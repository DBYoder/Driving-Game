class_name DroneFlight
extends Node3D
## A drone job (docs/BACKLOG.md A21): the DJI Agras T25 (SprayDrone) flown by hand from its
## truck (DroneTruck) at the edge of a strip of field the plane does badly (DroneJob), in real
## time. The truck's pad is where it takes off and lands: landed there, it gets a fresh
## battery (SWAP s) and its tank filled (FILL s from empty). With the strip done, landing on
## the pad finishes the job (job_done: main shows the pay, the same job card as the plane's).
##
## The pilot has to keep it in sight (Part 107): past SIGHT from the truck the gauges say so.
## A crash puts a new one on the pad a few seconds later, and costs its parts on the job.
##
## Your own pasture's thistles (BACKLOG A22: ThistleJob, farm_job()) fly the same way: the
## truck in the pasture, the patches growing there (ThistlePatches) and marked to spray. So does
## frost seeding its clover (CloverJob), the drone's spreading system on.
##
## Each job has its Route and A-B operations (ops: DroneRoute, BACKLOG A23), for the player's
## controller (DronePilot) to fly it by.
##
## The drone's the one the job's for (WorkOrder.drone: the T25, or the T50, BACKLOG A24), and
## the jobs are the strips, or with the T50 whole fields (`kind`). The truck keeps its
## batteries charging (DroneTruck.spares): landed, it gets the fullest, and its tank's filled
## by its size (SprayDrone.fill).

signal crashed(reason: String)
signal job_done(order: WorkOrder)

const RESET_AFTER := 3.5  ## s after a crash, back on the pad
const PAD_REACH := 4.0  ## m from the pad's middle: on it
const SWAP := 15.0  ## s to put a fresh battery in
const FILL := SprayDrone.FILL  ## s to fill the T25's empty tank (a 6 gal/min pump, 20 L; the T50's: SprayDrone.MODELS)
const SIGHT := 450.0  ## m from the pilot: past this, out of sight
const SPRAY_DROP := 0.27  ## m: the atomizers under its middle

var drone: SprayDrone
var camera: DroneCamera
var hud: DroneHud
var truck: DroneTruck
var route: RouteData
var airpark := {}  ## Landmarks.airpark (the operator's base: the jobs are round it)
var fields: Fields
var airspace: Airspace
var order: WorkOrder  ## the job
var job := 0  ## which job it is (DroneJob.pick)
var kind := "strip"  ## the jobs: "strip" (Drone jobs: DroneJob.pick) or "field" (Whole fields: DroneJob.pick_field)
var model := ""  ## the drone for the jobs (Drones.flies: the strips the smallest you've got, whole fields the biggest; "": the T25's strips, the T50's fields)
var daily := ""  ## (a drone job's never the daily job: main's job card asks)
var paid := false
var marker: FieldMarker
var thistles: ThistlePatches  ## your pasture's, on its job (farm_job)
var season_day := 196  ## the day of the year it's flown on (the thistles: rosettes or in flower)
var day := ""  ## the day the wind's for ("" today)
var active := false
var pilot: Object = DronePilot.new()  ## who flies it (anything with update(drone, delta))
var ops: DroneRoute  ## the job's Route and A-B (null: no job)
var crashes := 0
var _since_crash := -1.0
var _at_truck := 0.0  ## s landed on the pad, the motors off
var _redrawn := 0.0


func setup(r: RouteData, park: Dictionary, f: Fields = null, wires: PowerLines = null) -> void:
	route = r
	airpark = park
	fields = f if f != null else Fields.new(r)
	airspace = Airspace.new(r, wires)
	drone = SprayDrone.new()
	drone.airspace = airspace
	drone.visible = false
	drone.process_mode = Node.PROCESS_MODE_DISABLED
	drone.ground_height = func(p: Vector3) -> float: return route.terrain.height_at(p.x, p.z)
	drone.canopy = func(x: float, z: float) -> float:  # (the crop where CornField grows it)
		var crop := fields.crop_at(x, z)
		if (crop != Fields.CORN and crop != Fields.SOYBEANS) or CornField.clearance(route.terrain, x, z) < CornField.VERGE:
			return 0.0
		return CornCanopy.HEIGHT if crop == Fields.CORN else 0.3
	add_child(drone)
	drone.crashed.connect(_on_crashed)
	truck = DroneTruck.new()
	truck.visible = false
	add_child(truck)
	camera = DroneCamera.new()
	add_child(camera)
	camera.setup(drone, func(x: float, z: float) -> float: return route.terrain.height_at(x, z))
	hud = DroneHud.new()
	add_child(hud)
	hud.setup(drone)
	camera.view_changed.connect(hud.show_view)


## Is there an airpark on this route to work out of?
func available() -> bool:
	return not airpark.is_empty()


## Where it starts: the pad by the truck.
func start_spot() -> Transform3D:
	return Transform3D(truck.global_basis, truck.pad())


## At the truck by the job's field (new_job: its job, unless it's been set already), the
## drone on its pad, the camera by the pilot and the controller's screen up.
func begin() -> void:
	if order == null:
		new_job(job)
	active = true
	drone.mode = "M+"
	drone.process_mode = Node.PROCESS_MODE_INHERIT
	drone.visible = true
	drone.driver = pilot
	truck.visible = true
	reset()
	camera.make_current()
	hud.visible = true


func finish() -> void:
	active = false
	drone.driver = null
	drone.visible = false
	drone.process_mode = Node.PROCESS_MODE_DISABLED
	truck.visible = false
	hud.visible = false
	camera.clear_current(false)
	_drop_job()


## Job number `n` (DroneJob.pick, or pick_field for whole fields): its field marked, the
## truck parked by it.
func new_job(n: int) -> void:
	_drop_job()
	job = n
	var m := model if model != "" else ("t50" if kind == "field" else "t25")
	_take(DroneJob.pick_field(route, fields, airpark, n, m) if kind == "field" else DroneJob.pick(route, fields, airpark, n, m))


## Your own pasture's job (ThistleJob.make's `pick`, or CloverJob.make's): the truck in the
## pasture, its thistle patches growing there and marked; or the spreading system on for seed.
func farm_job(pick: Dictionary) -> void:
	_drop_job()
	_take(pick)
	if order == null:
		return
	if order.seeding:
		drone.set_seeder(true, CloverJob.load_area(order.drone))
	elif not order.spots.is_empty():
		thistles = ThistlePatches.new()
		add_child(thistles)
		thistles.setup(order.spots, route.terrain, season_day)


## The job `pick` ({order, truck}) taken: the field marked, the truck parked by it.
func _take(pick: Dictionary) -> void:
	if pick.is_empty():
		return
	order = pick.order
	if drone.model != order.drone:
		drone.set_model(order.drone)
	drone.battery = 1.0
	truck.fresh(drone.model)
	order.wind = wind()
	if not order.land.is_valid():  # (your own pasture's job knows its own: ThistleJob, CloverJob)
		order.land = WorkOrder.lookup(route, fields)
	var at: Transform3D = pick.truck
	var to_field := Vector3(order.rect.get_center().x, 0.0, order.rect.get_center().y) - at.origin
	truck.setup(1.0 if to_field.dot(at.basis.x) >= 0.0 else -1.0)  # (the pad on the field's side)
	truck.global_transform = at
	marker = FieldMarker.new()
	add_child(marker)
	marker.setup(order, route.terrain)
	hud.order = order
	hud.truck_at = truck.pad()
	hud.rig = truck
	ops = DroneRoute.new(order, truck.pad())
	hud.ops = ops
	camera.eye = truck.pilot_eye()
	hud.wind = order.wind
	drone.wind = Vector3(order.wind.x, 0.0, order.wind.y)
	paid = false


## The next job: another field.
func next_job() -> void:
	new_job(job + 1)


func _drop_job() -> void:
	if marker != null:
		marker.queue_free()
		marker = null
	if thistles != null:
		thistles.queue_free()
		thistles = null
	drone.set_seeder(false)
	order = null
	ops = null
	hud.order = null
	hud.ops = null
	hud.loading = false
	paid = false


## The day's wind (Wind.for_day), m/s on the ground's x/z.
func wind() -> Vector2:
	return Wind.for_day(day if day != "" else Challenge.today())


## On the pad, the motors off, a full tank and a fresh battery, facing the field.
func reset() -> void:
	if ops != null:  # (where it was, or crashed, its breakpoint; on the pad, it waits for go)
		ops.pause(drone)
	var had := drone.battery
	var pad := truck.pad()
	var to_field := Vector3.FORWARD
	if order != null:
		to_field = Vector3(order.rect.get_center().x - pad.x, 0.0, order.rect.get_center().y - pad.z)
	drone.place_on_ground(pad + Vector3.UP * 2.0, to_field)
	drone.battery = truck.swap(had)  # (the fullest of its own and the truck's)
	drone.forward_in = 0.0
	drone.side_in = 0.0
	drone.climb_in = 0.0
	drone.yaw_in = 0.0
	drone.spray = false
	if drone.mode == "Manual":
		drone.mode = "M+"
	_since_crash = -1.0
	_at_truck = 0.0
	hud.restart()
	hud.warning = ""
	camera.snap()


## Landed on the truck's pad.
func on_pad() -> bool:
	var p := drone.global_position
	var pad := truck.pad()
	return drone.on_ground and Vector2(p.x - pad.x, p.z - pad.z).length() < PAD_REACH


func _on_crashed(reason: String) -> void:
	crashes += 1
	if order != null and not paid:
		order.crashes += 1
	_since_crash = 0.0
	hud.message(reason, RESET_AFTER)
	crashed.emit(reason)


func _physics_process(delta: float) -> void:
	if not active:
		return
	if _since_crash >= 0.0:
		_since_crash += delta
		if _since_crash > RESET_AFTER:
			reset()
		return
	var p := drone.global_position
	if is_nan(route.terrain.height_at(p.x, p.z)):
		drone.crash("Flew off the map")
		return
	var far := Vector2(p.x - camera.eye.x, p.z - camera.eye.z).length() > SIGHT
	hud.warning = "Too far to see it: keep it in sight (Part 107)" if far else ""
	if pilot is DronePilot:
		var hand := pilot as DronePilot
		hand.route = ops
		if hand.said != "":
			hud.note(hand.said)
			hand.said = ""
	_work(delta)


## The job: the spray onto the field, the truck's battery and tank, and paid at the end.
func _work(delta: float) -> void:
	truck.charge(delta)
	var stopped := on_pad() and not drone.motors
	_at_truck = _at_truck + delta if stopped else 0.0
	if stopped:
		# Swapped for the fullest SWAP s after landing; waiting there, for a spare charged full.
		if _at_truck >= SWAP and (_at_truck - delta < SWAP or (truck.best() >= 1.0 and drone.battery < 1.0)):
			drone.battery = truck.swap(drone.battery)
		drone.tank = minf(drone.tank + delta / drone.fill, 1.0)
	hud.loading = stopped and (drone.tank < 1.0 or drone.battery < 1.0)
	if order == null or paid:
		return
	order.elapsed += delta
	if drone.sprayed > 0.0:
		# The swath's across the way it's going, whichever way its nose points: the atomizers
		# spin the spray out round it, and the rotors' wash carries it down (it flies a pass
		# backward or sideways as well as nose first).
		var p := drone.global_position
		var ground := route.terrain.height_at(p.x, p.z)
		var going := Vector3(drone.velocity.x, 0.0, drone.velocity.z)
		var across := drone.right() if going.length() < 0.5 else Vector3(-going.z, 0.0, going.x).normalized()
		order.spray(p, across, p.y - SPRAY_DROP - ground, drone.sprayed / SprayDrone.HOPPER_AREA, order.elapsed)
	_redrawn += delta
	if order.changed and marker != null and _redrawn > 0.1:
		marker.refresh()
		_redrawn = 0.0
	if order.done() and on_pad():
		paid = true
		if marker != null:
			marker.refresh()
		job_done.emit(order)
