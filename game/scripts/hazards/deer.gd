class_name Deer
extends Node3D
## White-tailed deer bolting across the road. Each run picks crossing spots, most of them
## at the creeks (where the road bridges them) and a few anywhere. Come up on one above
## 30 mph and a herd of one to three breaks from the field and runs for the road. Each
## deer sets its pace once, when it breaks, from how fast you're coming then (CROSS_LEAD:
## the first across your line from a little behind you to a second and a half ahead, the
## rest following on HERD_GAP behind it), and then just runs: hold your speed and line and
## about half the herds put one in your lane as you get there. They don't wait for you.
## Sometimes the first one gets there early and stops dead in your lane and stares, then
## bolts (late, sometimes; and sometimes back the way it came).
##
## They're an obstacle to see coming and deal with: brake, steer round them, or lean on the
## horn. Hit one and it's big damage, the combo's gone, and the deer goes tumbling off (no
## gore). A deer in your path that you don't hit scores "Deer dodged".
##
## They break cover FIELD_START from the road with the car hundreds of meters back, out
## in the corn where you can't see them anyway.
##
## Lean on the horn and the deer up ahead spook: one standing in the road bolts for the
## nearer ditch, ones on their way turn tail, ones already crossing hurry up.

const FIELD_START := 140.0  ## m from the centerline where they break cover
const RUN_SPEED := 12.0  ## m/s across the road
const BOLT_SPEED := 14.0
const MIN_PACE := 7.0
const MAX_PACE := 16.0
## s before the car gets there (at the speed it was going when they broke) that the first of a
## herd means to cross the car's line: from just behind it (into its side, if it holds on) to a
## second and a half ahead...
const CROSS_LEAD := Vector2(-0.2, 1.7)
const HERD_GAP := Vector2(0.3, 0.7)  ## ...and each one after it this much later
const FREEZE_LEAD := 3.0  ## s: one that's going to freeze gets there early, to stand and stare
const MIN_CAR_SPEED := 13.4  ## m/s (30 mph): slower than this and they stay put
const COMMITTED := 20.0  ## m from the centerline: closer than this and it's going for it
const CREEK_CHANCE := 0.8
const RANDOM_SPOTS := 4
const SPOT_SPACING := 600.0
const FREEZE_CHANCE := 0.3  ## the first deer stops dead in your lane
const FREEZE_MAX := 2.5  ## s
const BOLT_TIMES := Vector2(0.2, 1.0)  ## s before the car gets there, a frozen deer bolts (too late, some)
const TURN_BACK_CHANCE := 0.3
const THREAT_TIME := 1.0  ## s: a deer in your path this close counts as dodged if you miss it
const HALF := Vector2(0.25, 0.8)  ## half width, half length
const MASS := 70.0
const DAMAGE_PER_MS := 1.1  ## car health per m/s of closing speed
const DODGE_POINTS := 100
const GONE_RANGE := 450.0
const HORN_RANGE := 160.0  ## m ahead of the car that a honk spooks deer
const SUMMER_COAT := Color(0.6, 0.38, 0.21)
const WINTER_COAT := Color(0.44, 0.37, 0.3)
const WHITE := Color(0.9, 0.88, 0.82)  ## belly, throat, the underside of the tail, the rump
const HIP_Y := 0.92  ## the legs swing from here (each leg's mesh hangs from its hip)
const HIPS := [Vector3(-0.14, HIP_Y, -0.48), Vector3(0.14, HIP_Y, -0.48), Vector3(-0.13, HIP_Y, 0.46), Vector3(0.13, HIP_Y, 0.46)]


class Animal:
	var node: Node3D
	var legs: Array[Node3D] = []
	var pos: Vector3  ## on the ground
	var dir: Vector3  ## running direction (flat)
	var station: float  ## where it crosses the road
	var lead: float  ## s ahead of the car it means to reach the road
	var delay := 0.0  ## s before it starts running (a herd goes one after another)
	var speed := RUN_SPEED
	var phase := 0.0
	var will_freeze := false
	var frozen := false
	var froze_for := 0.0
	var bolt_time := 0.8
	var stays := false  ## never moves (QA: something to hit)
	var on_road_once := false
	var threat := false  ## was in the car's path, close
	var judged := false
	var spooked := false  ## honked at: running for it
	var buck := false  ## antlers (about one in three)


class Spot:
	var station: float
	var side: float  ## the side of the road they come from: +1 right, -1 left
	var herd: int
	var freeze := false
	var used := false


var route: RouteData
var car: Car
var run: Run
var props: PropField
var traffic: Traffic
var enabled := true
## More deer: harvest dusk 1.6, night 3 (Condition.deer_rate). More crossings, closer together.
var rate := 1.0
var spots: Array[Spot] = []
var animals: Array[Animal] = []
var crossings := 0  ## herds that broke cover this run
var hits := 0  ## deer the player hit
var dodges := 0
var froze := 0
var honked_off := 0  ## deer spooked by the horn
var _honking := false
## The closest a deer has been to the car when it appeared (checked by the QA drive).
var nearest_pop_in := INF
var _mesh: ArrayMesh
var _buck_mesh: ArrayMesh
var _foreleg: ArrayMesh
var _hind_leg: ArrayMesh
## The coat: a summer's red-brown, gray-brown from the fall (Condition.deer_coat; set_coat).
var coat := SUMMER_COAT
var _rng := RandomNumberGenerator.new()


func setup(r: RouteData, c: Car, game_run: Run, p: PropField, t: Traffic, seed_value: int) -> void:
	route = r
	car = c
	run = game_run
	props = p
	traffic = t
	_build_meshes()
	reset(seed_value)


## The season's coat (the deer made after this wear it: Main calls reset straight after).
func set_coat(c: Color) -> void:
	if c != coat or _mesh == null:
		coat = c
		_build_meshes()


func _build_meshes() -> void:
	_mesh = _body_mesh(false)
	_buck_mesh = _body_mesh(true)
	_foreleg = _leg(false)
	_hind_leg = _leg(true)


## Clear the deer away and pick this run's crossing spots.
func reset(seed_value: int) -> void:
	for a in animals:
		a.node.queue_free()
	animals.clear()
	spots.clear()
	crossings = 0
	hits = 0
	dodges = 0
	froze = 0
	honked_off = 0
	_rng.seed = seed_value * 7919 + 3
	var candidates: Array[float] = []
	for b: Array in route.bridges:
		if _rng.randf() < minf(CREEK_CHANCE * rate, 1.0):
			candidates.append(Bridges.deer_station(route, b))
	for i in roundi(RANDOM_SPOTS * rate * rate):
		candidates.append(_rng.randf_range(route.start_station + 600.0, route.finish_station - 400.0))
	for s in candidates:
		if s < route.start_station + 400.0 or s > route.finish_station - 200.0:
			continue
		var spacing := maxf(SPOT_SPACING / rate, 250.0)
		if spots.any(func(o: Spot) -> bool: return absf(o.station - s) < spacing):
			continue
		var side := 1.0 if _rng.randf() < 0.5 else -1.0
		var herd := 1 + _rng.randi() % 3
		var freeze := _rng.randf() < FREEZE_CHANCE
		if _path_blocked(s, side):
			continue  # they'd have to run through a farmyard
		add_spot(s, side, herd, freeze)
	spots.sort_custom(func(a: Spot, b: Spot) -> bool: return a.station < b.station)


## Is there a building in the way of a herd running in from `side` and across at `station`?
func _path_blocked(station: float, side: float) -> bool:
	var start := route.position_at(station)
	var across := route.right_at(station) * side
	var a := Vector2(start.x, start.z) + Vector2(across.x, across.z) * (FIELD_START + 6.0)
	var b := Vector2(start.x, start.z) - Vector2(across.x, across.z) * 60.0
	for bl: Dictionary in route.buildings:
		var p := Vector2(float(bl.x), float(bl.z))
		var reach := maxf(float(bl.length), float(bl.width)) / 2.0 + 8.0
		if Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) < reach:
			return true
	for box: Array in route.landmark_boxes:
		var p: Vector2 = box[0]
		var reach := maxf(box[1].x, box[1].y) + 8.0
		if Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) < reach:
			return true
	return false


func add_spot(station: float, side: float, herd: int, freeze: bool) -> Spot:
	var spot := Spot.new()
	spot.station = station
	spot.side = side
	spot.herd = herd
	spot.freeze = freeze
	spots.append(spot)
	return spot


## Distance up the road to the nearest deer that's on the road or about to be, within
## `ahead` meters of `station`, or INF. For drivers: hold your speed.
func danger_ahead(station: float, ahead: float) -> float:
	var nearest := INF
	for a in animals:
		if a.delay > 0.0 or a.judged:
			continue
		var gap := a.station - station
		if gap > -5.0 and gap < ahead and absf(_lateral(a)) < COMMITTED:
			nearest = minf(nearest, maxf(gap, 0.0))
	return nearest


## Is a deer (one that hasn't been judged yet) in the way within `ahead` meters up the road
## from `station`, within `half_width` of `lateral` (for drivers: brake)?
func in_path_ahead(station: float, lateral: float, ahead: float, half_width: float) -> bool:
	for a in animals:
		if a.delay > 0.0 or a.judged:
			continue
		var gap := a.station - station
		if gap > -2.0 and gap < ahead and absf(_lateral(a) - lateral) < half_width:
			return true
	return false


## A deer standing in the road `distance` ahead of the car, in its lane, that won't
## move (QA: something to hit).
func stand_in_road(distance: float) -> void:
	var spot := add_spot(car.station + distance, 1.0, 1, false)
	spot.used = true
	var a := _add_animal(spot, 0, car.lateral)
	a.stays = true
	a.on_road_once = true


## Send a herd across the road just ahead of the car: in 1.5 s (when a screenshot is
## taken) the first is in the lane, the others coming up behind it.
func cross_now(distance := 45.0) -> void:
	var spot := add_spot(car.station + distance, 1.0, 3, false)
	spot.used = true
	for i in spot.herd:
		var a := _add_animal(spot, i, 20.0 + i * 4.0)
		a.on_road_once = true


func _physics_process(delta: float) -> void:
	if car == null or not enabled:
		return
	if car.horn and not _honking:
		spook(HORN_RANGE)
	_honking = car.horn
	var speed := car.linear_velocity.length()
	if speed >= MIN_CAR_SPEED:
		var run_time := (FIELD_START - RoadMesher.GRAVEL_HALF_WIDTH) / RUN_SPEED
		for spot in spots:
			var to_go := spot.station - car.station
			var lead: float = FREEZE_LEAD if spot.freeze else CROSS_LEAD.y
			if spot.used or to_go < 0.0 or to_go > speed * (run_time + lead):
				continue
			spot.used = true
			if to_go > speed * run_time * 0.75:  # still time to make it look natural
				_release(spot)
	for a in animals.duplicate():
		_move(a, delta)
		if animals.has(a):
			_check_hits(a)
		if animals.has(a) and a.pos.distance_to(car.global_position) > GONE_RANGE \
				and (a.on_road_once or a.station < car.station):
			a.node.queue_free()
			animals.erase(a)


func _release(spot: Spot) -> void:
	crossings += 1
	var lead := _rng.randf_range(CROSS_LEAD.x, CROSS_LEAD.y)
	for i in spot.herd:
		var a := _add_animal(spot, i, FIELD_START + i * 2.0)
		a.lead = lead
		if i == 0 and spot.freeze:
			a.will_freeze = true
			a.lead = FREEZE_LEAD
		_set_pace(a)
		lead -= _rng.randf_range(HERD_GAP.x, HERD_GAP.y)
		nearest_pop_in = minf(nearest_pop_in, a.pos.distance_to(car.global_position))


## The pace a deer runs at, set once as it breaks: to cross the car's line `lead` seconds
## before the car gets there at the speed it's going now. It doesn't change its mind after.
func _set_pace(a: Animal) -> void:
	var across := absf(a.dir.dot(route.right_at(a.station)))
	var to_line := absf(_lateral(a) - car.lateral) / maxf(across, 0.5)
	var time_left := _car_eta(a) - a.lead
	a.speed = MAX_PACE if time_left < 0.05 else clampf(to_line / time_left, MIN_PACE, MAX_PACE)


## Deer `i` of a spot's herd, `from` meters out on the spot's side, headed across.
func _add_animal(spot: Spot, i: int, from: float) -> Animal:
	var a := Animal.new()
	a.station = spot.station + i * _rng.randf_range(3.0, 6.0)
	a.lead = CROSS_LEAD.y
	a.bolt_time = _rng.randf_range(BOLT_TIMES.x, BOLT_TIMES.y)
	var right := route.right_at(a.station)
	# Straight across, give or take: it passes through the crossing point either way.
	a.dir = (-right * spot.side).rotated(Vector3.UP, _rng.randf_range(-0.12, 0.12))
	var start := route.position_at(a.station) - a.dir * from
	a.pos = Vector3(start.x, _ground(start, a.station), start.z)
	a.phase = _rng.randf() * TAU
	a.buck = posmod(int(a.station * 10.0), 3) == 0  # (not from _rng: the deer's own dice stay as they were)
	a.node = _make_animal(a)
	add_child(a.node)
	_place(a)
	animals.append(a)
	return a


## Meters right of the centerline at the deer's crossing.
func _lateral(a: Animal) -> float:
	return (a.pos - route.position_at(a.station)).dot(route.right_at(a.station))


## Seconds until the car reaches the deer's crossing at the speed it's going now.
func _car_eta(a: Animal) -> float:
	var speed := maxf(car.linear_velocity.dot(route.tangent_at(car.station)), 1.0)
	return (a.station - car.station) / speed


func _move(a: Animal, delta: float) -> void:
	if a.delay > 0.0:
		a.delay -= delta
		return
	if a.stays:
		_place(a)
		return
	var lateral := _lateral(a)
	if absf(lateral) < RoadMesher.GRAVEL_HALF_WIDTH:
		a.on_road_once = true
	if a.spooked or a.froze_for > 0.0:
		a.speed = BOLT_SPEED
	# (Otherwise at the pace it set out at: _set_pace.)
	if a.will_freeze and a.froze_for == 0.0 and not a.frozen and absf(lateral - car.lateral) < 0.6 \
			and absf(lateral) < RoadMesher.PAVED_HALF_WIDTH and _car_eta(a) > a.bolt_time + 0.4:
		a.frozen = true  # deer in the headlights
		froze += 1
	if a.frozen:
		a.froze_for += delta
		if _car_eta(a) < a.bolt_time or a.froze_for > FREEZE_MAX:
			a.frozen = false
			if _rng.randf() < TURN_BACK_CHANCE:
				a.dir = -a.dir
		else:
			_watch_car(a)
			_place(a)
			return
	a.pos += a.dir * a.speed * delta
	a.pos.y = _ground(a.pos, a.station)
	a.phase += a.speed * delta * 1.3
	_watch_car(a)
	_place(a)


## A honk: the deer within `reach` ahead of the car run for it. Returns how many.
func spook(reach: float) -> int:
	var count := 0
	for a in animals:
		var ahead := a.station - car.station
		if a.spooked or a.stays or ahead < -5.0 or ahead > reach:
			continue
		a.spooked = true
		a.will_freeze = false
		a.delay = 0.0
		var lateral := _lateral(a)
		var right := route.right_at(a.station)
		var heading_in := a.dir.dot(right) * lateral < 0.0
		if a.frozen or absf(lateral) < RoadMesher.GRAVEL_HALF_WIDTH:
			# On the road: off it the shortest way.
			a.frozen = false
			var away := right * (signf(lateral) if absf(lateral) > 0.3 else signf(a.dir.dot(right)))
			a.dir = Vector3(away.x, 0.0, away.z).normalized()
		elif heading_in and not a.on_road_once:
			a.dir = -a.dir  # still in the field: back the way it came
		count += 1
	honked_off += count
	return count


## Did it get in the car's way (and did the car miss it)?
func _watch_car(a: Animal) -> void:
	if a.judged:
		return
	var eta := _car_eta(a)
	var in_path := absf(_lateral(a) - car.lateral) < car.stats.body_size.x / 2.0 + HALF.y + 0.3
	if in_path and eta > 0.0 and eta < THREAT_TIME:
		a.threat = true
	if car.station > a.station + car.stats.body_size.z:
		a.judged = true
		if a.threat and run.tracker.running():
			dodges += 1
			run.score.add("Deer dodged", DODGE_POINTS)


## Hit by the player, a cruiser or traffic?
func _check_hits(a: Animal) -> void:
	var deer_pos := Vector2(a.pos.x, a.pos.z)
	var deer_fwd := Vector2(a.dir.x, a.dir.z).normalized()
	for c: Car in [car] + traffic.other_cars:
		if absf(a.pos.y - c.global_position.y) > 2.5:
			continue
		var pos := Vector2(c.global_position.x, c.global_position.z)
		var fwd := Vector2(-c.global_transform.basis.z.x, -c.global_transform.basis.z.z).normalized()
		var half := Vector2(c.stats.body_size.x, c.stats.body_size.z) / 2.0
		var push := Traffic.push_apart(pos, fwd, half, deer_pos, deer_fwd, HALF)
		if push != Vector2.ZERO:
			var running := 0.0 if a.frozen or a.stays or a.delay > 0.0 else a.speed
			var closing := (c.linear_velocity - a.dir * running).length()
			c.bump(c.stats.mass / (c.stats.mass + MASS * 0.6), closing * DAMAGE_PER_MS, false)
			if c == car:
				hits += 1
				a.judged = true
			_send_flying(a, push, c.linear_velocity)
			return
	for v: Traffic.Vehicle in traffic.vehicles:
		var spec: Dictionary = Traffic.KINDS[v.kind]
		var fwd3: Vector3 = -v.node.global_transform.basis.z
		var fwd := Vector2(fwd3.x, fwd3.z).normalized()
		var center: Vector2 = Vector2(v.node.global_position.x, v.node.global_position.z) - fwd * float(spec.center)
		var half := Vector2(float(spec.width), float(spec.length)) / 2.0
		var push := Traffic.push_apart(center, fwd, half, deer_pos, deer_fwd, HALF)
		if push != Vector2.ZERO and absf(a.pos.y - v.node.global_position.y) < 2.5:
			_send_flying(a, push, fwd3 * v.speed)
			return


## Hit: the deer becomes a tumbling body, starting just clear of whatever hit it.
func _send_flying(a: Animal, push: Vector2, hit_velocity: Vector3) -> void:
	var body := RigidBody3D.new()
	body.mass = MASS
	body.collision_layer = 1 << (Car.DEBRIS_LAYER - 1)
	body.collision_mask = (1 << (Car.WORLD_LAYER - 1)) | (1 << (Car.CAR_LAYER - 1))
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.45, 1.8, 1.6)
	shape.shape = box
	shape.position = Vector3(0, 0.95, 0)
	body.add_child(shape)
	add_child(body)
	var away := Vector3(push.x, 0.0, push.y)
	var xf := a.node.global_transform
	body.global_transform = Transform3D(xf.basis, xf.origin + away * 1.05 + away.normalized() * 0.1)
	body.reset_physics_interpolation()
	a.node.reparent(body, false)
	a.node.transform = Transform3D.IDENTITY
	body.linear_velocity = hit_velocity * 1.15 + away.normalized() * 5.0 + Vector3.UP * 4.0
	body.angular_velocity = Vector3(_rng.randf_range(-6, 6), _rng.randf_range(-4, 4), _rng.randf_range(-6, 6))
	props.add_debris(body)
	animals.erase(a)


## The ground under a deer (the road surface on the road).
func _ground(p: Vector3, station: float) -> float:
	var s := route.nearest_station(p, station, 60.0)
	var center := route.position_at(s)
	var offset := (p - center).dot(route.right_at(s))
	var ground := route.terrain.height_at(p.x, p.z)
	if absf(offset) < RoadMesher.DITCH_EDGE:
		var road := center.y + RoadMesher.surface_height(offset)
		ground = road if is_nan(ground) else maxf(ground, road)
	return ground if not is_nan(ground) else p.y


func _place(a: Animal) -> void:
	var moving := a.delay <= 0.0 and not a.frozen and not a.stays and a.speed > 0.5
	var bound := absf(sin(a.phase)) * 0.25 if moving else 0.0
	a.node.global_transform = Transform3D(Basis.looking_at(a.dir, Vector3.UP), a.pos + Vector3.UP * bound)
	var swing := sin(a.phase) * 0.7 if moving else 0.0
	for i in a.legs.size():
		a.legs[i].rotation.x = swing if i < 2 else -swing


func _make_animal(a: Animal) -> Node3D:
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = _buck_mesh if a.buck else _mesh
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(body)
	for at: Vector3 in HIPS:
		var hip := Node3D.new()
		hip.position = at
		var leg := MeshInstance3D.new()
		leg.mesh = _foreleg if at.z < 0.0 else _hind_leg
		leg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		hip.add_child(leg)
		root.add_child(hip)
		a.legs.append(hip)
	return root


## A low-poly white-tailed deer facing -Z, flat-shaded: a deep-chested body tapering to the
## rump, the neck reaching forward, a head narrowing to the muzzle, big ears turned out, the
## tail up as a white flag (they're seen running), white under the belly, the throat and the
## tail; a buck's antlers.
func _body_mesh(buck: bool) -> ArrayMesh:
	var back := coat.darkened(0.15)
	var st := MeshKit.begin(true)
	# Sections along the body: [z, half width, bottom, top].
	_loft(st, [[-0.62, 0.12, 1.0, 1.24], [-0.42, 0.19, 0.84, 1.34], [0.05, 0.19, 0.88, 1.27],
		[0.42, 0.18, 0.92, 1.3], [0.62, 0.12, 0.98, 1.26]], back, coat, WHITE, coat, WHITE)
	_loft(st, [[-0.5, 0.1, 1.08, 1.3], [-0.72, 0.075, 1.46, 1.64]], back, coat, coat.lightened(0.25), coat, coat)  # neck
	_loft(st, [[-0.66, 0.085, 1.52, 1.74], [-0.84, 0.07, 1.53, 1.7], [-0.98, 0.04, 1.53, 1.61]],
		back, coat, WHITE, coat, Color(0.08, 0.07, 0.07))  # head, the nose dark
	_loft(st, [[0.58, 0.055, 1.16, 1.26], [0.7, 0.07, 1.3, 1.42], [0.76, 0.045, 1.44, 1.5]], back, WHITE, WHITE, WHITE, WHITE)  # tail
	for side: float in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.02, 0.03, 0.03), Vector3(side * 0.075, 1.66, -0.82), Color(0.05, 0.04, 0.04))  # eye
		var ear: Array[Vector3] = [Vector3(side * 0.04, 1.72, -0.68), Vector3(side * 0.1, 1.72, -0.7),
			Vector3(side * 0.22, 1.86, -0.7), Vector3(side * 0.15, 1.89, -0.68)]  # (its hollow faces forward)
		var facing := Vector3(side * 0.2, 0.0, -1.0)
		MeshKit.quad(st, ear[0], ear[1], ear[2], ear[3], facing, Color(0.85, 0.76, 0.68))
		MeshKit.quad(st, ear[0], ear[1], ear[2], ear[3], -facing, coat)
		if buck:
			# Each beam sweeps up, out and forward from the brow, two tines rising off it.
			var antler := Color(0.78, 0.72, 0.58)
			var beam: Array[Vector3] = [Vector3(side * 0.05, 1.72, -0.72), Vector3(side * 0.15, 1.9, -0.68),
				Vector3(side * 0.2, 1.97, -0.8), Vector3(side * 0.13, 1.98, -0.95)]
			for k in 3:
				_stick(st, beam[k], beam[k + 1], 0.016, antler)
			_stick(st, beam[1], beam[1] + Vector3(0, 0.15, -0.02), 0.012, antler)
			_stick(st, beam[2], beam[2] + Vector3(-side * 0.01, 0.14, -0.02), 0.012, antler)
	return MeshKit.finish(st)


## A body of sections along z ([z, half width, bottom, top] each), joined by flat faces:
## its top, sides and belly in their colors, and its ends capped.
static func _loft(st: SurfaceTool, sections: Array, top: Color, sides: Color, belly: Color, front: Color, back: Color) -> void:
	for i in sections.size() - 1:
		var a: Array = sections[i]
		var b: Array = sections[i + 1]
		var a_lo := [Vector3(-a[1], a[2], a[0]), Vector3(a[1], a[2], a[0])]
		var a_hi := [Vector3(-a[1], a[3], a[0]), Vector3(a[1], a[3], a[0])]
		var b_lo := [Vector3(-b[1], b[2], b[0]), Vector3(b[1], b[2], b[0])]
		var b_hi := [Vector3(-b[1], b[3], b[0]), Vector3(b[1], b[3], b[0])]
		MeshKit.quad(st, a_hi[0], a_hi[1], b_hi[1], b_hi[0], Vector3.UP, top)
		MeshKit.quad(st, a_lo[0], a_lo[1], b_lo[1], b_lo[0], Vector3.DOWN, belly)
		MeshKit.quad(st, a_lo[1], b_lo[1], b_hi[1], a_hi[1], Vector3.RIGHT, sides)
		MeshKit.quad(st, a_lo[0], b_lo[0], b_hi[0], a_hi[0], Vector3.LEFT, sides)
	for end: int in [0, sections.size() - 1]:
		var c: Array = sections[end]
		var out := Vector3(0, 0, signf(float(c[0]) - float(sections[1 if end == 0 else end - 1][0])))
		MeshKit.quad(st, Vector3(-c[1], c[2], c[0]), Vector3(c[1], c[2], c[0]), Vector3(c[1], c[3], c[0]),
			Vector3(-c[1], c[3], c[0]), out, front if end == 0 else back)


## A thin four-sided stick from a to b.
static func _stick(st: SurfaceTool, a: Vector3, b: Vector3, radius: float, color: Color) -> void:
	MeshKit.cylinder(st, radius, a.distance_to(b), (a + b) / 2.0, color, color, 4, b - a)


## A leg hanging from its hip at y = 0 to the hoof at -HIP_Y: a hind leg's ham is broad, a
## foreleg slim; both narrow to the cannon bone, the hoof dark.
func _leg(hind: bool) -> ArrayMesh:
	var upper := coat.darkened(0.08)
	var lower := coat.lightened(0.1)
	var st := MeshKit.begin(true)
	if hind:
		MeshKit.box(st, Vector3(0.12, 0.44, 0.2), Vector3(0, -0.12, 0.01), upper)  # the ham
		MeshKit.box(st, Vector3(0.055, 0.52, 0.06), Vector3(0, -0.6, 0.03), lower)
	else:
		MeshKit.box(st, Vector3(0.09, 0.42, 0.1), Vector3(0, -0.17, 0), upper)
		MeshKit.box(st, Vector3(0.05, 0.48, 0.055), Vector3(0, -0.62, 0), lower)
	MeshKit.box(st, Vector3(0.06, 0.06, 0.08), Vector3(0, -HIP_Y + 0.03, 0.02 if hind else -0.01), Color(0.12, 0.1, 0.09))
	return MeshKit.finish(st)
