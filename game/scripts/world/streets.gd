class_name Streets
extends RefCounted
## The side roads and town streets (tools/bake_streets.py): ribbons laid just above the
## ground, built in square cells so the WorldStreamer can load the ones near the car.
##
## Each street point comes with the surface height at its left edge, middle and right
## edge (left/right as you go along the points). Past each edge a grass skirt slopes down
## under the ground, so where a street crosses IA 1's ditch on a fill, or the ground falls
## away, the fill shows instead of a gap. Where a street meets IA 1 its end is cut along
## the edge of IA 1's pavement.
##
## Mesh attributes: UV.x = meters from the street's middle (negative = left), UV.y =
## meters along it, UV2.x = kind (0 paved, 1 gravel, 2 lane; 0.25 a paved street in town,
## with a concrete gutter; 3 a sidewalk), UV2.y = its half width.
##
## A paved street in town has a sidewalk along each side past a strip of grass, laid on the
## ground in the same surface as the street, stopping short of other streets and driveways,
## buildings and IA 1: where, the bake works out (RouteData.walks, tools/bake_lidar.py
## sidewalks), so building a cell as it streams in does nothing but lay them.

const CELL := 256.0
const CELL_HALF_DIAGONAL := 181.0
const KINDS := ["paved", "gravel", "lane"]
const SKIRT_OUT := 3.0  ## the skirt reaches this far past the edge...
const SKIRT_DROP := 1.4  ## ...and this far down
const IA1_EDGE := 4.3  ## where a street meeting IA 1 starts (IA 1's pavement is 4.26 m)
const PARKWAY := 2.0  ## m of grass between a town street's edge and its sidewalk...
const WALK := 1.5  ## ...the sidewalk this wide...
const WALK_UP := 0.06  ## ...just over the ground...
const WALK_EVERY := 2  ## ...with a row every this many of the street's points (they're 3 m apart)
const CURBED := 0.25
const SIDEWALK := 3.0

var route: RouteData
var streets: Array = []  ## Dictionaries: name, kind, half_width, joins, points (5 floats each)
var cells: Array[Vector2i] = []
var _runs := {}  ## cell -> [[street index, first point, last point], ...]
var _boxes := {}  ## cell -> a Rect2 per run (as _runs), its points and its half width round them
var _reach := 0.0  ## the widest street's half width: how far one reaches over a cell's border
var _along: Array[PackedFloat32Array] = []  ## per street: meters along it at each point
var _in_town: Array[bool] = []  ## per street: paved, in a town (curbs and sidewalks: RouteData.walks)


func _init(r: RouteData) -> void:
	route = r
	streets = r.streets
	for s in streets.size():
		_in_town.append(r.walks.has(s))
		_reach = maxf(_reach, float(streets[s].half_width))
		var flat: PackedFloat32Array = streets[s].points
		var n := flat.size() / 5
		var along := PackedFloat32Array([0.0])
		for i in range(1, n):
			along.append(along[i - 1] + _point(flat, i).distance_to(_point(flat, i - 1)))
		_along.append(along)
		var start := 0
		var cell := _cell_of(flat, 0)
		for i in range(1, n):
			var c := _cell_of(flat, i)
			if c != cell or i == n - 1:
				_add_run(cell, [s, start, i])  # shares point i with the next run, so they meet
				start = i
				cell = c
	for c: Vector2i in _runs:
		cells.append(c)
		var boxes: Array[Rect2] = []
		for run: Array in _runs[c]:
			var flat: PackedFloat32Array = streets[run[0]].points
			var box := Rect2(flat[run[1] * 5], flat[run[1] * 5 + 4], 0.0, 0.0)
			for i in range(run[1] + 1, run[2] + 1):
				box = box.expand(Vector2(flat[i * 5], flat[i * 5 + 4]))
			boxes.append(box.grow(float(streets[run[0]].half_width)))
		_boxes[c] = boxes


func cell_count() -> int:
	return cells.size()


func cell_center(i: int) -> Vector3:
	return Vector3((cells[i].x + 0.5) * CELL, 0.0, (cells[i].y + 0.5) * CELL)


## A cell's mesh: a surface for the paved streets and one for the gravel roads and lanes
## (named "asphalt" and "gravel"; a cell without one kind has only the other).
func build_cell(i: int) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for group: Array in [["paved"], ["gravel", "lane"]]:
		var verts := PackedVector3Array()
		var uvs := PackedVector2Array()
		var uv2s := PackedVector2Array()
		var indices := PackedInt32Array()
		for run: Array in _runs[cells[i]]:
			var street: Dictionary = streets[run[0]]
			if street.kind in group:
				_add_ribbon(run[0], run[1], run[2], verts, uvs, uv2s, indices)
				if _in_town[run[0]]:
					_add_walks(run[0], run[1], run[2], verts, uvs, uv2s, indices)
		if indices.is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_TEX_UV2] = uv2s
		arrays[Mesh.ARRAY_INDEX] = indices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_name(mesh.get_surface_count() - 1, "asphalt" if group[0] == "paved" else "gravel")
	return mesh


## The street (if any) whose surface is under (x, z): {"name", "kind"} or {}.
func street_at(x: float, z: float) -> Dictionary:
	var c := Vector2i(floori(x / CELL), floori(z / CELL))
	var found := _street_in_cell(c, x, z)
	if not found.is_empty():
		return found
	# A street's runs are filed under the cells its points are in, so one just across a
	# cell's border, with its edge reaching over it, is filed under the next cell.
	var in_x := x - c.x * CELL
	var in_z := z - c.y * CELL
	var dxs: Array[int] = [0]
	var dzs: Array[int] = [0]
	if in_x < _reach:
		dxs.append(-1)
	elif CELL - in_x < _reach:
		dxs.append(1)
	if in_z < _reach:
		dzs.append(-1)
	elif CELL - in_z < _reach:
		dzs.append(1)
	for dx in dxs:
		for dz in dzs:
			if dx != 0 or dz != 0:
				found = _street_in_cell(Vector2i(c.x + dx, c.y + dz), x, z)
				if not found.is_empty():
					return found
	return {}


func _street_in_cell(c: Vector2i, x: float, z: float) -> Dictionary:
	if not _runs.has(c):
		return {}
	var at := Vector2(x, z)
	var boxes: Array[Rect2] = _boxes[c]
	for r in boxes.size():
		if not boxes[r].has_point(at):
			continue  # (nowhere near this run)
		var run: Array = _runs[c][r]
		var street: Dictionary = streets[run[0]]
		var flat: PackedFloat32Array = street.points
		for i in range(run[1], run[2]):
			var a := Vector2(flat[i * 5], flat[i * 5 + 4])
			var b := Vector2(flat[i * 5 + 5], flat[i * 5 + 9])
			var p := Geometry2D.get_closest_point_to_segment(Vector2(x, z), a, b)
			if p.distance_to(Vector2(x, z)) <= float(street.half_width):
				return {"name": street.name, "kind": street.kind}
	return {}


func _cell_of(flat: PackedFloat32Array, i: int) -> Vector2i:
	return Vector2i(floori(flat[i * 5] / CELL), floori(flat[i * 5 + 4] / CELL))


func _add_run(cell: Vector2i, run: Array) -> void:
	if not _runs.has(cell):
		_runs[cell] = []
	_runs[cell].append(run)


func _add_ribbon(index: int, i0: int, i1: int, verts: PackedVector3Array, uvs: PackedVector2Array,
		uv2s: PackedVector2Array, indices: PackedInt32Array) -> void:
	var street: Dictionary = streets[index]
	var flat: PackedFloat32Array = street.points
	var n := flat.size() / 5
	var hw: float = street.half_width
	var kind := CURBED if _in_town[index] else float(KINDS.find(street.kind))
	var offsets := PackedFloat32Array([-hw - SKIRT_OUT, -hw, 0.0, hw, hw + SKIRT_OUT])
	var cols := offsets.size()
	var first := verts.size()
	for i in range(i0, i1 + 1):
		var p := _point(flat, i)
		var fwd := (_point(flat, mini(i + 1, n - 1)) - _point(flat, maxi(i - 1, 0)))
		fwd = Vector3(fwd.x, 0.0, fwd.z).normalized()
		var right := Vector3(-fwd.z, 0.0, fwd.x)
		var left_y := flat[i * 5 + 1]
		var mid_y := flat[i * 5 + 2]
		var right_y := flat[i * 5 + 3]
		var heights := PackedFloat32Array([left_y - SKIRT_DROP, left_y, mid_y, right_y, right_y - SKIRT_DROP])
		var joined: bool = (i == 0 and street.joins[0]) or (i == n - 1 and street.joins[1])
		for k in cols:
			var v := Vector3(p.x, heights[k], p.z) + right * offsets[k]
			if joined:
				v = _onto_ia1_edge(v, fwd)
			verts.append(v)
			uvs.append(Vector2(offsets[k], _along[index][i]))
			uv2s.append(Vector2(kind, hw))
	for row in i1 - i0:
		for k in cols - 1:
			var a := first + row * cols + k
			var b := a + cols
			indices.append_array([a, b + 1, a + 1, a, b, b + 1])


## A town street's sidewalks, both sides, over its points i0 to i1: a strip WALK wide,
## PARKWAY past its edge, on the ground, a row every WALK_EVERY points (and at the run's
## ends, so the next run's meet them), where the bake found room (RouteData.walks).
func _add_walks(index: int, i0: int, i1: int, verts: PackedVector3Array, uvs: PackedVector2Array,
		uv2s: PackedVector2Array, indices: PackedInt32Array) -> void:
	var street: Dictionary = streets[index]
	var flat: PackedFloat32Array = street.points
	var n := flat.size() / 5
	var hw: float = street.half_width
	var rows: Array[int] = []
	for i in range(i0, i1 + 1):
		if i == i0 or i == i1 or i % WALK_EVERY == 0:
			rows.append(i)
	var room: Array = route.walks[index]
	for side: float in [-1.0, 1.0]:
		var flags: String = room[0 if side < 0.0 else 1]
		var prev := -1  # the vertex index of the last good row's inner edge
		for i in rows:
			var p := _point(flat, i)
			var fwd := (_point(flat, mini(i + 1, n - 1)) - _point(flat, maxi(i - 1, 0)))
			fwd = Vector3(fwd.x, 0.0, fwd.z).normalized()
			var right := Vector3(-fwd.z, 0.0, fwd.x) * side
			var inner := p + right * (hw + PARKWAY)
			var outer := inner + right * WALK
			var hi := route.terrain.height_at(inner.x, inner.z)
			var ho := route.terrain.height_at(outer.x, outer.z)
			if flags[i] != "1" or is_nan(hi) or is_nan(ho):
				prev = -1
				continue
			var first := verts.size()
			verts.append(Vector3(inner.x, hi + WALK_UP, inner.z))
			verts.append(Vector3(outer.x, ho + WALK_UP, outer.z))
			for edge: float in [-WALK / 2.0, WALK / 2.0]:
				uvs.append(Vector2(edge * side, _along[index][i]))
				uv2s.append(Vector2(SIDEWALK, WALK / 2.0))
			if prev >= 0:
				# (wound like the street's, its front face up: flipped on the left side)
				if side > 0.0:
					indices.append_array([prev, first + 1, prev + 1, prev, first, first + 1])
				else:
					indices.append_array([prev, prev + 1, first + 1, prev, first + 1, first])
			prev = first


func _point(flat: PackedFloat32Array, i: int) -> Vector3:
	return Vector3(flat[i * 5], flat[i * 5 + 2], flat[i * 5 + 4])


## Slide an end-row vertex along the street until it's on the edge of IA 1's pavement
## (on its own side), so the end follows IA 1 instead of cutting square across it.
func _onto_ia1_edge(v: Vector3, fwd: Vector3) -> Vector3:
	var s := route.nearest_station(v, route.station_hint(v.x, v.z))
	var c := route.position_at(s)
	var right := route.right_at(s)
	var lateral := (v - c).dot(right)
	var rate := fwd.dot(right)  ## how fast the lateral offset changes along the street
	if absf(rate) < 0.2:
		return v  # running alongside: leave it be
	var t := (signf(lateral) * IA1_EDGE - lateral) / rate
	return v + fwd * clampf(t, -6.0, 6.0)
