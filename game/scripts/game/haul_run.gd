class_name HaulRun
extends Node
## The haul (docs/BACKLOG.md A8): your cattle to Thursday's sale in your own pickup and stock
## trailer. From your farm's lane on Highway 22 west of Kalona, east into town through the
## 4-way, along E Ave to 9th St, up 9th St to the Kalona Sales Barn, and backed up to one of
## its chutes. How you drive is how they get there (Haul: the trailer's own ride, and what
## the rig hits). Main starts it from the farm's Go to the sale (begin()) and takes it back
## when it's over (`over`): unloaded at a chute, or wrecked (the trucker brings them after all).

signal over(haul: Haul)

const FARM := Vector2(2535.0, -1037.5)  ## your farm's lane, on Highway 22 west of town (world x, z): the rig pulls out east
## Where it goes, in turn (world x, z), and what each is called on the way.
const WAYPOINTS := [[Vector2(5120.0, -1093.0), "the 4-way stop"], [Vector2(6240.0, -1110.0), "9th St"],
	[Vector2(6250.0, -711.0), "the sale barn"], [Vector2(6279.0, -703.0), "the chutes"]]
const REACHED := 20.0  ## m from a waypoint: on to the next
const DOCK_GAP := 2.0  ## m: the trailer's gate this near a chute's mouth...
const DOCK_ANGLE := deg_to_rad(25.0)  ## ...lined up with it this near...
const DOCK_STILL := 0.4  ## ...stopped (m/s)...
const DOCK_HOLD := 1.0  ## ...this long: they're unloaded
const YARD := 40.0  ## m from the chutes: in the yard
const YARD_HAND := 150.0  ## s in the yard without getting backed up: the yard hand backs it in for you
const WRECK_HOLD := 3.0  ## s after a wreck before it's over
const CAMERA_REACH := 9.0  ## m further back (and as far up) the chase camera sits, to see the pickup over the trailer

var car: Car
var camera: ChaseCamera
var trailer: StockTrailer
var haul: Haul
var docks: Array = []  ## the chutes (Landmarks.sale_barn.docks): Transform3D, z out toward the yard
var head := 0
var active := false
var next := 0  ## the next of WAYPOINTS
var docked := -1  ## the chute it was backed up to (-1: none yet; -2: the yard hand did it)
var _hold := 0.0
var _yard_time := 0.0
var _wrecked_time := -1.0


func setup(car_: Car, camera_: ChaseCamera, docks_: Array) -> void:
	car = car_
	camera = camera_
	docks = docks_
	trailer = StockTrailer.new()
	trailer.visible = false
	add_child(trailer)
	trailer.struck.connect(func(damage: float):
		if active:
			haul.knock(damage))
	car.hit.connect(func(damage: float, _smash: bool):
		if active:
			haul.knock(damage))


## Off to the sale with `head` head of about `weight` lb (`breeds`: their coats), the trailer
## hooked on, pulled out of the farm's lane. The car's already the pickup.
func begin(head_: int, weight: float, breeds: Array) -> void:
	head = head_
	haul = Haul.new()
	active = true
	next = 0
	docked = -1
	_hold = 0.0
	_yard_time = 0.0
	_wrecked_time = -1.0
	trailer.load_cattle(head, weight, breeds)
	trailer.visible = true
	trailer.hook(car)
	if camera:
		camera.reach = CAMERA_REACH
	put_at_farm()


## The rig at the farm's lane, pointed east on 22 in the eastbound lane.
func put_at_farm() -> void:
	var s := car.route.nearest_station(Vector3(FARM.x, 0.0, FARM.y))
	var east := _flat(car.route.position_at(s + 5.0) - car.route.position_at(s - 5.0))
	if east.x < 0.0:
		east = -east
	var right := Vector3(-east.z, 0.0, east.x)
	car.station = s
	car.place_on(car.route.position_at(s) + right * car.route.lane_offset(s), east)
	trailer.lay_out()
	if camera and camera.car:
		camera.snap()


## The rig lined up with chute `i`, the trailer's gate `gap` m out from its mouth, the pickup
## pointed out into the yard (the QA walk and pictures; main builds the world there first).
func put_at_dock(i: int, gap := 0.0) -> void:
	var d: Transform3D = docks[i]
	var out := _flat(d.basis.z)
	var at := d.origin + out * (gap + StockTrailer.BOX.y + StockTrailer.REACH + StockTrailer.hitch_of(car.stats).z)
	next = WAYPOINTS.size() - 1
	car.place_on(Vector3(at.x, _ground(at), at.z), out)
	trailer.lay_out()
	if camera and camera.car:
		camera.snap()


## Done with it: the trailer off, the camera back in.
func finish() -> void:
	active = false
	trailer.visible = false
	trailer.car = null
	if camera:
		camera.reach = 0.0


## The tow truck: back where the haul was going, at the last place it passed (or the farm).
## (Main builds the world round tow_spot() first.)
func tow() -> void:
	if next == 0:
		put_at_farm()
		return
	var from: Vector2 = WAYPOINTS[next - 1][0]
	var to: Vector2 = WAYPOINTS[next][0]
	var at := tow_spot()
	car.place_on(Vector3(at.x, _ground(at), at.z), Vector3(to.x - from.x, 0.0, to.y - from.y))
	trailer.lay_out()
	if camera and camera.car:
		camera.snap()


## Where the tow truck leaves the rig (tow()).
func tow_spot() -> Vector3:
	var at: Vector2 = FARM if next == 0 else WAYPOINTS[next - 1][0]
	return Vector3(at.x, 0.0, at.y)


## The ground's height at `p` (x, z): the world's surfaces there (a road, the yard), or the
## terrain's.
func _ground(p: Vector3) -> float:
	if car.is_inside_tree():
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 1000.0, p.z), Vector3(p.x, -1000.0, p.z), 1 << (Car.WORLD_LAYER - 1))
		q.exclude = [car.get_rid()]
		var hit := car.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			return float(hit.position.y)
	var h := car.route.terrain.height_at(p.x, p.z)
	return 0.0 if is_nan(h) else h


func _physics_process(delta: float) -> void:
	if not active:
		return
	car.boost.reset()  # (no boost, with cattle on)
	haul.feel(trailer.accel, delta)
	if _wrecked_time >= 0.0:
		_wrecked_time += delta
		if _wrecked_time > WRECK_HOLD:
			_end()
		return
	var at := Vector2(car.global_position.x, car.global_position.z)
	while next < WAYPOINTS.size() - 1 and at.distance_to(WAYPOINTS[next][0]) < REACHED:
		next += 1
	var chutes: Vector2 = WAYPOINTS[-1][0]
	if at.distance_to(chutes) < YARD:
		next = WAYPOINTS.size() - 1
		_yard_time += delta
	var chute := at_chute()
	_hold = _hold + delta if chute >= 0 and car.linear_velocity.length() < DOCK_STILL else 0.0
	if _hold >= DOCK_HOLD:
		docked = chute
		_end()
	elif _yard_time >= YARD_HAND:
		docked = -2
		_end()


## The rig's wrecked (rolled, or totaled): the trucker comes for them.
func wrecked() -> void:
	if active and _wrecked_time < 0.0:
		haul.wreck()
		_wrecked_time = 0.0


## The chute the trailer's backed up to (its gate at the mouth, lined up), or -1.
func at_chute() -> int:
	var gate := _gate()
	var back := _flat(trailer.global_transform.basis.z)
	for i in docks.size():
		var d: Transform3D = docks[i]
		var gap := Vector2(gate.x - d.origin.x, gate.z - d.origin.z).length()
		if gap < DOCK_GAP and back.angle_to(_flat(-d.basis.z)) < DOCK_ANGLE:
			return i
	return -1


## The trailer's back gate, at its floor (world).
func _gate() -> Vector3:
	return trailer.global_transform * Vector3(0.0, StockTrailer.FLOOR, StockTrailer.BOX.y)


func _end() -> void:
	var h := haul
	finish()
	over.emit(h)


## What the HUD says: [the top line, the way on, the big message, the cattle's word, its color].
func status() -> Array:
	var top := "HAULING %d HEAD TO THE SALE  ·  %s" % [head, car.stats.display_name]
	var at := Vector2(car.global_position.x, car.global_position.z)
	var target: Vector2 = WAYPOINTS[next][0]
	var to := target - at
	if next == WAYPOINTS.size() - 1 and not docks.is_empty():  # (the last bit: from the trailer's gate to the nearest chute)
		var gate := _gate()
		var nearest: Vector3 = docks[0].origin
		for d: Transform3D in docks:
			if Vector2(d.origin.x - gate.x, d.origin.z - gate.z).length() < Vector2(nearest.x - gate.x, nearest.z - gate.z).length():
				nearest = d.origin
		to = Vector2(nearest.x - gate.x, nearest.z - gate.z)
	var place := String(WAYPOINTS[next][1])
	var far := Hud.distance_text(to.length()) if to.length() > 30.0 else "%d ft" % roundi(to.length() * Hud.FEET)  # (backing in: to the foot)
	var way := "%s: %s %s" % [place[0].to_upper() + place.substr(1), far, _arrow(to)]
	var message := ""
	if _wrecked_time >= 0.0:
		message = "WRECKED: THE TRUCKER'S COMING FOR THEM"
	elif _hold > 0.0:
		message = "Hold it there..."
	elif next == WAYPOINTS.size() - 1 and at.distance_to(target) < YARD:
		message = "Back the trailer up to a chute (hold brake to back up)"
	var ride := Haul.ride_for(haul.stress)
	var word := "riding easy" if haul.jostle < 0.35 else ("shifting" if haul.jostle < 0.6 else "thrown around!")
	var color := Color(0.6, 1.0, 0.55) if haul.jostle < 0.35 else (Look.GOLD if haul.jostle < 0.6 else Color(1.0, 0.4, 0.35))
	return [top, way + "\nThe ride so far: %s" % ride, message, "The cattle: " + word, color]


## Which way `to` is (world x, z) from where the pickup's pointed, in words.
func _arrow(to: Vector2) -> String:
	var fwd := _flat(-car.global_transform.basis.z)
	var angle := Vector2(fwd.x, fwd.z).angle_to(to)  # (+: to the right, in x-east z-south)
	var ways := ["ahead", "ahead on the right", "to the right", "behind, on the right", "behind you",
		"behind, on the left", "to the left", "ahead on the left"]
	return ways[posmod(roundi(angle / (PI / 4.0)), 8)]


static func _flat(v: Vector3) -> Vector3:
	var f := Vector3(v.x, 0.0, v.z)
	return f.normalized() if f.length() > 0.001 else Vector3.FORWARD
