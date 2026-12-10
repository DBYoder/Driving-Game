class_name Livestock
extends Node3D
## Life in the fields: cattle grazing in the pastures, in small herds well back from the
## road (black Angus mostly, now and then a herd of red-and-white Herefords), and a flock
## of blackbirds wheeling over the fields somewhere up ahead (none at night or in a storm;
## a big one at harvest). The herds are placed from a seed per stretch of road, so they're
## in the same places every run, and only stretches near the car have them. They're
## scenery: nothing to hit (they're out past the fence, PropField.FENCE_OFFSET).
## (The birds sitting on the power lines are PowerLines'.)
##
## In the crop duster (`flying`: the plane, docs/BACKLOG.md A15) the stretches and the flock
## follow the plane instead: the flock's put up ahead of it, and a plane low over a herd
## scares its cattle into a trot away from it (scare); a bird in the plane's way is a bird
## strike (bird_in_the_way).

const CHUNK_LENGTH := 256.0
const VISIBLE_RADIUS := 1100.0
const HERD_OUT := Vector2(45.0, 170.0)  ## m from the road a herd's middle is
const HERD_SPREAD := 24.0  ## m round its middle its cattle graze
const HERD_SIZE := Vector2i(3, 9)
const CLEAR := 3.0  ## m a cow stands clear of a trunk or a building
const ANGUS := 0.7  ## share of the herds that are black Angus (the rest Herefords)
const GRAZING := 0.65  ## share of the cattle with their heads down
const COAT := {"angus": Color(0.075, 0.07, 0.065), "hereford": Color(0.44, 0.19, 0.10)}
const WHITE := Color(0.86, 0.84, 0.78)
## The flock: how many (per condition: none at night or in a storm), how far up the road
## and out from it it's put, how high, how wide it wheels and how fast.
const FLOCK := {"summer": 24, "harvest": 60, "winter": 18}
const FLOCK_AHEAD := Vector2(300.0, 650.0)
const FLOCK_OUT := Vector2(30.0, 170.0)
const FLOCK_HEIGHT := Vector2(14.0, 30.0)
const FLOCK_BEHIND := 250.0  ## once the car's this far past it, it's put up ahead again
const FLOCK_WHEEL := Vector2(35.0, 0.25)  ## radius (m) and rate (rad/s) of the flock's circling
const BIRD := Color(0.06, 0.06, 0.07)
const SCARE_RADIUS := 45.0  ## m: a plane passing this close (seen from above)...
const SCARE_HEIGHT := 25.0  ## ...and under this high over the ground scares a cow...
const TROT := 3.5  ## ...into a trot away from it, m/s...
const RUN_SECONDS := 6.0  ## ...for this long (or till the fence: out of the pasture)
const FLOCK_AHEAD_FLYING := Vector2(450.0, 900.0)  ## m ahead of the plane the flock's put up...
const FLOCK_SIDE_FLYING := 250.0  ## ...this far to either side at most...
const FLOCK_BEHIND_FLYING := 1200.0  ## ...again, once the plane's this far from it
const BIRD_REACH := 0.4  ## m: a bird's size, for a strike

var route: RouteData
var fields: Fields
var car: Car
var still := false  ## the flock held where it is (Main: --still)
var flock_size := 18  ## birds in the flock now (0: none)
var flying: Node3D  ## the crop duster, while it's flying (the stretches and the flock follow it, not the car)
var _meshes: Array[ArrayMesh] = []  ## angus grazing, angus standing, hereford grazing, hereford standing
var _chunks := {}  ## chunk -> its MultiMeshInstance3Ds
var _cattle := {}  ## chunk -> per cow: {node, i (its instance), xf (where it is), run (m/s, away), left (s)}
var _running: Array = []  ## the cows trotting off (their dictionaries in _cattle)
var _station := 0.0  ## where along the road the stretches are kept round (the car's, or the plane's nearest)
var _refresh_timer := 0.0
var _flock: MultiMeshInstance3D
var _anchor := Vector3.ZERO
var _anchor_station := -INF
var _birds: Array = []  ## per bird: [radius, rate, phase, bob]
var _t := 0.0
var _rng := RandomNumberGenerator.new()  ## where the flock goes next (the same every run)


func setup(r: RouteData, f: Fields, c: Car) -> void:
	route = r
	fields = f
	car = c
	for breed: String in ["angus", "hereford"]:
		for grazing: bool in [true, false]:
			_meshes.append(cow(breed, grazing))
	_rng.seed = 7
	var bird_rng := RandomNumberGenerator.new()
	bird_rng.seed = 11
	for i in FLOCK.values().max():
		_birds.append([bird_rng.randf_range(3.0, 13.0), bird_rng.randf_range(0.5, 1.0) * (1.0 if bird_rng.randf() < 0.5 else -1.0),
			bird_rng.randf_range(0.0, TAU), bird_rng.randf_range(0.6, 2.5)])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = flying_bird()
	mm.instance_count = _birds.size()
	_flock = MultiMeshInstance3D.new()
	_flock.multimesh = mm
	_flock.material_override = ShaderMaterial.new()
	_flock.material_override.shader = preload("res://shaders/bird.gdshader")
	_flock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flock)


## The flock's size for a condition (none at night or in a storm).
func apply_condition(c: Condition) -> void:
	flock_size = FLOCK.get(c.id, 0)
	_anchor_station = -INF


## The stretches and the flock following `plane` (the crop duster, flying), or the car again
## (null).
func follow(plane: Node3D) -> void:
	flying = plane
	_anchor_station = -INF
	_refresh_timer = 0.0


## Build the stretches near the car (or the plane) and drop far ones.
func refresh() -> void:
	_station = car.station if flying == null else route.nearest_station(flying.global_position)
	var first := maxi(0, floori((_station - VISIBLE_RADIUS) / CHUNK_LENGTH))
	var last := floori(minf(_station + VISIBLE_RADIUS, route.length) / CHUNK_LENGTH)
	for c: int in _chunks.keys():
		if c < first or c > last:
			for node: Node in _chunks[c]:
				node.queue_free()
			_chunks.erase(c)
			for cow_: Dictionary in _cattle.get(c, []):
				_running.erase(cow_)
			_cattle.erase(c)
	for c in range(first, last + 1):
		if not _chunks.has(c):
			_build_chunk(c)


func _process(delta: float) -> void:
	if car == null:
		return
	_refresh_timer -= delta
	if _refresh_timer <= 0.0:
		_refresh_timer = 0.5
		refresh()
	if not still:
		_t += delta
	_trot(delta)
	_move_flock()


## A stretch's cattle, from its seed: [mesh index, transform] each.
func generate(chunk: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(chunk * 4421 + 17)
	var s0 := chunk * CHUNK_LENGTH
	var s1 := minf(s0 + CHUNK_LENGTH, route.length - 1.0)
	var out := []
	for side: float in [-1.0, 1.0]:
		for attempt in 2:
			var s := rng.randf_range(s0, s1)
			var middle := route.position_at(s) + route.right_at(s) * side * rng.randf_range(HERD_OUT.x, HERD_OUT.y)
			if not _pasture(middle):
				continue
			var cell := Vector2i(floori((middle.x - fields.offset.x) / Fields.FIELD_SIZE), floori((middle.z - fields.offset.y) / Fields.FIELD_SIZE))
			var breed := 0 if Fields.cell_hash(cell.x + 31, cell.y + 5) < ANGUS else 2  # (a pasture's herd is all one breed)
			for i in rng.randi_range(HERD_SIZE.x, HERD_SIZE.y):
				var p := middle + Vector3(rng.randf_range(-HERD_SPREAD, HERD_SPREAD), 0.0, rng.randf_range(-HERD_SPREAD, HERD_SPREAD))
				var yaw := rng.randf_range(0.0, TAU)
				var grazing := rng.randf() < GRAZING
				if not _pasture(p):
					continue
				p.y = route.terrain.height_at(p.x, p.z)
				out.append([breed + (0 if grazing else 1), Transform3D(Basis(Vector3.UP, yaw), p)])
			break
	return out


## Out in a pasture, clear of the yards, the woods, the road, the trees and the buildings.
func _pasture(p: Vector3) -> bool:
	if fields.crop_at(p.x, p.z) != Fields.PASTURE or is_nan(route.terrain.height_at(p.x, p.z)):
		return false
	if route.terrain.yard_distance_smooth(p.x, p.z) < 15.0 or route.terrain.woods_smooth(p.x, p.z) >= CornField.WOODS_EDGE \
			or route.terrain.road_distance_smooth(p.x, p.z) < HERD_OUT.x - HERD_SPREAD:
		return false
	if route.in_landmark(p.x, p.z) or route.near_building(p.x, p.z, CLEAR):
		return false
	var trees := route.trees
	for k: int in route.trees_near(p.x, p.z):
		if Vector2(p.x - trees[k * 5], p.z - trees[k * 5 + 1]).length() < Scenery.trunk_radius(trees, k) + CLEAR:
			return false
	return true


func _build_chunk(chunk: int) -> void:
	var by_mesh := {}
	for cow_at: Array in generate(chunk):
		if not by_mesh.has(cow_at[0]):
			by_mesh[cow_at[0]] = []
		by_mesh[cow_at[0]].append(cow_at[1])
	var nodes := []
	var cattle := []
	for m: int in by_mesh:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _meshes[m]
		mm.instance_count = by_mesh[m].size()
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		for i in mm.instance_count:
			mm.set_instance_transform(i, by_mesh[m][i])
			cattle.append({"node": node, "i": i, "xf": by_mesh[m][i], "run": Vector3.ZERO, "left": 0.0})
		add_child(node)
		nodes.append(node)
	_chunks[chunk] = nodes
	_cattle[chunk] = cattle


func cattle_count() -> int:
	var n := 0
	for nodes: Array in _chunks.values():
		for node: MultiMeshInstance3D in nodes:
			n += node.multimesh.instance_count
	return n


## Where the cattle are now: every cow's spot (for the tests).
func cattle_spots() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for cattle: Array in _cattle.values():
		for cow_: Dictionary in cattle:
			out.append((cow_.xf as Transform3D).origin)
	return out


## The plane at `p`, `height` m over the ground: the cows close under it (not already off at
## a trot) turn and trot away from it. Returns how many it scared.
func scare(p: Vector3, height: float) -> int:
	if height > SCARE_HEIGHT:
		return 0
	var scared := 0
	for cattle: Array in _cattle.values():
		for cow_: Dictionary in cattle:
			if cow_.left > 0.0:
				continue
			var at: Vector3 = (cow_.xf as Transform3D).origin
			var away := Vector3(at.x - p.x, 0.0, at.z - p.z)
			if away.length() > SCARE_RADIUS:
				continue
			if away.length() < 0.5:
				away = Vector3.FORWARD
			cow_.run = away.normalized() * TROT
			cow_.left = RUN_SECONDS
			_running.append(cow_)
			scared += 1
	return scared


## The cows trotting off: on away from the plane, facing the way they go, till they've run
## their time or come to the pasture's edge.
func _trot(delta: float) -> void:
	for k in range(_running.size() - 1, -1, -1):
		var cow_: Dictionary = _running[k]
		cow_.left = maxf(cow_.left - delta, 0.0)
		var xf: Transform3D = cow_.xf
		var next: Vector3 = xf.origin + (cow_.run as Vector3) * delta
		if cow_.left <= 0.0 or not _pasture(next):
			cow_.left = 0.0
			_running.remove_at(k)
			continue
		next.y = route.terrain.height_at(next.x, next.z)
		xf = Transform3D(Basis.looking_at(cow_.run, Vector3.UP), next)
		cow_.xf = xf
		var node: MultiMeshInstance3D = cow_.node
		if is_instance_valid(node):
			node.multimesh.set_instance_transform(cow_.i, xf)


## Is a bird of the flock in the way of something at `p` reaching `reach` m round it (the
## plane's wing)?
func bird_in_the_way(p: Vector3, reach: float) -> bool:
	if flock_size == 0 or not _flock.visible:
		return false
	for i in flock_size:
		if _bird_at(i, _t).distance_to(p) < reach + BIRD_REACH:
			return true
	return false


# --- The flock ------------------------------------------------------------------------

## Wheel the flock round over its field, each bird on its own loop through it; put it up
## the road ahead once the car's gone by.
func _move_flock() -> void:
	_flock.visible = flock_size > 0
	if flock_size == 0:
		return
	if flying != null:
		var off := flying.global_position - _anchor
		if _anchor_station == -INF or Vector2(off.x, off.z).length() > FLOCK_BEHIND_FLYING:
			_place_flock_ahead()
	elif car.station - _anchor_station > FLOCK_BEHIND or absf(car.station - _anchor_station) > FLOCK_AHEAD.y + 400.0:
		_place_flock()
	_flock.multimesh.visible_instance_count = flock_size
	for i in flock_size:
		var a := _bird_at(i, _t)
		var b := _bird_at(i, _t + 0.1)
		var forward := (b - a).normalized()
		_flock.multimesh.set_instance_transform(i, Transform3D(Basis.looking_at(forward, Vector3.UP), a))


func _place_flock() -> void:
	_anchor_station = clampf(car.station + _rng.randf_range(FLOCK_AHEAD.x, FLOCK_AHEAD.y), 0.0, route.length)
	var side := 1.0 if _rng.randf() < 0.5 else -1.0
	_anchor = route.position_at(_anchor_station) + route.right_at(_anchor_station) * side * _rng.randf_range(FLOCK_OUT.x, FLOCK_OUT.y)
	var ground := route.terrain.height_at(_anchor.x, _anchor.z)
	_anchor.y = (_anchor.y if is_nan(ground) else ground) + _rng.randf_range(FLOCK_HEIGHT.x, FLOCK_HEIGHT.y)


## The flock put up ahead of the plane, off to one side or the other, over the ground.
func _place_flock_ahead() -> void:
	var p := flying.global_position
	var ahead := -flying.global_basis.z
	ahead = Vector3(ahead.x, 0.0, ahead.z).normalized() if Vector2(ahead.x, ahead.z).length() > 0.1 else Vector3.FORWARD
	var side := Vector3(-ahead.z, 0.0, ahead.x)
	_anchor = p + ahead * _rng.randf_range(FLOCK_AHEAD_FLYING.x, FLOCK_AHEAD_FLYING.y) \
		+ side * _rng.randf_range(-FLOCK_SIDE_FLYING, FLOCK_SIDE_FLYING)
	var ground := route.terrain.height_at(_anchor.x, _anchor.z)
	_anchor.y = (p.y if is_nan(ground) else ground) + _rng.randf_range(FLOCK_HEIGHT.x, FLOCK_HEIGHT.y)
	_anchor_station = 0.0  # (placed)


func _bird_at(i: int, t: float) -> Vector3:
	var bird: Array = _birds[i]
	var wheel := t * FLOCK_WHEEL.y
	var middle := _anchor + Vector3(cos(wheel), 0.0, sin(wheel)) * FLOCK_WHEEL.x
	var turn: float = t * bird[1] + bird[2]
	return middle + Vector3(cos(turn) * bird[0], sin(t * 1.3 + bird[2]) * bird[3], sin(turn) * bird[0])


# --- Meshes ---------------------------------------------------------------------------

## A cow (front toward -Z), grazing with its head down or standing with it up: a lofted
## barrel of a body, four legs, a neck, a blocky head with ears, a tail. A Hereford's face,
## belly and the switch of its tail are white.
static func cow(breed: String, grazing: bool) -> ArrayMesh:
	return cow_colored(COAT[breed], WHITE if breed == "hereford" else COAT[breed], grazing)


## A cow of any colors: its `coat`, and its face's, belly's and tail switch's (`light`: the
## coat's own for a solid-colored one).
static func cow_colored(coat: Color, light: Color, grazing: bool) -> ArrayMesh:
	var st := MeshKit.begin()
	var dark := coat.darkened(0.35)
	var sections := [
		[0.95, MeshKit.rounded(0.24, 0.80, 1.27, 0.1)],
		[0.62, MeshKit.rounded(0.33, 0.66, 1.33, 0.14)],
		[-0.1, MeshKit.rounded(0.37, 0.60, 1.31, 0.16)],
		[-0.6, MeshKit.rounded(0.32, 0.64, 1.37, 0.14)],
		[-0.88, MeshKit.rounded(0.22, 0.80, 1.31, 0.1)],
	]
	MeshKit.loft(st, sections, [light, coat, coat, coat, coat], [coat, coat])
	for x: float in [-0.2, 0.2]:
		for z: float in [-0.62, 0.68]:
			MeshKit.box(st, Vector3(0.14, 0.66, 0.16), Vector3(x, 0.39, z), coat)
			MeshKit.box(st, Vector3(0.15, 0.08, 0.17), Vector3(x, 0.04, z), Color(0.08, 0.07, 0.06))
	var neck_from := Vector3(0, 1.12, -0.78)
	var neck_to := Vector3(0, 0.5, -1.22) if grazing else Vector3(0, 1.2, -1.12)
	MeshKit.cylinder(st, 0.2, neck_from.distance_to(neck_to), (neck_from + neck_to) / 2.0, coat, coat, 6, neck_to - neck_from)
	if grazing:  # head hanging, nose to the grass
		MeshKit.box(st, Vector3(0.25, 0.46, 0.3), Vector3(0, 0.33, -1.3), light)
		MeshKit.box(st, Vector3(0.21, 0.12, 0.25), Vector3(0, 0.08, -1.33), dark)
		for side: float in [-1.0, 1.0]:
			MeshKit.box(st, Vector3(0.16, 0.05, 0.08), Vector3(side * 0.19, 0.5, -1.22), coat)
	else:
		MeshKit.box(st, Vector3(0.25, 0.3, 0.46), Vector3(0, 1.13, -1.3), light)
		MeshKit.box(st, Vector3(0.21, 0.2, 0.12), Vector3(0, 1.05, -1.56), dark)
		for side: float in [-1.0, 1.0]:
			MeshKit.box(st, Vector3(0.16, 0.05, 0.08), Vector3(side * 0.19, 1.26, -1.18), coat)
	MeshKit.box(st, Vector3(0.05, 0.55, 0.05), Vector3(0, 0.98, 0.98), coat)
	MeshKit.box(st, Vector3(0.08, 0.15, 0.08), Vector3(0, 0.66, 0.99), light if light != coat else dark)
	return MeshKit.finish(st)


## A blackbird in flight (front toward -Z): a slim body and two swept wings, whose tips
## (COLOR.r 1) shaders/bird.gdshader beats up and down.
static func flying_bird() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := [Vector3(0, 0, -0.18), Vector3(0.045, 0, 0.0), Vector3(0, 0, 0.17), Vector3(-0.045, 0, 0.0)]
	var tris := [[body[0], body[1], body[2], 0.0, 0.0, 0.0], [body[0], body[2], body[3], 0.0, 0.0, 0.0]]
	for side: float in [-1.0, 1.0]:  # (a third of a meter each)
		tris.append([Vector3(side * 0.03, 0, -0.07), Vector3(side * 0.34, 0.0, 0.05), Vector3(side * 0.03, 0, 0.06), 0.0, 1.0, 0.0])
	for t: Array in tris:
		for k in 3:
			st.set_color(Color(t[3 + k], 0, 0))
			st.set_normal(Vector3.UP)
			st.add_vertex(t[k])
	return st.commit()


## A bird sitting on a wire (front toward -Z, its feet at the origin): a dark round body
## and head, the tail hanging down behind.
static func perched_bird() -> ArrayMesh:
	var st := MeshKit.begin()
	MeshKit.box(st, Vector3(0.07, 0.08, 0.13), Vector3(0, 0.06, 0.0), BIRD)
	MeshKit.box(st, Vector3(0.05, 0.05, 0.05), Vector3(0, 0.115, -0.05), BIRD)
	MeshKit.box(st, Vector3(0.04, 0.02, 0.09), Vector3(0, 0.03, 0.09), BIRD)
	return MeshKit.finish(st)
