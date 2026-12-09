class_name Flight
extends Node3D
## A flight in the crop duster (docs/BACKLOG.md A10): the plane on the airpark's strip
## (Landmarks.airpark), flown by you (PlanePilot) or by a bot, with its camera (PlaneCamera) and its
## gauges (FlightHud). A crash puts it back on the strip a few seconds later; so does flying off the
## map (the corridor's detailed ground), with a warning on the way to the edge.

signal crashed(reason: String)

const RESET_AFTER := 3.5  ## s after a crash, back on the strip
const EDGE_LOOK := 350.0  ## m ahead: the edge of the map there, the warning's up
const OFF_MAP_HOLD := 3.0  ## s off the map: back on the strip

var plane: CropDuster
var camera: PlaneCamera
var hud: FlightHud
var sound: PlaneSound
var route: RouteData
var airpark := {}  ## Landmarks.airpark
var active := false
var pilot: Object = PlanePilot.new()  ## who flies it (anything with update(plane, delta))
var crashes := 0
var _since_crash := -1.0
var _off_map := 0.0


func setup(r: RouteData, park: Dictionary) -> void:
	route = r
	airpark = park
	plane = CropDuster.new()
	plane.visible = false
	plane.process_mode = Node.PROCESS_MODE_DISABLED
	plane.ground_height = func(p: Vector3) -> float: return route.terrain.height_at(p.x, p.z)
	add_child(plane)
	plane.crashed.connect(_on_crashed)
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


## Is there an airpark on this route to fly from?
func available() -> bool:
	return not airpark.is_empty()


## Where the plane starts (on the ground at the strip's start end, facing down it).
func start_spot() -> Transform3D:
	return airpark.start


## In the plane on the strip, the camera behind it and the gauges up.
func begin() -> void:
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
	var p := plane.global_position
	var here := route.terrain.height_at(p.x, p.z)
	var flat := Vector3(plane.velocity.x, 0.0, plane.velocity.z)
	var ahead := p + (flat.normalized() * EDGE_LOOK if flat.length() > 1.0 else Vector3.ZERO)
	var edge := is_nan(here) or is_nan(route.terrain.height_at(ahead.x, ahead.z))
	hud.warning = "The edge of the map: turn back" if edge else ""
	_off_map = _off_map + delta if is_nan(here) else 0.0
	if _off_map > OFF_MAP_HOLD:
		plane.crash("Flew off the map")
