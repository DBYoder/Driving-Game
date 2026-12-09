class_name CaseysInside
extends Node3D
## The inside of the Casey's in Kalona (CaseysLandmark builds its outside), where the hub is
## (docs/COLLECTION_PLAN.md §3): the counter with the pizza kitchen behind it, the heated
## pizza case, the donut case, the register and the lottery case on it; the coffee and
## fountain bar down the west wall and the lit cooler doors down the east wall; low aisles
## of snacks; the road-map rack by the door and the community board beside it, with the
## sale bill from the sale barn game (your farm's next sale, or the daily sale's), the crop
## duster's flyer and the top scores pinned in its corner.
##
## Its camera stands behind the counter, looking out the front windows at the pumps and E
## Ave. As the hub's menu moves between lines it turns to that line's thing (`frame`).
## Drawn unshaded, as a store's lit from inside whatever the weather. Its walls face in;
## the outside's all face out, so they don't hide it, and the outside's glass is only there
## from outside: from in here you see out through it.
## Its space is the store's (`setup`): x east, z out its front (south, to E Ave), y = 0 the
## floor.

const CEILING := 3.3
const FLOOR := 0.1  ## the floor's this far over y = 0 (the ground's highest under the store: the lot's concrete
## outside is laid a little over the ground, and mustn't show through)
const FLOOR_TILE := Color(0.80, 0.78, 0.72)
const FLOOR_TILE_2 := Color(0.74, 0.72, 0.67)
const WALL := Color(0.90, 0.87, 0.80)
const WAINSCOT := Color(0.46, 0.33, 0.24)  ## wood-look below the chair rail
const BAND := Color(0.74, 0.10, 0.12)  ## the red band round the top of the walls
const CEILING_TILE := Color(0.88, 0.88, 0.86)
const PANEL := Color(1.0, 1.0, 0.97)  ## the ceiling's lights
const COUNTER_FRONT := Color(0.52, 0.36, 0.24)
const COUNTER_TOP := Color(0.22, 0.22, 0.23)
const STAINLESS := Color(0.74, 0.75, 0.77)
const BLACK := Color(0.08, 0.08, 0.09)
const SHELF := Color(0.86, 0.86, 0.84)
const GLASS_LIT := Color(0.86, 0.93, 0.96)  ## the coolers' insides, lit
const WARM_LIT := Color(1.0, 0.80, 0.48)  ## the pizza case, lit
const CORK := Color(0.66, 0.50, 0.32)
const FRAME := Color(0.40, 0.27, 0.17)
const PAPER := Color(0.97, 0.96, 0.92)
const FLYER := Color(0.98, 0.88, 0.30)
const INK := Color(0.06, 0.06, 0.07)
const PRODUCTS: Array[Color] = [Color(0.85, 0.12, 0.10), Color(0.98, 0.78, 0.10), Color(0.12, 0.32, 0.72),
	Color(0.10, 0.55, 0.25), Color(0.95, 0.48, 0.08), Color(0.50, 0.18, 0.55), Color(0.92, 0.92, 0.90),
	Color(0.30, 0.18, 0.10), Color(0.95, 0.35, 0.55)]
## Where the hub's camera goes for each of its lines: [eye, what it looks at, fov] (the
## store's space). The menu panel's on the left, so the thing's framed right of the middle.
const POSES := {
	"driving": [Vector3(0.2, 1.7, -2.9), Vector3(2.0, 1.2, 7.5), 55.0],  # the map rack by the door, the pumps out the glass
	"farm": [Vector3(-4.0, 1.65, 4.3), Vector3(-4.95, 1.65, 6.8), 42.0],  # the sale bill on the board (your farm's next sale)
	"duster": [Vector3(-5.4, 1.8, 4.5), Vector3(-6.2, 1.95, 6.8), 38.0],  # the flyer
	"records": [Vector3(-5.4, 1.45, 4.5), Vector3(-6.2, 1.3, 6.8), 36.0],  # the scores, in the board's corner
	"settings": [Vector3(-1.6, 1.75, -4.4), Vector3(0.4, 1.05, -1.9), 58.0],  # the counter
	"quit": [Vector3(-1.6, 1.75, -4.4), Vector3(0.4, 1.05, -1.9), 58.0],
}
const EASE := 3.0  ## how quickly the camera gets there (1/s)

var camera: Camera3D
var width := 27.0
var depth := 14.0
var _eye := Vector3.ZERO
var _look := Vector3.ZERO
var _fov := 50.0
var _to: Array = POSES.driving
var _bill: Label3D
var _flyer: Label3D
var _scores: Label3D
var _bill_day := ""


## Build it in the store (`store`: Landmarks.caseys).
func setup(store: Dictionary) -> void:
	transform = store.floor
	width = float(store.width)
	depth = float(store.depth)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var st := MeshKit.begin(true)
	_room(st)
	_counter(st)
	_coolers(st)
	_coffee(st)
	for x: float in [-10.3, -8.0, 7.6, 9.9]:
		_gondola(st, x, -0.6, 4.0)
	_map_rack(st)
	_board(st)
	var node := MeshInstance3D.new()
	node.mesh = MeshKit.finish(st)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	node.material_override = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	camera = Camera3D.new()
	camera.near = 0.05
	camera.far = 4000.0
	add_child(camera)
	frame("driving", true)


## Turn to the hub's line `id`'s thing (straight there with `now`).
func frame(id: String, now := false) -> void:
	_to = POSES.get(id, POSES.driving)
	if now:
		_eye = _to[0]
		_look = _to[1]
		_fov = _to[2]
		_place()


func _process(delta: float) -> void:
	if not visible:
		return
	var k := 1.0 - exp(-EASE * delta)
	_eye = _eye.lerp(_to[0], k)
	_look = _look.lerp(_to[1], k)
	_fov = lerpf(_fov, _to[2], k)
	_place()


## The camera at the eye, looking at the thing, turned so it's right of the menu panel.
func _place() -> void:
	if camera == null:
		return
	var aspect := 16.0 / 9.0
	if is_inside_tree():
		aspect = get_viewport().get_visible_rect().size.aspect()
	var aside := atan(0.34 * tan(deg_to_rad(_fov) / 2.0) * aspect)
	var look := Transform3D(Basis(), _eye).looking_at(_look, Vector3.UP)
	camera.transform = Transform3D(Basis(Vector3.UP, aside) * look.basis, _eye)
	camera.fov = _fov


## The board's papers: the sale bill (your farm's next sale, if you've a farm saved: FarmSave;
## else this Thursday's daily sale), the flyer and the best runs and sale (`records_path`:
## the records file, and `farm_path` your farm's, "" for none).
func refresh(records_path: String, day := "", farm_path := "") -> void:
	if day == "":
		day = Challenge.today()
	var farm := FarmSave.load_farm(farm_path, CattleMarket.new())
	var next := (farm.date if farm.to_sale else Farm.shift(farm.date, 7)) if farm else day
	var key := "farm %d %s" % [farm.seed_value, next] if farm else day
	if key != _bill_day:
		_bill_day = key
		_bill.text = sale_bill(farm.sale_on(next, farm.market) if farm else SaleRingScreen.daily_sale(day, CattleMarket.new()))
	_scores.text = top_scores(records_path)


## "KALONA SALES BARN / Thursday, December 10 / Cattle at 9:00 AM / ... the early consignments".
static func sale_bill(sale: SaleDay) -> String:
	var lines: Array[String] = ["KALONA SALES BARN", sale.describe_date(), "Cattle at 9:00 AM", "",
		"EARLY CONSIGNMENTS"]
	if sale.special != "":
		lines.insert(2, sale.name())
	var kinds := {}
	for lot: Lot in sale.lots:
		kinds[lot.kind] = kinds.get(lot.kind, []) + [lot]
	for kind: String in [CattleMarket.FEEDER, CattleMarket.FAT, CattleMarket.BRED, CattleMarket.COW]:
		var some: Array = kinds.get(kind, [])
		some.sort_custom(func(a: Lot, b: Lot): return a.head > b.head)
		for lot: Lot in some.slice(0, 4 if kind == CattleMarket.FEEDER else 2):
			lines.append(lot.describe())
	lines.append("")
	lines.append("Lunchroom open" if sale.special == SaleDay.THANKSGIVING else "Hay sale at 11 · Lunchroom open")
	return "\n".join(lines)


## The best time and score on each route (any car, any condition), and the best sale day.
static func top_scores(records_path: String) -> String:
	var lines: Array[String] = ["TOP SCORES"]
	for id: String in Routes.IDS:
		var info := Routes.info(id)
		var best_time := 0.0
		var best_score := 0
		for car_id: String in CarStats.CARS:
			var car_name := CarStats.preset(car_id).display_name
			for c: String in Condition.IDS:
				var key := Routes.records_key(car_name if c == "summer" else "%s|%s" % [car_name, c], id)
				var r := RunTracker.saved_records(records_path, key)
				best_score = maxi(best_score, int(r[0]))
				if float(r[1]) > 0.0 and (best_time == 0.0 or float(r[1]) < best_time):
					best_time = float(r[1])
		if best_score > 0 or best_time > 0.0:
			lines.append("%s to %s: %s, %s" % [String(info.title).capitalize(), info.to,
				RunTracker.format_time(best_time) if best_time > 0.0 else "no finish", Hud._fmt(best_score)])
	var barn := BarnRecords.read(records_path)
	if barn.sales > 0:
		lines.append("Sale barn: %s" % SaleRingScreen._signed(barn.best_score))
	if lines.size() == 1:
		lines.append("Nobody yet. Be the first.")
	return "\n".join(lines)


## Shaded as if lit from the ceiling: what faces up brightest, the sides less, the
## undersides least.
static func _shade(color: Color, normal: Vector3) -> Color:
	var n := normal.normalized()
	var k := 0.80 + 0.20 * n.y if n.y >= 0.0 else 0.80 + 0.15 * n.y
	k -= 0.06 * absf(n.x)
	return Color(color.r * k, color.g * k, color.b * k, 1.0)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, color: Color,
		lit := false) -> void:
	MeshKit.quad(st, a, b, c, d, normal, color if lit else _shade(color, normal))


## An axis-aligned box from corner `a` to `b`, its faces out.
func _box(st: SurfaceTool, a: Vector3, b: Vector3, color: Color, lit := false) -> void:
	var lo := Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z))
	var hi := Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z))
	_quad(st, Vector3(lo.x, hi.y, lo.z), Vector3(hi.x, hi.y, lo.z), Vector3(hi.x, hi.y, hi.z), Vector3(lo.x, hi.y, hi.z),
		Vector3.UP, color, lit)
	_quad(st, Vector3(lo.x, lo.y, lo.z), Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, lo.y, hi.z), Vector3(lo.x, lo.y, hi.z),
		Vector3.DOWN, color, lit)
	_quad(st, Vector3(lo.x, lo.y, hi.z), Vector3(hi.x, lo.y, hi.z), Vector3(hi.x, hi.y, hi.z), Vector3(lo.x, hi.y, hi.z),
		Vector3.BACK, color, lit)
	_quad(st, Vector3(lo.x, lo.y, lo.z), Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, hi.y, lo.z), Vector3(lo.x, hi.y, lo.z),
		Vector3.FORWARD, color, lit)
	_quad(st, Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, lo.y, hi.z), Vector3(hi.x, hi.y, hi.z), Vector3(hi.x, hi.y, lo.z),
		Vector3.RIGHT, color, lit)
	_quad(st, Vector3(lo.x, lo.y, lo.z), Vector3(lo.x, lo.y, hi.z), Vector3(lo.x, hi.y, hi.z), Vector3(lo.x, hi.y, lo.z),
		Vector3.LEFT, color, lit)


## A wall's face from (x0, z0) to (x1, z1), y0 to y1, facing `normal` (into the store).
func _wall(st: SurfaceTool, x0: float, z0: float, x1: float, z1: float, y0: float, y1: float, normal: Vector3,
		color: Color) -> void:
	_quad(st, Vector3(x0, y0, z0), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z0), normal, color)


## A stretch of wall with its wood-look wainscot, chair rail and red band.
func _dressed_wall(st: SurfaceTool, x0: float, z0: float, x1: float, z1: float, normal: Vector3, top := CEILING) -> void:
	_wall(st, x0, z0, x1, z1, 0.0, 0.95, normal, WAINSCOT)
	_wall(st, x0, z0, x1, z1, 0.95, 1.0, normal, COUNTER_TOP)
	_wall(st, x0, z0, x1, z1, 1.0, top - 0.35, normal, WALL)
	_wall(st, x0, z0, x1, z1, top - 0.35, top - 0.15, normal, BAND)
	_wall(st, x0, z0, x1, z1, top - 0.15, top, normal, WALL)


## The floor, the ceiling and its lights, the walls (the front's open at its glass and the
## entrance, whose vestibule goes out to the doors).
func _room(st: SurfaceTool) -> void:
	var hx := width / 2.0 - 0.2
	var hz := depth / 2.0 - 0.2
	var tile := 0.6
	var nx := ceili(2.0 * hx / tile)
	var nz := ceili(2.0 * hz / tile)
	for i in nx:
		for j in nz:
			var x0 := -hx + i * tile
			var z0 := -hz + j * tile
			var x1 := minf(x0 + tile, hx)
			var z1 := minf(z0 + tile, hz)
			_quad(st, Vector3(x0, FLOOR, z0), Vector3(x1, FLOOR, z0), Vector3(x1, FLOOR, z1), Vector3(x0, FLOOR, z1), Vector3.UP,
				FLOOR_TILE if (i + j) % 2 == 0 else FLOOR_TILE_2)
	# The vestibule's floor, a step up (the front walk's under it), and its mat.
	_quad(st, Vector3(-3.9, 0.16, hz), Vector3(3.9, 0.16, hz), Vector3(3.9, 0.16, 8.1), Vector3(-3.9, 0.16, 8.1), Vector3.UP,
		FLOOR_TILE_2)
	_quad(st, Vector3(-3.9, FLOOR, hz), Vector3(3.9, FLOOR, hz), Vector3(3.9, 0.16, hz), Vector3(-3.9, 0.16, hz), Vector3.FORWARD,
		COUNTER_TOP)
	_quad(st, Vector3(-1.5, 0.165, 6.9), Vector3(1.5, 0.165, 6.9), Vector3(1.5, 0.165, 8.0), Vector3(-1.5, 0.165, 8.0), Vector3.UP,
		BLACK)
	_quad(st, Vector3(-hx, CEILING, -hz), Vector3(hx, CEILING, -hz), Vector3(hx, CEILING, hz), Vector3(-hx, CEILING, hz),
		Vector3.DOWN, CEILING_TILE, true)
	for i in range(-4, 5):
		for z: float in [-4.5, -1.0, 2.5, 5.5]:
			var c := Vector3(i * 2.8, CEILING - 0.01, z)
			_quad(st, c + Vector3(-0.3, 0, -0.6), c + Vector3(0.3, 0, -0.6), c + Vector3(0.3, 0, 0.6), c + Vector3(-0.3, 0, 0.6),
				Vector3.DOWN, PANEL, true)
	_dressed_wall(st, -hx, -hz, hx, -hz, Vector3.BACK)
	_dressed_wall(st, -hx, -hz, -hx, hz, Vector3.RIGHT)
	_dressed_wall(st, hx, -hz, hx, hz, Vector3.LEFT)
	# The front: solid where there's no glass, under and over the glass, open to the vestibule.
	var west: float = -float(CaseysLandmark.GLASS_FROM[0])
	var east: float = float(CaseysLandmark.GLASS_FROM[1])
	var glass_west := -(width / 2.0 - 0.9)
	var glass_east := width / 2.0 - 0.9
	for span: Array in [[-hx, glass_west], [west, -3.9], [3.9, east], [glass_east, hx]]:
		_dressed_wall(st, span[0], hz, span[1], hz, Vector3.FORWARD)
	for span: Array in [[glass_west, west], [east, glass_east]]:
		_wall(st, span[0], hz, span[1], hz, 0.0, 0.95, Vector3.FORWARD, WAINSCOT)
		_wall(st, span[0], hz, span[1], hz, 2.75, CEILING, Vector3.FORWARD, WALL)
	# The vestibule out to the doors, a little taller.
	var vz := 8.1
	for side: float in [-1.0, 1.0]:
		_dressed_wall(st, side * 3.9, hz, side * 3.9, vz, Vector3(-side, 0, 0), 3.6)
		_dressed_wall(st, side * 3.9, vz, side * 1.7, vz, Vector3.FORWARD, 3.6)
	_wall(st, -1.7, vz, 1.7, vz, 3.5, 3.6, Vector3.FORWARD, WALL)
	_wall(st, -3.9, hz, 3.9, hz, CEILING, 3.6, Vector3.FORWARD, WALL)
	_quad(st, Vector3(-3.9, 3.6, hz), Vector3(3.9, 3.6, hz), Vector3(3.9, 3.6, vz), Vector3(-3.9, 3.6, vz), Vector3.DOWN,
		CEILING_TILE, true)


## The counter across the store with the register, the lottery case, the pizza and donut
## cases on it, and the pizza kitchen behind it along the back wall.
func _counter(st: SurfaceTool) -> void:
	_box(st, Vector3(-3.6, 0.0, -2.4), Vector3(4.4, 0.98, -1.6), COUNTER_FRONT)
	_box(st, Vector3(-3.7, 0.98, -2.45), Vector3(4.5, 1.03, -1.5), COUNTER_TOP)
	# The pizza case: lit warm, slices on two racks.
	_box(st, Vector3(-3.4, 1.03, -2.3), Vector3(-2.4, 1.55, -1.75), STAINLESS)
	_box(st, Vector3(-3.32, 1.08, -1.74), Vector3(-2.48, 1.5, -1.73), WARM_LIT, true)
	for y: float in [1.12, 1.32]:
		for k in 4:
			var x := -3.25 + k * 0.2
			_quad(st, Vector3(x, y + 0.02, -1.72), Vector3(x + 0.16, y + 0.02, -1.72), Vector3(x + 0.08, y + 0.14, -1.72),
				Vector3(x + 0.08, y + 0.14, -1.72), Vector3.BACK, Color(0.96, 0.66, 0.18), true)
	# The donut case: glass on a steel base, the donuts in rows.
	_box(st, Vector3(-2.2, 1.03, -2.3), Vector3(-1.3, 1.1, -1.75), STAINLESS)
	_box(st, Vector3(-2.2, 1.48, -2.3), Vector3(-1.3, 1.5, -1.75), STAINLESS)
	for row in 2:
		for k in 5:
			var c := Vector3(-2.1 + k * 0.18, 1.14 + row * 0.18, -1.95)
			var color: Color = [Color(0.72, 0.48, 0.24), Color(0.36, 0.20, 0.10), Color(0.95, 0.62, 0.72)][(k + row) % 3]
			_box(st, c - Vector3(0.07, 0.0, 0.07), c + Vector3(0.07, 0.05, 0.07), color)
	# The register and its screen, and the lottery case at the end.
	_box(st, Vector3(2.3, 1.03, -2.3), Vector3(2.75, 1.13, -1.95), BLACK)
	_quad(st, Vector3(2.3, 1.15, -2.3), Vector3(2.75, 1.15, -2.3), Vector3(2.75, 1.42, -2.2), Vector3(2.3, 1.42, -2.2),
		Vector3(0, 0.35, -1), Color(0.30, 0.55, 0.80), true)  # (facing the clerk)
	_box(st, Vector3(3.0, 1.03, -2.35), Vector3(4.3, 1.45, -1.65), Color(0.20, 0.20, 0.22))
	for k in 8:
		var x := 3.06 + k * 0.155
		_box(st, Vector3(x, 1.08, -1.66), Vector3(x + 0.13, 1.4, -1.64), PRODUCTS[(k * 4) % PRODUCTS.size()], true)
	# The kitchen: a steel counter along the back wall, two ovens on it, the menu board over.
	var back := -depth / 2.0 + 0.2
	_box(st, Vector3(-6.0, 0.0, back), Vector3(6.0, 0.92, back + 0.8), STAINLESS)
	for x: float in [-3.2, -1.0]:
		_box(st, Vector3(x - 0.9, 0.92, back + 0.05), Vector3(x + 0.9, 1.55, back + 0.75), STAINLESS)
		_box(st, Vector3(x - 0.7, 1.12, back + 0.75), Vector3(x + 0.7, 1.32, back + 0.77), BLACK)
	_box(st, Vector3(-4.5, 2.1, back), Vector3(4.5, 3.0, back + 0.05), BLACK)
	_text("PIZZA  ·  BREAKFAST PIZZA  ·  SUBS  ·  WINGS", Vector3(0.0, 2.55, back + 0.06), 0.0, 56, 0.004, Color(1.0, 0.85, 0.3))


## The coolers down the east wall: lit, drinks on their shelves, the doors' black frames
## and handles.
func _coolers(st: SurfaceTool) -> void:
	var x := width / 2.0 - 0.2
	var doors := 11
	var z0 := -5.6
	var w := 1.0
	_quad(st, Vector3(x - 0.02, 0.15, z0), Vector3(x - 0.02, 0.15, z0 + doors * w), Vector3(x - 0.02, 2.3, z0 + doors * w),
		Vector3(x - 0.02, 2.3, z0), Vector3.LEFT, GLASS_LIT, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 601
	for shelf in 5:
		var y := 0.25 + shelf * 0.4
		var z := z0 + 0.05
		while z < z0 + doors * w - 0.1:
			var bw := rng.randf_range(0.07, 0.11)
			_quad(st, Vector3(x - 0.08, y, z), Vector3(x - 0.08, y, z + bw), Vector3(x - 0.08, y + 0.28, z + bw),
				Vector3(x - 0.08, y + 0.28, z), Vector3.LEFT, PRODUCTS[rng.randi() % PRODUCTS.size()], true)
			z += bw + 0.02
	for k in doors + 1:
		var z := z0 + k * w
		_box(st, Vector3(x - 0.2, 0.0, z - 0.04), Vector3(x, 2.4, z + 0.04), BLACK)
		if k < doors:
			_box(st, Vector3(x - 0.26, 0.9, z + w - 0.12), Vector3(x - 0.2, 1.6, z + w - 0.09), STAINLESS)
	_box(st, Vector3(x - 0.2, 0.0, z0), Vector3(x, 0.15, z0 + doors * w), BLACK)
	_box(st, Vector3(x - 0.2, 2.3, z0), Vector3(x, 2.5, z0 + doors * w), BLACK)
	_text("COLD DRINKS  ·  DAIRY", Vector3(x - 0.01, 2.8, z0 + doors * w / 2.0), -PI / 2.0, 64, 0.006, Color(0.98, 0.95, 0.9))


## The coffee and fountain bar down the west wall.
func _coffee(st: SurfaceTool) -> void:
	var x := -width / 2.0 + 0.2
	_box(st, Vector3(x, 0.0, -5.8), Vector3(x + 0.75, 0.92, -0.6), COUNTER_FRONT)
	_box(st, Vector3(x, 0.92, -5.85), Vector3(x + 0.8, 0.96, -0.55), COUNTER_TOP)
	# The fountain: red front, a row of nozzles, the ice chute.
	_box(st, Vector3(x, 0.96, -2.6), Vector3(x + 0.62, 1.9, -0.9), Color(0.72, 0.10, 0.12))
	for k in 6:
		var z := -2.45 + k * 0.27
		_box(st, Vector3(x + 0.62, 1.3, z), Vector3(x + 0.68, 1.42, z + 0.14), STAINLESS)
		_box(st, Vector3(x + 0.63, 1.5, z - 0.02), Vector3(x + 0.64, 1.75, z + 0.16), PRODUCTS[k], true)
	# The coffee: three brewers and their pots, the cups.
	for k in 3:
		var z := -5.5 + k * 0.75
		_box(st, Vector3(x, 0.96, z), Vector3(x + 0.5, 1.7, z + 0.5), BLACK)
		_box(st, Vector3(x + 0.12, 0.96, z + 0.12), Vector3(x + 0.42, 1.2, z + 0.38), Color(0.25, 0.14, 0.08))
	for k in 3:
		_box(st, Vector3(x + 0.1, 0.96, -3.1 + k * 0.14), Vector3(x + 0.22, 1.32, -2.98 + k * 0.14), PAPER)
	_text("COFFEE  ·  FOUNTAIN", Vector3(x + 0.01, 2.5, -3.2), PI / 2.0, 64, 0.006, Color(0.98, 0.95, 0.9))


## A low shelf of snacks from z0 to z1 at x, stocked both sides.
func _gondola(st: SurfaceTool, x: float, z0: float, z1: float) -> void:
	_box(st, Vector3(x - 0.5, 0.0, z0), Vector3(x + 0.5, 0.12, z1), BLACK)
	_box(st, Vector3(x - 0.06, 0.12, z0), Vector3(x + 0.06, 1.35, z1), SHELF)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(x * 100.0)
	for side: float in [-1.0, 1.0]:
		for shelf in 3:
			var y := 0.12 + shelf * 0.4
			_box(st, Vector3(x, y, z0), Vector3(x + side * 0.5, y + 0.03, z1), SHELF)
			var z := z0 + 0.04
			while z < z1 - 0.1:
				var bw := minf(rng.randf_range(0.18, 0.34), z1 - 0.04 - z)
				var color: Color = PRODUCTS[rng.randi() % PRODUCTS.size()]
				var top := y + 0.03 + rng.randf_range(0.2, 0.32)
				_box(st, Vector3(x + side * 0.08, y + 0.03, z), Vector3(x + side * 0.42, top, z + bw - 0.02), color)
				z += bw
	for z: float in [z0, z1]:  # the end caps
		_box(st, Vector3(x - 0.5, 0.12, z - 0.03), Vector3(x + 0.5, 1.4, z + 0.03), BAND)


## The rack of road maps by the door: Iowa's and the counties', their covers in rows.
func _map_rack(st: SurfaceTool) -> void:
	var z := depth / 2.0 - 0.6
	_box(st, Vector3(2.3, 0.0, z), Vector3(2.35, 1.75, z + 0.3), BLACK)
	_box(st, Vector3(3.25, 0.0, z), Vector3(3.3, 1.75, z + 0.3), BLACK)
	var covers: Array[Color] = [Color(0.95, 0.80, 0.15), Color(0.15, 0.35, 0.70), Color(0.80, 0.15, 0.12), Color(0.20, 0.55, 0.30)]
	for row in 4:
		var y := 0.55 + row * 0.3
		_box(st, Vector3(2.35, y - 0.02, z - 0.12), Vector3(3.25, y, z + 0.3), BLACK)
		for k in 3:
			var x := 2.4 + k * 0.29
			_quad(st, Vector3(x, y, z - 0.08), Vector3(x + 0.25, y, z - 0.08), Vector3(x + 0.25, y + 0.26, z - 0.02),
				Vector3(x, y + 0.26, z - 0.02), Vector3(0, 0.25, -1), covers[(row + k) % covers.size()], true)
	_box(st, Vector3(2.35, 1.75, z - 0.02), Vector3(3.25, 1.95, z + 0.02), PAPER, true)
	_text("IOWA MAPS", Vector3(2.8, 1.85, z - 0.03), PI, 48, 0.0035, INK)


## The community board on the wall west of the door: cork in a wood frame, the sale bill,
## the flyer and the scores pinned to it.
func _board(st: SurfaceTool) -> void:
	var z := depth / 2.0 - 0.21
	_box(st, Vector3(-7.0, 0.92, z - 0.03), Vector3(-4.25, 2.42, z), FRAME)
	_quad(st, Vector3(-6.92, 1.0, z - 0.035), Vector3(-4.33, 1.0, z - 0.035), Vector3(-4.33, 2.34, z - 0.035),
		Vector3(-6.92, 2.34, z - 0.035), Vector3.FORWARD, CORK)
	var papers := [[Vector2(-5.45, -4.42), Vector2(1.06, 2.28), PAPER], [Vector2(-6.85, -5.6), Vector2(1.72, 2.28), FLYER],
		[Vector2(-6.85, -5.6), Vector2(1.06, 1.64), PAPER]]
	for p: Array in papers:
		var x: Vector2 = p[0]
		var y: Vector2 = p[1]
		_quad(st, Vector3(x.x, y.x, z - 0.04), Vector3(x.y, y.x, z - 0.04), Vector3(x.y, y.y, z - 0.04), Vector3(x.x, y.y, z - 0.04),
			Vector3.FORWARD, p[2], true)
		_box(st, Vector3((x.x + x.y) / 2.0 - 0.015, y.y - 0.06, z - 0.06), Vector3((x.x + x.y) / 2.0 + 0.015, y.y - 0.03, z - 0.04),
			BAND, true)  # (a pin)
	_bill = _text("", Vector3(-4.935, 2.19, z - 0.045), PI, 26, 0.0018, INK, 0.96)
	_flyer = _text("AG PILOT WANTED\n\nCrop dusting out of the\nKalona airpark\n\nNo license needed", Vector3(-6.225, 2.19, z - 0.045),
		PI, 30, 0.0017, INK, 1.2)
	_scores = _text("", Vector3(-6.225, 1.55, z - 0.045), PI, 24, 0.0018, INK, 1.2)


## Lettering at `pos` (the store's space) turned `yaw` (0 faces out the front, PI in from
## it), its top at pos with `wrap` (m) wide lines, or centered on pos with 0.
func _text(text: String, pos: Vector3, yaw: float, font_size: int, pixel: float, color: Color, wrap := 0.0) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = font_size
	label.pixel_size = pixel
	label.outline_size = 0
	label.modulate = color
	label.shaded = false
	label.double_sided = false
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if wrap > 0.0:
		label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.autowrap_trim_flags = 0  # (keeps the blank lines)
		label.width = wrap / pixel
	label.position = pos
	label.rotation.y = yaw
	add_child(label)
	return label
