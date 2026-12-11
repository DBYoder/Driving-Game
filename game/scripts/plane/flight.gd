class_name Flight
extends Node3D
## A flight in the crop duster (docs/BACKLOG.md A10): the plane on the airpark's strip
## (Landmarks.airpark), flown by you (PlanePilot) or by a bot, with its camera (PlaneCamera) and its
## gauges (FlightHud). A crash puts it back on the strip a few seconds later; so does flying off the
## map (the corridor's detailed ground), with a warning on the way to the edge.
##
## On a job (begin(true), BACKLOG A10 part 3) there's a work order (WorkOrder): a field marked on
## the ground (FieldMarker) to spray. Stopped on the strip, the tender truck by the hangar fills
## the hopper; with the field done, stopping on the strip finishes the job (job_done: main shows
## the pay).
##
## The daily job (begin(true, day), BACKLOG A14) is the same for everyone that day: its field
## (daily_job) and its wind (Wind.for_day). Its pay goes on that day's leaderboard.

signal crashed(reason: String)
signal job_done(order: WorkOrder)

const RESET_AFTER := 3.5  ## s after a crash, back on the strip
const EDGE_LOOK := 350.0  ## m ahead: the edge of the map there, the warning's up
const OFF_MAP_HOLD := 3.0  ## s off the map: back on the strip
const RELOAD_SECONDS := 10.0  ## s to fill an empty hopper, stopped on the strip
const BOOM_UP := 0.85  ## m: the boom over the wheels' bottoms
const NOSE := 2.2  ## m ahead of the middle: the propeller and the windshield (where a bird hits)...
const NOSE_REACH := 1.6  ## ...and how far round it

var plane: CropDuster
var camera: PlaneCamera
var hud: FlightHud
var sound: PlaneSound
var route: RouteData
var airpark := {}  ## Landmarks.airpark
var fields: Fields  ## what's growing where (the jobs are on corn and soybeans)
var airspace: Airspace  ## the wires and the trees' crowns, to hit or fly under
var livestock: Livestock  ## the cattle to spook and the flock to hit (Main's; null: none)
var order: WorkOrder  ## the job (null: a free flight)
var job := 0  ## which job it is (WorkOrder.pick)
var daily := ""  ## the day of the daily job being flown ("": a free job)
var kit := {}  ## what the farm's bought the plane (DusterKit): on free jobs, not the daily job
var paid := false  ## the job's finished
var marker: FieldMarker
var day := ""  ## the day the wind's for (Wind: "" today; the QA walk's is fixed)
var tender: MeshInstance3D  ## the tender truck by the hangar
var active := false
var pilot: Object = PlanePilot.new()  ## who flies it (anything with update(plane, delta))
var crashes := 0
var _since_crash := -1.0
var _off_map := 0.0
var _redrawn := 0.0  ## s since the field's tint was redrawn


func setup(r: RouteData, park: Dictionary, f: Fields = null, wires: PowerLines = null) -> void:
	route = r
	airpark = park
	fields = f if f != null else Fields.new(r)
	airspace = Airspace.new(r, wires)
	airspace.flew_under.connect(_on_under)
	plane = CropDuster.new()
	plane.airspace = airspace
	plane.visible = false
	plane.process_mode = Node.PROCESS_MODE_DISABLED
	plane.ground_height = func(p: Vector3) -> float: return route.terrain.height_at(p.x, p.z)
	add_child(plane)
	plane.crashed.connect(_on_crashed)
	plane.bird_struck.connect(_on_bird_struck)
	camera = PlaneCamera.new()
	add_child(camera)
	camera.setup(plane, func(x: float, z: float) -> float: return route.terrain.height_at(x, z))
	hud = FlightHud.new()
	add_child(hud)
	hud.setup(plane)
	camera.view_changed.connect(hud.show_view)
	sound = PlaneSound.new()
	sound.plane = plane
	add_child(sound)
	if available():
		_park_tender()


## Is there an airpark on this route to fly from?
func available() -> bool:
	return not airpark.is_empty()


## Where the plane starts (on the ground at the strip's start end, facing down it).
func start_spot() -> Transform3D:
	return airpark.start


## In the plane on the strip, the camera behind it and the gauges up; on a job (`working`), the
## next work order, or `daily_day`'s daily job.
func begin(working := false, daily_day := "") -> void:
	daily = daily_day if working else ""
	plane.fit({} if daily != "" else kit)  # (the daily job's flown with the stock plane)
	if daily != "":
		new_job(daily_job(daily))
	elif working:
		new_job(job)
	else:
		_drop_job()
	hud.daily = daily != ""
	_set_wind()
	active = true
	plane.process_mode = Node.PROCESS_MODE_INHERIT
	plane.visible = true
	plane.driver = pilot
	reset()
	camera.make_current()
	hud.visible = true
	sound.on = true


func finish() -> void:
	active = false
	plane.driver = null
	plane.visible = false
	plane.process_mode = Node.PROCESS_MODE_DISABLED
	hud.visible = false
	sound.on = false
	camera.clear_current(false)
	_drop_job()


## Work order number `n` (WorkOrder.pick): its field marked, the hopper full, nothing sprayed.
func new_job(n: int) -> void:
	_drop_job()
	job = n
	order = WorkOrder.pick(route, fields, airpark, n)
	if order == null:
		return
	order.wind = wind()
	order.swath = plane.swath
	order.land = WorkOrder.lookup(route, fields)
	marker = FieldMarker.new()
	add_child(marker)
	marker.setup(order, route.terrain)
	hud.order = order
	paid = false


## The next free job (after the daily job, too): another field.
func next_job() -> void:
	daily = ""
	hud.daily = false
	plane.fit(kit)
	new_job(job + 1)
	_set_wind()


func _drop_job() -> void:
	if marker != null:
		marker.queue_free()
		marker = null
	order = null
	hud.order = null
	hud.loading = false
	paid = false


## The day's wind on the gauges, the windsock and the plane (it flies in it: A16).
func _set_wind() -> void:
	hud.wind = wind()
	plane.wind = Vector3(hud.wind.x, 0.0, hud.wind.y)
	if airpark.get("windsock") != null:
		(airpark.windsock as Windsock).set_wind(hud.wind)


## The day's wind (Wind.for_day), m/s on the ground's x/z: the daily job's day's, on one.
func wind() -> Vector2:
	var d := day
	if d == "":
		d = daily if daily != "" else Challenge.today()
	return Wind.for_day(d)


## `day`'s daily job: its WorkOrder.pick number, the same for everyone (clear of the free
## jobs' first thousand).
static func daily_job(day_: String) -> int:
	return 1000 + posmod(hash("dusting " + day_), 1000000)


## Is (x, z) on the strip (or just off its edge)?
func on_strip(p: Vector3) -> bool:
	var a: Vector3 = airpark.a
	var b: Vector3 = airpark.b
	var q := Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), Vector2(a.x, a.z), Vector2(b.x, b.z))
	return q.distance_to(Vector2(p.x, p.z)) < float(airpark.half_width) + 5.0


## The tender truck (a grain truck, its box full of the mix) parked on the apron by the hangar.
func _park_tender() -> void:
	var hangar: Rect2 = airpark.hangar
	var rng := RandomNumberGenerator.new()
	rng.seed = 22
	tender = MeshInstance3D.new()
	tender.mesh = TrafficModels.build("grain_truck", rng)
	var at := Vector3(hangar.position.x - 9.0, 0.0, hangar.end.y - 3.0)
	at.y = route.terrain.height_at(at.x, at.z)
	tender.transform = Transform3D(Basis(Vector3.UP, PI / 2.0), at)  # (facing the strip, west)
	add_child(tender)


## Back on the strip at its start end, stopped, the hopper full.
func reset() -> void:
	var at := start_spot()
	plane.place_on_ground(at.origin + Vector3.UP * 2.0, -at.basis.z)
	plane.pitch_in = 0.0
	plane.roll_in = 0.0
	plane.throttle_in = 0.0
	plane.spray = false
	_since_crash = -1.0
	_off_map = 0.0
	hud.restart()
	hud.warning = ""
	camera.snap()


func _on_crashed(reason: String) -> void:
	crashes += 1
	if order != null and not paid:
		order.crashes += 1
	_since_crash = 0.0
	hud.message(reason, RESET_AFTER)
	crashed.emit(reason)


## A bird through the windshield (CropDuster.strike_bird).
func _on_bird_struck() -> void:
	hud.message("Bird strike!", 2.5)


## Under span `span` of the wires: on a job, the first time under it, paid for (WorkOrder).
func _on_under(span: int) -> void:
	hud.message("Under the wires!", 1.5)
	if order != null and not paid:
		order.under[span] = true


func _physics_process(delta: float) -> void:
	if not active:
		return
	if _since_crash >= 0.0:
		_since_crash += delta
		if _since_crash > RESET_AFTER:
			reset()
		return
	var p := plane.global_position
	var here := route.terrain.height_at(p.x, p.z)
	var flat := Vector3(plane.velocity.x, 0.0, plane.velocity.z)
	var ahead := p + (flat.normalized() * EDGE_LOOK if flat.length() > 1.0 else Vector3.ZERO)
	var edge := is_nan(here) or is_nan(route.terrain.height_at(ahead.x, ahead.z))
	hud.warning = "The edge of the map: turn back" if edge else ""
	_off_map = _off_map + delta if is_nan(here) else 0.0
	if _off_map > OFF_MAP_HOLD:
		plane.crash("Flew off the map")
		return
	_wildlife()
	_work(delta)


## The flock in the way (a bird strike) and the cattle under a low pass (spooked: on a job,
## counted against it, WorkOrder.buzzed).
func _wildlife() -> void:
	if livestock == null or plane.on_ground or plane.wrecked != "":
		return
	var p := plane.global_position
	if livestock.bird_in_the_way(p - plane.global_basis.z * NOSE, NOSE_REACH):
		plane.strike_bird()
	var spooked := livestock.scare(p, plane.height())
	if spooked > 0:
		if order != null and not paid:
			order.buzzed += spooked
		hud.message("Spooked the cattle!", 1.5)


## The job: the spray onto the field, the hopper filled on the strip, and paid at the end.
func _work(delta: float) -> void:
	var stopped := plane.on_ground and plane.speed() < 1.0 and on_strip(plane.global_position)
	hud.loading = stopped and plane.hopper < 1.0
	if hud.loading:
		plane.hopper = minf(plane.hopper + delta / (RELOAD_SECONDS * plane.loads()), 1.0)  # (a bigger one takes longer)
	if order == null or paid:
		return
	order.elapsed += delta
	if plane.spraying():
		order.spray(plane.global_position, plane.global_basis.x, plane.height() + BOOM_UP,
			minf(delta / CropDuster.SPRAY_SECONDS, plane.hopper * plane.loads()), order.elapsed)  # (in stock hoppers)
	_redrawn += delta
	if order.changed and marker != null and _redrawn > 0.1:
		marker.refresh()
		_redrawn = 0.0
	if order.done() and stopped:
		paid = true
		if marker != null:
			marker.refresh()
		job_done.emit(order)
