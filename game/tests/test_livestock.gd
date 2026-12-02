extends "res://tests/test_case.gd"
## Life in the fields: cattle in the pastures, blackbirds on the wires and a flock wheeling
## over the fields ahead.

var route := RouteData.load_from(Routes.dir("highway1"))


func _livestock() -> Livestock:
	var l := Livestock.new()
	var car := Car.new()
	l.add_child(car)
	(Engine.get_main_loop() as SceneTree).root.add_child(l)
	l.setup(route, Fields.new(route), car)
	return l


func test_cattle_graze_in_the_pastures() -> void:
	var l := _livestock()
	var cattle := 0
	var herds := 0
	for c in int(route.length / Livestock.CHUNK_LENGTH):
		var cows := l.generate(c)
		check(str(cows) == str(l.generate(c)), "the same every run (stretch %d)" % c)
		herds += int(not cows.is_empty())
		for cow: Array in cows:
			var at: Vector3 = (cow[1] as Transform3D).origin
			cattle += 1
			check(l.fields.crop_at(at.x, at.z) == Fields.PASTURE, "in a pasture")
			check(route.terrain.road_distance_smooth(at.x, at.z) > PropField.FENCE_OFFSET + 5.0,
				"out past the fence (%.0f m from the road)" % route.terrain.road_distance_smooth(at.x, at.z))
			check(absf(at.y - route.terrain.height_at(at.x, at.z)) < 0.01, "standing on the ground")
			check(not route.near_building(at.x, at.z, Livestock.CLEAR), "not in a building")
	check(herds >= 4 and cattle >= 20, "a few herds along the way (%d, %d head)" % [herds, cattle])
	l.free()


func test_the_breeds_and_the_poses() -> void:
	var angus := Livestock.cow("angus", true)
	var hereford := Livestock.cow("hereford", false)
	var whites := func(mesh: ArrayMesh) -> int:
		var n := 0
		for c: Color in mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]:
			n += int(Vector3(c.r - Livestock.WHITE.r, c.g - Livestock.WHITE.g, c.b - Livestock.WHITE.b).length() < 0.02)
		return n
	check(whites.call(angus) == 0 and whites.call(hereford) > 0, "a Hereford's face and belly are white; an Angus is all black")
	check(Livestock.cow("angus", true).get_aabb().position.y < 0.05, "standing on its hooves")
	var low := Livestock.cow("angus", true).get_aabb()
	var high := Livestock.cow("angus", false).get_aabb()
	check(high.end.y > low.end.y - 0.01 and high.position.z < low.position.z, "head up, it reaches further forward")
	for mesh: ArrayMesh in [angus, hereford]:
		var tris: int = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() / 3
		check(tris < 500, "a cow's cheap: %d triangles" % tris)


func test_a_flock_wheels_ahead_but_not_at_night() -> void:
	var l := _livestock()
	l.car.station = route.start_station + 3000.0
	l.apply_condition(Condition.preset("harvest"))
	var harvest := l.flock_size
	l.apply_condition(Condition.preset("summer"))
	check(harvest > l.flock_size and l.flock_size > 10, "a big flock at harvest (%d), a smaller one in summer (%d)" % [harvest, l.flock_size])
	l._process(0.1)
	var mm := l._flock.multimesh
	check(l._flock.visible and mm.visible_instance_count == l.flock_size, "it's out")
	var ahead := l._anchor_station - l.car.station
	check(ahead >= Livestock.FLOCK_AHEAD.x and ahead <= Livestock.FLOCK_AHEAD.y, "up the road ahead (%.0f m)" % ahead)
	var ground := route.terrain.height_at(l._anchor.x, l._anchor.z)
	if is_nan(ground):  # (out past the detailed ground: by the road's height)
		ground = route.position_at(l._anchor_station).y
	# (Where the birds are, as _move_flock puts them: a headless MultiMesh doesn't keep them.)
	for i in mm.visible_instance_count:
		var p := l._bird_at(i, l._t)
		check(p.y > ground + 5.0 and Vector2(p.x - l._anchor.x, p.z - l._anchor.z).length() < 60.0, "over its field")
	var first := l._bird_at(0, l._t)
	l._process(0.5)
	check(l._bird_at(0, l._t).distance_to(first) > 1.0, "flying")
	l.car.station += 1200.0
	l._process(0.1)
	check(l._anchor_station > l.car.station, "once you're past, it's up ahead again")
	for id: String in ["night", "storm"]:
		l.apply_condition(Condition.preset(id))
		l._process(0.1)
		check(not l._flock.visible, "none in the %s" % id)
	check((preload("res://shaders/bird.gdshader") as Shader).code.contains("world_clock"), "their wings beat by the world's clock")
	l.free()


func test_birds_sit_on_the_wires() -> void:
	var lines := PowerLines.new()
	lines.setup(route, Streets.new(route))
	var spans := 0
	for i in lines.poles.size() - 1:
		var birds := lines.birds_on(i)
		spans += int(not birds.is_empty())
		for b: Transform3D in birds:
			var wires: Array = PowerLines._attach_points().slice(0, 2).map(func(a: Vector3) -> Vector3: return lines.poles[i] * a)
			var on := false
			for a: Vector3 in wires:
				var end: Vector3 = lines.poles[i + 1] * (lines.poles[i].affine_inverse() * a)
				var t := clampf(Vector2(b.origin.x - a.x, b.origin.z - a.z).length() / Vector2(end.x - a.x, end.z - a.z).length(), 0.0, 1.0)
				var wire := a.lerp(end, t) + Vector3.DOWN * PowerLines.SAG * 4.0 * t * (1.0 - t)
				on = on or wire.distance_to(b.origin) < 0.05
			check(on, "sitting on a wire")
	var share := float(spans) / lines.poles.size()
	check(share > 0.05 and share < 0.25, "on a span now and then (%.0f%%)" % (share * 100.0))
	lines.free()
