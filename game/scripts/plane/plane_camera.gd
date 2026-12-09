class_name PlaneCamera
extends Camera3D
## Follows the crop duster (Flight): behind it and a little above, along the way it's going (a
## climb or a dive taken in part), looking past it, the horizon tipping with a share of its bank.
## camera_next cycles the chase, a far chase and the cockpit (the pilot's eye, the plane hidden).

const VIEWS := [
	{"name": "Chase", "back": 15.0, "up": 3.2, "fov": 70.0},
	{"name": "Far chase", "back": 34.0, "up": 7.0, "fov": 62.0},
	{"name": "Cockpit", "back": 0.0, "up": 0.0, "fov": 78.0},
]
const BANK_SHARE := 0.35  ## of the plane's bank the chase's horizon takes
const PATH_SHARE := 0.55  ## of a climb or a dive the chase follows
const TURN_RATE := 3.0  ## a second: how fast the chase swings round behind
const EYE := Vector3(0.0, 1.5, 0.7)  ## the pilot's eye, in the plane
const CLEAR := 1.5  ## m over the ground, at least

signal view_changed(name: String)

var plane: CropDuster
var ground: Callable  ## (x, z) -> float: the terrain (NaN off the map)
var view := 0
var _dir := Vector3.FORWARD  ## the chase's look, smoothed
var _roll := 0.0


func setup(p: CropDuster, terrain: Callable) -> void:
	plane = p
	ground = terrain


func view_name() -> String:
	return String(VIEWS[view].name)


func snap() -> void:
	_dir = _wanted_dir()
	_roll = 0.0
	_place(1.0)


func _process(delta: float) -> void:
	if plane == null or not current:
		return
	_place(1.0 - exp(-delta * TURN_RATE))


func _unhandled_input(event: InputEvent) -> void:
	if current and plane != null and event.is_action_pressed("camera_next"):
		view = (view + 1) % VIEWS.size()
		snap()
		view_changed.emit(view_name())
		get_viewport().set_input_as_handled()


## Where the chase looks: the way it's going (its nose, slow on the ground), the climb or dive
## taken in part.
func _wanted_dir() -> Vector3:
	var nose := -plane.global_basis.z
	var path := plane.velocity.normalized() if plane.speed() > 8.0 else nose
	var flat := Vector3(path.x, 0.0, path.z)
	if flat.length() < 0.1:
		flat = Vector3(nose.x, 0.0, nose.z)
	flat = flat.normalized()
	return flat.lerp(path, PATH_SHARE if not plane.on_ground else 0.0).normalized()


func _place(blend: float) -> void:
	var xf := plane.get_global_transform_interpolated()
	var v: Dictionary = VIEWS[view]
	var cockpit: bool = v.name == "Cockpit"
	plane.visible = not cockpit
	fov = float(v.fov)
	if cockpit:
		global_transform = xf * Transform3D(Basis.IDENTITY, EYE)
		return
	_dir = _dir.slerp(_wanted_dir(), blend).normalized()
	_roll = lerpf(_roll, plane.bank() * BANK_SHARE, blend)
	var pos := xf.origin - _dir * float(v.back) + Vector3.UP * float(v.up)
	var h: float = ground.call(pos.x, pos.z) if ground.is_valid() else NAN
	if not is_nan(h):
		pos.y = maxf(pos.y, h + CLEAR)
	global_position = pos
	var target := xf.origin + _dir * 25.0 + Vector3.UP * 1.0
	var up := Vector3.UP.rotated(_dir, -_roll) if absf(_dir.y) < 0.95 else Vector3.UP
	look_at(target, up)
