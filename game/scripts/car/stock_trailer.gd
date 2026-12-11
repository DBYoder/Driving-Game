class_name StockTrailer
extends Node3D
## Your stock trailer, behind the pickup on the haul (docs/BACKLOG.md A8): a 24-foot aluminum
## gooseneck, slatted down the sides so you see the cattle in it, its neck over the pickup's
## bed and hooked to the ball there.
##
## It isn't a physics body. It follows the hitch the way a trailer does: its axles are
## dragged after the ball (pulled straight behind it, cutting the corners; backing up, pushed
## and swinging wide), at the ground under its wheels. Turned short it jackknifes, as far as
## the pickup's bed lets it (MAX_ANGLE). What its sides and back run into (a pole, a wall, a
## building) stops the rig: `struck` says how hard. Its own acceleration is how the cattle
## ride (Haul.feel()).
##
## Its space: the middle between its axles on the ground, -Z toward the hitch.

signal struck(damage: float)  ## its sides or back ran into something

const WIDTH := 2.13
const REACH := 6.9  ## m from the ball to the middle between the axles
const HITCH_Y := 1.10  ## the coupler's height (the pickup's bed floor and the ball)
const BOX := Vector2(-5.4, 1.9)  ## the box, front to back (z)
const NECK := -7.25  ## the front of the neck, over the pickup's bed
const FLOOR := 0.5
const SIDE_BOTTOM := 0.42
const SLATS := [[1.45, 1.6], [1.78, 1.93], [2.11, 2.26]]  ## the open bands down its sides and the gate, [bottom, top]
const ROOF := 2.45
const NECK_BOTTOM := 1.5
const AXLES := [-0.45, 0.45]
const WHEEL_R := 0.37
const WHEEL_X := 0.86
const MAX_ANGLE := deg_to_rad(80.0)  ## the most it swings off the pickup's line (its neck at the bed's side)
const JACKKNIFE := 4.0  ## damage, swung hard round to the stop
const HIT := Vector2(1.5, 3.0)  ## damage running into something: this, and this more for each m/s
const CRAWL := 1.5  ## m/s: up against something, the rig goes no faster than this
const PEN := 0.95  ## m of the trailer's floor a head takes, at most (MAX_SHOWN of them shown)
const MAX_SHOWN := 14
const ALUMINUM := Color(0.74, 0.75, 0.76)
const DARK := Color(0.12, 0.12, 0.12)
const FLOOR_COLOR := Color(0.24, 0.20, 0.16)

var car: Car
var hitch := Vector3.ZERO  ## the ball, in the car's body space
var hitch_angle := 0.0  ## radians the trailer's swung off the pickup's line (+: to its left)
var blocked := false  ## up against something
var accel := Vector3.ZERO  ## smoothed, its own space (for Haul.feel())
var _axle := Vector3.ZERO  ## the middle between its axles, on the ground (world)
var _at_lock := false
var _last_center := Vector3.ZERO
var _last_velocity := Vector3.ZERO
var _fresh := 0  ## ticks since it was laid out: no acceleration till it's moved twice
var _cattle: Node3D
var _wheels: Array[Node3D] = []


## The ball in a pickup's bed (its body space), from its shape (CarModel.SHAPES.pickup.bed):
## on the floor, just ahead of the rear axle.
static func hitch_of(stats: CarStats) -> Vector3:
	var bed: Array = CarModel.SHAPES.get(stats.style, {}).get("bed", [0.0, 0.0, 1.02, 0.0])
	return Vector3(0.0, CarModel.ground_y(stats) + float(bed[2]) + 0.08, stats.wheelbase / 2.0 - 0.17)


func _ready() -> void:
	_build()


## Hook it to `c`'s ball and lay it out straight behind.
func hook(c: Car) -> void:
	car = c
	hitch = hitch_of(c.stats)
	lay_out()


## Straight behind the pickup, at rest (after the pickup's been put down somewhere).
func lay_out() -> void:
	if car == null:
		return
	var h := car.global_transform * hitch
	var back := _flat(car.global_transform.basis.z)
	_axle = Vector3(h.x, 0.0, h.z) + back * REACH
	_place(h, -back)
	_fresh = 0
	accel = Vector3.ZERO
	hitch_angle = 0.0
	blocked = false
	_at_lock = false


## Where its axles are dragged to by the ball at `h` (flat, world), from `axle`: straight
## after it, REACH behind. Static for the tests.
static func drag(axle: Vector3, h: Vector3, forward_was: Vector3) -> Vector3:
	var to := Vector3(h.x - axle.x, 0.0, h.z - axle.z)
	var fwd := to.normalized() if to.length() > 0.01 else forward_was
	return Vector3(h.x, 0.0, h.z) - fwd * REACH


func _physics_process(delta: float) -> void:
	if car == null or not visible:
		return
	var h := car.global_transform * hitch
	if Vector3(h.x - _axle.x, 0.0, h.z - _axle.z).length() > REACH * 1.5:  # (the pickup's been put somewhere else)
		lay_out()
		return
	var was := _flat(-global_transform.basis.z)
	_axle = drag(_axle, h, was)
	var fwd := _flat(Vector3(h.x - _axle.x, 0.0, h.z - _axle.z))
	var truck := _flat(-car.global_transform.basis.z)
	var angle := truck.signed_angle_to(fwd, Vector3.UP)
	var at_lock := absf(angle) > MAX_ANGLE
	if at_lock:  # swung round to the stop: the neck's against the bed's side, so it comes with the pickup
		fwd = truck.rotated(Vector3.UP, signf(angle) * MAX_ANGLE)
		_axle = Vector3(h.x, 0.0, h.z) - fwd * REACH
		if not _at_lock and car.linear_velocity.length() > 0.5:
			struck.emit(JACKKNIFE)
	_at_lock = at_lock
	hitch_angle = clampf(angle, -MAX_ANGLE, MAX_ANGLE)
	_place(h, fwd)
	_feel(delta)
	_check_hits()
	for w: Node3D in _wheels:
		w.rotation.x -= car.forward_speed() * delta / WHEEL_R


## Puts it at its axles (_axle, flat) facing `fwd`, the hitch at `h`: on the ground under its
## wheels, pitched up to the ball, rolled with the ground.
func _place(h: Vector3, fwd: Vector3) -> void:
	var right := fwd.cross(Vector3.UP).normalized()
	var base := Vector3(_axle.x, h.y - HITCH_Y, _axle.z)  # (about the ground's height, where the pickup is)
	var yl := _ground(base - right * WHEEL_X)
	var yr := _ground(base + right * WHEEL_X)
	_axle.y = (yl + yr) / 2.0
	var rise := clampf((h.y - HITCH_Y - _axle.y) / REACH, -0.5, 0.5)
	var forward := (fwd * sqrt(1.0 - rise * rise) + Vector3.UP * rise).normalized()
	var side := (right * 2.0 * WHEEL_X + Vector3.UP * (yr - yl)).normalized()
	var up := side.cross(forward).normalized()
	global_transform = Transform3D(Basis(side, up, -forward).orthonormalized(), _axle)


## The ground's height under `p` (world, near the ground): what the world's surfaces have
## there, or p's own.
func _ground(p: Vector3) -> float:
	if not is_inside_tree():
		return p.y
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 4.0, p + Vector3.DOWN * 6.0, 1 << (Car.WORLD_LAYER - 1))
	q.exclude = [car.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return float(hit.position.y) if not hit.is_empty() else p.y


## Its own acceleration, smoothed like the pickup's (Car._accel): how the cattle ride.
func _feel(delta: float) -> void:
	var center := global_transform * Vector3(0.0, 1.2, (BOX.x + BOX.y) / 2.0)
	var velocity := (center - _last_center) / delta
	if _fresh >= 2:
		var a := global_transform.basis.inverse() * (velocity - _last_velocity) / delta
		accel = accel.lerp(a, 1.0 - exp(-delta * 8.0))
	_fresh += 1
	_last_center = center
	_last_velocity = velocity


## Down its sides and across its back, low and high: anything there (not the ground, not the
## pickup) stops the rig, hard the first time.
func _check_hits() -> void:
	if not is_inside_tree():
		return
	var space := get_world_3d().direct_space_state
	var xf := global_transform
	var half := WIDTH / 2.0
	var hit := false
	for y: float in [0.9, 1.9]:
		for ray: Array in [[Vector3(-half, y, BOX.x), Vector3(-half, y, BOX.y)], [Vector3(half, y, BOX.x), Vector3(half, y, BOX.y)],
				[Vector3(-half, y, BOX.y), Vector3(half, y, BOX.y)]]:
			var q := PhysicsRayQueryParameters3D.create(xf * ray[0], xf * ray[1], (1 << (Car.WORLD_LAYER - 1)) | (1 << (Car.WRECK_LAYER - 1)))
			q.exclude = [car.get_rid()]
			var found := space.intersect_ray(q)
			if not found.is_empty() and (found.normal as Vector3).y < 0.7:
				hit = true
				break
		if hit:
			break
	var speed := car.linear_velocity.length()
	if hit and not blocked and speed > 0.3:
		struck.emit(minf(HIT.x + HIT.y * speed, 25.0))
		car.bump_to(car.linear_velocity * 0.25, 0.0)
	elif hit and speed > CRAWL:
		car.bump_to(car.linear_velocity * CRAWL / speed, 0.0)
	blocked = hit


static func _flat(v: Vector3) -> Vector3:
	var f := Vector3(v.x, 0.0, v.z)
	return f.normalized() if f.length() > 0.001 else Vector3.FORWARD


## Cattle in it, as seen through the slats: `head` of them (as many as fit on its floor) of
## about `weight` lb, `breeds` their coats ("Angus", "Hereford"...).
func load_cattle(head: int, weight: float, breeds: Array = []) -> void:
	if _cattle:
		_cattle.free()
	_cattle = Node3D.new()
	add_child(_cattle)
	var shown := mini(mini(head, MAX_SHOWN), int((BOX.y - BOX.x - 0.6) / PEN) * 2)
	if shown <= 0:
		return
	var size := clampf(0.55 + weight / 2600.0, 0.7, 1.05)  # (a 560# calf about three-quarters a cow's size)
	var kinds := {"Hereford": Livestock.cow("hereford", false), "black white-face": Livestock.cow_colored(Livestock.COAT.angus,
		Livestock.WHITE, false)}
	var black := Livestock.cow("angus", false)
	var rows := ceili(shown / 2.0)
	var step := minf((BOX.y - BOX.x - 0.4 - 2.6 * size) / maxf(rows - 1, 1), 2.4 * size)
	var groups := {}
	for i in shown:
		var breed: String = breeds[i % breeds.size()] if not breeds.is_empty() else "Angus"
		var mesh: ArrayMesh = kinds.get(breed, black)
		if not groups.has(mesh):
			groups[mesh] = []
		var row := i / 2
		var x := (-0.48 if i % 2 == 0 else 0.48) + randf_range(-0.05, 0.05)
		var z := BOX.x + 0.3 + 1.56 * size + row * step + (0.35 if i % 2 else 0.0)
		groups[mesh].append(Transform3D(Basis(Vector3.UP, randf_range(-0.12, 0.12)).scaled(Vector3.ONE * size), Vector3(x, FLOOR + 0.05, z)))
	for mesh: ArrayMesh in groups:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = groups[mesh].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, groups[mesh][i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		_cattle.add_child(node)


## Its body: the floor, the sides and the gate, slatted above, the roof over it all and the
## neck, the coupler down to the ball, the fenders and the lights; its four wheels apart (they turn).
func _build() -> void:
	var st := MeshKit.begin(true)
	var half := WIDTH / 2.0
	var length := BOX.y - BOX.x
	var mid := (BOX.x + BOX.y) / 2.0
	var t := 0.04  # (the sheet)
	MeshKit.box(st, Vector3(WIDTH - 2.0 * t, 0.06, length), Vector3(0.0, FLOOR, mid), FLOOR_COLOR)
	MeshKit.box(st, Vector3(0.12, 0.14, length + 0.2), Vector3(0.0, FLOOR - 0.1, mid - 0.1), DARK)  # the frame
	# The sides and the gate: solid to the first slat, then bands between the open ones.
	var bands := [[SIDE_BOTTOM, SLATS[0][0]]]
	for i in SLATS.size():
		bands.append([SLATS[i][1], SLATS[i + 1][0] if i + 1 < SLATS.size() else ROOF])
	for b: Array in bands:
		var h := float(b[1]) - float(b[0])
		var y := (float(b[0]) + float(b[1])) / 2.0
		for side: float in [-1.0, 1.0]:
			MeshKit.box(st, Vector3(t, h, length), Vector3(side * (half - t / 2.0), y, mid), ALUMINUM)
		MeshKit.box(st, Vector3(WIDTH, h, t), Vector3(0.0, y, BOX.y - t / 2.0), ALUMINUM)
	# The posts across the slats, down the sides and in the gate.
	var posts := 7
	for i in posts:
		var z := lerpf(BOX.x + 0.05, BOX.y - 0.05, float(i) / (posts - 1))
		for side: float in [-1.0, 1.0]:
			MeshKit.box(st, Vector3(t + 0.02, ROOF - SLATS[0][0], 0.08), Vector3(side * (half - t / 2.0), (ROOF + SLATS[0][0]) / 2.0, z), ALUMINUM)
	for x: float in [-half + 0.04, 0.0, half - 0.04]:
		MeshKit.box(st, Vector3(0.08, ROOF - SLATS[0][0], t + 0.02), Vector3(x, (ROOF + SLATS[0][0]) / 2.0, BOX.y - t / 2.0), ALUMINUM)
	MeshKit.box(st, Vector3(0.05, 0.9, 0.05), Vector3(0.12, 1.0, BOX.y + 0.03), DARK)  # the gate's latch
	# The front: the box's front wall, the neck over the bed (open under), the coupler down to the ball.
	MeshKit.box(st, Vector3(WIDTH, ROOF - SIDE_BOTTOM, t), Vector3(0.0, (ROOF + SIDE_BOTTOM) / 2.0, BOX.x + t / 2.0), ALUMINUM)
	var neck_len := BOX.x - NECK
	for side: float in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(t, ROOF - NECK_BOTTOM, neck_len), Vector3(side * (half - t / 2.0), (ROOF + NECK_BOTTOM) / 2.0,
			(NECK + BOX.x) / 2.0), ALUMINUM)
	MeshKit.box(st, Vector3(WIDTH, ROOF - NECK_BOTTOM, t), Vector3(0.0, (ROOF + NECK_BOTTOM) / 2.0, NECK + t / 2.0), ALUMINUM)
	MeshKit.box(st, Vector3(WIDTH, 0.05, neck_len), Vector3(0.0, NECK_BOTTOM, (NECK + BOX.x) / 2.0), DARK)
	MeshKit.box(st, Vector3(0.16, NECK_BOTTOM - HITCH_Y, 0.16), Vector3(0.0, (NECK_BOTTOM + HITCH_Y) / 2.0, -REACH), DARK)
	MeshKit.box(st, Vector3(0.22, 0.08, 0.22), Vector3(0.0, HITCH_Y + 0.04, -REACH), DARK)
	MeshKit.box(st, Vector3(WIDTH + 0.02, 0.05, BOX.y - NECK), Vector3(0.0, ROOF + 0.02, (NECK + BOX.y) / 2.0), ALUMINUM.darkened(0.1))
	# The fenders over the wheels, outside the sides, and the lights.
	for side: float in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.14, 0.04, 1.9), Vector3(side * (half + 0.05), SIDE_BOTTOM + 0.38, 0.0), ALUMINUM)
		MeshKit.box(st, Vector3(0.14, 0.38, 0.04), Vector3(side * (half + 0.05), SIDE_BOTTOM + 0.19, -0.95), ALUMINUM)
		MeshKit.box(st, Vector3(0.12, 0.2, 0.05), Vector3(side * (half - 0.15), 0.62, BOX.y + 0.03), Color(0.62, 0.04, 0.05))
		MeshKit.box(st, Vector3(0.06, 0.06, 0.06), Vector3(side * (half - 0.04), ROOF - 0.08, BOX.y + 0.02), Color(1.0, 0.52, 0.08))
		MeshKit.box(st, Vector3(0.05, 0.08, 0.08), Vector3(side * (half + 0.02), 0.6, BOX.x + 0.2), Color(1.0, 0.52, 0.08))
	var body := MeshInstance3D.new()
	body.mesh = MeshKit.finish(st)
	var paint := body.mesh.surface_get_material(0) as StandardMaterial3D
	paint.roughness = 0.45
	paint.metallic = 0.35
	add_child(body)
	# The wheels: a tire and a white steel wheel, each on its own to turn.
	var wt := MeshKit.begin()
	MeshKit.cylinder(wt, WHEEL_R, 0.2, Vector3.ZERO, Color(0.06, 0.06, 0.06), Color(0.06, 0.06, 0.06), 14)
	MeshKit.cylinder(wt, WHEEL_R * 0.6, 0.21, Vector3.ZERO, Color(0.85, 0.85, 0.83), Color(0.85, 0.85, 0.83), 10)
	var wheel_mesh := MeshKit.finish(wt)
	for z: float in AXLES:
		for side: float in [-1.0, 1.0]:
			var w := MeshInstance3D.new()
			w.mesh = wheel_mesh
			w.position = Vector3(side * WHEEL_X, WHEEL_R, z)
			add_child(w)
			_wheels.append(w)
