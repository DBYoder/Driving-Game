class_name SaleBarnLandmark
extends RefCounted
## The Kalona Sales Barn at 121 9th St, on the east side of 9th St between A and B Ave, 390 m
## south of IA 22 (data/routes/highway22/landmarks.json). Where things stand and how big they
## are is off the 2019 lidar and the aerial photo's lots; the look is off the owner's photo of
## the barn's north side:
## - the sale building, 27 m by 21 m: white-painted block, two stories, its parapet stepping up
##   toward 9th St, the name in black across the north side over two roll-up doors, a man door
##   at the east end, windows in dark frames, an exhaust fan and a floodlight;
## - its low wing on the east end under a dark steel gable;
## - the pen barn behind it, south to the yard: a tall middle under a galvanized gable over the
##   alley, lean-tos each side over the pens, pipe-fenced pens with cattle in most;
## - the covered pens east of that, the same under a gable running east-west, and two steel
##   sheds north of them;
## - the unloading chutes at the pen barn's south end, off the gravel yard: a trailer backs
##   north into one (`docks`, for the haul).
## Built with the Landmarks node's helpers and material in one mesh, the cattle in a MultiMesh
## per kind (Livestock's cattle).

const PAINT := Color(0.88, 0.89, 0.88, 0.0)  ## the painted block
const ROLL_DOOR := Color(0.15, 0.16, 0.17, 0.0)
const SASH := Color(0.12, 0.13, 0.14, 0.0)  ## the windows' frames and bars
const MAN_DOOR := Color(0.33, 0.34, 0.35, 0.0)
const WING_ROOF := Color(0.26, 0.29, 0.31, 0.0)
const GALVANIZED := Color(0.70, 0.72, 0.73, 0.0)  ## the pens' roofs and sheeting
const STEEL_WALL := Color(0.86, 0.87, 0.86, 0.0)  ## the sheds' white steel siding
const UNDERSIDE := Color(0.42, 0.43, 0.43, 0.0)  ## a roof seen from under it
const PIPE := Color(0.55, 0.57, 0.58, 0.0)  ## the pens' pipe fences
const GRAVEL := Color(0.56, 0.53, 0.48, 0.0)
const BUMPER := Color(0.95, 0.77, 0.10, 0.0)
const PLACARD := Color(0.93, 0.93, 0.90, 0.0)
const INK := Color(0.07, 0.08, 0.11)  ## the name's letters
const WALL := 0.3  ## the block walls' thickness
## The sale building's north side, from its west end (on 9th St) east: [m along, the parapet's
## top]. Its roof falls the same way, from ROOF_WEST to ROOF_EAST, behind the parapet.
const STEPS := [[0.0, 9.0], [9.5, 8.2], [23.6, 7.4], [25.5, 6.6]]
const ROOF_WEST := 8.3
const ROOF_EAST := 6.1
const UPSTAIRS := 5.0  ## the upper windows' middles
## Along the north side from its west end: [m along, what]: the upper windows (w, h) and the
## ground floor's windows, roll-up doors and man door.
const NORTH_UP := [[10.5, Vector2(2.1, 1.7)], [17.5, Vector2(1.8, 1.6)], [20.8, Vector2(1.8, 1.6)],
	[23.9, Vector2(1.4, 1.4)], [25.5, Vector2(0.8, 1.1)]]
const NORTH_DOWN := [[4.0, "window"], [12.5, "window"], [17.5, "roll"], [21.0, "roll"], [23.6, "small"],
	[24.6, "small"], [25.9, "door"]]
const SIGN_AT := 18.2  ## the name's middle, m along from the west end...
const SIGN_UP := 6.95  ## ...and up
const WING_EAVE := 3.4
const WING_RIDGE := 4.9
## The pen barn: the tall middle over the alley, the lean-tos each side.
const MIDDLE_HALF := 4.5
const MIDDLE_EAVE := 5.3
const MIDDLE_RIDGE := 7.4
const LEAN_HIGH := 4.7
const LEAN_LOW := 2.8
const ALLEY_HALF := 2.0
const CROSS_ALLEY := 3.0  ## along the sale building's back wall, from the alley to its doors
const PEN_LENGTH := 7.5  ## m along the alley a pen
## The covered pens east of it: a gable east-west, the alley under the ridge.
const EAST_EAVE := 3.2
const EAST_RIDGE := 5.0
const EAST_ALLEY_HALF := 1.5
const EAST_PEN := 6.6
const RAILS := [0.35, 0.7, 1.05, 1.4, 1.75]  ## the pipe fences' rails, m up
const POST_EVERY := 3.0
const CHUTE_HALF := 1.5  ## an unloading chute's half width (a stock trailer's 2.4 m between)
const DOCK_HEIGHT := 0.45  ## its floor at the mouth (a trailer's floor), sloping down into the barn
const DOCK_FLAT := 2.5  ## m in from the mouth before the slope
const CATTLE_RANGE := 450.0
const PEN_FULL := 0.75  ## share of the pens with cattle in them...
const HEAD := Vector2i(2, 6)  ## ...this many to a pen
const ROOM := 1.7  ## m between two cattle's middles

var lm: Landmarks
var _font: FontVariation
var _rng := RandomNumberGenerator.new()
var _pens: Array[Rect2] = []  ## (local x/z, on the floors in _pen_floor)
var _pen_floor: Array[float] = []


func _init(landmarks: Landmarks) -> void:
	lm = landmarks
	_font = FontVariation.new()
	_font.base_font = ThemeDB.fallback_font
	_font.variation_embolden = 1.1


## Everything, in the group's space: x east, z south, its origin (x, z) on the ground there.
func build(l: Dictionary) -> void:
	var origin := Vector3(float(l.x), 0.0, float(l.z))
	var rect := func(r: Array) -> Rect2:
		return Rect2(float(r[0]) - origin.x, float(r[1]) - origin.z, float(r[2]) - float(r[0]), float(r[3]) - float(r[1]))
	var barn: Rect2 = rect.call(l.barn)
	var pens: Rect2 = rect.call(l.pens)
	var east: Rect2 = rect.call(l.east_pens)
	var g := lm._group(origin, barn.merge(pens).merge(east))
	var st: SurfaceTool = g.st
	_rng.seed = 121  # (the same cattle every run)
	for r: Array in l.gravel:
		_slab(st, g, rect.call(r), GRAVEL, 0.05)
	_sale_building(st, g, barn, String(l.name).to_upper())
	_wing(st, g, rect.call(l.wing))
	var mouths: Array[Vector2] = []
	for d: Array in l.docks:
		mouths.append(Vector2(float(d[0]) - origin.x, float(d[1]) - origin.z))
	var fl := _pen_barn(st, g, pens, mouths)
	_east_pens(st, g, east)
	for sh: Array in l.get("sheds", []):
		_shed(st, g, rect.call(sh), float(sh[4]), float(sh[5]))
	var docks: Array[Transform3D] = []
	for i in mouths.size():
		docks.append(_chute(st, g, mouths[i], pens.end.y, fl, i + 1))
	for at: Array in l.lights:
		lm._lot_light(st, g, Vector2(float(at[0]) - origin.x, float(at[1]) - origin.z))
	lm._finish(g)
	_cattle(g)
	lm.sale_barn = {"docks": docks}


## The highest ground under `r` (local y), sampled every 2 m: a floor laid there is never under it.
func _floor(g: Dictionary, r: Rect2) -> float:
	var top := -INF
	for i in ceili(r.size.x / 2.0) + 1:
		for j in ceili(r.size.y / 2.0) + 1:
			top = maxf(top, lm._ground_y(g, Vector2(minf(r.position.x + i * 2.0, r.end.x), minf(r.position.y + j * 2.0, r.end.y))))
	return top


## The sale building over `r`: its north side's the one in the photo.
func _sale_building(st: SurfaceTool, g: Dictionary, r: Rect2, name: String) -> void:
	var base: float = g.base
	var fl := _floor(g, r) + 0.15
	var x0 := r.position.x
	var x1 := r.end.x
	var zn := r.position.y
	var zs := r.end.y
	var low := fl + float(STEPS[-1][1])
	lm._solid(g, Vector3(r.get_center().x, (base + low) / 2.0, r.get_center().y), Vector3(r.size.x / 2.0, (low - base) / 2.0, r.size.y / 2.0))
	# The north and south walls, a box per step of the parapet, its coping on top.
	for i in STEPS.size():
		var a := x0 + float(STEPS[i][0])
		var b := x1 if i == STEPS.size() - 1 else x0 + float(STEPS[i + 1][0])
		var top := fl + float(STEPS[i][1])
		for z: float in [zn + WALL / 2.0, zs - WALL / 2.0]:
			MeshKit.box(st, Vector3(b - a, top - base, WALL), Vector3((a + b) / 2.0, (top + base) / 2.0, z), PAINT)
			MeshKit.box(st, Vector3(b - a + 0.02, 0.1, WALL + 0.08), Vector3((a + b) / 2.0, top + 0.05, z), Landmarks.COPING)
	# The west wall (on 9th St) at the parapet's top, the east at its foot.
	for side: Array in [[x0 + WALL / 2.0, fl + float(STEPS[0][1])], [x1 - WALL / 2.0, low]]:
		var x := float(side[0])
		var top := float(side[1])
		MeshKit.box(st, Vector3(WALL, top - base, r.size.y - 0.02), Vector3(x, (top + base) / 2.0, r.get_center().y), PAINT)
		MeshKit.box(st, Vector3(WALL + 0.08, 0.1, r.size.y), Vector3(x, top + 0.05, r.get_center().y), Landmarks.COPING)
	# The roof behind the parapet, falling east, two units and a vent on it.
	var rise := ROOF_WEST - ROOF_EAST
	var n := Vector3(rise, x1 - x0, 0.0).normalized()
	MeshKit.quad(st, Vector3(x0 + WALL, fl + ROOF_WEST, zn + WALL), Vector3(x1 - WALL, fl + ROOF_EAST, zn + WALL),
		Vector3(x1 - WALL, fl + ROOF_EAST, zs - WALL), Vector3(x0 + WALL, fl + ROOF_WEST, zs - WALL), n, Landmarks.MEMBRANE)
	for unit: Vector2 in [Vector2(8.0, 6.0), Vector2(15.0, 13.0)]:
		var y := fl + ROOF_WEST - rise * unit.x / (x1 - x0)
		MeshKit.box(st, Vector3(1.8, 1.1, 1.4), Vector3(x0 + unit.x, y + 0.4, zn + unit.y), Landmarks.METAL)
	# The north side: upstairs windows, the ground floor, the name, the fan and the floodlight.
	var north := Vector3.FORWARD
	for w: Array in NORTH_UP:
		_sash(st, Vector3(x0 + float(w[0]), fl + UPSTAIRS, zn), w[1], north)
	for o: Array in NORTH_DOWN:
		var at := x0 + float(o[0])
		match String(o[1]):
			"window":
				_sash(st, Vector3(at, fl + 1.9, zn), Vector2(1.2, 1.4), north)
			"small":
				_sash(st, Vector3(at, fl + 1.9, zn), Vector2(0.7, 1.0), north)
			"roll":
				_roll_door(st, Vector3(at, fl, zn), north)
			"door":
				_man_door(st, Vector3(at, fl, zn), north)
				MeshKit.box(st, Vector3(0.3, 0.2, 0.25), Vector3(at, fl + 2.6, zn - 0.12), Landmarks.LAMP)
				lm._lamp(g, Vector3(at, fl + 2.45, zn - 0.3), "lot")
	_text(g, name, 96, 0.011, Vector3(x0 + SIGN_AT, fl + SIGN_UP, zn - 0.02), north, INK)
	MeshKit.cylinder(st, 0.42, 0.3, Vector3(x0 + 22.6, fl + UPSTAIRS + 0.2, zn - 0.15), Landmarks.METAL, SASH, 10, north)
	MeshKit.box(st, Vector3(0.5, 0.3, 0.35), Vector3(x0 + 19.6, fl + 7.75, zn - 0.17), Landmarks.METAL)
	MeshKit.box(st, Vector3(0.4, 0.04, 0.25), Vector3(x0 + 19.6, fl + 7.58, zn - 0.2), Landmarks.LAMP)
	lm._lamp(g, Vector3(x0 + 19.6, fl + 7.4, zn - 0.5), "lot")
	# The west side, on 9th St: windows up and down, a door with its light.
	var west := Vector3.LEFT
	for z: float in [3.0, 8.0, 13.0, 18.0]:
		_sash(st, Vector3(x0, fl + UPSTAIRS, zn + z), Vector2(1.5, 1.4), west)
	for z: float in [5.0, 15.5]:
		_sash(st, Vector3(x0, fl + 1.9, zn + z), Vector2(1.2, 1.2), west)
	_man_door(st, Vector3(x0, fl, zn + 10.5), west)
	MeshKit.box(st, Vector3(0.25, 0.2, 0.3), Vector3(x0 - 0.12, fl + 2.6, zn + 10.5), Landmarks.LAMP)
	lm._lamp(g, Vector3(x0 - 0.3, fl + 2.45, zn + 10.5), "lot")
	# The east side past the wing: a door and a window.
	_man_door(st, Vector3(x1, fl, zs - 3.0), Vector3.RIGHT)
	_sash(st, Vector3(x1, fl + 1.9, zs - 6.0), Vector2(1.2, 1.2), Vector3.RIGHT)
	_sash(st, Vector3(x1, fl + UPSTAIRS, zs - 5.0), Vector2(1.5, 1.4), Vector3.RIGHT)


## A window in a dark frame on a wall facing `normal`, centered at `c`, `size` across and up:
## its glass (lit at night), the frame, its bars (two across, one up) and a sill.
func _sash(st: SurfaceTool, c: Vector3, size: Vector2, normal: Vector3) -> void:
	var across := Vector3.UP.cross(normal).normalized()
	var face := c + normal * 0.03
	var hx := across * size.x / 2.0
	var hy := Vector3.UP * size.y / 2.0
	MeshKit.quad(st, face - hx - hy, face + hx - hy, face + hx + hy, face - hx + hy, normal, Landmarks.WINDOW)
	var bar := func(center: Vector3, along: Vector3, length: float, thick: float) -> void:
		var dims := along.abs() * length + (Vector3.ONE - along.abs()) * thick
		MeshKit.box(st, dims, center, SASH)
	for s: float in [-1.0, 1.0]:
		bar.call(face + hy * s, across, size.x + 0.12, 0.1)
		bar.call(face + hx * s, Vector3.UP, size.y, 0.1)
	for t: float in [-1.0 / 3.0, 1.0 / 3.0]:  # (three panes up, two across)
		bar.call(face + hy * t, across, size.x, 0.05)
	bar.call(face, Vector3.UP, size.y, 0.05)
	MeshKit.box(st, across.abs() * (size.x + 0.2) + Vector3(0, 0.07, 0) + normal.abs() * 0.14, c - hy + normal * 0.07 - Vector3(0, 0.06, 0),
		Landmarks.SILL)


## A roll-up door 2.9 m wide and 3.3 m tall, its foot at `c`: the slats, a header over it.
func _roll_door(st: SurfaceTool, c: Vector3, normal: Vector3) -> void:
	var across := Vector3.UP.cross(normal).normalized()
	var face := c + normal * 0.02
	var hx := across * 1.45
	MeshKit.quad(st, face - hx, face + hx, face + hx + Vector3.UP * 3.3, face - hx + Vector3.UP * 3.3, normal, ROLL_DOOR)
	var y := 0.4
	while y < 3.3:
		MeshKit.box(st, across.abs() * 2.9 + Vector3(0, 0.03, 0) + normal.abs() * 0.02, face + Vector3.UP * y + normal * 0.01,
			ROLL_DOOR.darkened(0.3))
		y += 0.4
	MeshKit.box(st, across.abs() * 3.2 + Vector3(0, 0.3, 0) + normal.abs() * 0.25, face + Vector3.UP * 3.5 + normal * 0.1,
		ROLL_DOOR)


## A steel man door, its foot at `c`, a small window in it.
func _man_door(st: SurfaceTool, c: Vector3, normal: Vector3) -> void:
	var across := Vector3.UP.cross(normal).normalized()
	var face := c + normal * 0.03
	var hx := across * 0.48
	MeshKit.quad(st, face - hx, face + hx, face + hx + Vector3.UP * 2.15, face - hx + Vector3.UP * 2.15, normal, MAN_DOOR)
	var w := face + normal * 0.01 + Vector3.UP * 1.6
	MeshKit.quad(st, w - across * 0.18 - Vector3.UP * 0.25, w + across * 0.18 - Vector3.UP * 0.25, w + across * 0.18 + Vector3.UP * 0.25,
		w - across * 0.18 + Vector3.UP * 0.25, normal, Landmarks.WINDOW)
	MeshKit.box(st, across.abs() * 1.1 + Vector3(0, 0.08, 0) + normal.abs() * 0.08, face + Vector3.UP * 2.19, SASH)


## A steel shed over `r` (the lidar's, round the pens): white walls, a galvanized gable along
## its long side, a roll-up door in one end.
func _shed(st: SurfaceTool, g: Dictionary, r: Rect2, eave: float, ridge: float) -> void:
	var base: float = g.base
	var fl := _floor(g, r) + 0.1
	lm._box(st, g, Vector3(r.position.x, base, r.position.y), Vector3(r.end.x, fl + eave, r.end.y), STEEL_WALL)
	if r.size.x >= r.size.y:
		lm._gable_x(st, r.position.x, r.end.x, r.position.y, r.end.y, fl + eave, fl + ridge, 0.3, GALVANIZED, STEEL_WALL)
		if r.size.y > 3.5:
			_roll_door(st, Vector3(r.end.x, fl, r.get_center().y), Vector3.RIGHT)
	else:
		lm._gable_z(st, r.position.x, r.end.x, r.position.y, r.end.y, fl + eave, fl + ridge, 0.3, 0.3, GALVANIZED, STEEL_WALL)
		if r.size.x > 3.5:
			_roll_door(st, Vector3(r.get_center().x, fl, r.end.y), Vector3.BACK)


## The low wing on the east end: painted block under a dark steel gable running east-west.
func _wing(st: SurfaceTool, g: Dictionary, r: Rect2) -> void:
	var base: float = g.base
	var fl := _floor(g, r) + 0.1
	lm._box(st, g, Vector3(r.position.x, base, r.position.y), Vector3(r.end.x, fl + WING_EAVE, r.end.y), PAINT)
	lm._gable_x(st, r.position.x, r.end.x, r.position.y, r.end.y, fl + WING_EAVE, fl + WING_RIDGE, 0.35, WING_ROOF, PAINT)
	var north := Vector3.FORWARD
	_sash(st, Vector3(r.get_center().x + 1.4, fl + 1.9, r.position.y), Vector2(1.0, 1.0), north)
	_man_door(st, Vector3(r.get_center().x - 1.6, fl, r.position.y), north)


## A roof plane from a to b to c to d, its top facing `out`, and its underside (you see it from
## under the open pen roofs).
func _roof(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3, color: Color) -> void:
	MeshKit.quad(st, a, b, c, d, out, color)
	MeshKit.quad(st, a - out * 0.03, b - out * 0.03, c - out * 0.03, d - out * 0.03, -out, UNDERSIDE)


## A pipe fence along an axis from `a` to `b` (local, its foot at their y): posts and rails.
func _fence(st: SurfaceTool, a: Vector3, b: Vector3) -> void:
	var length := a.distance_to(b)
	if length < 0.2:
		return
	var along := (b - a) / length
	for y: float in RAILS:
		MeshKit.box(st, along.abs() * length + (Vector3.ONE - along.abs()) * 0.06, (a + b) / 2.0 + Vector3.UP * y, PIPE)
	var n := ceili(length / POST_EVERY)
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		MeshKit.box(st, Vector3(0.09, 1.95, 0.09), p + Vector3.UP * 0.975, PIPE)


## A fence that's also solid (a car stops at it).
func _wall_fence(st: SurfaceTool, g: Dictionary, a: Vector3, b: Vector3) -> void:
	_fence(st, a, b)
	var along := (b - a).normalized()
	_solid_run(g, a, b, along)


func _solid_run(g: Dictionary, a: Vector3, b: Vector3, along: Vector3) -> void:
	var length := a.distance_to(b)
	if length < 0.2:
		return
	lm._solid(g, (a + b) / 2.0 + Vector3.UP * 0.9, (along.abs() * length + (Vector3.ONE - along.abs()) * 0.12) / 2.0 + Vector3(0, 0.9 - 0.06, 0))


## The pen barn over `r`: the alley down the middle from the sale building's back to the
## chutes, pens each side. Returns its floor (local y).
func _pen_barn(st: SurfaceTool, g: Dictionary, r: Rect2, mouths: Array[Vector2]) -> float:
	var base: float = g.base
	var fl := _floor(g, r) + 0.12
	lm._box(st, g, Vector3(r.position.x, base, r.position.y), Vector3(r.end.x, fl, r.end.y), Landmarks.CONCRETE, false)
	var cx := r.get_center().x
	var z0 := r.position.y
	var z1 := r.end.y
	# The tall middle: a gable over the alley, the gable end over the chutes sheeted.
	var m0 := cx - MIDDLE_HALF
	var m1 := cx + MIDDLE_HALF
	for side: float in [-1.0, 1.0]:
		var eave := Vector3(cx + side * (MIDDLE_HALF + 0.3), fl + MIDDLE_EAVE - 0.3 * (MIDDLE_RIDGE - MIDDLE_EAVE) / MIDDLE_HALF, 0.0)
		var ridge := Vector3(cx, fl + MIDDLE_RIDGE, 0.0)
		var out := Vector3(side * (MIDDLE_RIDGE - MIDDLE_EAVE), MIDDLE_HALF, 0.0).normalized()
		_roof(st, eave + Vector3(0, 0, z0), eave + Vector3(0, 0, z1 + 0.3), ridge + Vector3(0, 0, z1 + 0.3), ridge + Vector3(0, 0, z0), out,
			GALVANIZED)
	for face: float in [1.0, -1.0]:
		var z := z1 + 0.01 * face
		MeshKit.tri(st, Vector3(m0, fl + MIDDLE_EAVE, z), Vector3(m1, fl + MIDDLE_EAVE, z), Vector3(cx, fl + MIDDLE_RIDGE, z),
			Vector3(0, 0, face), GALVANIZED)
		MeshKit.quad(st, Vector3(m0, fl + 3.7, z), Vector3(m1, fl + 3.7, z), Vector3(m1, fl + MIDDLE_EAVE, z), Vector3(m0, fl + MIDDLE_EAVE, z),
			Vector3(0, 0, face), GALVANIZED)
	# The lean-tos each side, high against the middle.
	for side: float in [-1.0, 1.0]:
		var inner := cx + side * MIDDLE_HALF
		var outer := (r.end.x + 0.4) if side > 0.0 else (r.position.x - 0.4)
		var drop := (LEAN_HIGH - LEAN_LOW) * 0.4 / (absf(outer - inner) - 0.4)
		var out := Vector3(side * (LEAN_HIGH - LEAN_LOW), absf(outer - inner) - 0.4, 0.0).normalized()
		_roof(st, Vector3(inner, fl + LEAN_HIGH, z0), Vector3(outer, fl + LEAN_LOW - drop, z0), Vector3(outer, fl + LEAN_LOW - drop, z1 + 0.3),
			Vector3(inner, fl + LEAN_HIGH, z1 + 0.3), out, GALVANIZED)
	# The posts: the middle's every 6 m, the outer walls' every 3.
	var z := z0 + 6.0
	while z < z1 - 0.5:
		for x: float in [m0, m1]:
			MeshKit.box(st, Vector3(0.2, fl + MIDDLE_EAVE - base, 0.2), Vector3(x, (fl + MIDDLE_EAVE + base) / 2.0, z), PIPE)
		z += 6.0
	for x: float in [m0, m1]:  # (holding up the sheeting over the chutes)
		MeshKit.box(st, Vector3(0.2, fl + MIDDLE_EAVE - base, 0.2), Vector3(x, (fl + MIDDLE_EAVE + base) / 2.0, z1 - 0.1), PIPE)
	for x: float in [r.position.x + 0.1, r.end.x - 0.1]:
		z = z0 + POST_EVERY
		while z < z1 + 0.1:
			MeshKit.box(st, Vector3(0.14, fl + LEAN_LOW - 0.1 - base, 0.14), Vector3(x, (fl + LEAN_LOW - 0.1 + base) / 2.0, minf(z, z1 - 0.1)),
				PIPE)
			z += POST_EVERY
	# The pens: fences along the alley and the outer walls, across every PEN_LENGTH, and along the
	# south end but for the chutes' gaps.
	var a0 := cx - ALLEY_HALF
	var a1 := cx + ALLEY_HALF
	var w0 := r.position.x + 0.1
	var w1 := r.end.x - 0.1
	var top := z0 + CROSS_ALLEY
	_wall_fence(st, g, Vector3(w0, fl, z0), Vector3(w0, fl, z1))
	_wall_fence(st, g, Vector3(w1, fl, z0), Vector3(w1, fl, z1))
	for x: float in [a0, a1]:
		_fence(st, Vector3(x, fl, top), Vector3(x, fl, z1))
	var cuts: Array[float] = [top]
	var c := top + PEN_LENGTH
	while c < z1 - PEN_LENGTH * 0.6:
		cuts.append(c)
		c += PEN_LENGTH
	cuts.append(z1)
	for i in cuts.size():
		if i < cuts.size() - 1:
			_fence(st, Vector3(w0, fl, cuts[i]), Vector3(a0, fl, cuts[i]))
			_fence(st, Vector3(a1, fl, cuts[i]), Vector3(w1, fl, cuts[i]))
			_pens.append(Rect2(w0, cuts[i], a0 - w0, cuts[i + 1] - cuts[i]))
			_pens.append(Rect2(a1, cuts[i], w1 - a1, cuts[i + 1] - cuts[i]))
			_pen_floor.append(fl)
			_pen_floor.append(fl)
	# The south end, gaps where the chutes come in.
	var xs: Array[float] = [w0]
	for m: Vector2 in mouths:
		xs.append_array([m.x - CHUTE_HALF, m.x + CHUTE_HALF])
	xs.append(w1)
	for i in range(0, xs.size(), 2):
		_wall_fence(st, g, Vector3(xs[i], fl, z1), Vector3(xs[i + 1], fl, z1))
	return fl


## The covered pens over `r`: a galvanized gable running east-west on posts, the alley under
## its ridge, pens north and south of it.
func _east_pens(st: SurfaceTool, g: Dictionary, r: Rect2) -> void:
	var base: float = g.base
	var fl := _floor(g, r) + 0.12
	lm._box(st, g, Vector3(r.position.x, base, r.position.y), Vector3(r.end.x, fl, r.end.y), Landmarks.CONCRETE, false)
	var cz := r.get_center().y
	var half := r.size.y / 2.0
	for side: float in [-1.0, 1.0]:
		var eave := Vector3(0.0, fl + EAST_EAVE - 0.4 * (EAST_RIDGE - EAST_EAVE) / half, cz + side * (half + 0.4))
		var ridge := Vector3(0.0, fl + EAST_RIDGE, cz)
		var out := Vector3(0.0, half, side * (EAST_RIDGE - EAST_EAVE)).normalized()
		_roof(st, eave + Vector3(r.position.x - 0.3, 0, 0), eave + Vector3(r.end.x + 0.3, 0, 0), ridge + Vector3(r.end.x + 0.3, 0, 0),
			ridge + Vector3(r.position.x - 0.3, 0, 0), out, GALVANIZED)
	for x: float in [r.position.x, r.end.x]:
		for face: float in [1.0, -1.0]:
			var e := x + 0.01 * face * signf(x - r.get_center().x)
			MeshKit.tri(st, Vector3(e, fl + EAST_EAVE, r.position.y), Vector3(e, fl + EAST_EAVE, r.end.y), Vector3(e, fl + EAST_RIDGE, cz),
				Vector3(face * signf(x - r.get_center().x), 0, 0), GALVANIZED)
	# Posts round the edge every 4 m or so, and down the middle under the ridge.
	var n := ceili(r.size.x / 4.0)
	for i in n + 1:
		var x := lerpf(r.position.x + 0.1, r.end.x - 0.1, float(i) / n)
		for z: float in [r.position.y + 0.1, r.end.y - 0.1]:
			MeshKit.box(st, Vector3(0.14, fl + EAST_EAVE - base, 0.14), Vector3(x, (fl + EAST_EAVE + base) / 2.0, z), PIPE)
		if i % 2 == 1:
			MeshKit.box(st, Vector3(0.18, fl + EAST_RIDGE - base, 0.18), Vector3(x, (fl + EAST_RIDGE + base) / 2.0, cz), PIPE)
	# The fences: round the edge, the alley's sides, across every EAST_PEN.
	var p0 := Vector3(r.position.x + 0.1, fl, r.position.y + 0.1)
	var p1 := Vector3(r.end.x - 0.1, fl, r.end.y - 0.1)
	_wall_fence(st, g, p0, Vector3(p1.x, fl, p0.z))
	_wall_fence(st, g, Vector3(p0.x, fl, p1.z), p1)
	_wall_fence(st, g, p0, Vector3(p0.x, fl, p1.z))
	_wall_fence(st, g, Vector3(p1.x, fl, p0.z), p1)
	for z: float in [cz - EAST_ALLEY_HALF, cz + EAST_ALLEY_HALF]:
		_fence(st, Vector3(p0.x, fl, z), Vector3(p1.x, fl, z))
	var count := maxi(1, roundi((p1.x - p0.x) / EAST_PEN))
	var step := (p1.x - p0.x) / count
	for i in count:
		var x := p0.x + i * step
		if i > 0:
			_fence(st, Vector3(x, fl, p0.z), Vector3(x, fl, cz - EAST_ALLEY_HALF))
			_fence(st, Vector3(x, fl, cz + EAST_ALLEY_HALF), Vector3(x, fl, p1.z))
		_pens.append(Rect2(x, p0.z, step, cz - EAST_ALLEY_HALF - p0.z))
		_pens.append(Rect2(x, cz + EAST_ALLEY_HALF, step, p1.z - cz - EAST_ALLEY_HALF))
		_pen_floor.append(fl)
		_pen_floor.append(fl)


## An unloading chute from its mouth (`mouth`, local) north to the pen barn's south end
## (`back`): solid sides, sheeted low with rails over that, its floor at a trailer's height
## at the mouth sloping down into the barn, yellow bumper posts each side, its number and a
## light over it. Returns where a trailer backs to: at the mouth, its floor's height, z out
## of the chute (south).
func _chute(st: SurfaceTool, g: Dictionary, mouth: Vector2, back: float, fl: float, number: int) -> Transform3D:
	var base: float = g.base
	var dock := _floor(g, Rect2(mouth.x - CHUTE_HALF, back, CHUTE_HALF * 2.0, mouth.y - back)) + DOCK_HEIGHT
	var flat := mouth.y - DOCK_FLAT
	lm._box(st, g, Vector3(mouth.x - CHUTE_HALF, base, flat), Vector3(mouth.x + CHUTE_HALF, dock, mouth.y), Landmarks.CONCRETE, false)
	# The ramp down into the barn, and its sides.
	var l := Vector3(mouth.x - CHUTE_HALF, 0, 0)
	var rgt := Vector3(mouth.x + CHUTE_HALF, 0, 0)
	var up := Vector3(0, flat - back, fl - dock).normalized()
	MeshKit.quad(st, l + Vector3(0, fl, back), rgt + Vector3(0, fl, back), rgt + Vector3(0, dock, flat), l + Vector3(0, dock, flat), up,
		Landmarks.CONCRETE)
	for x: Vector3 in [l, rgt]:
		var o := Vector3(signf(x.x - mouth.x), 0, 0)
		MeshKit.quad(st, x + Vector3(0, base, back), x + Vector3(0, base, flat), x + Vector3(0, dock, flat), x + Vector3(0, fl, back), o,
			Landmarks.CONCRETE)
	# The sides: sheeting to 1.1 m, rails over it, posts at the ends and the middle.
	for x: float in [mouth.x - CHUTE_HALF - 0.05, mouth.x + CHUTE_HALF + 0.05]:
		var a := Vector3(x, 0, back)
		var b := Vector3(x, 0, mouth.y)
		MeshKit.box(st, Vector3(0.05, dock + 1.1 - fl, mouth.y - back), (a + b) / 2.0 + Vector3(0, (fl + dock + 1.1) / 2.0, 0), GALVANIZED)
		for y: float in [1.45, 1.8]:
			MeshKit.box(st, Vector3(0.06, 0.06, mouth.y - back), (a + b) / 2.0 + Vector3(0, dock + y, 0), PIPE)
		for t: float in [0.0, 0.5, 1.0]:
			var p := a.lerp(b, t)
			MeshKit.box(st, Vector3(0.12, dock + 2.0 - base, 0.12), Vector3(p.x, (dock + 2.0 + base) / 2.0, p.z), PIPE)
		lm._solid(g, (a + b) / 2.0 + Vector3(0, (dock + 2.0 + base) / 2.0, 0), Vector3(0.08, (dock + 2.0 - base) / 2.0, (mouth.y - back) / 2.0))
	# The bumper posts at the mouth.
	for s: float in [-1.0, 1.0]:
		var p := Vector3(mouth.x + s * (CHUTE_HALF + 0.45), 0, mouth.y + 0.25)
		var gy := lm._ground_y(g, Vector2(p.x, p.z))
		lm._box(st, g, Vector3(p.x - 0.13, gy - 0.3, p.z - 0.13), Vector3(p.x + 0.13, gy + 1.15, p.z + 0.13), BUMPER)
		lm._solid(g, Vector3(p.x, gy + 0.425, p.z), Vector3(0.13, 0.725, 0.13))
	# The header over its back gate, its number on a placard on that, a light on top.
	MeshKit.box(st, Vector3(CHUTE_HALF * 2.0 + 0.3, 0.15, 0.15), Vector3(mouth.x, dock + 2.0, back + 0.1), PIPE)
	var face := Vector3(mouth.x, dock + 2.55, back + 0.12)
	MeshKit.box(st, Vector3(0.9, 0.9, 0.04), face, PLACARD)
	_text(g, str(number), 96, 0.0075, face + Vector3(0, 0, 0.03), Vector3.BACK, INK)
	MeshKit.box(st, Vector3(0.3, 0.12, 0.25), face + Vector3(0, 0.51, 0.08), Landmarks.LAMP)
	lm._lamp(g, face + Vector3(0, 0.4, 0.4), "lot")
	return Transform3D(g.basis, g.at + g.basis * Vector3(mouth.x, dock, mouth.y))


## A slab of `color` on the ground (it follows the slope) over `area` (local), `lift` up.
func _slab(st: SurfaceTool, g: Dictionary, area: Rect2, color: Color, lift: float) -> void:
	var nx := maxi(1, ceili(area.size.x / 3.0))
	var nz := maxi(1, ceili(area.size.y / 3.0))
	for i in nx:
		for j in nz:
			var corners: Array[Vector3] = []
			for c: Vector2 in [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]:
				var p := area.position + area.size * c / Vector2(nx, nz)
				corners.append(Vector3(p.x, lm._ground_y(g, p) + lift, p.y))
			MeshKit.quad(st, corners[0], corners[1], corners[2], corners[3], Vector3.UP, color)


## Lettering painted on a wall facing `normal` (lit by the sun, not at night).
func _text(g: Dictionary, text: String, font_size: int, pixel: float, pos: Vector3, normal: Vector3, color: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = font_size
	label.pixel_size = pixel
	label.outline_size = 0
	label.modulate = color
	label.font = _font
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.double_sided = false
	label.shaded = true
	label.visibility_range_end = Landmarks.LABEL_RANGE
	label.position = g.at + g.basis * pos
	label.rotation.y = g.basis.get_euler().y + atan2(normal.x, normal.z)
	lm.add_child(label)


## The cattle in the pens: most pens have a few head, black Angus mostly, some Herefords and
## black baldies, standing or heads down at the feed. A MultiMesh per kind, drawn while the
## barn's within CATTLE_RANGE.
func _cattle(g: Dictionary) -> void:
	var kinds := [Livestock.cow("angus", false), Livestock.cow("angus", true), Livestock.cow("hereford", false),
		Livestock.cow_colored(Livestock.COAT.angus, Livestock.WHITE, false)]
	var placed: Array = [[], [], [], []]
	for i in _pens.size():
		var pen := _pens[i].grow(-1.0)
		if pen.size.x < 1.0 or pen.size.y < 1.0 or _rng.randf() > PEN_FULL:
			continue
		var spots: Array[Vector2] = []
		for k in _rng.randi_range(HEAD.x, HEAD.y):
			for attempt in 12:
				var p := pen.position + Vector2(_rng.randf(), _rng.randf()) * pen.size
				if spots.all(func(q: Vector2) -> bool: return q.distance_to(p) >= ROOM):
					spots.append(p)
					break
		for p: Vector2 in spots:
			var roll := _rng.randf()
			var kind := 0 if roll < 0.45 else 1 if roll < 0.65 else 2 if roll < 0.82 else 3
			var xf := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), Vector3(p.x, _pen_floor[i], p.y))
			placed[kind].append(xf)
	for k in kinds.size():
		if placed[k].is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = kinds[k]
		mm.instance_count = placed[k].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, placed[k][i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.transform = Transform3D(g.basis, g.at)
		node.visibility_range_end = CATTLE_RANGE
		lm.add_child(node)
