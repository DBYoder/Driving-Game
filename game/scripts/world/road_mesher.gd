class_name RoadMesher
extends RefCounted
## Builds the road surface along the route, one chunk of samples at a time.
## Paint and surface colors come from road.gdshader using UV.x = meters from centerline,
## so stripes stay crisp at any distance with no extra geometry. UV.y is the station
## (for dashes), UV2 says which way passing is allowed, COLOR.r is 1 on a bridge's
## deck (concrete shoulders, square edges, no foreslope: Bridges adds the rails), COLOR.g
## on a town's main street, and COLOR.b how much of a snowbank there's room for (BANK).

const CHUNK_SAMPLES := 128
const LANE_WIDTH := 3.66  ## 12 ft
const PAVED_HALF_WIDTH := 4.26  ## lane + 2 ft paved shoulder
const GRAVEL_HALF_WIDTH := 6.5
## Rumble strips milled into the pavement: down the middle, this far either side of it,
## and on the paved shoulder, between these offsets (just past the edge line). None on a
## bridge, through a town's curbed main street or across the 4-way. road.gdshader paints
## their grooves STRIP_PITCH apart.
const CENTER_STRIP := 0.22
const EDGE_STRIP := Vector2(LANE_WIDTH + 0.17, LANE_WIDTH + 0.55)
const STRIP_PITCH := 0.3

const DITCH_EDGE := 10.0  ## where the grassy foreslope meets the ditch bottom

## Winter's snowbanks: the plow's windrow along the outside of each shoulder, from BANK.x m
## out, highest at .y (the gravel's edge), gone by .z, BANK_HEIGHT m at its highest
## (road.gdshader lifts the road's own vertices there by ground_snow: the car drives
## through, as through soft snow). COLOR.b says how much of a bank there is: none on a
## bridge, through a town's curbed main street, by the 4-way or across the mouth of a
## street, a driveway, a lot or a landmark's yard, tapering BANK_TAPER m either side.
const BANK := Vector3(5.3, GRAVEL_HALF_WIDTH, 7.7)
const BANK_HEIGHT := 0.65
const BANK_TAPER := 6.0
const MOUTH_ROOM := 3.0  ## m clear past a street's or driveway's edges
const CROSSROAD_ROOM := 25.0  ## ...either side of a crossroad (a speed trap's cruiser parks 15 m past one)

## Cross-section, left to right: [meters from centerline, height above the profile].
## Asphalt, gravel shoulder, then a 1:3.5 grass foreslope down into the ditch (gentle
## enough to drive back out of), ending in a short skirt tucked into the ditch bottom
## that the bake carved into the terrain 1.25 m below the road.
const SECTION := [
	[-DITCH_EDGE - 0.3, -1.5],
	[-DITCH_EDGE, -1.1],
	[-GRAVEL_HALF_WIDTH, -0.08],
	[-PAVED_HALF_WIDTH, 0.0],
	[0.0, 0.04],
	[PAVED_HALF_WIDTH, 0.0],
	[GRAVEL_HALF_WIDTH, -0.08],
	[DITCH_EDGE, -1.1],
	[DITCH_EDGE + 0.3, -1.5],
]
## The same with points for the snowbank's shape from BANK.x to .z, each on the slope it's
## on (the road's built with them when there's snow: `banks`).
const BANKED_SECTION := [
	[-DITCH_EDGE - 0.3, -1.5],
	[-DITCH_EDGE, -1.1],
	[-7.7, -0.4297],
	[-7.1, -0.2549],
	[-GRAVEL_HALF_WIDTH, -0.08],
	[-5.9, -0.0586],
	[-5.3, -0.0371],
	[-PAVED_HALF_WIDTH, 0.0],
	[0.0, 0.04],
	[PAVED_HALF_WIDTH, 0.0],
	[5.3, -0.0371],
	[5.9, -0.0586],
	[GRAVEL_HALF_WIDTH, -0.08],
	[7.1, -0.2549],
	[7.7, -0.4297],
	[DITCH_EDGE, -1.1],
	[DITCH_EDGE + 0.3, -1.5],
]


const DECK_HALF_WIDTH := 7.2
## A bridge's cross-section: the same road, then the deck's square concrete edges (as many
## points as SECTION, so a row of either meets a row of the other)...
const DECK_SECTION := [
	[-DECK_HALF_WIDTH, -1.2],
	[-DECK_HALF_WIDTH, -0.1],
	[-GRAVEL_HALF_WIDTH, -0.08],
	[-PAVED_HALF_WIDTH, 0.0],
	[0.0, 0.04],
	[PAVED_HALF_WIDTH, 0.0],
	[GRAVEL_HALF_WIDTH, -0.08],
	[DECK_HALF_WIDTH, -0.1],
	[DECK_HALF_WIDTH, -1.2],
]
## ...and as many as BANKED_SECTION.
const BANKED_DECK_SECTION := [
	[-DECK_HALF_WIDTH, -1.2],
	[-DECK_HALF_WIDTH, -0.65],
	[-DECK_HALF_WIDTH, -0.1],
	[-6.85, -0.09],
	[-GRAVEL_HALF_WIDTH, -0.08],
	[-5.9, -0.0586],
	[-5.3, -0.0371],
	[-PAVED_HALF_WIDTH, 0.0],
	[0.0, 0.04],
	[PAVED_HALF_WIDTH, 0.0],
	[5.3, -0.0371],
	[5.9, -0.0586],
	[GRAVEL_HALF_WIDTH, -0.08],
	[6.85, -0.09],
	[DECK_HALF_WIDTH, -0.1],
	[DECK_HALF_WIDTH, -0.65],
	[DECK_HALF_WIDTH, -1.2],
]


## Height of the road surface above the profile at a lateral offset (0 outside the section).
static func surface_height(offset: float) -> float:
	for i in SECTION.size() - 1:
		var a: Array = SECTION[i]
		var b: Array = SECTION[i + 1]
		if offset >= a[0] and offset <= b[0]:
			return lerpf(a[1], b[1], (offset - a[0]) / (b[0] - a[0]))
	return 0.0

## Is `lateral` m right of the centerline at `station` on a rumble strip?
static func rumble_strip(r: RouteData, station: float, lateral: float) -> bool:
	var a := absf(lateral)
	if a > EDGE_STRIP.y or (a > CENTER_STRIP and a < EDGE_STRIP.x):
		return false
	return r.deck_at(station).is_empty() and not r.curbed(station) and not r.in_junction(station)

var route: RouteData
var banks := false  ## build the road with the snowbank's points (BANKED_SECTION): WorldStreamer, when there's snow
## Per side (-1 left, 1 right): the stretches with no snowbank, [from, to] stations, in
## order and apart (bank_at)...
var _gaps := {-1: PackedVector2Array(), 1: PackedVector2Array()}
var _gap_starts := {-1: PackedFloat32Array(), 1: PackedFloat32Array()}  ## ...and their starts


func _init(r: RouteData) -> void:
	route = r
	_find_gaps()


## How much of a snowbank there is at `station` on `side` (-1 left, 1 right), 0-1.
func bank_at(station: float, side: int) -> float:
	var gaps: PackedVector2Array = _gaps[side]
	var i: int = (_gap_starts[side] as PackedFloat32Array).bsearch(station)
	var d := INF
	if i > 0:
		d = maxf(station - gaps[i - 1].y, 0.0)
	if i < gaps.size():
		d = minf(d, gaps[i].x - station)
	var peak := route.position_at(station) + route.right_at(station) * side * BANK.y
	if route.in_landmark(peak.x, peak.z) or route.near_junction(peak.x, peak.z):
		return 0.0
	return smoothstep(0.0, BANK_TAPER, d)


func _find_gaps() -> void:
	var gaps := {-1: [], 1: []}
	var both := func(from: float, to: float) -> void:
		gaps[-1].append(Vector2(from, to))
		gaps[1].append(Vector2(from, to))
	for b: Array in route.decks:
		both.call(float(b[0]) - 2.0, float(b[1]) + 2.0)
	for t: Array in route.town_streets:
		if t[2]:
			both.call(float(t[0]), float(t[1]))
	if route.junction_gap.y > 0.0:
		both.call(route.junction_gap.x - 30.0, route.junction_gap.y + 30.0)
	for c: Dictionary in route.crossroads:
		both.call(float(c.station) - CROSSROAD_ROOM, float(c.station) + CROSSROAD_ROOM)
	# Each street's and driveway's mouth: as wide as it is where it meets the road, slanting
	# across it or not.
	for st: Dictionary in route.streets:
		var flat: PackedFloat32Array = st.points
		var n := flat.size() / 5
		if n < 2:
			continue
		for e: int in [0, 1]:
			if not st.joins[e]:
				continue
			var i := 0 if e == 0 else n - 1
			var j := 1 if e == 0 else n - 2
			var end := Vector3(flat[i * 5], 0.0, flat[i * 5 + 4])
			var at := _station_side(end)
			if at.y == 0.0:
				continue
			var away := Vector3(flat[j * 5] - end.x, 0.0, flat[j * 5 + 4] - end.z).normalized()
			var across := absf(away.dot(route.right_at(at.x)))
			var half := float(st.half_width) / maxf(across, 0.35) + MOUTH_ROOM
			gaps[int(at.y)].append(Vector2(at.x - half, at.x + half))
	# Lots up against the road: their frontage.
	for lot: Dictionary in route.lots:
		var outline: Array = lot.outline
		var m := outline.size() / 2
		for k in m:
			var a := Vector2(outline[k * 2], outline[k * 2 + 1])
			var b := Vector2(outline[(k + 1) % m * 2], outline[(k + 1) % m * 2 + 1])
			var steps := maxi(ceili(a.distance_to(b) / 2.0), 1)
			for q in steps:
				var p := a.lerp(b, float(q) / steps)
				if route.terrain.road_distance_smooth(p.x, p.y) > BANK.z + 2.0:
					continue
				var at := _station_side(Vector3(p.x, 0.0, p.y))
				if at.y != 0.0:
					gaps[int(at.y)].append(Vector2(at.x - MOUTH_ROOM, at.x + MOUTH_ROOM))
	for side: int in [-1, 1]:
		var list: Array = gaps[side]
		list.sort_custom(func(p: Vector2, q: Vector2) -> bool: return p.x < q.x)
		var merged := PackedVector2Array()
		for g: Vector2 in list:
			if not merged.is_empty() and g.x <= merged[merged.size() - 1].y:
				var last := merged[merged.size() - 1]
				merged[merged.size() - 1] = Vector2(last.x, maxf(last.y, g.y))
			else:
				merged.append(g)
		_gaps[side] = merged
		var starts := PackedFloat32Array()
		for g in merged:
			starts.append(g.x)
		_gap_starts[side] = starts


## (station, side) of a point near the road: side -1 left of it, 1 right, 0 if it isn't
## near (BANK.z + 3 m) the road at all.
func _station_side(p: Vector3) -> Vector2:
	var hint := route.station_hint(p.x, p.z)
	if hint < 0.0:
		return Vector2.ZERO
	var s := route.nearest_station(p, hint, 300.0)
	var off := p - route.position_at(s)
	off.y = 0.0
	if off.length() > BANK.z + 3.0:
		return Vector2.ZERO
	return Vector2(s, signf(off.dot(route.right_at(s))))


func chunk_count() -> int:
	return ceili(float(route.points.size() - 1) / CHUNK_SAMPLES)


func chunk_center(c: int) -> Vector3:
	var mid := mini((c * CHUNK_SAMPLES) + CHUNK_SAMPLES / 2, route.points.size() - 1)
	return route.points[mid]


## A chunk's mesh, with a row of vertices every `step` route samples (1 up close, more
## for far away). Every step includes the chunk's end rows, so neighbors always meet.
## The Kalona 4-way's stretch is left out (Junction paves it), with rows on its ends.
func build_chunk(c: int, step := 1) -> ArrayMesh:
	var i0 := c * CHUNK_SAMPLES
	var i1 := mini(i0 + CHUNK_SAMPLES, route.points.size() - 1)
	var rows: Array[int] = []
	for i in range(i0, i1, step):
		rows.append(i)
	rows.append(i1)
	var gap := Vector2i(-1, -1)
	if route.junction_gap.y > 0.0:
		gap = Vector2i(roundi(route.junction_gap.x / route.spacing), roundi(route.junction_gap.y / route.spacing))
		for g in [gap.x, gap.y]:
			if g > i0 and g < i1 and not rows.has(g):
				rows.append(g)
		rows.sort()
	var section: Array = BANKED_SECTION if banks else SECTION
	var deck_section: Array = BANKED_DECK_SECTION if banks else DECK_SECTION
	var cols := section.size()
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var lines := PackedVector2Array()  ## UV2: solid center line for (northbound, southbound)
	var decks := PackedColorArray()  ## COLOR.r: on a bridge; COLOR.g: a town's main street
	var indices := PackedInt32Array()
	for i in rows:
		var station := i * route.spacing
		var center := route.points[i]
		var right := route.right_at(station)
		var solid := Vector2(float(route.no_passing(station, 1.0)), float(route.no_passing(station, -1.0)))
		var on_deck := not route.deck_at(station).is_empty()
		var town := 0.0 if on_deck else float(route.curbed(station))
		var bank := [bank_at(station, -1), bank_at(station, 1)] if banks else [0.0, 0.0]
		for s in (deck_section if on_deck else section):
			verts.append(center + right * s[0] + Vector3.UP * s[1])
			uvs.append(Vector2(s[0], station))
			lines.append(solid)
			var b: float = bank[0] if s[0] < 0.0 else (bank[1] if s[0] > 0.0 else 0.0)
			decks.append(Color(1, 0, 0) if on_deck else Color(0, town, b))
	for row in rows.size() - 1:
		if rows[row] >= gap.x and rows[row + 1] <= gap.y:
			continue  # the 4-way's own pavement
		for col in cols - 1:
			var a := row * cols + col
			var b := a + 1
			var c2 := a + cols
			var d := c2 + 1
			# Clockwise seen from above while driving north (+row is forward, +col is right).
			indices.append_array([a, c2, d, a, d, b])

	var mesh := ArrayMesh.new()
	if indices.is_empty():
		return mesh  # (all the 4-way's: nothing of ours)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = lines
	arrays[Mesh.ARRAY_COLOR] = decks
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
