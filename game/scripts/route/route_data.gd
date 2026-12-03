class_name RouteData
extends RefCounted
## A baked route (see tools/bake_route.py): a centerline sampled every `spacing` meters,
## plus the crossroads, bridges and terrain along it. Each route has its own folder,
## data/routes/<id>/ (Routes lists them).
##
## Distances along the road are "stations" in meters from the first sample.
## World axes: x = east, y = up, z = south (so driving north is -z).

const MILE_M := 1609.344
const RAILED_BRIDGE_M := 3.0  ## a bridge standing this high has a deck and guardrails (tools/config.py)
const RAIL_APPROACH_M := 25.0  ## the guardrails run on this far past each end of the deck
const LANE := 1.83  ## the middle of a lane, off the centerline, on a two-lane road
const TALL_BARN_M := 14.0  ## see tidy_kind()
const CONCRETE_BINS_RATIO := 1.4  ## a co-op's bin this many times as tall as it's long...
const CONCRETE_BINS_SIDE := 12.0  ## ...and at least this wide is its slip-formed concrete bins (tidy_kind())
const JUNCTION_CLEAR := 3.0  ## nothing roadside stands this close to the 4-way's pavement
const ROAD_END_M := 25.0  ## a road that runs on past the finish is closed this far short of its end
const BUILDING_CELL := 32.0  ## near_building()'s grid
const BUILDING_REACH := 4.0  ## the farthest near_building() looks past a footprint

var id := Routes.DEFAULT  ## which route (one of Routes.IDS)
var info: Dictionary  ## what the game knows about it besides the data (Routes.INFO)
var title: String
var spacing: float
var length: float
var start_station: float
var finish_station: float
## Where a road that runs on past the finish (into town) ends: a ROAD CLOSED barricade
## (Landmarks) that traffic stops for and the tow truck stays this side of. The road's
## own end (length) if it stops at the finish.
var road_end: float
var points := PackedVector3Array()
var crossroads: Array = []  ## Dictionaries: station, name, route, kind, side
## Where the road crosses a dip on a fill: [from, to, height, open]. `height` is the deck
## over the ground at the deepest; from RAILED_BRIDGE_M up it's a real bridge (decks),
## lower a culvert. `open` (1): a creek runs under it and the ground there is the real
## ground; 0: a road does (US 218 under IA 1), and the fill's left in.
var bridges: Array = []
var decks: Array = []  ## the real bridges (bridges at least RAILED_BRIDGE_M up)
var terrain: TerrainTiles
var horizon: HorizonTerrain
## Real buildings from the lidar (tools/bake_lidar.py): Dictionaries with x, z, length,
## width, yaw, height, kind ("house", "barn", "shed", "bin", "elevator"). Empty if not baked.
var buildings: Array = []
## Real trees from the lidar: 5 floats each (x, z, height, crown radius, conifer 0/1).
var trees := PackedFloat32Array()
var _tree_cells := {}  ## cell (x * 4096 + z) -> Array of tree indices: built the first time trees_near is asked
## Named creeks, city limits and the county line (tools/bake_places.py).
var places := {"creeks": [], "cities": [], "counties": []}
## Side roads and town streets (tools/bake_streets.py): Dictionaries with name, kind
## ("paved", "gravel", "lane"), half_width, joins ([start, end] meet the highway) and points
## (PackedFloat32Array, 5 per point: x, left edge y, middle y, right edge y, z).
var streets: Array = []
## Where the town streets' sidewalks go (walks.json, tools/bake_lidar.py sidewalks): street
## index -> [left, right], a "1" or "0" per point. Empty if not baked.
var walks := {}
## The towns' side streets' lights (walks.json "lights", tools/bake_lidar.py street_lights):
## [x, z, the arm's yaw] each. Empty if not baked.
var street_lights: Array = []
## Parking lots and paved yards in town (tools/bake_lots.py): Dictionaries with outline
## (x, z, ...) and color (0-255). Empty if not baked.
var lots: Array = []
## Stretches that are a town's main street (landmarks.json, id "town_street"): [from, to,
## curbs, lights]: a parking lane and a concrete gutter where the gravel shoulders would
## be, and street lights.
var town_streets: Array = []
## Hand-built landmarks (the route's landmarks.json, built by Landmarks): Dictionaries with
## id, name, x, z and the `clear` rectangles their own buildings fill.
var landmarks: Array = []
## Their `clear` rectangles, each [center: Vector2, half extents: Vector2, yaw]: written
## [x0, z0, x1, z1] square to the compass, or [x, z, half_x, half_z, yaw] turned with the
## building (yaw like rotation.y).
var landmark_boxes: Array = []
## The Kalona 4-way stop where both runs start, laid out like the real one (the route's
## junction.json, from tools/junction.py; Junction builds it). Its pavement replaces the
## road between junction_gap's stations. Empty if not baked.
var junction := {}
var junction_gap := Vector2(-1.0, -1.0)
var _junction_outline := PackedVector2Array()  ## the edge of its pavement
var _junction_near := PackedVector2Array()  ## ...and JUNCTION_CLEAR m out from it
var _junction_box := Rect2()  ## round the second
var _building_cells := {}  ## Vector2i -> indices of the buildings reaching it (near_building)
var _no_pass_north := PackedByteArray()  ## per sample: 1 = solid line for northbound
var _no_pass_south := PackedByteArray()
## The way back (Routes "reversed"): the baked route, stations running the other way
## (reversed_as). "Northbound" is our way either way.
var reversed := false
var _way_out: RouteData  ## the baked route it's the way back along (null: this is it)


## A route by its id (Routes.IDS): its baked data, the other way along it for a way back.
static func load_route(route_id: String) -> RouteData:
	var r := load_from(Routes.dir(route_id))
	if r == null or not bool(Routes.info(route_id).get("reversed", false)):
		return r
	return r.reversed_as(route_id)


static func load_from(dir: String) -> RouteData:
	var text := FileAccess.get_file_as_string(dir.path_join("route.json"))
	var d = JSON.parse_string(text)
	if typeof(d) != TYPE_DICTIONARY:
		push_error("could not read %s/route.json" % dir)
		return null

	var r := RouteData.new()
	r.id = dir.trim_suffix("/").get_file()
	r.info = Routes.info(r.id)
	r.title = d.name
	r.spacing = d.spacing_m
	r.start_station = d.start_station
	r.finish_station = d.finish_station
	r.crossroads = d.crossroads
	r.bridges = d.bridges
	r.decks = r.bridges.filter(func(b: Array) -> bool: return b.size() >= 4 and float(b[2]) >= RAILED_BRIDGE_M)

	var flat: Array = d.points
	r.points.resize(flat.size() / 3)
	for i in r.points.size():
		r.points[i] = Vector3(flat[i * 3], flat[i * 3 + 1], flat[i * 3 + 2])
	r.length = (r.points.size() - 1) * r.spacing
	r.road_end = r.length - ROAD_END_M if r.length - r.finish_station > 200.0 else r.length

	r._no_pass_north = r._flags(d.no_passing.northbound)
	r._no_pass_south = r._flags(d.no_passing.southbound)
	r.terrain = TerrainTiles.load_from(dir, d.terrain)
	r.horizon = HorizonTerrain.load_from(dir, d.horizon)
	if r.terrain == null or r.horizon == null:
		return null
	var structures = _optional_json(dir.path_join("structures.json"))
	if typeof(structures) == TYPE_DICTIONARY:
		r.buildings = structures.buildings
		for b: Dictionary in r.buildings:
			b.kind = tidy_kind(b)
	if FileAccess.file_exists(dir.path_join("trees.bin")):
		r.trees = FileAccess.get_file_as_bytes(dir.path_join("trees.bin")).to_float32_array()
	var places = _optional_json(dir.path_join("places.json"))
	if typeof(places) == TYPE_DICTIONARY:
		r.places = places
	var streets = _optional_json(dir.path_join("streets.json"))
	if typeof(streets) == TYPE_DICTIONARY:
		for st: Dictionary in streets.streets:
			st.points = PackedFloat32Array(st.points)
			r.streets.append(st)
	var walks = _optional_json(dir.path_join("walks.json"))
	if typeof(walks) == TYPE_DICTIONARY:
		for k: String in walks.walks:
			r.walks[int(k)] = walks.walks[k]
		r.street_lights = walks.get("lights", [])
	var lots = _optional_json(dir.path_join("lots.json"))
	if typeof(lots) == TYPE_DICTIONARY:
		r.lots = lots.lots
	var landmarks = _optional_json(dir.path_join("landmarks.json"))
	if typeof(landmarks) == TYPE_DICTIONARY:
		r.landmarks = landmarks.landmarks
		for l: Dictionary in r.landmarks:
			if l.id == "town_street":
				r.town_streets.append([float(l.from), float(l.to), bool(l.get("curbs", false)), bool(l.get("lights", false))])
			for c: Array in l.get("clear", []):
				if c.size() == 5:
					r.landmark_boxes.append([Vector2(c[0], c[1]), Vector2(c[2], c[3]), float(c[4])])
				else:
					r.landmark_boxes.append([Vector2(c[0] + c[2], c[1] + c[3]) / 2.0, Vector2(c[2] - c[0], c[3] - c[1]) / 2.0, 0.0])
		r._clear_for_landmarks()
	var junction = _optional_json(dir.path_join("junction.json"))
	if typeof(junction) == TYPE_DICTIONARY:
		r._set_junction(junction)
	return r


## The way back along this route, as route `route_id`: the same road and world, the
## stations running the other way (s -> length - s), so it starts at the far end and left
## is right. What's placed by station (the road, crossroads, bridges, passing zones, town
## streets, creeks, city limits and the county line, the 4-way's gap) is turned round;
## what's placed in the world (the ground, buildings, trees, streets, lots, landmarks, the
## 4-way itself) is shared as it is.
func reversed_as(route_id: String) -> RouteData:
	var r := RouteData.new()
	var L := length
	r.id = route_id
	r.info = Routes.info(route_id)
	r.title = title
	r.spacing = spacing
	r.length = length
	r.reversed = true
	r._way_out = self
	# Its start is past the middle of the far intersection, its finish at the 4-way's stop
	# line coming the other way.
	var kalona_middle := start_station + float(info.start_stop_line)
	var far_middle := finish_station + float(info.finish_stop_line)
	r.start_station = L - far_middle - float(r.info.start_stop_line)
	r.finish_station = L - kalona_middle - float(r.info.finish_stop_line)
	r.road_end = L - ROAD_END_M if L - r.finish_station > 200.0 else L
	r.points = points.duplicate()
	r.points.reverse()
	r.crossroads = crossroads.map(func(c: Dictionary) -> Dictionary:
		var m := c.duplicate()
		m.station = L - float(c.station)
		m.side = {"left": "right", "right": "left"}.get(c.get("side", ""), c.get("side", ""))
		return m)
	r.crossroads.reverse()
	r.bridges = bridges.map(func(b: Array) -> Array:
		var m := b.duplicate()
		m[0] = L - float(b[1])
		m[1] = L - float(b[0])
		return m)
	r.bridges.reverse()
	r.decks = r.bridges.filter(func(b: Array) -> bool: return b.size() >= 4 and float(b[2]) >= RAILED_BRIDGE_M)
	r._no_pass_north = _no_pass_south.duplicate()  # (theirs is ours now)
	r._no_pass_north.reverse()
	r._no_pass_south = _no_pass_north.duplicate()
	r._no_pass_south.reverse()
	r.terrain = terrain
	r.horizon = horizon
	r.buildings = buildings
	r.trees = trees
	r.places = places.duplicate()
	r.places.creeks = _mirrored(places.get("creeks", []), func(m: Dictionary, _c: Dictionary): pass)
	r.places.cities = _mirrored(places.get("cities", []), func(m: Dictionary, c: Dictionary): m.entering = not bool(c.entering))
	r.places.counties = _mirrored(places.get("counties", []), func(m: Dictionary, c: Dictionary):
		m.entering = c.leaving
		m.leaving = c.entering)
	r.streets = streets
	r.lots = lots
	r.landmarks = landmarks.map(func(l: Dictionary) -> Dictionary:
		if l.id != "town_street":
			return l
		var m := l.duplicate()
		m.from = L - float(l.to)
		m.to = L - float(l.from)
		return m)
	for t: Array in town_streets:
		r.town_streets.append([L - float(t[1]), L - float(t[0]), t[2], t[3]])
	r.landmark_boxes = landmark_boxes
	r.junction = junction
	if junction_gap.y > 0.0:
		r.junction_gap = Vector2(L - junction_gap.y, L - junction_gap.x)
	r._junction_outline = _junction_outline
	r._junction_near = _junction_near
	r._junction_box = _junction_box
	r._building_cells = _building_cells
	return r


## The baked route this is the way back along, or itself: for what's built by walking
## the road (the power line, a main street's lights), so they stand where they do going
## the other way.
func way_out() -> RouteData:
	return _way_out if _way_out else self


## A copy of a list of things at stations, each mirrored (and `turn` called on the copy
## and the original to turn it round), in the new order.
func _mirrored(list: Array, turn: Callable) -> Array:
	var out := list.map(func(c: Dictionary) -> Dictionary:
		var m := c.duplicate()
		m.station = length - float(c.station)
		turn.call(m, c)
		return m)
	out.reverse()
	return out


func _set_junction(j: Dictionary) -> void:
	junction = j
	junction_gap = Vector2(j.gap[0], j.gap[1])
	var flat: Array = j.outline
	for i in flat.size() / 2:
		_junction_outline.append(Vector2(flat[i * 2], flat[i * 2 + 1]))
	var grown := Geometry2D.offset_polygon(_junction_outline, JUNCTION_CLEAR)
	_junction_near = grown[0] if not grown.is_empty() else _junction_outline
	_junction_box = Rect2(_junction_near[0], Vector2.ZERO)
	for v in _junction_near:
		_junction_box = _junction_box.expand(v)
	# The ground under its pavement, pulled down so it can't poke through.
	var per_tile := terrain.grid * terrain.grid
	for c: Array in j.terrain:
		terrain.heights[int(c[0]) * per_tile + int(c[1])] = float(c[2])
	# The lidar's buildings and trees out on it (a light pole or a tree in a turning lane).
	buildings = buildings.filter(func(b: Dictionary): return not near_junction(b.x, b.z))
	var kept := PackedFloat32Array()
	for i in trees.size() / 5:
		if not near_junction(trees[i * 5], trees[i * 5 + 1]):
			kept.append_array(trees.slice(i * 5, i * 5 + 5))
	trees = kept


## Is (x, z) on the 4-way's pavement?
func on_junction(x: float, z: float) -> bool:
	var p := Vector2(x, z)
	return _junction_box.has_point(p) and Geometry2D.is_point_in_polygon(p, _junction_outline)


## Is (x, z) on the 4-way's pavement or within JUNCTION_CLEAR m of it?
func near_junction(x: float, z: float) -> bool:
	var p := Vector2(x, z)
	return _junction_box.has_point(p) and Geometry2D.is_point_in_polygon(p, _junction_near)


## Curbs and gutters here (a town's main street), not gravel shoulders.
func curbed(station: float) -> bool:
	for t: Array in town_streets:
		if t[2] and station >= t[0] and station <= t[1]:
			return true
	return false


## Is the road at `station` the 4-way's (left out of the road mesh)?
func in_junction(station: float) -> bool:
	return station > junction_gap.x and station < junction_gap.y


## The middle of the right-hand lane at a station, off the centerline: LANE, but through
## the 4-way IA 1's lanes shift out for its left-turn lanes.
func lane_offset(station: float) -> float:
	if not in_junction(station):
		return LANE
	if _way_out:
		return _way_out.lane_offset(length - station)  # (its lanes shift out both ways alike)
	var lanes: Array = junction.lanes
	var f := clampf((station - junction_gap.x) / float(junction.lane_step), 0.0, lanes.size() - 1.0)
	var i := mini(int(f), lanes.size() - 2)
	return lerpf(float(lanes[i]), float(lanes[i + 1]), f - i)


## The real bridge whose deck `station` is on (with `margin` m more at each end), or [].
func deck_at(station: float, margin := 0.0) -> Array:
	for b: Array in decks:
		if station >= float(b[0]) - margin and station <= float(b[1]) + margin:
			return b
	return []


## Is (x, z) where a landmark stands (inside one of its `clear` rectangles)?
func in_landmark(x: float, z: float) -> bool:
	for box: Array in landmark_boxes:
		var d := Vector2(x, z) - (box[0] as Vector2)
		var yaw: float = box[2]
		var half: Vector2 = box[1]
		# The box's own axes: x turned by yaw is (cos, -sin), z is (sin, cos).
		if absf(d.dot(Vector2(cos(yaw), -sin(yaw)))) <= half.x and absf(d.dot(Vector2(sin(yaw), cos(yaw)))) <= half.y:
			return true
	return false


const TREE_CELL := 24.0

## The trees (indices into `trees`, five floats each: x, z, height, crown radius, conifer)
## whose trunks stand in the 3 x 3 cells of TREE_CELL m round (x, z): every tree within
## 24 m of it, and some further. (Things put down by the road step round them: the power
## poles, the fences, the hay bales; Scenery.crown_radius and trunk_radius say how big.)
func trees_near(x: float, z: float) -> Array:
	if _tree_cells.is_empty() and not trees.is_empty():
		for k in trees.size() / 5:
			var key := floori(trees[k * 5] / TREE_CELL) * 4096 + floori(trees[k * 5 + 1] / TREE_CELL)
			if _tree_cells.has(key):
				(_tree_cells[key] as Array).append(k)  # (an Array: a packed one would be a copy)
			else:
				_tree_cells[key] = [k]
	var out := []
	var cx := floori(x / TREE_CELL)
	var cz := floori(z / TREE_CELL)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			out.append_array(_tree_cells.get((cx + dx) * 4096 + cz + dz, []))
	return out


## Is (x, z) within `clearance` m (up to BUILDING_REACH) of a building's footprint? (Things
## put down by the road step round them: the power poles.)
func near_building(x: float, z: float, clearance: float) -> bool:
	if _building_cells.is_empty() and not buildings.is_empty():
		_grid_buildings()
	var p := Vector2(x, z)
	for i: int in _building_cells.get(Vector2i(floori(x / BUILDING_CELL), floori(z / BUILDING_CELL)), []):
		var b: Dictionary = buildings[i]
		var d := p - Vector2(float(b.x), float(b.z))
		var yaw := float(b.yaw)
		# The footprint's own axes, as Scenery turns it: x is (cos, -sin), z is (sin, cos).
		var u := absf(d.dot(Vector2(cos(yaw), -sin(yaw)))) - float(b.length) / 2.0
		var v := absf(d.dot(Vector2(sin(yaw), cos(yaw)))) - float(b.width) / 2.0
		if Vector2(maxf(u, 0.0), maxf(v, 0.0)).length() < clearance:
			return true
	return false


## Each building into every grid cell it (and BUILDING_REACH around it) touches. Done on
## first use: after the landmarks and the junction have taken theirs out.
func _grid_buildings() -> void:
	for i in buildings.size():
		var b: Dictionary = buildings[i]
		var r := Vector2(float(b.length), float(b.width)).length() / 2.0 + BUILDING_REACH
		for cx in range(floori((float(b.x) - r) / BUILDING_CELL), floori((float(b.x) + r) / BUILDING_CELL) + 1):
			for cz in range(floori((float(b.z) - r) / BUILDING_CELL), floori((float(b.z) + r) / BUILDING_CELL) + 1):
				var key := Vector2i(cx, cz)
				if not _building_cells.has(key):
					_building_cells[key] = []
				_building_cells[key].append(i)


## Leave out the lidar's buildings and trees where a landmark stands: its own model
## replaces them.
func _clear_for_landmarks() -> void:
	buildings = buildings.filter(func(b: Dictionary): return not in_landmark(b.x, b.z))
	var kept := PackedFloat32Array()
	for i in trees.size() / 5:
		if not in_landmark(trees[i * 5], trees[i * 5 + 1]):
			kept.append_array(trees.slice(i * 5, i * 5 + 5))
	trees = kept


## What the lidar calls a barn but stands over TALL_BARN_M is a co-op's: a big round
## steel bin (a footprint about as wide as it's long), or the elevator itself (long and
## narrow, the leg and the headhouse up top). No barn's that tall. A co-op's "bin" that
## stands well over its width (CONCRETE_BINS_RATIO) is no steel bin either: it's a block
## of slip-formed concrete bins, like Wellman's, drawn as the elevator (fluted into its
## bins, a headhouse on top).
static func tidy_kind(b: Dictionary) -> String:
	var long := maxf(float(b.length), float(b.width))
	var short := maxf(minf(float(b.length), float(b.width)), 0.1)
	var kind: String = b.kind
	if kind == "barn" and float(b.height) >= TALL_BARN_M:
		kind = "bin" if long / short <= 1.4 else "elevator"
	if kind == "bin" and short >= CONCRETE_BINS_SIDE and float(b.height) >= CONCRETE_BINS_RATIO * long:
		kind = "elevator"
	return kind


## A data file that may not have been baked: its parsed JSON, or null.
static func _optional_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func position_at(station: float) -> Vector3:
	var f := clampf(station / spacing, 0.0, points.size() - 1.0)
	var i := mini(int(f), points.size() - 2)
	return points[i].lerp(points[i + 1], f - i)


## Unit direction of travel (our way) at a station.
func tangent_at(station: float) -> Vector3:
	return (position_at(station + spacing) - position_at(station - spacing)).normalized()


## Unit vector pointing to the driver's right, kept level.
func right_at(station: float) -> Vector3:
	var t := tangent_at(station)
	return Vector3(-t.z, 0.0, t.x).normalized()


## Station of the road point nearest the terrain tile under (x, z), or -1 off the
## corridor: a hint for nearest_station.
func station_hint(x: float, z: float) -> float:
	var h := terrain.station_hint(x, z)
	return length - h if _way_out and h >= 0.0 else h


## Station of the centerline point closest to `pos` (ignoring height).
## With a hint, only searches `window` meters either side of it.
func nearest_station(pos: Vector3, hint := -1.0, window := 250.0) -> float:
	var i0 := 0
	var i1 := points.size() - 1
	if hint >= 0.0:
		i0 = clampi(int((hint - window) / spacing), 0, points.size() - 1)
		i1 = clampi(int((hint + window) / spacing), 0, points.size() - 1)
	var best := i0
	var best_d := INF
	for i in range(i0, i1 + 1):
		var p := points[i]
		var d := (p.x - pos.x) * (p.x - pos.x) + (p.z - pos.z) * (p.z - pos.z)
		if d < best_d:
			best_d = d
			best = i
	return best * spacing


## True where the center line is solid for traffic going `direction` (+1 our way, -1 the other):
## not enough sight distance to pass, or in town.
func no_passing(station: float, direction: float) -> bool:
	var i := clampi(roundi(station / spacing), 0, points.size() - 1)
	return (_no_pass_north if direction > 0.0 else _no_pass_south)[i] == 1


func _flags(zones: Array) -> PackedByteArray:
	var flags := PackedByteArray()
	flags.resize(points.size())
	for z in zones:
		for i in range(clampi(ceili(z[0] / spacing), 0, points.size()), clampi(floori(z[1] / spacing) + 1, 0, points.size())):
			flags[i] = 1
	return flags


## Miles driven from the start line.
func mile_at(station: float) -> float:
	return (station - start_station) / MILE_M


## The first named crossroad (not a ramp) ahead of `station`, or {} near the end.
func next_crossroad(station: float) -> Dictionary:
	for c in crossroads:
		if c.station > station and c.kind != "ramp":
			return c
	return {}
