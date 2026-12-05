class_name CaseysLandmark
extends RefCounted
## The Casey's at 601 E Ave (IA 22) in Kalona, on the 6th St corner, 840 m east of the four-way
## where the runs start (data/routes/highway22/landmarks.json). Where things stand and how big they
## are is off the 2019 lidar and the aerial photo: the store 27 m by 14 m and 4.5 m to its
## roof, its front to E Ave; the fuel canopy out front, 21 m by 17 m and 6.1 m to its top;
## the concrete lot from 6th St to the next lot east, with drives out to both streets.
## The look is the chain's current one (COLLECTION_PLAN.md §3.1): cream stucco over a dark
## stone base, a red standing-seam mansard round the roof, the entrance raised under a
## curved red roof with the red sign box and the slanted white "Casey's", plate glass both
## sides of it under black awnings, small blue quilt blocks with red centers on the walls,
## the ice chest by the door, black bollards and a yellow curb. The canopy's red fascia
## carries the name on all four sides over three pump islands; a price sign stands by the
## corner. The windows, the canopy's lights and the signs light up at night.
## The hub moves inside (COLLECTION_PLAN.md item 13).
## Built with the Landmarks node's helpers and material, like its others.

const NAME := "Casey's"
const STUCCO := Color(0.85, 0.79, 0.66, 0.0)
const STONE := Color(0.35, 0.27, 0.21, 0.0)  ## the base round the walls and the canopy's posts
const RED := Color(0.72, 0.09, 0.11, 0.0)  ## the sign boxes and the canopy's fascia
const SEAM := Color(0.56, 0.10, 0.10, 0.0)  ## the standing-seam roofs, a darker red
const WHITE := Color(0.93, 0.93, 0.91, 0.0)  ## the canopy's soffit and band, the pumps
const SLAB := Color(0.67, 0.66, 0.63, 0.0)  ## the lot's concrete
const AWNING := Color(0.10, 0.10, 0.11, 0.0)
const YELLOW := Color(0.95, 0.77, 0.10, 0.0)  ## the curb and the islands' posts
const STRIPE := Color(0.93, 0.93, 0.90, 0.0)
const QUILT_BLUE := Color(0.13, 0.24, 0.55, 0.0)
const QUILT_WHITE := Color(0.94, 0.93, 0.88, 0.0)
const QUILT_RED := Color(0.74, 0.10, 0.12, 0.0)
const FENCE := Color(0.42, 0.31, 0.22, 0.0)  ## the dumpster's enclosure
const ICE_BLUE := Color(0.15, 0.40, 0.78)
const PRICES := Color(1.0, 0.30, 0.16)  ## the price sign's red LEDs
const WALL := 3.7  ## the stucco's top: the mansard from here...
const ROOF := 4.5  ## ...to the roof (the lidar's 4.5 m)
const ENTRY := 5.6  ## the raised entrance's walls, its curved roof over them
const CANOPY_LOW := 4.9  ## the canopy's soffit (room for a box truck)...
const CANOPY_TOP := 6.1  ## ...and its top (the lidar's 6.1 m)
const ISLAND_SPACING := 6.5  ## the pump islands across the canopy, running north-south
const ISLAND_LENGTH := 10.0
const STALL := 3.0  ## the parking along the store's front
const STALL_DEPTH := 5.5
const WALK := 3.2  ## the store's front walk, out from its wall
const GLASS_FROM := [7.2, 4.6]  ## the front's plate glass starts this far west and east of the door's middle
## (west of the door, the wall between: the community board's inside it, CaseysInside)

var lm: Landmarks
var _font: FontVariation


func _init(landmarks: Landmarks) -> void:
	lm = landmarks
	_font = FontVariation.new()
	_font.base_font = ThemeDB.fallback_font
	_font.variation_embolden = 0.9
	_font.variation_transform = Transform2D(Vector2(1.0, 0.0), Vector2(0.24, 1.0), Vector2.ZERO)  # slanted


## Everything, in the store's space: x east, z south (toward E Ave), y = 0 its floor.
func build(l: Dictionary) -> void:
	var w := float(l.width)
	var d := float(l.depth)
	var g := lm._group(Vector3(float(l.x), 0.0, float(l.z)), Rect2(-w / 2.0, -d / 2.0, w, d + WALK))
	# The floor's level with the highest ground under the store and its walk (sampled every
	# meter: there's a hump in the middle), so the walk's a step up from the lot all along and
	# the lot's concrete stays under the floor inside.
	var top := -INF
	for i in ceili(w) + 1:
		for j in ceili(d + WALK) + 1:
			top = maxf(top, lm._ground_y(g, Vector2(minf(-w / 2.0 + i, w / 2.0), minf(-d / 2.0 + j, d / 2.0 + WALK))))
	g.at.y += top
	g.base -= top
	var local := func(x: float, z: float) -> Vector2: return Vector2(x - float(l.x), z - float(l.z))
	var lot: Array = l.lot
	var a: Vector2 = local.call(float(lot[0]), float(lot[1]))
	var b: Vector2 = local.call(float(lot[2]), float(lot[3]))
	var st: SurfaceTool = g.st
	_slab(st, g, Rect2(a, b - a), SLAB, 0.07)
	for drive: Array in l.drives:
		var p: Vector2 = local.call(float(drive[0]), float(drive[1]))
		var q: Vector2 = local.call(float(drive[2]), float(drive[3]))
		_slab(st, g, Rect2(p, q - p), SLAB, 0.09)  # (over the sidewalk)
	_store(st, g, w, d)
	var c: Array = l.canopy
	var cc: Vector2 = local.call(float(c[0]), float(c[1]))
	_canopy(st, g, Rect2(cc - Vector2(float(c[2]), float(c[3])) / 2.0, Vector2(float(c[2]), float(c[3]))))
	_price_sign(st, g, local.call(float(l.sign[0]), float(l.sign[1])))
	for at: Array in l.lights:
		lm._lot_light(st, g, local.call(float(at[0]), float(at[1])))
	lm._finish(g)
	lm.caseys = {"floor": Transform3D(g.basis, g.at), "width": w, "depth": d}


## The store, centered on the origin, `w` across and `d` deep, its front at z = d / 2.
func _store(st: SurfaceTool, g: Dictionary, w: float, d: float) -> void:
	var base: float = g.base
	var front := d / 2.0
	lm._solid(g, Vector3(0.0, (base + ROOF) / 2.0, 0.0), Vector3(w / 2.0, (ROOF - base) / 2.0, d / 2.0))
	# The walls' outsides only (nothing over or under them: you're inside, CaseysInside).
	_walls(st, Rect2(-w / 2.0 - 0.06, -front - 0.06, w + 0.12, d + 0.12), base, 0.95, STONE)
	_walls(st, Rect2(-w / 2.0, -front, w, d), 0.95, WALL, STUCCO)
	_mansard(st, w, d)
	MeshKit.box(st, Vector3(w - 1.6, 0.06, d - 1.6), Vector3(0.0, ROOF - 0.035, 0.0), Landmarks.MEMBRANE)
	for x: float in [-6.0, 5.0]:  # the rooftop units
		MeshKit.box(st, Vector3(1.8, 1.0, 1.3), Vector3(x, ROOF + 0.45, -1.5), Landmarks.METAL)
	# The front walk, a step up, its curb painted yellow, the bollards along it.
	lm._box(st, g, Vector3(-w / 2.0 - 0.7, base, front), Vector3(w / 2.0 + 0.7, 0.15, front + WALK), Landmarks.CONCRETE, false)
	lm._box(st, g, Vector3(-w / 2.0 - 0.7, -0.1, front + WALK - 0.08), Vector3(w / 2.0 + 0.7, 0.16, front + WALK + 0.04),
		YELLOW, false)
	for x: float in [-12.0, -8.6, -5.2, 5.2, 8.6, 12.0]:
		var at := Vector3(x, 0.65, front + WALK - 0.45)
		MeshKit.box(st, Vector3(0.2, 1.0, 0.2), at, AWNING)
		MeshKit.box(st, Vector3(0.24, 0.05, 0.24), at + Vector3(0, 0.5, 0), AWNING)
		lm._solid(g, at, Vector3(0.1, 0.5, 0.1))
	# The stalls out front, nose in to the walk.
	var n := floori((w + 1.0) / STALL)
	for i in n + 1:
		var x := -n * STALL / 2.0 + i * STALL
		_stripe(st, g, Vector2(x, front + WALK + 0.2), Vector2(x, front + WALK + STALL_DEPTH))
	# The plate glass both sides of the door, under black awnings.
	for side: float in [-1.0, 1.0]:
		var x0 := side * float(GLASS_FROM[int(side > 0.0)])
		var x1 := side * (w / 2.0 - 0.9)
		_glass(st, Vector3(minf(x0, x1), 0.95, front), Vector3(maxf(x0, x1), 2.75, front), 1.6)
		_awning(st, minf(x0, x1) - 0.2, maxf(x0, x1) + 0.2, front, 3.15, 1.1)
	_entrance(st, g, front)
	# The ice chest by the door.
	lm._box(st, g, Vector3(4.9, 0.15, front + 0.05), Vector3(6.5, 1.35, front + 0.85), QUILT_WHITE)
	_text(g, "ICE", 64, 0.006, Vector3(5.7, 1.0, front + 0.87), Vector3.BACK, ICE_BLUE, false, null)
	# The quilt blocks: one on each end wall, one each side of the front's glass.
	for side: float in [-1.0, 1.0]:
		_quilt(st, Vector3(side * (w / 2.0 + 0.01), 2.3, 0.0), Vector3(side, 0.0, 0.0), 1.9)
		_quilt(st, Vector3(side * (w / 2.0 - 0.45), 2.0, front + 0.01), Vector3.BACK, 0.7)
	# The dumpster's enclosure out back, by the east end.
	lm._box(st, g, Vector3(w / 2.0 + 1.2, base, -front + 0.4), Vector3(w / 2.0 + 4.8, 1.9, -front + 4.2), FENCE)


## Four walls round `area` (x/z) from y0 to y1, their faces out.
func _walls(st: SurfaceTool, area: Rect2, y0: float, y1: float, color: Color) -> void:
	var c := [Vector2(area.position.x, area.position.y), Vector2(area.end.x, area.position.y), area.end,
		Vector2(area.position.x, area.end.y)]
	for i in 4:
		var a: Vector2 = c[i]
		var b: Vector2 = c[(i + 1) % 4]
		var n := Vector3(b.y - a.y, 0.0, a.x - b.x).normalized()  # (out: the corners go round clockwise from above)
		MeshKit.quad(st, Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y), n, color)


## The red standing-seam mansard round the roof: its foot sticks out past the walls, its top
## is in from them.
func _mansard(st: SurfaceTool, w: float, d: float) -> void:
	var out := 0.35
	var inset := 0.8
	var y0 := WALL - 0.05
	var f := [Vector3(-w / 2.0 - out, y0, -d / 2.0 - out), Vector3(w / 2.0 + out, y0, -d / 2.0 - out),
		Vector3(w / 2.0 + out, y0, d / 2.0 + out), Vector3(-w / 2.0 - out, y0, d / 2.0 + out)]
	var c := [Vector3(-w / 2.0 + inset, ROOF, -d / 2.0 + inset), Vector3(w / 2.0 - inset, ROOF, -d / 2.0 + inset),
		Vector3(w / 2.0 - inset, ROOF, d / 2.0 - inset), Vector3(-w / 2.0 + inset, ROOF, d / 2.0 - inset)]
	var sides := [[0, 1, Vector3.FORWARD], [1, 2, Vector3.RIGHT], [2, 3, Vector3.BACK], [3, 0, Vector3.LEFT]]
	for s: Array in sides:
		var i: int = s[0]
		var j: int = s[1]
		var n: Vector3 = s[2]
		MeshKit.quad(st, f[i], f[j], c[j], c[i], n + Vector3.UP * 0.9, SEAM)
		MeshKit.quad(st, f[i], f[j], f[j] - Vector3(0, 0.15, 0), f[i] - Vector3(0, 0.15, 0), n, SEAM)
		# The seams: a rib every 0.6 m up the slope, on the long sides (the front and back).
		if absf(n.z) < 0.5:
			continue
		var slope := (n * (ROOF - y0) + Vector3.UP * (out + inset)).normalized()
		var x := -w / 2.0 + inset + 0.3
		while x < w / 2.0 - inset:
			var foot := Vector3(x, y0, f[i].z) + slope * 0.03
			var crest := Vector3(x, ROOF, c[i].z) + slope * 0.03
			var half := Vector3(0.025, 0, 0)
			MeshKit.quad(st, foot - half, foot + half, crest + half, crest - half, slope, SEAM.darkened(0.25))
			x += 0.6


## The entrance: raised over the store's front, stucco on the stone base, under a curved red
## roof, the sign box across it and the glass doors under that.
func _entrance(st: SurfaceTool, g: Dictionary, front: float) -> void:
	var base: float = g.base
	var half := 4.0
	var out := front + 1.2
	var back := front - 2.0
	var door := 1.7
	lm._solid(g, Vector3(0.0, (base + ENTRY) / 2.0, (front + out) / 2.0), Vector3(half, (ENTRY - base) / 2.0, (out - front) / 2.0))
	# Over the roof, a box; under it, only the faces you see from outside, so from inside the
	# store (CaseysInside) you see out through the doors.
	var low := ROOF - 0.2
	lm._box(st, g, Vector3(-half, low, back), Vector3(half, ENTRY, out), STUCCO, false)
	for side: float in [-1.0, 1.0]:
		var n := Vector3(side, 0, 0)
		for layer: Array in [[half, 0.95, low, out, STUCCO], [half + 0.06, base, 0.95, out + 0.06, STONE]]:
			var x: float = side * float(layer[0])
			MeshKit.quad(st, Vector3(x, layer[1], front), Vector3(x, layer[1], layer[3]), Vector3(x, layer[2], layer[3]),
				Vector3(x, layer[2], front), n, layer[4])
			var x0: float = side * door
			MeshKit.quad(st, Vector3(x0, layer[1], layer[3]), Vector3(x, layer[1], layer[3]), Vector3(x, layer[2], layer[3]),
				Vector3(x0, layer[2], layer[3]), Vector3.BACK, layer[4])
		MeshKit.quad(st, Vector3(side * door, 0.95, out + 0.06), Vector3(side * (half + 0.06), 0.95, out + 0.06),
			Vector3(side * (half + 0.06), 0.95, out), Vector3(side * door, 0.95, out), Vector3.UP, STONE)
	MeshKit.quad(st, Vector3(-door, 3.5, out), Vector3(door, 3.5, out), Vector3(door, low, out), Vector3(-door, low, out),
		Vector3.BACK, STUCCO)
	# The curved roof: a shallow arc across, 0.9 m higher in the middle, overhanging a little.
	var reach := half + 0.25
	var rise := 0.9
	var radius := (reach * reach + rise * rise) / (2.0 * rise)
	var center := ENTRY + rise - radius
	var steps := 10
	var arc: Array[Vector2] = []
	for i in steps + 1:
		var t := lerpf(-asin(reach / radius), asin(reach / radius), float(i) / steps)
		arc.append(Vector2(radius * sin(t), center + radius * cos(t)))
	for i in steps:
		var p := arc[i]
		var q := arc[i + 1]
		var n := Vector3((p.x + q.x) / 2.0, (p.y + q.y) / 2.0 - center, 0.0).normalized()
		MeshKit.quad(st, Vector3(p.x, p.y, back - 0.25), Vector3(q.x, q.y, back - 0.25), Vector3(q.x, q.y, out + 0.25),
			Vector3(p.x, p.y, out + 0.25), n, SEAM)
		for z: float in [out, back]:  # the stucco under the curve, front and back
			var face := Vector3(0, 0, signf(z - front + 0.5))
			var px := clampf(p.x, -half, half)
			var qx := clampf(q.x, -half, half)
			MeshKit.quad(st, Vector3(px, ENTRY, z), Vector3(qx, ENTRY, z), Vector3(qx, maxf(q.y, ENTRY), z),
				Vector3(px, maxf(p.y, ENTRY), z), face, STUCCO)
	# The sign box, the name across it in white over a black shadow (lit at night).
	MeshKit.box(st, Vector3(6.6, 1.3, 0.16), Vector3(0.0, 4.75, out + 0.08), RED)
	MeshKit.box(st, Vector3(6.8, 0.06, 0.2), Vector3(0.0, 5.43, out + 0.08), WHITE)
	MeshKit.box(st, Vector3(6.8, 0.06, 0.2), Vector3(0.0, 4.07, out + 0.08), WHITE)
	_name(g, 120, 0.0085, Vector3(0.0, 4.8, out + 0.17), Vector3.BACK)
	# The doors and the glass over them; a black awning between.
	_glass(st, Vector3(-1.7, 0.15, out), Vector3(1.7, 3.5, out), 1.7)
	MeshKit.box(st, Vector3(3.4, 0.1, 0.1), Vector3(0.0, 2.45, out + 0.06), AWNING)
	_awning(st, -2.1, 2.1, out, 3.75, 0.9)


## Plate glass on a wall facing +z (the store's front), from corner `a` to `b` (x and y; z is
## the wall), black mullions about every `pane` m, lit at night.
func _glass(st: SurfaceTool, a: Vector3, b: Vector3, pane: float) -> void:
	var z := a.z + 0.03
	MeshKit.quad(st, Vector3(a.x, a.y, z), Vector3(b.x, a.y, z), Vector3(b.x, b.y, z), Vector3(a.x, b.y, z), Vector3.BACK,
		Landmarks.WINDOW)
	var n := maxi(1, roundi((b.x - a.x) / pane))
	for i in n + 1:
		MeshKit.box(st, Vector3(0.09, b.y - a.y + 0.1, 0.09), Vector3(lerpf(a.x, b.x, float(i) / n), (a.y + b.y) / 2.0, z + 0.02),
			AWNING)
	for y: float in [a.y, b.y]:
		MeshKit.box(st, Vector3(b.x - a.x + 0.09, 0.1, 0.09), Vector3((a.x + b.x) / 2.0, y, z + 0.02), AWNING)


## A black awning over the front from x0 to x1, its top on the wall (z) at `y`, `out` deep.
func _awning(st: SurfaceTool, x0: float, x1: float, z: float, y: float, out: float) -> void:
	var drop := out * 0.35
	var n := Vector3(0, out, drop).normalized()
	MeshKit.quad(st, Vector3(x0, y, z), Vector3(x1, y, z), Vector3(x1, y - drop, z + out), Vector3(x0, y - drop, z + out), n, AWNING)
	MeshKit.quad(st, Vector3(x0, y - drop, z + out), Vector3(x1, y - drop, z + out), Vector3(x1, y - drop - 0.25, z + out),
		Vector3(x0, y - drop - 0.25, z + out), Vector3.BACK, AWNING)
	MeshKit.quad(st, Vector3(x1, y - drop - 0.25, z + out), Vector3(x0, y - drop - 0.25, z + out), Vector3(x0, y - 0.2, z),
		Vector3(x1, y - 0.2, z), Vector3.DOWN, AWNING)


## A quilt block `size` across on a wall facing `normal`: blue, a white diamond in it, a red
## square in that.
func _quilt(st: SurfaceTool, center: Vector3, normal: Vector3, size: float) -> void:
	var across := Vector3.UP.cross(normal).normalized()
	var up := Vector3.UP
	var layers := [[size / 2.0, 0.0, QUILT_BLUE, 0.02], [size * 0.42, PI / 4.0, QUILT_WHITE, 0.03], [size * 0.2, 0.0, QUILT_RED, 0.04]]
	for layer: Array in layers:
		var r: float = layer[0]
		var turn: float = layer[1]
		var corners: Array[Vector3] = []
		for k in 4:
			var t := turn + PI / 4.0 + k * PI / 2.0
			var reach := r * (sqrt(2.0) if turn == 0.0 else 1.0)
			corners.append(center + normal * float(layer[3]) + (across * cos(t) + up * sin(t)) * reach)
		MeshKit.quad(st, corners[0], corners[1], corners[2], corners[3], normal, layer[2])


## The canopy over the pumps, over `area` (local x/z): posts at the islands' ends, the red
## fascia with the name on every side, a white soffit with its lights, and the islands
## running north-south under it, two pumps each.
func _canopy(st: SurfaceTool, g: Dictionary, area: Rect2) -> void:
	var mid := area.get_center()
	var y := lm._ground_y(g, mid)
	var low := y + CANOPY_LOW
	var high := y + CANOPY_TOP
	MeshKit.box(st, Vector3(area.size.x, high - low, area.size.y), Vector3(mid.x, (low + high) / 2.0, mid.y), RED)
	MeshKit.box(st, Vector3(area.size.x + 0.06, 0.12, area.size.y + 0.06), Vector3(mid.x, low + 0.2, mid.y), WHITE)
	MeshKit.box(st, Vector3(area.size.x - 0.3, 0.04, area.size.y - 0.3), Vector3(mid.x, high + 0.01, mid.y), Landmarks.MEMBRANE)
	MeshKit.box(st, Vector3(area.size.x - 0.02, 0.04, area.size.y - 0.02), Vector3(mid.x, low - 0.01, mid.y), WHITE)
	var islands := floori(area.size.x / ISLAND_SPACING)
	for i in islands:
		var x := mid.x + (i - (islands - 1) / 2.0) * ISLAND_SPACING
		var gy := lm._ground_y(g, Vector2(x, mid.y))
		# The island: a curb of concrete, yellow posts at its ends.
		MeshKit.box(st, Vector3(1.3, 0.4, ISLAND_LENGTH), Vector3(x, gy, mid.y), Landmarks.CONCRETE)
		for end: float in [-1.0, 1.0]:
			var post := Vector3(x, gy + 0.2 + 0.55, mid.y + end * (ISLAND_LENGTH / 2.0 - 0.3))
			MeshKit.box(st, Vector3(0.22, 1.1, 0.22), post, YELLOW)
			lm._solid(g, post, Vector3(0.11, 0.55, 0.11))
			# The canopy's posts, stone at their feet.
			var foot := Vector3(x, lm._ground_y(g, Vector2(x, mid.y + end * 3.6)) - 0.3, mid.y + end * 3.6)
			MeshKit.box(st, Vector3(0.5, low - foot.y, 0.5), Vector3(x, (foot.y + low) / 2.0, foot.z), WHITE)
			MeshKit.box(st, Vector3(0.66, 1.4, 0.66), Vector3(x, foot.y + 0.7, foot.z), STONE)
			lm._solid(g, Vector3(x, (foot.y + low) / 2.0, foot.z), Vector3(0.33, (low - foot.y) / 2.0, 0.33))
			# A pump, its screens and its red top to both sides.
			var pump := Vector3(x, gy + 0.2 + 0.95, mid.y + end * 1.9)
			lm._box(st, g, pump - Vector3(0.3, 0.95, 0.55), pump + Vector3(0.3, 0.95, 0.55), WHITE)
			MeshKit.box(st, Vector3(0.64, 0.36, 1.14), pump + Vector3(0, 0.78, 0), RED)
			for side: float in [-1.0, 1.0]:
				var n := Vector3(side, 0, 0)
				var c := pump + n * 0.31 + Vector3(0, 0.2, 0)
				MeshKit.quad(st, c + Vector3(0, -0.17, 0.25 * side), c + Vector3(0, -0.17, -0.25 * side),
					c + Vector3(0, 0.17, -0.25 * side), c + Vector3(0, 0.17, 0.25 * side), n, Landmarks.SIGN_BLACK)
				MeshKit.box(st, Vector3(0.12, 0.3, 0.16), pump + n * 0.36 + Vector3(0, -0.3, 0.3), Landmarks.SIGN_BLACK)
		# The lights in the soffit over the lanes each side of the island; a glow over each.
		for side: float in [-1.0, 1.0]:
			for dz: float in [-3.5, 3.5]:
				var c := Vector3(x + side * 2.2, low - 0.04, mid.y + dz)
				MeshKit.quad(st, c + Vector3(-0.35, 0, -0.7), c + Vector3(-0.35, 0, 0.7), c + Vector3(0.35, 0, 0.7),
					c + Vector3(0.35, 0, -0.7), Vector3.DOWN, Landmarks.LAMP)
			lm._lamp(g, Vector3(x + side * 2.2, low - 0.25, mid.y), "lot")
	# The name on all four sides.
	var at := (low + high) / 2.0 + 0.03
	for n: Vector3 in [Vector3.BACK, Vector3.FORWARD, Vector3.LEFT, Vector3.RIGHT]:
		var out := absf(n.z) * area.size.y / 2.0 + absf(n.x) * area.size.x / 2.0 + 0.02
		_name(g, 125, 0.0085, Vector3(mid.x, at, mid.y) + n * out, n)


## The price sign by the corner, square to E Ave so it reads both ways along it: two posts,
## the red box with the name and the black board of prices under it, lit at night.
func _price_sign(st: SurfaceTool, g: Dictionary, at: Vector2) -> void:
	var y := lm._ground_y(g, at) - 0.3
	for dz: float in [-1.3, 1.3]:
		var post := Vector3(at.x, y + 3.3, at.y + dz)
		MeshKit.box(st, Vector3(0.25, 6.6, 0.25), post, Landmarks.POLE)
		lm._solid(g, post, Vector3(0.125, 3.3, 0.125))
	MeshKit.box(st, Vector3(0.4, 1.4, 3.4), Vector3(at.x, y + 6.0, at.y), RED)
	MeshKit.box(st, Vector3(0.36, 1.7, 3.2), Vector3(at.x, y + 4.4, at.y), Landmarks.SIGN_BLACK)
	for side: float in [-1.0, 1.0]:
		var n := Vector3(side, 0, 0)
		_name(g, 64, 0.0085, Vector3(at.x + side * 0.21, y + 6.03, at.y), n)
		_text(g, "UNLEADED  2.89\nE10  2.79\nDIESEL  3.39", 44, 0.0085, Vector3(at.x + side * 0.19, y + 4.4, at.y), n, PRICES,
			true, null)


## The name in slanted white over a black shadow, lit at night.
func _name(g: Dictionary, font_size: int, pixel: float, pos: Vector3, normal: Vector3) -> void:
	var across := Vector3.UP.cross(normal).normalized()
	_text(g, NAME, font_size, pixel, pos - normal * 0.005 + (across * 0.5 - Vector3.UP * 0.5) * font_size * pixel * 0.08, normal,
		Color(0.04, 0.04, 0.04), true, _font)
	_text(g, NAME, font_size, pixel, pos, normal, Landmarks.LETTERS, true, _font)


func _text(g: Dictionary, text: String, font_size: int, pixel: float, pos: Vector3, normal: Vector3, color: Color,
		lit: bool, font: Font) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = font_size
	label.pixel_size = pixel
	label.outline_size = 0
	label.modulate = color
	if font != null:
		label.font = font
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.line_spacing = -4.0
	label.double_sided = false
	label.shaded = not lit
	label.visibility_range_end = Landmarks.LABEL_RANGE
	label.position = g.at + g.basis * pos
	label.rotation.y = g.basis.get_euler().y + atan2(normal.x, normal.z)
	lm.add_child(label)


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


## A parking stripe on the lot from `a` to `b` (local).
func _stripe(st: SurfaceTool, g: Dictionary, a: Vector2, b: Vector2) -> void:
	var side := Vector2(-(b - a).y, (b - a).x).normalized() * 0.06
	var corners: Array[Vector3] = []
	for p: Vector2 in [a - side, a + side, b + side, b - side]:
		corners.append(Vector3(p.x, lm._ground_y(g, p) + 0.085, p.y))
	MeshKit.quad(st, corners[0], corners[1], corners[2], corners[3], Vector3.UP, STRIPE)
