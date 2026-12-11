class_name DroneCamera
extends Camera3D
## The drone's views (docs/DRONE_PLAN.md, "The views"; BACKLOG A21), camera_next to change:
## from the truck (the pilot's own eyes, where the real pilot looks from: turning to follow
## the drone out across the field, small out there), the drone's camera (the picture on the
## controller's screen: ahead and a little down, the way a pass is lined up), and behind it
## (a chase, for comfort).

const VIEWS := ["From the truck", "The drone's camera", "Behind it"]
const CHASE_BACK := 7.0  ## m behind it...
const CHASE_UP := 2.6  ## ...and over it
const FPV_DOWN := deg_to_rad(18.0)  ## the drone's camera, tipped down
const TURN_RATE := 4.0  ## a second: how fast the chase swings round
const CLEAR := 1.2  ## m over the ground, at least

signal view_changed(name: String)

var drone: SprayDrone
var eye := Vector3.ZERO  ## where the pilot stands (DroneTruck.pilot_eye)
var ground: Callable  ## (x, z) -> float: the terrain (NaN off the map)
var view := 0
var _behind := Vector3.BACK  ## the chase's offset's way, smoothed


func setup(d: SprayDrone, terrain: Callable) -> void:
	drone = d
	ground = terrain


func view_name() -> String:
	return VIEWS[view]


func snap() -> void:
	_behind = -drone.forward()
	_place(1.0)


func _process(delta: float) -> void:
	if drone == null or not current:
		return
	_place(1.0 - exp(-delta * TURN_RATE))


func _unhandled_input(event: InputEvent) -> void:
	if current and drone != null and event.is_action_pressed("camera_next"):
		view = (view + 1) % VIEWS.size()
		snap()
		view_changed.emit(view_name())
		get_viewport().set_input_as_handled()


func _place(follow: float) -> void:
	var at := drone.global_position
	match view:
		0:
			fov = 50.0
			global_position = eye
			if at.distance_to(eye) > 0.5:
				look_at(at, Vector3.UP)
		1:
			fov = 80.0
			var b := Basis(Vector3.UP, drone.heading) * Basis(Vector3.RIGHT, -FPV_DOWN)
			global_transform = Transform3D(b, at + drone.forward() * 0.55 + Vector3.UP * 0.05)
		_:
			fov = 68.0
			_behind = _behind.slerp(-drone.forward(), clampf(follow, 0.0, 1.0)).normalized()
			var p := at + _behind * CHASE_BACK + Vector3.UP * CHASE_UP
			var h := float(ground.call(p.x, p.z)) if ground.is_valid() else NAN
			if not is_nan(h):
				p.y = maxf(p.y, h + CLEAR)
			global_position = p
			look_at(at + Vector3.UP * 0.3, Vector3.UP)
