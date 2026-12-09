class_name AirparkLandmark
extends RefCounted
## The Kalona airpark (closed; restored in the game as a grass strip for the crop duster, BACKLOG
## A10), 650 m south of IA 22 and 2 km west of the four-way (data/routes/highway22/landmarks.json):
## - the strip, mown down a run of hay ground (drawn by the terrain: WorldStreamer.set_airstrip),
##   its edges marked every 60 m with half-buried tires painted white, and a row of them across
##   each end;
## - the hangar by its north end, east of it: white steel under a galvanized gable, its door
##   open to the strip, with a gravel apron out to the strip's edge;
## - the windsock on its pole beside the strip, orange and white, in a south wind.
## The map ends 400 m north of the strip and runs 2 km south, so the plane starts at the north
## end and takes off south.
## Built with the Landmarks node's helpers and material in one mesh.

const STEEL := Color(0.90, 0.90, 0.88, 0.0)
const TRIM := Color(0.55, 0.12, 0.10, 0.0)  ## the corners and the eaves: barn red
const GALVANIZED := Color(0.70, 0.72, 0.73, 0.0)
const INSIDE := Color(0.10, 0.10, 0.11, 0.0)  ## the dark inside, through the open door
const GRAVEL := Color(0.56, 0.53, 0.48, 0.0)
const TIRE_WHITE := Color(0.94, 0.94, 0.92, 0.0)
const POLE := Color(0.62, 0.63, 0.64, 0.0)
const SOCK_ORANGE := Color(0.98, 0.42, 0.08, 0.0)
const SOCK_WHITE := Color(0.95, 0.95, 0.92, 0.0)
const MARK_EVERY := 60.0  ## m between the edge markers
const EAVE := 5.0
const RIDGE := 6.8
const DOOR_HIGH := 4.2  ## the door's opening (an 11 m wingspan through it)
const DOOR_WIDE := 12.0
const SOCK_POLE := 6.0
const SOCK_LENGTH := 2.8
const SOCK_DROOP := 0.18  ## rad: a breeze, not a gale
const START_IN := 15.0  ## m in from the strip's start end (north), where the plane starts

var lm: Landmarks


func _init(landmarks: Landmarks) -> void:
	lm = landmarks


func build(l: Dictionary) -> void:
	var origin := Vector3(float(l.x), 0.0, float(l.z))
	var ends: Array = l.strip
	var a := Vector2(float(ends[0]), float(ends[1]))
	var b := Vector2(float(ends[2]), float(ends[3]))
	var half := float(l.width) / 2.0
	var hangar := Rect2(float(l.hangar[0]) - origin.x, float(l.hangar[1]) - origin.z,
		float(l.hangar[2]) - float(l.hangar[0]), float(l.hangar[3]) - float(l.hangar[1]))
	var g := lm._group(origin, hangar)
	var st: SurfaceTool = g.st
	var local := func(p: Vector2) -> Vector2: return p - Vector2(origin.x, origin.z)
	_markers(st, g, local.call(a), local.call(b), half)
	var strip_edge: float = (local.call(a) as Vector2).x + half
	_slab(st, g, Rect2(strip_edge, hangar.position.y + 2.0, hangar.position.x - strip_edge, hangar.size.y - 4.0), GRAVEL, 0.04)
	_hangar(st, g, hangar)
	var sock: Vector2 = local.call(Vector2(float(l.windsock[0]), float(l.windsock[1])))
	_windsock(st, g, sock, Vector2(0.35, -1.0).normalized())
	lm._finish(g)
	var dir := (b - a).normalized()
	var start := a + dir * START_IN
	var ground_at := func(p: Vector2) -> float:
		var h := lm.route.terrain.height_at(p.x, p.y)
		return 0.0 if is_nan(h) else h
	lm.airpark = {
		"a": Vector3(a.x, ground_at.call(a), a.y),
		"b": Vector3(b.x, ground_at.call(b), b.y),
		"half_width": half,
		"start": Transform3D(Basis.looking_at(Vector3(dir.x, 0.0, dir.y), Vector3.UP), Vector3(start.x, ground_at.call(start), start.y)),
		"hangar": Rect2(hangar.position + Vector2(origin.x, origin.z), hangar.size),
	}


## Half-buried tires, painted white, down both edges and in a row across each end.
func _markers(st: SurfaceTool, g: Dictionary, a: Vector2, b: Vector2, half: float) -> void:
	var length := a.distance_to(b)
	var along := (b - a) / length
	var across := Vector2(-along.y, along.x)
	var spots: Array[Vector2] = []
	var n := floori(length / MARK_EVERY)
	for i in n + 1:
		var at := a + along * (length * i / n)
		for side: float in [-1.0, 1.0]:
			spots.append(at + across * side * (half + 0.6))
	for end: Vector2 in [a, b]:
		for k: float in [-0.5, -0.17, 0.17, 0.5]:
			spots.append(end + across * k * half * 1.6)
	for p: Vector2 in spots:
		MeshKit.cylinder(st, 0.38, 0.24, Vector3(p.x, lm._ground_y(g, p) + 0.12, p.y), TIRE_WHITE, TIRE_WHITE, 10,
			Vector3(across.x, 0.0, across.y))


## The hangar over `r` (local): white steel, red trim, a galvanized gable running north-south, its
## door open in the west wall.
func _hangar(st: SurfaceTool, g: Dictionary, r: Rect2) -> void:
	var fl := _floor(g, r)
	var x0 := r.position.x
	var x1 := r.end.x
	var z0 := r.position.y
	var z1 := r.end.y
	var mid := (z0 + z1) / 2.0
	lm._box(st, g, Vector3(x0, fl - 1.0, z0), Vector3(x1, fl + EAVE, z1), STEEL)
	for corner: Vector2 in [Vector2(x0, z0), Vector2(x0, z1), Vector2(x1, z0), Vector2(x1, z1)]:
		MeshKit.box(st, Vector3(0.22, EAVE, 0.22), Vector3(corner.x, fl + EAVE / 2.0, corner.y), TRIM)
	lm._gable_z(st, x0, x1, z0, z1, fl + EAVE, fl + RIDGE, 0.35, 0.3, GALVANIZED, STEEL)
	# The door, open: the dark inside, framed in red.
	MeshKit.quad(st, Vector3(x0 - 0.03, fl, mid - DOOR_WIDE / 2.0), Vector3(x0 - 0.03, fl, mid + DOOR_WIDE / 2.0),
		Vector3(x0 - 0.03, fl + DOOR_HIGH, mid + DOOR_WIDE / 2.0), Vector3(x0 - 0.03, fl + DOOR_HIGH, mid - DOOR_WIDE / 2.0),
		Vector3.LEFT, INSIDE)
	MeshKit.box(st, Vector3(0.12, 0.25, DOOR_WIDE + 0.5), Vector3(x0 - 0.06, fl + DOOR_HIGH + 0.12, mid), TRIM)
	for side: float in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.12, DOOR_HIGH, 0.25), Vector3(x0 - 0.06, fl + DOOR_HIGH / 2.0, mid + side * (DOOR_WIDE / 2.0 + 0.12)), TRIM)


## The windsock at `at` (local), on its galvanized pole, blowing `toward` (flat).
func _windsock(st: SurfaceTool, g: Dictionary, at: Vector2, toward: Vector2) -> void:
	var base := Vector3(at.x, lm._ground_y(g, at), at.y)
	MeshKit.cylinder(st, 0.06, SOCK_POLE, base + Vector3.UP * SOCK_POLE / 2.0, POLE, POLE, 6, Vector3.UP)
	var top := base + Vector3.UP * (SOCK_POLE - 0.3)
	var dir := Vector3(toward.x, -sin(SOCK_DROOP), toward.y).normalized()
	MeshKit.cylinder(st, 0.36, 0.06, top, POLE, POLE, 12, dir)  # (the ring it hangs from)
	var bands := 5
	for i in bands:
		var r0 := lerpf(0.36, 0.18, float(i) / bands)
		var r1 := lerpf(0.36, 0.18, float(i + 1) / bands)
		_frustum(st, top + dir * SOCK_LENGTH * i / bands, top + dir * SOCK_LENGTH * (i + 1) / bands, r0, r1,
			SOCK_ORANGE if i % 2 == 0 else SOCK_WHITE)


## A cone's slice from `p0` (radius r0) to `p1` (r1), open at the ends, its outside out.
static func _frustum(st: SurfaceTool, p0: Vector3, p1: Vector3, r0: float, r1: float, color: Color) -> void:
	var axis := (p1 - p0).normalized()
	var u := axis.cross(Vector3.UP).normalized()
	var v := u.cross(axis)
	var sides := 12
	for k in sides:
		var a0 := TAU * k / sides
		var a1 := TAU * (k + 1) / sides
		var d0 := u * cos(a0) + v * sin(a0)
		var d1 := u * cos(a1) + v * sin(a1)
		MeshKit.quad(st, p0 + d0 * r0, p0 + d1 * r0, p1 + d1 * r1, p1 + d0 * r1, (d0 + d1).normalized(), color)


## A gravel (or any) ground cover over `area` (local), laid on the ground `lift` m up.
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


## The highest ground under `r` (local y), every 2 m: a floor there is never under it.
func _floor(g: Dictionary, r: Rect2) -> float:
	var top := -INF
	for i in ceili(r.size.x / 2.0) + 1:
		for j in ceili(r.size.y / 2.0) + 1:
			top = maxf(top, lm._ground_y(g, Vector2(minf(r.position.x + i * 2.0, r.end.x), minf(r.position.y + j * 2.0, r.end.y))))
	return top
