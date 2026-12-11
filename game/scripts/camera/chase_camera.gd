class_name ChaseCamera
extends Camera3D
## Follows the car. camera_next cycles chase / in car / far chase / drone / hood. In the
## car you sit behind the wheel, with the dash in front of you (Cockpit).
## Runs in _process off the car's interpolated transform, so it stays smooth at any frame rate.

const MODES := [
	{"name": "Chase", "back": 6.5, "up": 2.3, "look_ahead": 6.0, "look_up": 0.9},
	{"name": "In car"},
	{"name": "Far chase", "back": 13.0, "up": 4.5, "look_ahead": 10.0, "look_up": 1.0},
	{"name": "Drone", "back": 60.0, "up": 42.0, "look_ahead": 50.0, "look_up": 0.0},
	{"name": "Hood", "back": -1.05, "up": 0.62, "look_ahead": 30.0, "look_up": 0.4},  # just ahead of the windshield
]
## The view shakes (if the setting's on; never from the drone): it jitters this many m with
## all four tires on a rumble strip, on the gravel or the grass at speed, and flat out...
const STRIP_SHAKE := 0.02
const ROUGH_SHAKE := 0.014
const SPEED_SHAKE := 0.004
const JOINT_KICK := 1.4  ## ...and drops (m/s, sprung back) as a bridge joint knocks the car

var car: Car
var mode := 0
var crash_cam := false  ## slowly circle the car (after a wreck)
var showroom := false  ## circle close and low, for the car-select screen
var reach := 0.0  ## m further back (and as far up, to see the pickup over the trailer) in the chase views: a trailer behind (HaulRun)
var _heading := Vector3.FORWARD
var _orbit := 0.0
var _boost_kick := 0.0  ## 0..1, eases in and out with the boost
var _dip := 0.0  ## m the view's dropped (a bridge joint's knock)...
var _dip_speed := 0.0  ## ...and how fast it's moving


func setup(c: Car) -> void:
	car = c
	near = 0.2
	far = 3300.0  # just past where the fog is total
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	snap()


func mode_name() -> String:
	return MODES[mode].name


## Jump straight to the follow position (after a respawn or camera change).
func snap() -> void:
	_heading = _flat_forward(car.get_global_transform_interpolated())
	_follow(1.0)


func _process(delta: float) -> void:
	if car == null:
		return
	var inside: bool = MODES[mode].name == "In car" and not showroom and not crash_cam
	_show_cockpit(inside)
	near = 0.03 if inside else 0.2
	if inside:
		cockpit().update(car, delta)
	if showroom:
		_circle(delta, 7.0, 1.4, 0.25, 50.0, 2.4)  # the car on the right, the garage panel on the left
	elif crash_cam:
		_circle(delta, 9.0, 3.5, 0.5, 60.0)
	else:
		_boost_kick = move_toward(_boost_kick, 1.0 if car.boost.active else 0.0, delta * (3.0 if car.boost.active else 1.2))
		_follow(1.0 - exp(-delta * 5.0))
		_rattle(delta)



## Shake the view: a jitter on a rumble strip, on the gravel or the grass, and a faint
## one flat out (too fast to see as anything but a blur), and a sprung dip at a bridge joint.
func _rattle(delta: float) -> void:
	var kick := car.jolt
	car.jolt = 0.0
	if not Settings.shake or MODES[mode].name == "Drone":
		_dip = 0.0
		_dip_speed = 0.0
		return
	var speed := car.linear_velocity.length()
	var rough := 0.0
	for w: Car.Wheel in car.wheels:
		if w.grounded and w.surface != "asphalt":
			rough += 1.0 / car.wheels.size()
	var shake := STRIP_SHAKE * car.rumble_strip + ROUGH_SHAKE * rough * smoothstep(3.0, 20.0, speed) \
		+ SPEED_SHAKE * smoothstep(35.0, 70.0, speed)
	_dip_speed += -kick * JOINT_KICK + (-_dip * 400.0 - _dip_speed * 24.0) * delta
	_dip += _dip_speed * delta
	var b := global_basis
	global_position += (b.x * randf_range(-0.4, 0.4) + b.y * randf_range(-1.0, 1.0)) * shake + b.y * _dip


## Circle the car; `aside` shifts it that far to the right of the frame.
func _circle(delta: float, radius: float, height: float, rate: float, view: float, aside := 0.0) -> void:
	var target := car.get_global_transform_interpolated().origin
	_orbit += delta * rate
	var pos := target + Vector3(cos(_orbit) * radius, height, sin(_orbit) * radius)
	var ground := car.route.terrain.height_at(pos.x, pos.z)
	if not is_nan(ground):
		pos.y = maxf(pos.y, ground + 1.0)
	global_position = pos
	var right := (target - pos).cross(Vector3.UP).normalized()
	look_at(target + Vector3.UP * 0.5 - right * aside, Vector3.UP)
	fov = view


func _unhandled_input(event: InputEvent) -> void:
	if not current:  # (another camera's up: the crop duster's, the Casey's)
		return
	if event.is_action_pressed("camera_next"):
		mode = (mode + 1) % MODES.size()
		snap()


func _follow(blend: float) -> void:
	var xf := car.get_global_transform_interpolated()
	var m: Dictionary = MODES[mode]
	if m.name == "In car":
		var body := car.model.body_node()
		global_transform = xf * car.model.transform * body.transform * cockpit().eye
		fov = Cockpit.FOV + 8.0 * _boost_kick
		return
	if m.name == "Hood":
		global_transform = xf * Transform3D(Basis.IDENTITY, Vector3(0, m.up, m.back))
		fov = 75.0 + 12.0 * _boost_kick
		return
	# Swing behind the direction of travel with a little lag, ignoring pitch and roll.
	_heading = _heading.slerp(_flat_forward(xf), blend).normalized()
	var extra := reach if m.name != "Drone" else 0.0
	var pos: Vector3 = xf.origin - _heading * (m.back + extra) * (1.0 + 0.25 * _boost_kick) + Vector3.UP * (m.up + extra)
	var ground := car.route.terrain.height_at(pos.x, pos.z)
	if not is_nan(ground):
		pos.y = maxf(pos.y, ground + 0.8)
	global_position = pos
	look_at(xf.origin + _heading * m.look_ahead + Vector3.UP * m.look_up, Vector3.UP)
	# A wider view at speed sells the sense of speed.
	# Boosting, it widens more and drops back a little, so the car pulls away from you.
	fov = lerpf(68.0, 82.0, clampf(car.linear_velocity.length() / 45.0, 0.0, 1.0)) + 12.0 * _boost_kick


## The car's inside (built the first time it's needed, and again for a new car).
func cockpit() -> Cockpit:
	var body := car.model.body_node()
	var c := body.get_node_or_null("Cockpit") as Cockpit
	if c == null:
		c = Cockpit.new()
		c.name = "Cockpit"
		body.add_child(c)
		c.build(car.stats)
	return c


func _show_cockpit(on: bool) -> void:
	if on:
		if not cockpit().active:
			cockpit().active = true
			car.model.show_cabin_floor(false)
	elif car.model and car.model.body_node():
		var c := car.model.body_node().get_node_or_null("Cockpit") as Cockpit
		if c and c.active:
			c.active = false
			car.model.show_cabin_floor(true)


func _flat_forward(xf: Transform3D) -> Vector3:
	var f := -xf.basis.z
	f.y = 0.0
	return f.normalized() if f.length() > 0.01 else _heading
