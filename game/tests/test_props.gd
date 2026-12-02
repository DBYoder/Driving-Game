extends "res://tests/test_case.gd"

var route := RouteData.load_from("res://data/routes/highway1")
var fields := Fields.new(route)


func _field() -> PropField:
	var f := PropField.new()
	f.route = route
	f.fields = fields
	return f


func _all(field: PropField) -> Array:
	var props := []
	for c in ceili(route.length / PropField.CHUNK_LENGTH):
		props.append_array(field.generate(c))
	return props


func test_props_are_the_same_every_run() -> void:
	var a := _all(_field())
	var b := _all(_field())
	check(a.size() == b.size() and a.size() > 0, "same number of props (%d vs %d)" % [a.size(), b.size()])
	for i in mini(a.size(), b.size()):
		if a[i].kind != b[i].kind or not a[i].position.is_equal_approx(b[i].position):
			check(false, "prop %d differs between runs" % i)
			return


func test_prop_density_and_placement() -> void:
	var field := _field()
	var props := _all(field)
	var counts := {"mailbox": 0, "fence": 0, "bale": 0}
	var miles := route.length / RouteData.MILE_M
	for p in props:
		counts[p.kind] += 1
		if p.kind != "bale":
			var s := route.nearest_station(p.position)
			for c in route.crossroads:
				check(absf(c.station - s) >= PropField.CROSSROAD_CLEARANCE - 3.0,
					"%s %d sits on the %s crossroad" % [p.kind, p.id, c.name])
		else:
			var crop := fields.crop_at(p.position.x, p.position.z)
			check(crop == Fields.HAY or crop == Fields.PASTURE, "bale %d is in a %s field" % [p.id, crop])
	print("        props: %d mailboxes, %d fence spans, %d hay bales over %.1f mi" % [
		counts.mailbox, counts.fence, counts.bale, miles])
	check(counts.mailbox / miles > 2.0 and counts.mailbox / miles < 8.0, "a few mailboxes per mile")
	check(counts.fence > 100, "some fence lines")
	check(counts.bale > 10, "some hay bales")


func test_crop_lookup_is_stable() -> void:
	check(Fields.cell_hash(3, -7) == Fields.cell_hash(3, -7), "hash is deterministic")
	var seen := {}
	for x in range(-20, 20):
		for z in range(-20, 20):
			seen[fields.crop_at(x * Fields.FIELD_SIZE + 1.0, z * Fields.FIELD_SIZE + 1.0)] = true
	check(seen.size() == 4, "all four crops appear (%s)" % [seen.keys()])


func test_road_distance_is_smooth_and_exact_on_the_grid() -> void:
	var t := route.terrain
	var corner := Vector2(t.coords[3]) * t.size
	var k := 3 * t.grid * t.grid + 5 * t.grid + 7
	check_near(t.road_distance_smooth(corner.x + 7 * t.step, corner.y + 5 * t.step), t.road_distance[k], 1e-3,
		"matches the grid at a grid point")
	var halfway := t.road_distance_smooth(corner.x + 7.5 * t.step, corner.y + 5 * t.step)
	check_near(halfway, (t.road_distance[k] + t.road_distance[k + 1]) / 2.0, 1e-3, "in between, it's in between")


func test_corn_canopy_tops_the_corn_fields() -> void:
	var fields := Fields.new(route)
	var with_corn := 0
	for i in range(0, route.terrain.count(), 37):
		var mesh := CornCanopy.build(route, fields, i, 16.0)
		if mesh == null:
			continue
		with_corn += 1
		var arrays := mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var kinds: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		var walls := 0
		for v in verts.size():
			if kinds[v].x == 0.0:
				var lo := Vector2(route.terrain.coords[i]) * route.terrain.size
				var ground := route.terrain.height_at(clampf(verts[v].x, lo.x, lo.x + route.terrain.size - 0.01),
					clampf(verts[v].z, lo.y, lo.y + route.terrain.size - 0.01))
				check_near(verts[v].y - ground, CornCanopy.HEIGHT, 0.6, "tile %d: the top sits corn-high over the ground" % i)
			else:
				walls += 1
		check(verts.size() > walls, "tile %d has a top, not just walls" % i)
	check(with_corn > 5, "corn somewhere along the route (%d tiles sampled)" % with_corn)


func test_driveways_have_mailboxes_and_fences_leave_them_a_gap() -> void:
	for r: RouteData in [route, RouteData.load_from("res://data/routes/highway22")]:
		var f := PropField.new()
		f.route = r
		f.fields = Fields.new(r)
		f._find_lanes()
		check(f._lanes.size() >= 5, "%s: driveways off the road (%d)" % [r.id, f._lanes.size()])
		var props := []
		for c in ceili(r.length / PropField.CHUNK_LENGTH):
			props.append_array(f.generate(c))
		var missing := 0
		for lane: Dictionary in f._lanes:
			var mouth: Vector2 = lane.points[0]
			var has := props.any(func(p): return p.kind == "mailbox" \
				and Vector2(p.position.x, p.position.z).distance_to(mouth) < PropField.LANE_MAILBOX + 3.0)
			var crossing: bool = f._near_crossroad(float(lane.station) - PropField.LANE_MAILBOX)
			if not has and not crossing:
				missing += 1
		check(missing == 0, "%s: a mailbox by every driveway (%d without)" % [r.id, missing])
		var blocked := props.filter(func(p): return p.kind == "fence" and f._on_lane(p.position, r.nearest_station(p.position)))
		check(blocked.is_empty(), "%s: no fence across a driveway (%d)" % [r.id, blocked.size()])
		f.free()


func test_fences_and_bales_stand_clear_of_the_trunks() -> void:
	for id: String in ["highway1", "highway22"]:
		var way := RouteData.load_route(id)
		var field := PropField.new()
		field.route = way
		field.fields = Fields.new(way)
		var trees := way.trees
		var cells := {}  # (a grid of the test's own: not RouteData's)
		for k in trees.size() / 5:
			var key := Vector2i(floori(trees[k * 5] / 50.0), floori(trees[k * 5 + 1] / 50.0))
			if not cells.has(key):
				cells[key] = []
			(cells[key] as Array).append(k)
		var through := []
		var spans := 0
		var bales := 0
		for c in ceili(way.length / PropField.CHUNK_LENGTH):
			for prop in field.generate(c):
				if prop.kind != "fence" and prop.kind != "bale":
					continue
				spans += int(prop.kind == "fence")
				bales += int(prop.kind == "bale")
				var at := Vector2(prop.position.x, prop.position.z)
				var cell := Vector2i(floori(at.x / 50.0), floori(at.y / 50.0))
				for dx in range(-1, 2):
					for dz in range(-1, 2):
						for k: int in cells.get(Vector2i(cell.x + dx, cell.y + dz), []):
							var trunk := Vector2(trees[k * 5], trees[k * 5 + 1])
							var radius := 2.0 * minf(trees[k * 5 + 3], trees[k * 5 + 2] * 0.625) * (0.05 if trees[k * 5 + 4] > 0.5 else 0.045)
							var reach := radius + (PropField.BALE_RADIUS if prop.kind == "bale" else 0.05)
							var d := at.distance_to(trunk)
							if prop.kind == "fence":
								var along := Vector2(sin(prop.yaw), cos(prop.yaw)) * 2.0
								d = Geometry2D.get_closest_point_to_segment(trunk, at - along, at + along).distance_to(trunk)
							if d < reach:
								through.append("%s at (%.0f, %.0f)" % [prop.kind, at.x, at.y])
		check(spans > 500 and bales > 50, "%s: %d fence spans and %d bales" % [id, spans, bales])
		check(through.is_empty(), "%s: fences through a trunk and bales on one: %s" % [id, through])


func test_corn_is_built_before_it_shows_at_full_boost() -> void:
	# The corn's clumps were built only from 20 m past where they show, the nearest first:
	# at full boost the four or five blocks across the road in a row weren't done in time,
	# and on a slower machine (the web build) the first rows came up 30 m from the car. Now
	# they're built ahead of the car as far as it goes in CornField.LEAD_SECONDS, the ones
	# it'll reach first first. A drive through the corn on Highway 1 at boost speed, one
	# physics tick at a time, with the game's own build budget a tick:
	var root := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	var car := Car.new()
	root.add_child(car)
	car.setup(CarStats.preset("legend"), route)
	var corn := CornField.new()
	root.add_child(corn)
	corn.setup(route, fields, car, null)
	corn.set_physics_process(false)
	corn.set_process(false)
	var speed := Boost.MAX_SPEED
	var s := 6000.0
	car.place_at(s, 1.8)
	corn.warm_up()
	car.linear_velocity = route.tangent_at(s) * speed
	var ahead := corn._wanted_blocks()
	var forward := Vector2(route.tangent_at(s).x, route.tangent_at(s).z)
	var here := Vector2(car.global_position.x, car.global_position.z)
	var first_unbuilt := Vector2i.MAX
	var reach := 0.0
	for b: Vector2i in ahead:
		var mid := (Vector2(b) + Vector2.ONE * 0.5) * CornField.BLOCK - here
		reach = maxf(reach, mid.dot(forward))
		if first_unbuilt == Vector2i.MAX and not corn._blocks.has(b):
			first_unbuilt = b
	check(reach > CornField.BUILD_RADIUS + speed * CornField.LEAD_SECONDS * 0.8,
		"at %.0f mph it wants the corn %.0f m ahead" % [speed * Hud.MPH, reach])
	check(first_unbuilt != Vector2i.MAX and ((Vector2(first_unbuilt) + Vector2.ONE * 0.5) * CornField.BLOCK - here).dot(forward) > 0.0,
		"and builds what's ahead first")
	while s < 12000.0:
		s += speed / 60.0
		car.place_at(s, 1.8)
		car.linear_velocity = route.tangent_at(s) * speed
		corn._stream()
	check(corn.nearest_pop_in >= CornField.CLUMP_GONE,
		"no clumps came up nearer than %.0f m (nearest %.0f m)" % [CornField.CLUMP_GONE, corn.nearest_pop_in])
	root.free()
