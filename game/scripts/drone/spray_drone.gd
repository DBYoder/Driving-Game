class_name SprayDrone
extends Node3D
## The DJI Agras T25 (docs/DRONE_PLAN.md, docs/BACKLOG.md A21): four rotors on folding arms,
## a 20 L spray tank in the middle, the battery slotted in behind it, radar domes front and
## back, two spinning atomizers under the back rotors.
##
## It flies the way a spray drone does, the opposite of the plane. In position mode the right
## stick asks for a speed over the ground, and let go, it brakes and hovers where it is,
## holding its place in the wind (up to WIND_LIMIT: past that it's carried along). In M+, the
## hand-flown mode, its radar holds it `hold` over the crop (HOLD to start) and the left
## stick nudges that up and down; in Manual the left stick climbs and sinks it and it holds
## its height over sea level (its barometer), not over the ground. The left stick turns it.
## Its radar also sees trees, poles and buildings ahead and stops it short of them; it
## doesn't see the wires.
##
## The tank sprays RATE gallons an acre, SWATH across, the flow following its speed (so it
## puts out nothing hovering): a tank does TANK_AREA, about 2.6 acres. The battery lasts
## HOVER_FULL hovering with a full tank, longer as the tank empties (a rotor's power goes as
## the weight to the 1.5). Under LOW it warns; under CRITICAL it comes down where it is;
## flat, it falls.
##
## With its spreading system on (set_seeder(), A22: frost seeding your pastures' clover), the
## tank's a hopper of seed, LOAD_SEED_KG a load, flung out a swath wide by a spinner under it.
##
## DJI's T25 figures where they're published (the weights, the tank, the speeds, the wind it
## holds in); the acceleration and the battery's time are estimates (DRONE_PLAN.md).
##
## Or it's the DJI Agras T50 (set_model(), BACKLOG A24): the 40 L drone, bigger and heavier,
## with two rotors on each arm, one over the other (MODELS: its own figures). Or the Hylio
## AG-272 (A25): the US-made big drone, eight arms round it with a rotor on each, an 18 gal
## tank, and nozzles under its rotors in place of DJI's atomizers. The constants here are the
## T25's, the first drone; a drone flies by its own (`empty_kg`, `tank_kg`...).

signal crashed(reason: String)

const G := 9.8
const EMPTY_KG := 32.0  ## kg, with its battery (25.4 kg without)
const TANK_KG := 20.0  ## kg: a full tank (20 L)
const TANK_L := 20.0
const SWATH := 7.0  ## m across, from HOLD over the crop
const RATE := 2.0  ## gallons an acre (DJI's corn case)
const GALLON := 3.785  ## L
const TANK_AREA := TANK_L / (RATE * GALLON) * WorkOrder.ACRE  ## m² a tank sprays (2.6 acres)
const LOAD_SEED_KG := 25.0  ## kg: the spreading system's hopper, full (DJI: a 35 L hopper, 25 kg)
const SEED_TAN := Color(0.92, 0.80, 0.52)  ## the seed flung out, catching the light (it shows over the brown grass)
## m² the plane's stock hopper sprays: a work order counts product in these (WorkOrder.spray),
## so an acre sprayed by the drone is the same product, and the same money, as the plane's.
const HOPPER_AREA := WorkOrder.SWATH * WorkOrder.PAR_CRUISE * CropDuster.SPRAY_SECONDS
const MAX_SPEED := 10.0  ## m/s (22 mph): Manual
const MPLUS_SPEED := 7.0  ## m/s (16 mph): M+
const CLIMB := 4.0  ## m/s up or down, at most
const YAW_RATE := deg_to_rad(90.0)  ## a second, full stick
const ACCEL := 3.0  ## m/s² with a full tank (more as it empties): an estimate
const HOLD := 3.0  ## m over the crop: where the radar holds it to spray
const HOLD_MAX := 30.0
const HOVER_FULL := 480.0  ## s on a battery hovering with a full tank (estimated from the T40's 7 minutes)
const WIND_LIMIT := 6.0  ## m/s: the most wind it holds its place in
const LOW := 0.3  ## of the battery: time to bring it back
const CRITICAL := 0.1  ## of the battery: it comes down where it is
const LAND_SPEED := 1.5  ## m/s down, coming down by itself
const MAX_TILT := deg_to_rad(25.0)
const SPAN := 2.3  ## m across the rotors' tips
const LENGTH := 2.5  ## m front to back, the rotors' tips
const ROTOR := 0.5  ## m: a rotor's radius
const LEGS := 0.5  ## m: its middle over the skids' bottoms
const TOP := 0.35  ## m: its top over its middle
const LAND_SINK := 2.5  ## m/s down at touchdown: more is a crash
const SCRAPE := 2.5  ## m/s along the ground at touchdown: more is a crash
const LOOK := 4.0  ## m past where it'd stop: how far ahead the radar stops it short of something
const DARK := Color(0.19, 0.2, 0.21)
const GRAY := Color(0.45, 0.46, 0.47)
const TANK_WHITE := Color(0.86, 0.87, 0.84)
const FILL := 50.0  ## s to fill the T25's empty tank at the truck (a 6 gal/min pump, 20 L)
## The drones, by their spec sheets: kg with the battery in and no load, L of spray tank, kg of
## seed in the spreading system's hopper, m of swath, s hovering on a battery with a full tank,
## m across the rotors' tips and front to back, a rotor's radius, two rotors an arm (coaxial),
## the body's size against the T25's, s to fill its tank at the truck, its arms; and its kit's
## batteries (DroneTruck): the spares beside the one flying, s to charge one flat to full, and
## how many chargers (charging at once). The T50's: 39.9 kg and its 12.1 kg DB1560 battery, a
## 40 L tank, the spreading system's 75 L hopper at 50 kg, 92 kg at takeoff spraying with about
## 7 minutes hovering (18 empty), 54-inch propellers, 2.8 m by 3.1 m unfolded. Its swath is
## DJI's corn case (8.5 m at 10 ft and 22 mph). The AG-272's, from Hylio's spec sheet: 53 kg
## without its batteries, flown on two 14S 42 Ah packs together (13.5 kg each: a pair's one
## battery here), an 18 gal (68 L) tank, 148 kg at takeoff (181 kg at most), about 8 minutes on
## a full tank (about 20 empty), up to 40 ft (12.2 m) of swath, 120 in (3.05 m) across with its
## arms out; its rotors' size isn't published (0.84 m taken, what fits eight round it). Its
## pump's flow (15 L/min) is less than the others', so its tank fills at the same 6 gal/min.
## No spreading system for it (seed_kg 0). Its kit, from a dealer's listing: eight batteries
## (four pairs) and four chargers, a pair charging in about 30 minutes (Hylio's manual).
const MODELS := {
	"t25": {"name": "T25", "empty_kg": EMPTY_KG, "tank_l": TANK_L, "seed_kg": LOAD_SEED_KG, "swath": SWATH,
		"hover_full": HOVER_FULL, "span": SPAN, "length": LENGTH, "rotor": ROTOR, "coaxial": false, "size": 1.0, "fill": FILL,
		"arms": 4, "spares": 2, "charge": 600.0, "chargers": 1},
	"t50": {"name": "T50", "empty_kg": 52.0, "tank_l": 40.0, "seed_kg": 50.0, "swath": 8.5,
		"hover_full": 420.0, "span": 3.1, "length": 2.8, "rotor": 0.69, "coaxial": true, "size": 1.3, "fill": 100.0,
		"arms": 4, "spares": 2, "charge": 600.0, "chargers": 1},
	"ag272": {"name": "AG-272", "empty_kg": 80.0, "tank_l": 68.0, "seed_kg": 0.0, "swath": 12.2,
		"hover_full": 480.0, "span": 3.05, "length": 3.05, "rotor": 0.42, "coaxial": false, "size": 1.5, "fill": 170.0,
		"arms": 8, "spares": 3, "charge": 1800.0, "chargers": 4},
}

var velocity := Vector3.ZERO  ## m/s over the ground
var heading := 0.0  ## rad: which way its nose is (0: -z, north), counterclockwise from above
var forward_in := 0.0  ## -1..1: the right stick, back to forward
var side_in := 0.0  ## -1..1: the right stick, left to right
var climb_in := 0.0  ## -1..1: the left stick, down to up
var yaw_in := 0.0  ## -1..1: the left stick, left to right
var spray := false  ## the spray switch
var mode := "M+"  ## "M+" (the height held over the crop), "Manual", or "Route" or "A-B" (flown as M+ is: DroneRoute)
var model := "t25"  ## which drone it is (MODELS: set_model())
var empty_kg := EMPTY_KG  ## its figures (MODELS)
var tank_kg := TANK_KG  ## kg: its spray tank, full
var seed_kg := LOAD_SEED_KG  ## kg: its spreading system's hopper, full
var swath := SWATH
var tank_area := TANK_AREA  ## m² its spray tank does
var hover_full := HOVER_FULL
var span := SPAN
var length := LENGTH
var rotor := ROTOR
var top := TOP
var fill := FILL  ## s to fill its tank at the truck, from empty
var tank := 1.0  ## how full, 0..1
var seeder := false  ## the spreading system on in place of the spray tank (set_seeder())
var load_kg := TANK_KG  ## kg, full: the spray tank's, or the hopper's seed
var load_area := TANK_AREA  ## m² a full one does
var battery := 1.0  ## 0..1
var hold := HOLD  ## m over the crop, in M+
var altitude := 0.0  ## m: the height Manual holds its middle at
var on_ground := true
var motors := false  ## spinning
var wrecked := ""  ## why it crashed ("" while it hasn't)
var braking := false  ## the radar's seen something ahead and stopped it short
var sprayed := 0.0  ## m² sprayed in the last tick
var driver: Object  ## anything with update(drone, delta), or null: hands off
var ground_height: Callable  ## (Vector3) -> float: the ground (NaN off the map)
var canopy: Callable  ## (x, z) -> float: the crop's top over the ground there (none: bare ground)
var wind := Vector3.ZERO  ## the air's movement over the ground, m/s (the day's wind)
var collide := true  ## hit the world's solid things (buildings, trunks, poles, the ground)
var airspace: Airspace  ## and the wires and the trees' crowns (null: none)
var _tilt := Vector2.ZERO  ## (pitch, roll), rad: how it leans
var _rotors: Array[Node3D] = []
var _discs: Array[MeshInstance3D] = []
var _mist: Array[MeshInstance3D] = []
var _fan: MeshInstance3D  ## the seed flung out by the spinner (seeder)
var _spinner: MeshInstance3D
var _lights: Array[MeshInstance3D] = []
var _clock := 0.0


func _ready() -> void:
	_build()


func mass() -> float:
	return empty_kg + load_kg * tank


## Drone `id`'s figures (MODELS: "t25", "t50", "ag272"; the T25's for one it doesn't know).
static func spec(id: String) -> Dictionary:
	return MODELS.get(id, MODELS.t25)


## m² drone `id`'s spray tank does, full (2 gallons an acre).
static func tank_area_of(id: String) -> float:
	return float(spec(id).tank_l) / (RATE * GALLON) * WorkOrder.ACRE


## It's drone `id` (MODELS): its weights, its tank, its swath, its battery, its size and its
## look (built again if it's been built). The spray tank on.
func set_model(id: String) -> void:
	var s := spec(id)
	model = id if MODELS.has(id) else "t25"
	empty_kg = s.empty_kg
	tank_kg = s.tank_l  # (1 kg a liter, as the T25's)
	seed_kg = s.seed_kg
	swath = s.swath
	tank_area = tank_area_of(model)
	hover_full = s.hover_full
	span = s.span
	length = s.length
	rotor = s.rotor
	top = TOP * float(s.size)
	fill = s.fill
	if is_inside_tree() or not _rotors.is_empty():
		for c in get_children():
			c.free()
		_rotors.clear()
		_discs.clear()
		_mist.clear()
		_lights.clear()
		_fan = null
		_spinner = null
		_build()
	set_seeder(false)


## The spreading system on (`area`: m² a full hopper of seed does) or off (the spray tank).
func set_seeder(on: bool, area := -1.0) -> void:
	seeder = on
	load_kg = seed_kg if on else tank_kg
	load_area = (area if area > 0.0 else tank_area) if on else tank_area
	if _spinner != null:
		_spinner.visible = on


## m/s over the ground, flat.
func speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func airspeed() -> float:
	return (velocity - wind).length()


## Which way its nose points (flat).
func forward() -> Vector3:
	return Vector3(-sin(heading), 0.0, -cos(heading))


## Its right (flat).
func right() -> Vector3:
	return Vector3(cos(heading), 0.0, -sin(heading))


## Where the radar reads down to at `p`: the ground, or the crop's top on it.
func surface(p: Vector3) -> float:
	return _ground(p) + (float(canopy.call(p.x, p.z)) if canopy.is_valid() else 0.0)


## The skids' height over the crop (what the radar holds in M+), m.
func height() -> float:
	var p := global_position
	return p.y - LEGS - surface(p)


func spraying() -> bool:
	return spray and tank > 0.0 and motors and not on_ground and wrecked == ""


## A second's share of the battery, flying now: hovering at its weight, a little more going
## fast through the air.
func drain() -> float:
	var hover := pow(mass() / (empty_kg + tank_kg), 1.5) / hover_full
	return hover * (1.0 + 0.1 * pow(minf(airspeed() / MAX_SPEED, 1.5), 2.0))


## s of battery left before it has to come down (CRITICAL), at this.
func seconds_left() -> float:
	return maxf(battery - CRITICAL, 0.0) / drain()


## On the ground at `pos` facing `facing`: the motors off, a full tank and a fresh battery.
func place_on_ground(pos: Vector3, facing: Vector3) -> void:
	heading = atan2(-facing.x, -facing.z)
	velocity = Vector3.ZERO
	sprayed = 0.0  # (not the last flight's last tick, onto this one's pad)
	on_ground = true
	motors = false
	wrecked = ""
	braking = false
	tank = 1.0
	battery = 1.0
	hold = HOLD
	_tilt = Vector2.ZERO
	global_position = Vector3(pos.x, _ground(pos) + LEGS, pos.z)
	altitude = global_position.y + HOLD
	_orient()
	reset_physics_interpolation()


## Hovering at `pos` facing `facing` (tests): what it's over held in M+, the height in Manual.
func place_in_air(pos: Vector3, facing: Vector3) -> void:
	heading = atan2(-facing.x, -facing.z)
	velocity = Vector3.ZERO
	sprayed = 0.0
	on_ground = false
	motors = true
	wrecked = ""
	braking = false
	_tilt = Vector2.ZERO
	global_position = pos
	hold = maxf(height(), 0.0)
	altitude = pos.y
	_orient()
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	step(delta)


## One tick: sitting, or flying.
func step(delta: float) -> void:
	sprayed = 0.0
	if wrecked != "":
		return
	if driver:
		driver.update(self, delta)
	_clock += delta
	if on_ground:
		_sit()
	else:
		_fly(delta)
	_animate(delta)


## On the ground: the left stick up spins it up and takes off (to HOLD over the crop in M+);
## let go, the motors stop.
func _sit() -> void:
	velocity = Vector3.ZERO
	motors = climb_in > 0.3 and battery > CRITICAL
	if motors and climb_in > 0.6:
		on_ground = false
		hold = HOLD
		altitude = global_position.y + HOLD
		velocity.y = 1.0


func _fly(delta: float) -> void:
	battery = maxf(battery - drain() * delta, 0.0)
	if battery <= 0.0:
		crash("The battery went flat")
		return
	var critical := battery < CRITICAL
	var accel := ACCEL * (empty_kg + tank_kg) / mass()
	heading = wrapf(heading - yaw_in * YAW_RATE * delta, -PI, PI)
	# Across the ground: the stick's speed, braked short of what the radar sees ahead.
	var stick := Vector2(side_in, forward_in).limit_length(1.0)
	var want := (right() * stick.x + forward() * stick.y) * (MAX_SPEED if mode == "Manual" else MPLUS_SPEED)
	if critical:
		want = Vector3.ZERO
	braking = _blocked(want, accel)
	if braking:
		want = Vector3.ZERO
	var flat_wind := Vector3(wind.x, 0.0, wind.z)
	var excess := flat_wind.length() - WIND_LIMIT
	if excess > 0.0:
		want += flat_wind.normalized() * excess  # (more wind than it can hold against: carried)
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var change := (want - flat).limit_length(accel * delta)
	flat += change
	# Up and down: the radar's height over the crop (M+) or the barometer's (Manual).
	var p := global_position
	var vy := 0.0
	if critical:
		vy = -LAND_SPEED
	elif mode != "Manual":  # (M+, and Route and A-B: DroneRoute)
		hold = clampf(hold + climb_in * CLIMB * delta, 0.0, HOLD_MAX)
		vy = clampf((surface(p) + LEGS + hold - p.y) * 1.5, -CLIMB, CLIMB)
		if hold <= 0.0 and climb_in < -0.3:
			vy = minf(vy, -LAND_SPEED)  # (down onto it: landing)
	else:
		altitude += climb_in * CLIMB * delta
		vy = clampf((altitude - p.y) * 1.5, -CLIMB, CLIMB)
	var vy_now := move_toward(velocity.y, vy, accel * 2.0 * delta)
	velocity = Vector3(flat.x, vy_now, flat.z)
	# It leans into where it's speeding up, and into the air going by.
	var push := change / maxf(delta, 0.0001) + (velocity - wind) * 0.25
	var lean := Vector2(-push.dot(forward()) / G, push.dot(right()) / G)
	lean = Vector2(clampf(lean.x, -MAX_TILT, MAX_TILT), clampf(lean.y, -MAX_TILT, MAX_TILT))
	_tilt = _tilt.lerp(lean, minf(delta * 6.0, 1.0))
	var next := p + velocity * delta
	if _hits_something(p, next):
		return
	if collide and airspace != null:
		var into := airspace.check(p, next, right(), true, span, LEGS, top)
		if into != "":
			crash(into)
			return
	global_position = next
	_orient()
	_touch_ground()
	if spraying():
		sprayed = minf(swath * speed() * delta, tank * load_area)
		tank = maxf(tank - sprayed / load_area, 0.0)


## Is something solid in the way of `want` (m/s), within where it'd stop and LOOK past it?
## The radar's: trees, poles, buildings, a bank. (Not the wires.)
func _blocked(want: Vector3, accel: float) -> bool:
	if want.length() < 0.1 or not is_inside_tree():
		return false
	var dir := want.normalized()
	var v := maxf(Vector3(velocity.x, 0.0, velocity.z).dot(dir), 0.0)
	var reach := v * v / (2.0 * accel) + LOOK
	var p := global_position
	if airspace != null:
		var ahead := []
		for i in 4:
			ahead.append(p + dir * (reach * (i + 1) / 4.0))
		if airspace.in_a_crown(ahead):
			return true
	if collide:
		var q := PhysicsRayQueryParameters3D.create(p, p + dir * reach, 1 << (Car.WORLD_LAYER - 1))
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty() and Vector3(hit.normal).y < 0.6:
			return true
	return false


## Into anything solid that isn't the ground under it (a trunk, a pole, a building): wrecked.
func _hits_something(from: Vector3, to: Vector3) -> bool:
	if not collide or not is_inside_tree():
		return false
	var space := get_world_3d().direct_space_state
	for tip: Vector3 in [Vector3.ZERO, forward() * length / 2.0, right() * span / 2.0, -right() * span / 2.0]:
		var q := PhysicsRayQueryParameters3D.create(from + tip, to + tip + (to - from) * 0.5, 1 << (Car.WORLD_LAYER - 1))
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and Vector3(hit.normal).y < 0.6:
			crash("Flew into " + CropDuster.what_hit(hit))
			return true
	return false


## On the ground (or into it): down gently and slowly, it's landed; else it's crashed.
func _touch_ground() -> void:
	var p := global_position
	var ground := _ground(p)
	if p.y - LEGS > ground or velocity.y > 0.0:
		return
	if -velocity.y > LAND_SINK or speed() > SCRAPE:
		crash("Hit the ground" if speed() > SCRAPE else "Came down too hard")
		return
	on_ground = true
	velocity = Vector3.ZERO
	global_position.y = ground + LEGS
	_tilt = Vector2.ZERO
	_orient()


## Wrecked, for `reason` (it stops where it is).
func crash(reason: String) -> void:
	wrecked = reason
	velocity = Vector3.ZERO
	motors = false
	crashed.emit(reason)


func _orient() -> void:
	global_basis = Basis(Vector3.UP, heading) * Basis(Vector3.RIGHT, _tilt.x) * Basis(Vector3.BACK, -_tilt.y)


## The ground's height under `p`: what's solid straight down (collide), else ground_height's;
## -INF where there's neither.
func _ground(p: Vector3) -> float:
	if collide and is_inside_tree():
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, p.y + 2.0, p.z), Vector3(p.x, p.y - 400.0, p.z),
			1 << (Car.WORLD_LAYER - 1))
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			return float(hit.position.y)
	if ground_height.is_valid():
		var h := float(ground_height.call(p))
		return -INF if is_nan(h) else h
	return -INF


## The rotors turning, the spray's mist, the lights flashing.
func _animate(delta: float) -> void:
	for i in _rotors.size():
		(_rotors[i] as Node3D).rotate_y((1.0 if i % 2 == 0 else -1.0) * (60.0 if motors else 0.0) * delta)
		_discs[i].visible = motors
		(_rotors[i] as Node3D).visible = not motors  # (spinning, the blades are a blur)
	for m: MeshInstance3D in _mist:
		m.visible = spraying() and not seeder
	if _fan != null:
		_fan.visible = spraying() and seeder
		_spinner.rotate_y(40.0 * delta)
	for i in _lights.size():
		_lights[i].visible = motors and fmod(_clock + i * 0.25, 1.0) < 0.5


## The T25: the body and its tank and battery, four arms out to the motors with a rotor on
## each, skids, the radar domes and the camera, the atomizers under the back rotors. The T50's
## the same, `size` bigger, with a second rotor under each arm's motor (coaxial) and its
## atomizers under those. The AG-272's eight arms go out all round it, its two batteries side
## by side, and a nozzle under each rotor.
func _build() -> void:
	var s := spec(model)
	var k := float(s.size)
	var coaxial: bool = s.coaxial
	var octo := int(s.arms) == 8
	var under := -0.2 * k  # (the lower rotors, coaxial: under the arms)
	var st := MeshKit.begin(true)
	MeshKit.box(st, Vector3(0.55, 0.28, 0.85) * k, Vector3(0.0, 0.0, 0.0), DARK)  # the body
	MeshKit.box(st, Vector3(0.5, 0.4, 0.46) * k, Vector3(0.0, 0.32, -0.05) * k, TANK_WHITE)  # the tank
	MeshKit.box(st, Vector3(0.12, 0.05, 0.12) * k, Vector3(0.0, 0.545, -0.05) * k, DARK)  # its cap
	for x: float in ([-0.1, 0.1] if octo else [0.0]):  # the battery (the AG-272's pair, side by side)
		var w := 0.18 if octo else 0.36
		MeshKit.box(st, Vector3(w, 0.26, 0.3) * k, Vector3(x, 0.25, 0.38) * k, GRAY)
		MeshKit.box(st, Vector3(w - 0.06, 0.04, 0.06) * k, Vector3(x, 0.4, 0.5) * k, DARK)  # its handle
	var motors_at := _motor_spots()
	for m: Vector3 in motors_at:
		var root := (Vector3(m.x, 0.0, m.z).normalized() * 0.3 * k + Vector3(0.0, 0.05, 0.0) if octo
			else Vector3(signf(m.x) * 0.22 * k, 0.05, signf(m.z) * 0.3 * k))
		MeshKit.cylinder(st, 0.035 * k, root.distance_to(m), (root + m) / 2.0, DARK, DARK, 6, m - root)  # the arm
		MeshKit.cylinder(st, 0.075 * k, 0.14 * k, m + Vector3(0.0, 0.03, 0.0), DARK, GRAY, 10, Vector3.UP)  # the motor
		var low := m + (Vector3(0.0, under, 0.0) if coaxial else Vector3.ZERO)
		if coaxial:  # the lower motor, under the arm
			MeshKit.cylinder(st, 0.065 * k, 0.12 * k, low + Vector3(0.0, 0.02, 0.0), DARK, GRAY, 10, Vector3.UP)
			MeshKit.cylinder(st, 0.03 * k, -under, m + Vector3(0.0, under / 2.0, 0.0), DARK, DARK, 6, Vector3.UP)
		if octo:  # a nozzle under each rotor, on its drop tube
			MeshKit.cylinder(st, 0.015 * k, 0.22, low + Vector3(0.0, -0.13, 0.0), GRAY, GRAY, 5, Vector3.UP)
			MeshKit.cylinder(st, 0.03 * k, 0.05, low + Vector3(0.0, -0.26, 0.0), Color(0.15, 0.3, 0.7), GRAY, 8, Vector3.UP)
		elif m.z > 0.0:  # the atomizers, under the back rotors
			MeshKit.cylinder(st, 0.02 * k, 0.22, low + Vector3(0.0, -0.13, 0.0), GRAY, GRAY, 5, Vector3.UP)
			MeshKit.cylinder(st, 0.08 * k, 0.03, low + Vector3(0.0, -0.25, 0.0), GRAY, Color(0.6, 0.6, 0.6), 12, Vector3.UP)
	for side: float in [-1.0, 1.0]:  # the skids
		for z: float in [-0.28 * k, 0.28 * k]:
			var a := Vector3(side * 0.22 * k, -0.12, z)
			var b := Vector3(side * 0.36 * k, -LEGS + 0.02, z)
			MeshKit.cylinder(st, 0.022 * k, a.distance_to(b), (a + b) / 2.0, DARK, DARK, 5, b - a)
		MeshKit.cylinder(st, 0.025 * k, 0.85 * k, Vector3(side * 0.36 * k, -LEGS + 0.025, 0.0), DARK, DARK, 6, Vector3.BACK)
	for z: float in [-0.46 * k, 0.46 * k]:  # the radar domes
		MeshKit.cylinder(st, 0.09 * k, 0.08 * k, Vector3(0.0, -0.04, z), Color(0.75, 0.76, 0.75), DARK, 10, Vector3(0.0, 0.0, signf(z)))
	MeshKit.box(st, Vector3(0.12, 0.08, 0.06) * k, Vector3(0.0, 0.1, -0.44 * k), Color(0.08, 0.08, 0.1))  # the camera
	var body := MeshInstance3D.new()
	body.mesh = MeshKit.finish(st)
	(body.mesh.surface_get_material(0) as StandardMaterial3D).roughness = 0.5
	add_child(body)
	# The rotors: two blades at rest; turning, a faint disc.
	var blur := StandardMaterial3D.new()
	blur.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	blur.albedo_color = Color(0.12, 0.12, 0.13, 0.28)
	blur.cull_mode = BaseMaterial3D.CULL_DISABLED
	blur.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for m: Vector3 in motors_at:
		for at: float in ([0.11 * k, under - 0.08 * k] if coaxial else [0.11]):  # (coaxial: one over the arm, one under)
			var turning := Node3D.new()
			turning.position = m + Vector3(0.0, at, 0.0)
			var bt := MeshKit.begin(true)
			MeshKit.box(bt, Vector3(rotor * 2.0, 0.015 * k, 0.07 * k), Vector3.ZERO, DARK)
			var blades := MeshInstance3D.new()
			blades.mesh = MeshKit.finish(bt)
			turning.add_child(blades)
			add_child(turning)
			_rotors.append(turning)
			var disc := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = rotor
			cyl.bottom_radius = rotor
			cyl.height = 0.01
			cyl.radial_segments = 24
			cyl.rings = 1
			disc.mesh = cyl
			disc.material_override = blur
			disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			disc.position = turning.position
			disc.visible = false
			add_child(disc)
			_discs.append(disc)
		# Its light at the arm's end: green ahead, red behind.
		var light := MeshInstance3D.new()
		var bulb := BoxMesh.new()
		bulb.size = Vector3(0.05, 0.04, 0.05)
		light.mesh = bulb
		var glow := StandardMaterial3D.new()
		glow.albedo_color = Color(0.2, 1.0, 0.3) if m.z < 0.0 else Color(1.0, 0.15, 0.1)
		glow.emission_enabled = true
		glow.emission = glow.albedo_color
		glow.emission_energy_multiplier = 3.0
		light.material_override = glow
		light.position = m + Vector3(0.0, -0.07, 0.0)
		light.visible = false
		add_child(light)
		_lights.append(light)
	# The spray: a column of mist off each atomizer, pushed down by the rotors and spreading
	# to the swath on the crop (crop_spray.gdshader).
	var mist := ShaderMaterial.new()
	mist.shader = preload("res://shaders/crop_spray.gdshader")
	for m: Vector3 in motors_at:
		if m.z < 0.0 and not octo:
			continue
		var column := MeshInstance3D.new()
		column.mesh = _mist_column(m + Vector3(0.0, -0.27 + (under if coaxial else 0.0), 0.0), swath / (6.0 if octo else 4.0) + 0.3)
		column.material_override = mist
		column.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		column.visible = false
		add_child(column)
		_mist.append(column)
	# The spreading system: a spinner disc under the hopper, and the seed it flings out a swath
	# wide, falling fast (it's heavier than the spray).
	var grain := ShaderMaterial.new()
	grain.shader = preload("res://shaders/crop_spray.gdshader")
	grain.set_shader_parameter("tint", SEED_TAN)
	grain.set_shader_parameter("strength", 0.6)
	_fan = MeshInstance3D.new()
	_fan.mesh = _mist_column(Vector3(0.0, -0.3, 0.05), swath / 2.0)
	_fan.material_override = grain
	_fan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fan.visible = false
	add_child(_fan)
	var disc := CylinderMesh.new()
	disc.top_radius = 0.16 * k
	disc.bottom_radius = 0.16 * k
	disc.height = 0.03
	var dark := StandardMaterial3D.new()
	dark.albedo_color = DARK
	disc.material = dark
	_spinner = MeshInstance3D.new()
	_spinner.mesh = disc
	_spinner.position = Vector3(0.0, -0.22, 0.05)
	_spinner.visible = seeder
	add_child(_spinner)


## Where the motors are, on the arms' ends: four in an X, or the AG-272's eight round it (two
## either side of its nose).
func _motor_spots() -> Array[Vector3]:
	var out: Array[Vector3] = []
	if int(spec(model).arms) == 8:
		for i in 8:
			var a := deg_to_rad(22.5 + 45.0 * i)
			out.append(Vector3(sin(a), 0.0, -cos(a)) * (span / 2.0 - rotor) + Vector3(0.0, 0.08, 0.0))
		return out
	for z: float in [-1.0, 1.0]:
		for x: float in [-1.0, 1.0]:
			out.append(Vector3(x * (span / 2.0 - rotor), 0.08, z * (length / 2.0 - rotor)))
	return out


## Mist from `from` down HOLD + LEGS, spreading to `half` across (an atomizer's: half the
## swath between the two): two sheets crossed. UV.x across, UV.y down (the shader thins it out
## to the bottom).
static func _mist_column(from: Vector3, half_at_bottom := SWATH / 4.0 + 0.3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const ROWS := 5
	var drop := HOLD + LEGS + 0.5
	for across: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
		var at := func(f: float, u: float) -> Vector3:
			var half := lerpf(0.1, half_at_bottom, pow(f, 0.7))
			return from + across * lerpf(-half, half, u) + Vector3.DOWN * drop * f
		for i in ROWS:
			var f0 := float(i) / ROWS
			var f1 := float(i + 1) / ROWS
			for v: Vector2 in [Vector2(0, f0), Vector2(1, f0), Vector2(1, f1), Vector2(0, f0), Vector2(1, f1), Vector2(0, f1)]:
				st.set_uv(v)
				st.add_vertex(at.call(v.y, v.x))
	return st.commit()
