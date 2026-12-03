extends "res://tests/test_case.gd"
## The traffic's models (TrafficModels): built of parts that meet, the semi's trailer on
## its tractor, and every lamp lit at night on the vehicle, not in the air beside it.


## The distances along a ray to every triangle of a mesh it passes through, nearest first.
func _hits(mesh: ArrayMesh, from: Vector3, dir: Vector3) -> Array:
	var v: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var out := []
	for i in range(0, v.size(), 3):
		var p: Variant = Geometry3D.ray_intersects_triangle(from, dir, v[i], v[i + 1], v[i + 2])
		if p != null:
			out.append(from.distance_to(p))
	out.sort()
	return out


## The boxes TrafficModels makes in `build`, as [size, center, yaw].
func _boxes(make: Callable) -> Array:
	MeshKit.boxes_made = []
	make.call()
	var boxes: Array = MeshKit.boxes_made
	MeshKit.boxes_made = null
	return boxes


## How far two boxes go into each other if each pokes out of the other somewhere (one
## part through another), or 0 (apart, touching, or one wholly inside the other).
func _crossing(a: Array, b: Array) -> float:
	var depth := INF
	var a_out := false
	var b_out := false
	for k in 3:
		var a_lo: float = a[1][k] - a[0][k] / 2.0
		var a_hi: float = a[1][k] + a[0][k] / 2.0
		var b_lo: float = b[1][k] - b[0][k] / 2.0
		var b_hi: float = b[1][k] + b[0][k] / 2.0
		var overlap := minf(a_hi, b_hi) - maxf(a_lo, b_lo)
		if overlap < 0.012:
			return 0.0
		depth = minf(depth, overlap)
		a_out = a_out or a_lo < b_lo - 0.01 or a_hi > b_hi + 0.01
		b_out = b_out or b_lo < a_lo - 0.01 or b_hi > a_hi + 0.01
	return depth if a_out and b_out else 0.0


func test_the_semi_is_a_tractor_coupled_to_its_trailer() -> void:
	# It was a box of a cab with a dark box on its roof, and a white slab behind with
	# nothing joining them.
	var semi := TrafficModels.build("semi", RandomNumberGenerator.new())
	var kingpin := Vector3(0, TrafficModels.VAN_FLOOR + 0.5, TrafficModels.SEMI_TRAILER + 0.9)
	var down := _hits(semi, kingpin, Vector3.DOWN)
	check(down.size() >= 2 and is_equal_approx(down[0], 0.5), "the trailer's floor over the kingpin")
	check(down.size() >= 2 and down[1] - down[0] < 0.02, "sits on the fifth wheel (%s)" % [down.slice(0, 2)])
	var ahead := _hits(semi, Vector3(0, 2.5, TrafficModels.SEMI_TRAILER - 0.01), Vector3.FORWARD)
	check(ahead.size() > 0 and ahead[0] > 0.3 and ahead[0] < 1.0, "a gap behind the sleeper, not into it (%s)" % [ahead.slice(0, 1)])
	var up := _hits(semi, Vector3(0, 0.3, TrafficModels.SEMI_FRONT + 3.5), Vector3.UP)
	check(up.size() >= 4, "hood over the frame: a nose, not a box")
	var tris := (semi.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	check(tris < 2000, "still a light model (%d triangles)" % tris)


func test_the_trucks_parts_meet_and_none_goes_through_another() -> void:
	for kind: String in ["semi", "grain_truck"]:
		var boxes := _boxes(func(): TrafficModels.build(kind, RandomNumberGenerator.new()))
		check(boxes.size() > 20, "%s: built of its parts (%d)" % [kind, boxes.size()])
		var through := []
		for i in boxes.size():
			for j in range(i + 1, boxes.size()):
				if _crossing(boxes[i], boxes[j]) > 0.0:
					through.append("%s at %s and %s at %s" % [boxes[i][0], boxes[i][1], boxes[j][0], boxes[j][1]])
		check(through.is_empty(), "%s: no part through another: %s" % [kind, through.slice(0, 3)])


func test_every_lamp_sits_on_its_vehicle() -> void:
	# The grain truck's and the combine's floated in the air ahead of them, the semi's under
	# its trailer; the beacons hung in front of the cabs.
	for kind: String in Traffic.KINDS:
		if kind == "buggy":
			continue  # (its lanterns stand out on brackets, as a buggy's do)
		var model := TrafficModels.build(kind, RandomNumberGenerator.new())
		var lit := []  # (a lambda can't assign to a local outside it)
		var lamps := _boxes(func(): lit.append(TrafficModels.lamps(kind, Traffic.KINDS[kind])))
		(lit[0] as Node).free()
		check(lamps.size() >= 4, "%s: lamps" % kind)
		TrafficModels._brake_meshes.erase(kind)  # (cached: built once a kind)
		var stops := _boxes(func(): lit.append(TrafficModels.brake_lamps(kind, Traffic.KINDS[kind])))
		if lit[1]:
			(lit[1] as Node).free()
		check((stops.size() >= 2) == not kind in TrafficModels.NO_BRAKE_LIGHTS, "%s: brake lights (%d)" % [kind, stops.size()])
		lamps.append_array(stops)
		for lamp: Array in lamps:
			var size: Vector3 = lamp[0]
			var gap := INF
			for axis in 3:
				for sign: float in [-1.0, 1.0]:
					var dir := Vector3.ZERO
					dir[axis] = sign
					var hits := _hits(model, lamp[1], dir)
					if hits.size() > 0:
						gap = minf(gap, hits[0] - size[axis] / 2.0)
			check(gap < 0.03, "%s: the lamp at %s is on the vehicle (%.2f m off)" % [kind, lamp[1], gap])


func test_the_cars_are_shaped_and_the_pickups_bed_is_open() -> void:
	# The sedan was one slab with a glass box on it, the pickup's bed a solid block, the horse a
	# stack of boxes. Now they're lofted: a nose lower than the deck, an open bed, a horse whose
	# muzzle leads the buggy's footprint.
	var rng := RandomNumberGenerator.new()
	var car := TrafficModels.build("car", rng)
	var nose: float = 3.0 - _hits(car, Vector3(0, 3.0, -2.3), Vector3.DOWN)[0]
	var deck: float = 3.0 - _hits(car, Vector3(0, 3.0, 1.8), Vector3.DOWN)[0]
	check(nose < deck - 0.08, "the sedan's nose (%.2f m) is lower than its deck (%.2f m)" % [nose, deck])
	var pickup := TrafficModels.build("pickup", rng)
	var floor_y: float = 3.0 - _hits(pickup, Vector3(0, 3.0, 1.2), Vector3.DOWN)[0]
	check(floor_y < 0.9, "the pickup's bed is open: its floor's %.2f m up, the walls' tops 1.19" % floor_y)
	var buggy := TrafficModels.build("buggy", rng)
	var spec: Dictionary = Traffic.KINDS.buggy
	var muzzle: float = -4.0 + _hits(buggy, Vector3(0, 1.6, -4.0), Vector3.BACK)[0]
	var front: float = -spec.length / 2.0 + spec.center
	check(absf(muzzle - front) < 0.1, "the horse's muzzle (z %.2f) leads the buggy's footprint (%.2f)" % [muzzle, front])


func test_the_farm_machines_and_the_plow_have_their_parts() -> void:
	# The tractor, the combine and the plow truck were stacks of boxes with solid yellow discs
	# for tires. Now: fenders over a tractor's big back tires, the combine's snouts leading its
	# footprint and its grain tank flared out past its body, the plow's blade out ahead.
	var rng := RandomNumberGenerator.new()
	var tractor := TrafficModels.build("tractor", rng)
	var over_tire := _hits(tractor, Vector3(0.98, 4.0, -2.1), Vector3.DOWN)
	check(over_tire.size() >= 2 and 4.0 - over_tire[0] > 1.75 and 4.0 - over_tire[0] < 1.95,
		"a fender over the tractor's back tire (%s)" % [over_tire.slice(0, 2)])
	var combine := TrafficModels.build("combine", rng)
	var snout: float = -7.0 + _hits(combine, Vector3(-1.84, 0.6, -7.0), Vector3.BACK)[0]
	check(absf(snout - TrafficModels.COMBINE_FRONT) < 0.15, "the corn head's snouts lead the combine (z %.2f)" % snout)
	var flare: float = 6.0 - _hits(combine, Vector3(1.55, 6.0, 1.0), Vector3.DOWN)[0]
	check(flare > 3.4, "its grain tank flares out past the body (%.2f m up at 1.55 m out)" % flare)
	var plow := TrafficModels.build("snowplow", rng)
	var blade: float = -8.0 + _hits(plow, Vector3(0, 0.6, -8.0), Vector3.BACK)[0]
	check(blade < TrafficModels.PLOW_FRONT - 0.5, "the plow's blade out ahead of the bumper (z %.2f)" % blade)
	for kind: String in ["tractor", "combine", "snowplow"]:
		var tris := (TrafficModels.build(kind, rng).surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		check(tris < 2200, "%s: still a light model (%d triangles)" % [kind, tris])
