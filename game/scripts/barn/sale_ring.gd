class_name SaleRing
extends Node3D
## The Kalona Sales Barn's ring in 3D (docs/COLLECTION_PLAN.md §4.3, item 6), after the
## owner's photo of it: a wide dirt ring behind a steel pipe fence; the auctioneer and the
## clerks behind a plywood block at the back, under the board, with buyers on a raised row
## behind the fence either side of them; plywood wainscot, white walls and red steel; and
## the tiered seats in front, where you sit. A lot walks in through the gate on the left,
## mills about while it sells, and goes out through the white gate on the right.
##
## SaleRingScreen shows it behind its own panels and drives it: bring_in() a lot, send_out()
## once it's sold, step() every frame, and the board's text.

const HALF := Vector2(9.0, 5.0)  ## the ring's half width (x) and half depth (z), m
const IN_GATE := Vector3(-HALF.x, 0.0, -2.6)  ## the middle of the gate in (the left side's)
const OUT_GATE := Vector3(HALF.x, 0.0, -2.6)  ## and out (the right side's)
const GATE_WIDTH := 2.6
const WALL_OUT := 1.5  ## m the side walls are out past the fence
const PLATFORM := 0.9  ## m the back row's floor is up
const BLOCK := Rect2(-5.2, -HALF.y - 0.5, 3.6, 1.5)  ## the auctioneer's block, in x and z
const ROWS := 6  ## of seats in front
const ROW := Vector2(0.9, 0.42)  ## each row's depth and rise, m
const SEAT := 0.45  ## m a bench is over its row's floor
const YOUR_ROW := 3
const YOUR_SEAT := 1.0  ## x
const WALK := 1.6  ## m/s, walking in or out
const MILL := 0.45  ## m/s, milling about
const SHOWN := 10  ## the most head of a lot in the ring at once
const SHOWN_BIG := 6  ## of cattle over 1,000#
const MATURE := 1300.0  ## lb: a cow the size of Livestock.cow()
const RINGMEN := [Vector3(-6.6, 0.0, 1.6), Vector3(3.8, 0.0, -1.2)]  ## where the ringmen stand
## Where the regulars sit (by their numbers: Regular.cast()), their heads: two on the back
## row, two down front.
const SEATS := {14: Vector3(-7.0, PLATFORM + SEAT + 0.75, -HALF.y - 1.2), 27: Vector3(-5.5, SEAT + 0.75, HALF.y + 1.6),
	33: Vector3(6.0, ROW.y + SEAT + 0.75, HALF.y + 2.5), 41: Vector3(6.5, PLATFORM + SEAT + 0.75, -HALF.y - 1.2)}

const DIRT := Color(0.40, 0.31, 0.23)
const CONCRETE := Color(0.52, 0.51, 0.49)
const STEEL := Color(0.50, 0.51, 0.50)
const PLYWOOD := Color(0.70, 0.55, 0.36)
const WALL := Color(0.86, 0.86, 0.84)
const RED_STEEL := Color(0.46, 0.13, 0.09)
const GATE_WHITE := Color(0.88, 0.88, 0.86)
const JEANS := Color(0.17, 0.21, 0.31)
const BOOTS := Color(0.22, 0.15, 0.10)
const SHIRTS := [Color(0.55, 0.12, 0.10), Color(0.20, 0.30, 0.50), Color(0.25, 0.35, 0.22), Color(0.45, 0.45, 0.45),
	Color(0.55, 0.42, 0.25), Color(0.85, 0.85, 0.82), Color(0.12, 0.12, 0.13), Color(0.42, 0.28, 0.16), Color(0.30, 0.18, 0.30)]
const SKINS := [Color(0.85, 0.66, 0.53), Color(0.78, 0.58, 0.45), Color(0.62, 0.44, 0.32), Color(0.90, 0.72, 0.60)]
const HATS := [Color(0.85, 0.82, 0.74), Color(0.12, 0.11, 0.10), Color(0.55, 0.40, 0.25), Color(0.20, 0.26, 0.45),
	Color(0.60, 0.12, 0.10), Color(0.30, 0.36, 0.22)]
## A breed's [coat, face and belly] (Lot.BREEDS, and Holsteins).
const COLORS := {
	"Angus": [Color(0.075, 0.07, 0.065), Color(0.075, 0.07, 0.065)],
	"Simm-Angus": [Color(0.09, 0.08, 0.07), Color(0.09, 0.08, 0.07)],
	"black white-face": [Color(0.075, 0.07, 0.065), Color(0.86, 0.84, 0.78)],
	"Hereford": [Color(0.44, 0.19, 0.10), Color(0.86, 0.84, 0.78)],
	"Charolais-cross": [Color(0.80, 0.74, 0.60), Color(0.84, 0.78, 0.64)],
	"red Angus": [Color(0.36, 0.13, 0.07), Color(0.36, 0.13, 0.07)],
	"Holstein": [Color(0.08, 0.08, 0.08), Color(0.92, 0.92, 0.90)],
}


## One of a lot, in the ring or on its way in or out.
class Beast:
	var node: MeshInstance3D
	var path: Array[Vector3] = []  ## where it's walking, in turn
	var leaving := false
	var wait := 0.0  ## s it stands before walking on
	var settled := false  ## it's got to its first spot in the ring (and only mills about now)
	var size := 1.0  ## its scale against a mature cow


var board: Label3D  ## over the block: the head, their average weight and the bid
var camera: Camera3D  ## your seat
var cattle: Array[Beast] = []
var shout: Label3D  ## a ringman's "YEP!", over his head
var pointing := -1  ## the ringman pointing at a bidder (-1: neither)
var gate_in: Node3D  ## the gates' leaves, on their hinges
var gate_out: Node3D
var open_in := 0.0  ## how far open the gates are, 0–1
var open_out := 0.0
var _rng := RandomNumberGenerator.new()
var _ringmen: Array[Node3D] = []
var _point := 0.0  ## s left of the point (and the shout)
var _point_at := Vector3.ZERO
static var _meshes := {}  ## breed -> its cow


func _init() -> void:
	_rng.seed = 1952
	_build_room()
	_build_ring()
	_build_people()
	_build_lights()
	camera = Camera3D.new()
	camera.fov = 58.0
	camera.current = true
	add_child(camera)
	var eye := Vector3(YOUR_SEAT, YOUR_ROW * ROW.y + SEAT + 0.85, _row_z(YOUR_ROW) + 0.55)
	camera.look_at_from_position(eye, Vector3(-0.6, 0.7, -2.2))


## A lot comes in: the head of it there's room for, through the gate on the left (and any of
## the last lot still in the ring go out).
func bring_in(lot: Lot) -> void:
	send_out()
	for b: Beast in cattle.duplicate():  # (the last lot's that hadn't got in yet: never mind them)
		if b.node.position.x < -HALF.x - 0.5:
			_drop(b)
	var shown := clampi(lot.head, 1, SHOWN_BIG if lot.weight > 1000.0 else SHOWN)
	var size := clampf(pow(lot.weight / MATURE, 1.0 / 3.0), 0.6, 1.2) * (1.08 if lot.kind == CattleMarket.BULL else 1.0)
	for i in shown:
		var b := Beast.new()
		b.size = size * _rng.randf_range(0.95, 1.05)
		b.node = MeshInstance3D.new()
		b.node.mesh = _cow((lot.cattle[i] as Bovine).breed if i < lot.cattle.size() else lot.breed)  # (yours: each its own)
		b.node.scale = Vector3.ONE * b.size
		var lane := _rng.randf_range(-0.5, 0.5)
		b.node.position = IN_GATE + Vector3(-2.5 - i * 1.9 * size, 0.0, lane)
		b.node.rotation.y = -PI / 2.0  # (facing in: +x)
		b.path = [IN_GATE + Vector3(1.5, 0.0, lane), _spot()]
		add_child(b.node)
		cattle.append(b)


## Sold (or not): out they go, through the gate on the right.
func send_out() -> void:
	var i := 0
	for b: Beast in cattle:
		if b.leaving:
			continue
		b.leaving = true
		var lane := _rng.randf_range(-0.5, 0.5)
		b.path = [OUT_GATE + Vector3(-1.5, 0.0, lane), OUT_GATE + Vector3(2.5, 0.0, lane), OUT_GATE + Vector3(7.0, 0.0, lane)]
		b.wait = i * 0.35
		i += 1


## A ringman takes a bid: the one nearer the bidder turns to them (at `at`), points and
## shouts `word`.
func yep(at: Vector3, word := "YEP!") -> void:
	pointing = 0 if RINGMEN[0].distance_to(at) <= RINGMEN[1].distance_to(at) else 1
	_point_at = at
	_point = 1.1
	shout.text = word
	shout.position = RINGMEN[pointing] + Vector3(0.0, 2.35, 0.0)


## Where a bidder sits: you in your seat, the regulars in theirs (Online at the clerk's
## computer, on the block), and the rest of the crowd anywhere in the seats.
func seat(b: Bidder) -> Vector3:
	if b.you:
		return camera.position
	if b is Regular and (b as Regular).style == Regular.Style.ONLINE:
		return Vector3(BLOCK.position.x + BLOCK.size.x * 0.8, PLATFORM + 1.6, BLOCK.position.y)
	if b is Regular and SEATS.has(b.number):
		return SEATS[b.number]
	var r := b.number % 3
	return Vector3(-HALF.x + 0.6 + fposmod(b.number * 3.7, 2.0 * HALF.x - 1.2), r * ROW.y + SEAT + 0.6, _row_z(r) + 0.6)


## Moves the cattle and the gates on.
func step(delta: float) -> void:
	for b: Beast in cattle.duplicate():
		if b.wait > 0.0:
			b.wait -= delta
			continue
		if b.path.is_empty():
			if b.leaving:
				_drop(b)
				continue
			b.settled = true
			b.wait = _rng.randf_range(1.5, 6.0)  # (stands a while, then wanders off somewhere else)
			b.path = [_spot()]
			continue
		var to := b.path[0] - b.node.position
		to.y = 0.0
		var far := to.length()
		var milling := b.settled and not b.leaving
		var go := minf(far, (MILL if milling else WALK) * delta)
		if far > 0.001:
			b.node.position += to / far * go
			b.node.rotation.y = lerp_angle(b.node.rotation.y, atan2(-to.x, -to.z), minf(1.0, delta * 4.0))
		if far < 0.25:
			b.path.pop_front()
	_keep_apart()
	var coming := cattle.any(func(b: Beast): return not b.leaving and b.node.position.x < -HALF.x + 1.0)
	var going := cattle.any(func(b: Beast): return b.leaving and b.node.position.x < HALF.x + 1.5)  # (open till they're all through)
	open_in = move_toward(open_in, 1.0 if coming else 0.0, delta * 1.5)
	open_out = move_toward(open_out, 1.0 if going else 0.0, delta * 1.5)
	gate_in.rotation.y = open_in * PI / 2.0
	gate_out.rotation.y = -open_out * PI / 2.0
	_point = maxf(_point - delta, 0.0)
	if _point == 0.0:
		pointing = -1
	shout.visible = _point > 0.25
	for k in _ringmen.size():
		var man := _ringmen[k]
		var yaw: float = man.get_meta("yaw")
		var raise := 0.0
		if k == pointing:
			var to := _point_at - man.position
			yaw = atan2(-to.x, -to.z)
			raise = atan2(to.y - 1.4, Vector2(to.x, to.z).length()) + PI / 2.0  # (up from hanging down, to the bidder)
		man.rotation.y = lerp_angle(man.rotation.y, yaw, minf(1.0, delta * 10.0))
		var shoulder: Node3D = man.get_node("Shoulder")
		shoulder.rotation.x = lerpf(shoulder.rotation.x, raise, minf(1.0, delta * 14.0))


## How many of the cattle are inside the ring's fence.
func in_ring() -> int:
	return cattle.filter(func(b: Beast): return absf(b.node.position.x) < HALF.x and absf(b.node.position.z) < HALF.y).size()


## Somewhere in the ring to stand: in the middle of it, where the seats can see them, clear
## of the block and the ringmen.
func _spot() -> Vector3:
	for i in 20:
		var p := Vector3(_rng.randf_range(-6.0, 6.0), 0.0, _rng.randf_range(-3.0, 3.2))
		if RINGMEN.all(func(r: Vector3): return r.distance_to(p) > 1.8):
			return p
	return Vector3.ZERO


## Nudges the cattle in the ring out of each other, and out of the ringmen.
func _keep_apart() -> void:
	for i in cattle.size():
		var a := cattle[i].node
		if absf(a.position.x) > HALF.x:
			continue
		for j in range(i + 1, cattle.size()):
			var b := cattle[j].node
			var d := Vector3(a.position.x - b.position.x, 0.0, a.position.z - b.position.z)
			var least := 1.5 * (cattle[i].size + cattle[j].size) / 2.0
			if absf(b.position.x) < HALF.x and d.length() < least and d.length() > 0.001:
				var push := d.normalized() * (least - d.length()) * 0.5
				a.position += push
				b.position -= push
		for r: Vector3 in RINGMEN:
			var d := Vector3(a.position.x - r.x, 0.0, a.position.z - r.z)
			if d.length() < 1.2 and d.length() > 0.001:
				a.position += d.normalized() * (1.2 - d.length())


func _drop(b: Beast) -> void:
	cattle.erase(b)
	b.node.queue_free()


static func _cow(breed: String) -> ArrayMesh:
	if not _meshes.has(breed):
		var c: Array = COLORS.get(breed, COLORS["Angus"])
		_meshes[breed] = Livestock.cow_colored(c[0], c[1], false)
	return _meshes[breed]


## The front edge of row `r` of the seats in front.
static func _row_z(r: int) -> float:
	return HALF.y + 1.0 + r * ROW.x


# --- Building it ------------------------------------------------------------------------

func _add(mesh: Mesh) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	add_child(node)
	return node


## The barn: floors, the stands, the walls, the steel, the ceiling, the alleys to the gates.
func _build_room() -> void:
	var st := MeshKit.begin(true)
	var left := -HALF.x - WALL_OUT
	var right := HALF.x + WALL_OUT
	var back := -HALF.y - 3.6
	var front := _row_z(ROWS)
	var top := 7.6
	# The concrete round the ring, and the back row's platform (its front plywood).
	MeshKit.box(st, Vector3(right - left, 0.1, front - back), Vector3(0, -0.06, (front + back) / 2.0), CONCRETE)
	MeshKit.box(st, Vector3(right - left, PLATFORM, -HALF.y - back), Vector3(0, PLATFORM / 2.0, (back - HALF.y) / 2.0), CONCRETE)
	_panels(st, Vector3(left, 0.0, -HALF.y + 0.01), Vector3(right, PLATFORM, -HALF.y + 0.01), Vector3(0, 0, 1))
	var back_row := back + 1.4  # (a step up for the back row's back bench)
	MeshKit.box(st, Vector3(right - left, 0.42, back_row - back), Vector3(0, PLATFORM + 0.21, (back + back_row) / 2.0), CONCRETE)
	# The seats in front: concrete steps, each with a plank bench.
	for r in ROWS:
		var z := _row_z(r)
		if r > 0:
			MeshKit.box(st, Vector3(right - left, r * ROW.y, ROW.x), Vector3(0, r * ROW.y / 2.0, z + ROW.x / 2.0), CONCRETE.darkened(0.04 * (r % 2)))
		MeshKit.box(st, Vector3(right - left - 0.4, 0.05, 0.32), Vector3(0, r * ROW.y + SEAT - 0.025, z + 0.6), Color(0.55, 0.42, 0.28))
		for x in range(int(left) + 1, int(right), 3):
			MeshKit.box(st, Vector3(0.08, SEAT - 0.05, 0.08), Vector3(x, r * ROW.y + (SEAT - 0.05) / 2.0, z + 0.6), STEEL.darkened(0.3))
	for b in 2:  # the back row's benches
		var floor_y := PLATFORM + 0.42 * b
		var z := -HALF.y - 1.2 - 1.5 * b
		MeshKit.box(st, Vector3(right - left - 0.4, 0.05, 0.32), Vector3(0, floor_y + SEAT - 0.025, z), Color(0.55, 0.42, 0.28))
	# The walls: plywood up to the girt, white steel liner over it.
	var wainscot := 3.4
	_panels(st, Vector3(left, PLATFORM, back), Vector3(right, wainscot, back), Vector3(0, 0, 1))
	MeshKit.box(st, Vector3(right - left, top - wainscot, 0.1), Vector3(0, (top + wainscot) / 2.0, back - 0.05), WALL)
	for side: float in [-1.0, 1.0]:
		var x := side * (HALF.x + WALL_OUT)
		var door := Vector2(IN_GATE.z - GATE_WIDTH / 2.0 - 0.05, IN_GATE.z + GATE_WIDTH / 2.0 + 0.05)
		for span: Vector2 in [Vector2(back, door.x), Vector2(door.y, front)]:
			MeshKit.box(st, Vector3(0.1, 2.4, span.y - span.x), Vector3(x, 1.2, (span.x + span.y) / 2.0), PLYWOOD.darkened(0.05))
		MeshKit.box(st, Vector3(0.1, top - 2.4, front - back), Vector3(x, (top + 2.4) / 2.0, (front + back) / 2.0), WALL)
		# The alley behind the gate, dark.
		var dim := Color(0.13, 0.12, 0.11)
		var out := x + side * 3.5
		for z: float in [door.x - 0.05, door.y + 0.05]:
			MeshKit.box(st, Vector3(7.0, 2.4, 0.1), Vector3(out, 1.2, z), dim)
		MeshKit.box(st, Vector3(0.1, 2.4, door.y - door.x), Vector3(x + side * 7.0, 1.2, (door.x + door.y) / 2.0), dim.darkened(0.4))
		MeshKit.box(st, Vector3(7.0, 0.1, door.y - door.x + 0.2), Vector3(out, 2.45, (door.x + door.y) / 2.0), dim)
		MeshKit.box(st, Vector3(7.0, 0.05, door.y - door.x), Vector3(out, 0.0, (door.x + door.y) / 2.0), DIRT.darkened(0.45))
	# The red steel: columns, the girts, the trusses overhead.
	for x: float in [left + 0.2, -0.5, right - 0.2]:
		MeshKit.box(st, Vector3(0.35, top - PLATFORM, 0.35), Vector3(x, (top + PLATFORM) / 2.0, back + 0.25), RED_STEEL)
	for x: float in [left + 0.15, right - 0.15]:
		for z: float in [back + 0.3, 1.5, front - 0.5]:
			MeshKit.box(st, Vector3(0.35, top, 0.35), Vector3(x, top / 2.0, z), RED_STEEL)
		MeshKit.box(st, Vector3(0.2, 0.3, front - back), Vector3(x, wainscot - 1.0, (front + back) / 2.0), RED_STEEL)
	MeshKit.box(st, Vector3(right - left, 0.3, 0.2), Vector3(0, wainscot, back + 0.12), RED_STEEL)
	for z: float in [back + 0.3, -1.0, 4.5, front - 0.5]:
		MeshKit.box(st, Vector3(right - left, 0.45, 0.25), Vector3(0, top - 0.4, z), RED_STEEL)
	MeshKit.box(st, Vector3(right - left, 0.1, front - back), Vector3(0, top + 0.05, (front + back) / 2.0), WALL.darkened(0.15))
	# The speakers hanging over the ring, a deer mount and a sign on the back wall.
	MeshKit.box(st, Vector3(1.0, 0.8, 0.7), Vector3(-0.5, 6.2, -2.0), Color(0.16, 0.24, 0.18))
	MeshKit.box(st, Vector3(0.05, 1.0, 0.05), Vector3(-0.5, 7.1, -2.0), STEEL.darkened(0.4))
	var mount := Vector3(-7.4, 4.7, back + 0.15)
	MeshKit.box(st, Vector3(0.5, 0.6, 0.12), mount, Color(0.35, 0.24, 0.14))
	MeshKit.box(st, Vector3(0.3, 0.5, 0.5), mount + Vector3(0, -0.05, 0.3), Color(0.45, 0.32, 0.2))
	for side: float in [-1.0, 1.0]:
		for k in 3:
			MeshKit.box(st, Vector3(0.05, 0.5 + 0.1 * k, 0.05), mount + Vector3(side * (0.25 + 0.18 * k), 0.55 + 0.05 * k, 0.3), Color(0.78, 0.72, 0.6),
				side * 0.4)
	MeshKit.box(st, Vector3(2.6, 0.7, 0.05), Vector3(1.6, 4.3, back + 0.1), Color(0.95, 0.95, 0.93))
	_add(MeshKit.finish(st))
	var sign := _text("KALONA SALES BARN", 64, Color(0.12, 0.12, 0.25))
	sign.pixel_size = 0.0032
	sign.position = Vector3(1.6, 4.3, back + 0.14)
	add_child(sign)
	# The board over the block.
	var at := Vector3(BLOCK.position.x + BLOCK.size.x / 2.0, 4.75, back + 0.12)
	var frame := MeshKit.begin(true)
	MeshKit.box(frame, Vector3(5.2, 1.6, 0.12), at, Color(0.2, 0.2, 0.2))
	MeshKit.box(frame, Vector3(5.0, 1.4, 0.05), at + Vector3(0, 0, 0.07), Color(0.01, 0.01, 0.01))
	_add(MeshKit.finish(frame))
	board = _text("", 110, Color(1.0, 0.55, 0.2))
	board.position = at + Vector3(0, 0, 0.11)
	board.pixel_size = 0.0036
	board.line_spacing = 4.0
	add_child(board)


## Plywood sheets, 1.2 m wide, a shade apart, from `a` to `b` (a wall's corners) facing `facing`.
func _panels(st: SurfaceTool, a: Vector3, b: Vector3, facing: Vector3) -> void:
	var x := a.x
	while x < b.x - 0.01:
		var w := minf(1.2, b.x - x)
		var shade := PLYWOOD.darkened(_rng.randf_range(0.0, 0.08))
		MeshKit.box(st, Vector3(w - 0.01, b.y - a.y, 0.06), Vector3(x + w / 2.0, (a.y + b.y) / 2.0, a.z + facing.z * 0.03), shade)
		x += w


## The ring: its dirt, the pipe fence round it, the gates and the block.
func _build_ring() -> void:
	var st := MeshKit.begin()
	# The dirt, a little uneven in color: shared corners, so it shades smoothly.
	var n := Vector2i(36, 20)
	var shades := []
	for i in (n.x + 1) * (n.y + 1):
		shades.append(DIRT.darkened(_rng.randf_range(-0.06, 0.1)))
	var at := func(i: int, j: int) -> Vector3:
		return Vector3(-HALF.x + 2.0 * HALF.x * i / n.x, 0.0, -HALF.y + 2.0 * HALF.y * j / n.y)
	for i in n.x:
		for j in n.y:
			var corners := [[i, j], [i + 1, j], [i, j + 1], [i + 1, j], [i + 1, j + 1], [i, j + 1]]
			for c: Array in corners:
				st.set_color(shades[c[0] * (n.y + 1) + c[1]])
				st.add_vertex(at.call(c[0], c[1]))
	_add(MeshKit.finish(st))
	var steel := MeshKit.begin(true)
	# The fence: square posts every 3 m and three pipe rails, in front and down the sides;
	# along the back, rails on the platform's edge.
	var rails := [0.45, 0.85, 1.25]
	var x := -HALF.x
	while x <= HALF.x + 0.01:
		MeshKit.box(steel, Vector3(0.14, 1.4, 0.14), Vector3(x, 0.7, HALF.y), STEEL)
		MeshKit.box(steel, Vector3(0.12, 1.0, 0.12), Vector3(x, PLATFORM + 0.5, -HALF.y), STEEL)
		x += 3.0
	for h: float in rails:
		MeshKit.cylinder(steel, 0.04, 2.0 * HALF.x, Vector3(0, h, HALF.y), STEEL, STEEL, 6)
	for h: float in [PLATFORM + 0.5, PLATFORM + 0.95]:
		MeshKit.cylinder(steel, 0.035, 2.0 * HALF.x, Vector3(0, h, -HALF.y), STEEL, STEEL, 6)
	for side: float in [-1.0, 1.0]:
		var sx := side * HALF.x
		var gate := Vector2(IN_GATE.z - GATE_WIDTH / 2.0, IN_GATE.z + GATE_WIDTH / 2.0)
		for z: float in [-HALF.y, gate.x, gate.y, 0.5, HALF.y]:
			MeshKit.box(steel, Vector3(0.14, 1.5, 0.14), Vector3(sx, 0.75, z), STEEL)
		for h: float in rails:
			for span: Vector2 in [Vector2(-HALF.y, gate.x), Vector2(gate.y, HALF.y)]:
				MeshKit.cylinder(steel, 0.04, span.y - span.x, Vector3(sx, h, (span.x + span.y) / 2.0), STEEL, STEEL, 6, Vector3.BACK)
	# The white sheet panels by the out gate, as in the photo.
	for z: float in [gate_z(0.5), gate_z(1.4)]:
		MeshKit.box(steel, Vector3(0.06, 1.5, 0.9), Vector3(HALF.x - 0.05, 0.8, z), GATE_WHITE)
	# The block: plywood, a counter on top, papers and a microphone.
	var block := Vector3(BLOCK.position.x + BLOCK.size.x / 2.0, 0.0, BLOCK.position.y + BLOCK.size.y / 2.0)
	MeshKit.box(steel, Vector3(BLOCK.size.x, 1.9, BLOCK.size.y), block + Vector3(0, 0.95, 0), PLYWOOD)
	MeshKit.box(steel, Vector3(BLOCK.size.x + 0.12, 0.06, BLOCK.size.y + 0.12), block + Vector3(0, 1.93, 0), PLYWOOD.darkened(0.25))
	for k in 4:
		MeshKit.box(steel, Vector3(0.22, 0.01, 0.3), block + Vector3(-1.2 + 0.7 * k, 1.965, 0.1 * (k % 2)), Color(0.95, 0.95, 0.92), 0.2 * k)
	MeshKit.cylinder(steel, 0.015, 0.35, block + Vector3(-0.2, 2.12, 0.3), Color(0.1, 0.1, 0.1), Color(0.1, 0.1, 0.1), 5, Vector3(0, 1, 0.6))
	for k in 2:  # a couple of vents in its face, as in the photo
		MeshKit.box(steel, Vector3(0.3, 0.12, 0.02), block + Vector3(-0.6 + 1.2 * k, 0.35, BLOCK.size.y / 2.0 + 0.01), Color(0.25, 0.2, 0.15))
	_add(MeshKit.finish(steel))
	gate_in = _gate(Vector3(-HALF.x, 0.0, IN_GATE.z - GATE_WIDTH / 2.0), false)
	gate_out = _gate(Vector3(HALF.x, 0.0, OUT_GATE.z - GATE_WIDTH / 2.0), true)


## The z of the right side's white panels, `k` panels in front of the out gate.
static func gate_z(k: float) -> float:
	return OUT_GATE.z + GATE_WIDTH / 2.0 + k


## A gate's leaf, hung at `hinge` and closed along +z: pipe, or a white sheet.
func _gate(hinge: Vector3, sheet: bool) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = hinge
	add_child(pivot)
	var st := MeshKit.begin(true)
	if sheet:
		MeshKit.box(st, Vector3(0.06, 1.45, GATE_WIDTH - 0.1), Vector3(0, 0.8, GATE_WIDTH / 2.0), GATE_WHITE)
	else:
		for h: float in [0.3, 0.7, 1.1, 1.45]:
			MeshKit.cylinder(st, 0.035, GATE_WIDTH - 0.1, Vector3(0, h, GATE_WIDTH / 2.0), STEEL, STEEL, 6, Vector3.BACK)
		for z: float in [0.05, GATE_WIDTH - 0.1]:
			MeshKit.box(st, Vector3(0.07, 1.25, 0.07), Vector3(0, 0.88, z), STEEL)
	var leaf := MeshInstance3D.new()
	leaf.mesh = MeshKit.finish(st)
	pivot.add_child(leaf)
	return pivot


## The people: the crowd in the seats and on the back row, the auctioneer and the clerks at
## the block, and the ringmen in the ring.
func _build_people() -> void:
	var st := MeshKit.begin(true)
	for r in ROWS:
		var x := -HALF.x - WALL_OUT + 0.6
		while x < HALF.x + WALL_OUT - 0.6:
			# (Nobody right beside you or in front of you: just their heads at the bottom of the view.)
			var clear: float = [0.0, 2.5, 7.0, 9.0][clampi(r - YOUR_ROW + 3, 0, 3)]
			var near := absf(x - YOUR_SEAT) < clear
			if not near and r <= YOUR_ROW and _rng.randf() < 0.42:
				_someone(st, Vector3(x, r * ROW.y + SEAT, _row_z(r) + 0.6), 0.0, true)
			x += _rng.randf_range(0.65, 0.9)
	for b in 2:
		var x := -HALF.x + 0.4
		while x < HALF.x - 0.4:
			if (x < BLOCK.position.x - 0.3 or x > BLOCK.end.x + 0.3) and _rng.randf() < 0.55:
				_someone(st, Vector3(x, PLATFORM + 0.42 * b + SEAT, -HALF.y - 1.2 - 1.5 * b), PI, true)
			x += _rng.randf_range(0.65, 0.95)
	# The auctioneer in the middle of the block, a clerk either side, on tall stools.
	for k in 3:
		var x := BLOCK.position.x + BLOCK.size.x * (0.2 + 0.3 * k)
		person(st, Vector3(x, PLATFORM + 0.8, BLOCK.position.y - 0.25), PI, true, SHIRTS[[1, 5, 4][k]], SKINS[k], [1, 2, 0][k],
			HATS[[3, 0, 0][k]])
	_add(MeshKit.finish(st))
	for k in RINGMEN.size():
		_ringmen.append(_ringman(RINGMEN[k], PI + 0.3 * (1 - 2 * k), SKINS[k + 1], HATS[[0, 2][k]]))
	shout = _text("", 72, Color(1.0, 0.9, 0.3))
	shout.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	shout.outline_size = 12
	shout.outline_modulate = Color(0.1, 0.05, 0.0)
	shout.pixel_size = 0.006
	shout.no_depth_test = true
	add_child(shout)


## A ringman: in a white shirt and a hat, a cane in his left hand, and his right arm on a
## shoulder to point with. Turns on his own node.
func _ringman(at: Vector3, yaw: float, skin: Color, hat: Color) -> Node3D:
	var man := Node3D.new()
	man.position = at
	man.rotation.y = yaw
	add_child(man)
	var st := MeshKit.begin(true)
	person(st, Vector3.ZERO, 0.0, false, SHIRTS[5], skin, 2, hat, false)
	MeshKit.box(st, Vector3(0.03, 1.05, 0.03), Vector3(-0.32, 0.52, -0.1), Color(0.4, 0.28, 0.16))  # his cane
	var body := MeshInstance3D.new()
	body.mesh = MeshKit.finish(st)
	man.add_child(body)
	var shoulder := Node3D.new()
	shoulder.name = "Shoulder"
	shoulder.position = Vector3(0.26, 0.86 + 0.56, -0.02)
	man.add_child(shoulder)
	var arm := MeshKit.begin(true)
	MeshKit.box(arm, Vector3(0.1, 0.5, 0.13), Vector3(0, -0.23, 0), SHIRTS[5].darkened(0.08))
	MeshKit.box(arm, Vector3(0.09, 0.1, 0.1), Vector3(0, -0.52, 0), skin)
	var arm_mesh := MeshInstance3D.new()
	arm_mesh.mesh = MeshKit.finish(arm)
	shoulder.add_child(arm_mesh)
	man.set_meta("yaw", yaw)
	return man


func _someone(st: SurfaceTool, at: Vector3, yaw: float, seated: bool) -> void:
	var hat := _rng.randi() % 5  # (more caps and hats than bare heads)
	person(st, at + Vector3(0, 0, _rng.randf_range(-0.05, 0.05)), yaw + _rng.randf_range(-0.3, 0.3), seated,
		SHIRTS[_rng.randi() % SHIRTS.size()], SKINS[_rng.randi() % SKINS.size()], [0, 1, 1, 2, 2][hat], HATS[_rng.randi() % HATS.size()])


## A person (facing -z at `yaw` 0) standing at `at`, or `seated` on a bench whose top is at
## `at`: jeans and boots, a `shirt`, and a `hat` (0 none, 1 a cap, 2 a cowboy hat). (A
## ringman's right arm is his own node, to point with: `right_arm` false.)
static func person(st: SurfaceTool, at: Vector3, yaw: float, seated: bool, shirt: Color, skin: Color, hat: int, hat_color: Color,
		right_arm := true) -> void:
	var b := Basis(Vector3.UP, yaw)
	var put := func(size: Vector3, local: Vector3, color: Color) -> void:
		MeshKit.box(st, size, at + b * local, color, yaw)
	var hip := 0.0 if seated else 0.86
	if seated:
		put.call(Vector3(0.36, 0.15, 0.44), Vector3(0, 0.075, -0.2), JEANS)
		put.call(Vector3(0.34, 0.42, 0.14), Vector3(0, -0.21, -0.38), JEANS)
		put.call(Vector3(0.34, 0.07, 0.24), Vector3(0, -0.41, -0.43), BOOTS)
	else:
		for side: float in [-0.1, 0.1]:
			put.call(Vector3(0.15, 0.82, 0.17), Vector3(side, 0.45, 0.0), JEANS)
			put.call(Vector3(0.15, 0.08, 0.26), Vector3(side, 0.04, -0.04), BOOTS)
	put.call(Vector3(0.42, 0.58, 0.25), Vector3(0, hip + 0.31, 0.0), shirt)
	for side: float in ([-1.0, 1.0] if right_arm else [-1.0]):
		put.call(Vector3(0.1, 0.5, 0.13), Vector3(side * 0.26, hip + 0.33, -0.02), shirt.darkened(0.08))
	put.call(Vector3(0.2, 0.24, 0.22), Vector3(0, hip + 0.74, 0.0), skin)
	put.call(Vector3(0.21, 0.17, 0.05), Vector3(0, hip + 0.77, 0.1), Color(0.2, 0.14, 0.09))  # (the back of the head)
	match hat:
		1:
			put.call(Vector3(0.22, 0.09, 0.24), Vector3(0, hip + 0.88, 0.01), hat_color)
			put.call(Vector3(0.2, 0.025, 0.13), Vector3(0, hip + 0.85, -0.16), hat_color.darkened(0.1))
		2:
			put.call(Vector3(0.46, 0.025, 0.42), Vector3(0, hip + 0.87, 0.0), hat_color)
			put.call(Vector3(0.22, 0.14, 0.26), Vector3(0, hip + 0.95, 0.0), hat_color)
		_:
			put.call(Vector3(0.21, 0.06, 0.23), Vector3(0, hip + 0.88, 0.01), Color(0.2, 0.14, 0.09))


## The lights: the fixtures overhead, and what they and the room give off.
func _build_lights() -> void:
	var st := MeshKit.begin(true)
	for x: float in [-6.0, -2.0, 2.0, 6.0]:
		for z: float in [-5.0, -1.5, 2.0, 5.5]:
			MeshKit.box(st, Vector3(1.3, 0.08, 0.3), Vector3(x, 7.1, z), Color.WHITE)
	var lamps := _add(st.commit())
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.98, 0.92)
	lamps.material_override = glow
	for x: float in [-5.0, 5.0]:
		for z: float in [-3.0, 3.0]:
			var omni := OmniLight3D.new()
			omni.position = Vector3(x, 6.6, z)
			omni.omni_range = 14.0
			omni.light_energy = 0.9
			omni.light_color = Color(1.0, 0.97, 0.9)
			add_child(omni)
	var sun := DirectionalLight3D.new()  # (a soft key from overhead, for the shapes)
	sun.rotation = Vector3(deg_to_rad(-62.0), deg_to_rad(25.0), 0.0)
	sun.light_energy = 0.45
	add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.1, 0.1, 0.1)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.96, 0.9)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)


static func _text(text: String, size: int, color: Color) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = size
	label.pixel_size = 0.002
	label.modulate = color
	label.outline_size = 0
	label.shaded = false
	label.double_sided = false
	return label
