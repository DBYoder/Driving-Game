class_name CropDuster
extends Node3D
## The ag plane (docs/BACKLOG.md A10): a single-seat, low-wing crop duster after the Piper
## Pawnee, yellow, with its hopper ahead of a high cockpit and a spray boom along the wing's
## trailing edge.
##
## It flies by an arcade flight model of its own, not the physics engine's. Pitch is a real
## plane's: hands off, the nose follows the air at a trim angle, so it holds its airspeed
## (about 100 mph loaded) and the throttle makes it climb or sink; the stick moves the nose
## off that angle (back to slow down and climb, forward to dive). Roll is an arcade's: the
## stick sets a bank (up to 60°) and it holds it, banked, the nose comes round with the turn
## and the nose comes up enough to hold its height; off the stick it rolls level. The wing's
## lift grows with its angle to the air up to the stall, then falls away, and past the stall
## the nose drops. Drag grows with lift. The propeller's thrust is power-limited (strong
## slow, less fast). Near the ground the wing lifts more (ground effect). On the ground it
## rolls on its wheels and steers with the rudder; eased back at about 60 mph it flies. A
## hard landing, a wingtip or the nose in the ground, or flying into anything, wrecks it
## (`crashed`).
##
## A full hopper is 570 kg heavier, so it stalls faster; spraying (`spray`) empties it. The
## farm can buy it a bigger hopper and a wider boom (fit: DusterKit).
## The origin is the center of gravity, at the wing; -z is forward.
##
## It flies in the air, and the air moves (`wind`, the day's: docs/BACKLOG.md A16): the lift,
## the drag, the propeller and the controls go by its airspeed, so it's carried along with the
## wind. Flying a line across it means crabbing into it, the nose off the line; into a headwind
## it's off the ground at less speed over it; on its wheels, the tires hold it straight.

signal crashed(reason: String)
signal bird_struck  ## a bird through the windshield (strike_bird): not a crash

const G := 9.8
const RHO := 1.225  ## kg/m³, the air
const EMPTY_MASS := 800.0  ## kg, with fuel and the pilot
const HOPPER_KG := 570.0  ## a full hopper (150 gal)
const WING_AREA := 17.0  ## m²
const WINGSPAN := 11.0
const CL0 := 0.5  ## lift at no angle (a cambered wing): about level at cruise
const CL_SLOPE := 5.0  ## a radian
const STALL_ALPHA := deg_to_rad(15.0)
const STALLED_CL := 0.55  ## of the lift at the stall, past it
const CD0 := 0.06  ## an ag plane's: spray booms, struts, the gear
const K_INDUCED := 0.06
const SIDE_FORCE := 1.2  ## how hard the air pushes it straight (sideslip)
const POWER := 150000.0  ## W, at the propeller (235 hp, a little generous)
const STATIC_THRUST := 4000.0  ## N, at a standstill
const GROUND_EFFECT := 0.25  ## more lift at the ground, fading out a wingspan up
const TRIM_ALPHA := deg_to_rad(1.6)  ## the wing's angle to the air, hands off
const WEATHERVANE := 2.0  ## a second: how fast the nose swings back to it
const ROLL_RATE := deg_to_rad(80.0)  ## a second, at most
const BANK_GAIN := 3.0  ## a second: how hard it rolls to the bank the stick asks
const PITCH_RATE := deg_to_rad(35.0)  ## a second, full stick (so full stick is 17.5° more angle)
const MAX_BANK := deg_to_rad(60.0)
const STALL_DROP := deg_to_rad(40.0)  ## a second, the nose down past the stall
const FULL_CONTROL := 30.0  ## m/s: the controls have all their bite from here
const THROTTLE_RATE := 0.8  ## a second, the throttle's travel
const GEAR_HEIGHT := 1.35  ## m, the center of gravity over the main wheels' bottoms
const MAIN_GEAR_Z := -0.55  ## the main wheels, ahead of the center of gravity
const TAIL_WHEEL := Vector2(4.2, -0.75)  ## (z, y): the tailwheel's bottom
const ROLLING := 0.04  ## rolling resistance, a share of its weight on the wheels
const BRAKES := 4.0  ## m/s² at idle on the ground
const HELD := 0.3  ## m/s: slower than this at idle on the ground, the brakes hold it still
const TAXI_TURN := deg_to_rad(45.0)  ## a second, full rudder, slow
const TIRE_GRIP := 6.0  ## a second: how fast the tires take out a skid
const TAIL_DOWN := 0.1257  ## rad (7.2°): sitting on its tailwheel (atan(0.6 / 4.75))
const TAIL_UP_SPEED := 18.0  ## m/s: the tail's up, rolling
const COUGH_SECONDS := 4.0  ## after a bird strike, the engine coughs this long...
const COUGH_POWER := 0.35  ## ...giving about this share of its power, sputtering
const CRASH_SINK := 4.0  ## m/s down at touchdown: more is a crash
const CRASH_BANK := deg_to_rad(10.0)  ## banked more than this at touchdown (a wingtip is 12°)
const SPRAY_SECONDS := 75.0  ## a full hopper sprayed out
const YELLOW := Color(0.95, 0.74, 0.08)
const DARK := Color(0.12, 0.12, 0.13)
const WHITE := Color(0.93, 0.93, 0.9)
const GLASS := Color(0.2, 0.28, 0.32)

var velocity := Vector3.ZERO
var throttle := 0.0  ## 0..1, where the throttle's set (the driver moves it)
var pitch_in := 0.0  ## -1 (nose down) .. 1 (nose up)
var roll_in := 0.0  ## -1 (left) .. 1 (right)
var throttle_in := 0.0  ## -1 (back) .. 1 (forward): moves the throttle
var spray := false  ## the spray valve, held open
var hopper := 1.0  ## how full, 0..1
var hopper_kg := HOPPER_KG  ## a full hopper's load (fit: the bigger one's more)
var spray_seconds := SPRAY_SECONDS  ## how long a full hopper sprays (the bigger one's longer)
var swath := WorkOrder.SWATH  ## m across, under the boom (fit: the wider one's wider)
var driver: Object  ## anything with update(plane, delta), or null: hands off
var on_ground := false
var wrecked := ""  ## why it crashed ("" while it hasn't)
var cough := 0.0  ## s left of the engine coughing (a bird strike)
var cracked := false  ## the windshield, since a bird strike (till it's back on the strip)
var alpha := 0.0  ## the wing's angle to the air, rad (as last flown)
## (Vector3) -> float: the ground's height under a point where there's nothing solid to hit (the
## terrain, past where the world's built its collision; flat in the tests). NaN: none.
var ground_height: Callable
var wind := Vector3.ZERO  ## the air's movement over the ground, m/s (the day's wind: Flight)
var collide := true  ## hit the world's solid things (the ground near the focus, buildings, trunks)
var airspace: Airspace  ## and the wires and the trees' crowns (Flight's; null: none)
var _prop: Node3D
var _plume: MeshInstance3D  ## the spray, while it's spraying


func _ready() -> void:
	_build()


func mass() -> float:
	return EMPTY_MASS + hopper_kg * hopper


## Its speed over the ground (m/s).
func speed() -> float:
	return velocity.length()


## Its velocity through the air (m/s): over the ground, less the wind.
func air() -> Vector3:
	return velocity - wind


## Its airspeed (m/s): what the wing, the propeller and the gauges go by.
func airspeed() -> float:
	return air().length()


## The bank (rad, right wing down +).
func bank() -> float:
	var b := global_transform.basis
	return atan2(-b.x.y, b.y.y)


## The nose's pitch (rad, up +).
func pitch() -> float:
	return asin(clampf(-global_transform.basis.z.y, -1.0, 1.0))


## How high the wheels are over the ground (m).
func height() -> float:
	return global_position.y - gear_height() - _ground(global_position)


## The center of gravity over the main wheels' bottoms, at the nose's pitch.
func gear_height() -> float:
	var p := pitch()
	return GEAR_HEIGHT * cos(p) + MAIN_GEAR_Z * sin(p)


## The stock plane, or with `kit`'s parts (DusterKit: part → true).
func fit(kit: Dictionary) -> void:
	var big := DusterKit.HOPPER if kit.get("hopper", false) else 1.0
	hopper_kg = HOPPER_KG * big
	spray_seconds = SPRAY_SECONDS * big
	swath = DusterKit.SWATH if kit.get("boom", false) else WorkOrder.SWATH


## A full hopper's load, in the stock hopper's (1, or the bigger one's more).
func loads() -> float:
	return spray_seconds / SPRAY_SECONDS


func spraying() -> bool:
	return spray and hopper > 0.0 and not on_ground and wrecked == ""


## On the ground at `pos` facing `facing` (flat), on its tailwheel, stopped, hopper full.
func place_on_ground(pos: Vector3, facing: Vector3) -> void:
	var f := Vector3(facing.x, 0.0, facing.z).normalized()
	global_transform = Transform3D(Basis.looking_at(f, Vector3.UP) * Basis(Vector3.RIGHT, TAIL_DOWN), pos)
	global_position.y = _ground(pos) + gear_height()
	velocity = Vector3.ZERO
	throttle = 0.0
	on_ground = true
	wrecked = ""
	hopper = 1.0
	cough = 0.0
	cracked = false  # (a new windshield: back on the strip)
	reset_physics_interpolation()


## In the air at `pos`, level, its nose `facing`, at `speed_` m/s airspeed (tests, and a reset).
func place_in_air(pos: Vector3, facing: Vector3, speed_: float) -> void:
	var f := Vector3(facing.x, 0.0, facing.z).normalized()
	global_transform = Transform3D(Basis.looking_at(f, Vector3.UP), pos)
	velocity = f * speed_ + wind  # (speed_ m/s through the air, and along with it)
	throttle = 0.55
	on_ground = false
	wrecked = ""
	cough = 0.0
	reset_physics_interpolation()


## The wing's lift coefficient at `alpha_` (rad), `h` m over the ground.
static func lift_coefficient(alpha_: float, h := INF) -> float:
	var cl := CL0 + CL_SLOPE * alpha_
	if absf(alpha_) > STALL_ALPHA:
		cl = (CL0 + CL_SLOPE * STALL_ALPHA * signf(alpha_)) * STALLED_CL
	if h < WINGSPAN:
		cl *= 1.0 + GROUND_EFFECT * (1.0 - maxf(h, 0.0) / WINGSPAN)
	return cl


## The engine's share of its power now: all of it, or (coughing after a bird strike) about
## COUGH_POWER, sputtering.
func power() -> float:
	if cough <= 0.0:
		return 1.0
	return clampf(COUGH_POWER + 0.25 * sin(cough * 23.0) + 0.1 * sin(cough * 61.0), 0.05, 1.0)


## A bird through the windshield: the engine coughs for COUGH_SECONDS and the windshield's
## cracked. Not a crash. (One at a time: false while it's still coughing from the last.)
func strike_bird() -> bool:
	if cough > 0.0 or wrecked != "":
		return false
	cough = COUGH_SECONDS
	cracked = true
	bird_struck.emit()
	return true


## The propeller's pull at `throttle_` and `v` m/s (N).
static func thrust(throttle_: float, v: float) -> float:
	return throttle_ * minf(STATIC_THRUST, POWER / maxf(v, 1.0))


func _physics_process(delta: float) -> void:
	step(delta)


## One tick of flying (or rolling).
func step(delta: float) -> void:
	if wrecked != "":
		return
	if driver:
		driver.update(self, delta)
	throttle = clampf(throttle + throttle_in * THROTTLE_RATE * delta, 0.0, 1.0)
	cough = maxf(cough - delta, 0.0)
	if spraying():
		hopper = maxf(hopper - delta / spray_seconds, 0.0)
	_turn(delta)
	_fly(delta)
	if _prop:
		_prop.rotate_z(-(20.0 + 140.0 * throttle) * delta)
	if _plume:
		_plume.visible = spraying()


## The stick and the turn: roll, pitch, and the nose round with the bank.
func _turn(delta: float) -> void:
	var v := airspeed()
	var bite := clampf(v / FULL_CONTROL, 0.15, 1.0)
	var bank_ := bank()
	var b := global_transform.basis
	var yaw := 0.0
	var roll := 0.0
	var pitch_rate := pitch_in * PITCH_RATE * bite
	if on_ground:
		yaw = -roll_in * TAXI_TURN * clampf(1.0 - speed() / 40.0, 0.25, 1.0)  # (the rudder and the tailwheel)
		roll = -bank_ / maxf(delta, 0.001)  # (level on its wheels)
		# Three-point slow, the tail up rolling fast, and back on the stick it sits back to fly.
		var p := pitch()
		var target := TAIL_DOWN * clampf(1.0 - (v - 8.0) / (TAIL_UP_SPEED - 8.0), 0.0, 1.0)
		if v > 15.0 and pitch_in > 0.0:
			target = maxf(target, minf(pitch_in * 2.0, 1.0) * TAIL_DOWN)
		pitch_rate = clampf((target - p) * 4.0, -PITCH_RATE, PITCH_RATE)
	else:
		roll = clampf((roll_in * MAX_BANK - bank_) * BANK_GAIN, -ROLL_RATE, ROLL_RATE) * bite
		# The nose to the air: the trim angle, more in a bank (to hold the height), plus the stick.
		var cl := (CL0 + CL_SLOPE * TRIM_ALPHA) / maxf(cos(bank_), 0.5)
		pitch_rate -= WEATHERVANE * bite * (alpha - (cl - CL0) / CL_SLOPE)
		if alpha > STALL_ALPHA:
			pitch_rate -= STALL_DROP
		if v > 5.0:
			yaw = -G * tan(clampf(bank_, -1.3, 1.3)) / v * cos(pitch())  # (coordinated: the lift's sideways pull)
	b = Basis(Vector3.UP, yaw * delta) * b * Basis(Vector3.RIGHT, pitch_rate * delta) * Basis(Vector3.BACK, -roll * delta)
	global_transform.basis = b.orthonormalized()


## The air, the engine, gravity and the ground on it.
func _fly(delta: float) -> void:
	var b := global_transform.basis
	var fwd := -b.z
	var up := b.y
	var right := b.x
	var air_ := air()
	var v := air_.length()
	var h := height()
	var m := mass()
	var force := Vector3.DOWN * G * m + fwd * thrust(throttle * power(), v)
	if v > 1.0:
		var dir := air_ / v
		alpha = atan2(-air_.dot(up), air_.dot(fwd))
		var q := 0.5 * RHO * v * v
		var cl := lift_coefficient(alpha, h)
		var lift_dir := (up - dir * up.dot(dir)).normalized()
		force += lift_dir * q * WING_AREA * cl
		force -= dir * q * WING_AREA * (CD0 + K_INDUCED * cl * cl)
		force -= right * air_.dot(right) / v * q * WING_AREA * SIDE_FORCE
	else:
		alpha = 0.0
	if on_ground:
		var flat := Vector3(velocity.x, 0.0, velocity.z)
		var load := maxf(G * m - maxf(force.y + G * m, 0.0), 0.0)  # (what the wheels carry)
		if flat.length() > 0.05:
			var resist := ROLLING * load + (BRAKES * m if throttle < 0.05 else 0.0)
			force -= flat.normalized() * minf(resist, flat.length() * m / delta)
		var side := Vector3(right.x, 0.0, right.z).normalized()
		velocity -= side * velocity.dot(side) * minf(TIRE_GRIP * delta, 1.0)  # (the tires roll straight)
	velocity += force / m * delta
	if on_ground and throttle < 0.05 and Vector2(velocity.x, velocity.z).length() < HELD:
		velocity = Vector3(0.0, velocity.y, 0.0)  # (stopped at idle: the brakes hold it, wind or no wind)
	var next := global_position + velocity * delta
	if _hits_something(global_position, next):
		return
	if collide and airspace != null:
		var into := airspace.check(global_position, next, global_basis.x, not on_ground)
		if into != "":
			crash(into)
			return
	global_position = next
	_touch_ground()


## Into anything that isn't the ground under it (a tree, a building, a bank): wrecked.
func _hits_something(from: Vector3, to: Vector3) -> bool:
	if not collide or not is_inside_tree():
		return false
	var b := global_transform.basis
	var space := get_world_3d().direct_space_state
	for tip: Vector3 in [-b.z * 3.4, b.x * WINGSPAN / 2.0, -b.x * WINGSPAN / 2.0]:
		var q := PhysicsRayQueryParameters3D.create(from + tip, to + tip + (to - from) * 0.5, 1 << (Car.WORLD_LAYER - 1))
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and Vector3(hit.normal).y < 0.6:
			crash("Flew into " + what_hit(hit))
			return true
	return false


## What a ray hit: "a tree" (the scenery's trunks), "a grain bin", "a building", "the ground",
## or a body's own "what" meta ("a power pole").
static func what_hit(hit: Dictionary) -> String:
	var c: Object = hit.get("collider")
	if c != null:
		if c.has_meta("what"):
			return String(c.get_meta("what"))
		return "the ground" if c.has_meta("surface") else "a building"
	var rid: RID = hit.get("rid", RID())
	if rid.is_valid():
		var shape := PhysicsServer3D.body_get_shape(rid, int(hit.get("shape", 0)))
		if shape.is_valid() and PhysicsServer3D.shape_get_type(shape) == PhysicsServer3D.SHAPE_CYLINDER:
			var r := float((PhysicsServer3D.shape_get_data(shape) as Dictionary).get("radius", 0.0))
			return "a tree" if r <= Scenery.TRUNK_RADIUS + 0.01 else "a grain bin"
	return "a building"


## On (or into) the ground: the wheels, a wingtip, the nose.
func _touch_ground() -> void:
	var p := global_position
	var ground := _ground(p)
	var b := global_transform.basis
	for tip: float in [-1.0, 1.0]:
		var t := p + b.x * tip * WINGSPAN / 2.0
		if t.y < _ground(t) + 0.2:
			crash("Caught a wingtip")
			return
	var nose := p - b.z * 3.4 + b.y * 0.3
	if nose.y < _ground(nose) + 0.3:
		crash("Nosed into the ground")
		return
	var gear := gear_height()
	if p.y - gear > ground + (0.05 if velocity.y <= 0.0 else 0.0):  # (rising: off; over a dip: still on)
		on_ground = false
		return
	if not on_ground:
		var sink := -velocity.y
		if sink > CRASH_SINK:
			crash("Landed too hard")
			return
		if absf(bank()) > CRASH_BANK:
			crash("Landed on a wing")
			return
		on_ground = true
	global_position.y = ground + gear
	velocity.y = maxf(velocity.y, 0.0)


## Wrecked, for `reason` (the plane stops where it is).
func crash(reason: String) -> void:
	wrecked = reason
	velocity = Vector3.ZERO
	crashed.emit(reason)


## The ground's height under `p`: what's solid straight down (collide), else ground_height's;
## -INF where there's neither.
func _ground(p: Vector3) -> float:
	if collide and is_inside_tree():
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, p.y + 3.0, p.z), Vector3(p.x, p.y - 400.0, p.z), 1 << (Car.WORLD_LAYER - 1))
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			return float(hit.position.y)
	if ground_height.is_valid():
		var h := float(ground_height.call(p))
		return -INF if is_nan(h) else h
	return -INF


## The plane: a lofted fuselage (the cowl, the hopper, the high cockpit, the tail cone), the
## low wing with its struts and spray boom, the tail, the gear, the wire cutter and the prop.
func _build() -> void:
	var st := MeshKit.begin(true)
	MeshKit.loft(st, [
		[-3.25, MeshKit.rounded(0.30, -0.05, 0.55, 0.12)],
		[-2.6, MeshKit.rounded(0.52, -0.25, 0.75, 0.16)],
		[-1.5, MeshKit.rounded(0.55, -0.35, 0.85, 0.12)],
		[-0.3, MeshKit.rounded(0.52, -0.38, 0.95, 0.1)],
		[0.2, MeshKit.rounded(0.48, -0.36, 1.05, 0.1)],
		[1.4, MeshKit.rounded(0.42, -0.32, 1.05, 0.1)],
		[2.6, MeshKit.rounded(0.28, -0.18, 0.75, 0.08)],
		[4.4, MeshKit.rounded(0.1, 0.05, 0.45, 0.04)],
	], [YELLOW, YELLOW, YELLOW, YELLOW, YELLOW], [DARK, YELLOW])
	MeshKit.box(st, Vector3(0.9, 0.04, 0.9), Vector3(0.0, 0.88, -1.4), DARK)  # the hopper's lid
	MeshKit.box(st, Vector3(0.7, 0.03, 0.6), Vector3(0.0, 0.78, -2.2), DARK)  # the anti-glare panel
	# The cockpit: a greenhouse of glass over the high seat, framed.
	MeshKit.box(st, Vector3(0.86, 0.55, 1.15), Vector3(0.0, 1.3, 0.75), GLASS)
	MeshKit.box(st, Vector3(0.9, 0.05, 1.2), Vector3(0.0, 1.6, 0.75), YELLOW)
	for z: float in [0.17, 1.33]:
		MeshKit.box(st, Vector3(0.9, 0.55, 0.05), Vector3(0.0, 1.3, z), YELLOW)
	# The wire cutter up the windshield, and the cable back to the fin.
	MeshKit.box(st, Vector3(0.04, 0.8, 0.12), Vector3(0.0, 1.35, 0.05), DARK)
	MeshKit.cylinder(st, 0.012, 3.1, Vector3(0.0, 1.3, 2.75), DARK, DARK, 4, Vector3(0.0, -0.15, 1.0))
	# The wing: low, a little dihedral, with the struts up to the fuselage and the boom behind.
	for side: float in [-1.0, 1.0]:
		var half := WINGSPAN / 2.0
		var root := Vector3(side * 0.45, -0.32, 0.3)
		var tip := Vector3(side * half, -0.32 + half * 0.05, 0.3)
		var a := root + Vector3(0, 0, -0.8)
		var b := tip + Vector3(0, 0, -0.75)
		var c := tip + Vector3(0, 0, 0.75)
		var d := root + Vector3(0, 0, 0.85)
		var thick := Vector3(0, 0.09, 0)
		MeshKit.quad(st, a + thick, b + thick * 0.6, c + thick * 0.6, d + thick, Vector3.UP, YELLOW)
		MeshKit.quad(st, a - thick, b - thick * 0.6, c - thick * 0.6, d - thick, Vector3.DOWN, YELLOW)
		MeshKit.quad(st, a + thick, b + thick * 0.6, b - thick * 0.6, a - thick, Vector3.FORWARD, YELLOW)
		MeshKit.quad(st, d + thick, c + thick * 0.6, c - thick * 0.6, d - thick, Vector3.BACK, YELLOW)
		MeshKit.quad(st, b + thick * 0.6, c + thick * 0.6, c - thick * 0.6, b - thick * 0.6, Vector3(side, 0, 0), WHITE)
		var strut_foot := root.lerp(tip, 0.45) + Vector3(0, 0.1, 0)
		var strut_head := Vector3(side * 0.45, 0.7, 0.3)
		MeshKit.cylinder(st, 0.035, strut_foot.distance_to(strut_head), (strut_foot + strut_head) / 2.0, DARK, DARK, 5,
			strut_head - strut_foot)
		MeshKit.cylinder(st, 0.025, half - 0.9, Vector3(side * (half + 0.4) / 2.0, -0.42, 1.2), DARK, DARK, 5)  # the boom
		for i in 9:
			MeshKit.box(st, Vector3(0.03, 0.1, 0.03), Vector3(side * lerpf(0.9, half - 0.4, i / 8.0), -0.49, 1.2), DARK)
		# The gear: a leg and a wheel.
		var wheel := Vector3(side * 1.05, -GEAR_HEIGHT + 0.3, -0.55)
		MeshKit.cylinder(st, 0.05, 1.1, (wheel + Vector3(side * 0.4, -0.3, -0.5)) / 2.0, DARK, DARK, 5,
			Vector3(side * 0.4, -0.3, -0.5) - wheel)
		MeshKit.cylinder(st, 0.3, 0.16, wheel, DARK, Color(0.6, 0.6, 0.6), 12)
	# The tail: the stabilizer, the fin and rudder, the tailwheel.
	MeshKit.box(st, Vector3(3.6, 0.06, 0.9), Vector3(0.0, 0.3, 4.0), YELLOW)
	MeshKit.quad(st, Vector3(0, 0.45, 3.5), Vector3(0, 1.75, 4.1), Vector3(0, 1.75, 4.6), Vector3(0, 0.45, 4.55), Vector3.RIGHT, YELLOW)
	MeshKit.quad(st, Vector3(0, 0.45, 3.5), Vector3(0, 1.75, 4.1), Vector3(0, 1.75, 4.6), Vector3(0, 0.45, 4.55), Vector3.LEFT, YELLOW)
	MeshKit.box(st, Vector3(0.05, 0.55, 0.3), Vector3(0.0, 1.45, 4.45), DARK)  # the rudder's number panel
	MeshKit.cylinder(st, 0.13, 0.08, Vector3(0.0, -0.62, 4.2), DARK, DARK, 8)
	MeshKit.cylinder(st, 0.14, 0.25, Vector3(0.0, 0.25, -3.35), DARK, DARK, 10, Vector3.FORWARD)  # the spinner
	var body := MeshInstance3D.new()
	body.mesh = MeshKit.finish(st)
	var paint := body.mesh.surface_get_material(0) as StandardMaterial3D
	paint.roughness = 0.4
	add_child(body)
	_prop = Node3D.new()
	_prop.position = Vector3(0.0, 0.25, -3.5)
	add_child(_prop)
	var pt := MeshKit.begin()
	MeshKit.box(pt, Vector3(0.14, 2.1, 0.04), Vector3.ZERO, DARK)
	var blades := MeshInstance3D.new()
	blades.mesh = MeshKit.finish(pt)
	_prop.add_child(blades)
	_plume = MeshInstance3D.new()
	_plume.mesh = _spray_plume()
	var mist := ShaderMaterial.new()
	mist.shader = preload("res://shaders/crop_spray.gdshader")
	_plume.material_override = mist
	_plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_plume.visible = false
	add_child(_plume)


## The spray off the boom: three sheets of mist fanning back and down behind the wing, spreading
## a little as they go (crop_spray.gdshader).
static func _spray_plume() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const LENGTH := 14.0
	const ROWS := 6
	for drop: float in [2.2, 3.4, 4.6]:
		var row := func(f: float, u: float) -> Vector3:
			var half := WINGSPAN / 2.0 - 0.4 + f * 1.6
			return Vector3(lerpf(-half, half, u), -0.5 - drop * pow(f, 1.4), 1.2 + f * LENGTH)
		for i in ROWS:
			var f0 := float(i) / ROWS
			var f1 := float(i + 1) / ROWS
			for v: Vector2 in [Vector2(0, f0), Vector2(1, f0), Vector2(1, f1), Vector2(0, f0), Vector2(1, f1), Vector2(0, f1)]:
				st.set_uv(v)
				st.add_vertex(row.call(v.y, v.x))
	return st.commit()
