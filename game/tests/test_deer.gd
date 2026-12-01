extends "res://tests/test_case.gd"

var route := RouteData.load_from("res://data/routes/highway1")


func _spots(seed_value: int) -> Array[float]:
	var deer := Deer.new()
	deer.route = route
	deer.reset(seed_value)
	var out: Array[float] = []
	for spot in deer.spots:
		out.append(spot.station)
	deer.free()
	return out


func test_crossings_are_spread_along_the_route() -> void:
	for seed_value in [1, 2, 3, 99]:
		var spots := _spots(seed_value)
		check(spots.size() >= 4, "seed %d: only %d crossings" % [seed_value, spots.size()])
		for i in spots.size():
			check(spots[i] > route.start_station + 400.0 and spots[i] < route.finish_station - 200.0,
				"seed %d: crossing at %.0f is off the route" % [seed_value, spots[i]])
			if i > 0:
				check(spots[i] - spots[i - 1] >= Deer.SPOT_SPACING,
					"seed %d: crossings %.0f m apart" % [seed_value, spots[i] - spots[i - 1]])


func test_most_crossings_are_at_the_creeks() -> void:
	var at_creeks := 0
	var total := 0
	for seed_value in 20:
		for s in _spots(seed_value):
			total += 1
			for b: Array in route.bridges:
				if absf(s - Bridges.deer_station(route, b)) < 1.0:  # (short of a real bridge's rails)
					at_creeks += 1
	check(at_creeks * 2 > total, "%d of %d crossings at creeks" % [at_creeks, total])


func test_same_seed_same_deer() -> void:
	check(_spots(7) == _spots(7), "a run's deer are fixed by its seed")
	check(_spots(7) != _spots(8), "a different run, different deer")


## Whether any vertex of the mesh is this color (they're stored to 8 bits).
func _has_color(mesh: ArrayMesh, color: Color) -> bool:
	for k: Color in mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]:
		if absf(k.r - color.r) < 0.004 and absf(k.g - color.g) < 0.004 and absf(k.b - color.b) < 0.004:
			return true
	return false


func test_a_deer_looks_like_one() -> void:
	# It was a stack of boxes, shaded soft into blobs: a box of a body with a white plank
	# under it, a neck straight up, stub ears; no bucks, and the same coat all year.
	var d := Deer.new()
	d._build_meshes()
	for leg: ArrayMesh in [d._foreleg, d._hind_leg]:
		check_near(Deer.HIP_Y + leg.get_aabb().position.y, 0.0, 0.01, "a leg reaches from its hip to the ground")
	check(d._hind_leg.get_aabb().size.z > d._foreleg.get_aabb().size.z + 0.05, "a hind leg's ham is broader than a foreleg")
	check(d._buck_mesh.get_aabb().end.y > d._mesh.get_aabb().end.y + 0.08, "a buck carries antlers")
	var head_front := d._mesh.get_aabb().position.z
	check(head_front < -0.95, "the head reaches forward, out past the chest (%.2f)" % head_front)
	check(_has_color(d._mesh, Deer.WHITE), "white belly, throat and flag")
	var summer := Condition.preset("summer").deer_coat
	for id: String in ["winter", "harvest"]:
		var c := Condition.preset(id).deer_coat
		check(c.s < summer.s - 0.15, "%s: the gray-brown coat (%s against %s)" % [id, c, summer])
	check(_has_color(d._mesh, summer), "a summer coat")
	d.set_coat(Condition.preset("winter").deer_coat)
	check(_has_color(d._mesh, Deer.WINTER_COAT) and not _has_color(d._mesh, summer), "the winter coat once it's set")
	d.free()


## A drive at `mph` holding the lane through a herd of `herd` crossing at `station` (seeded),
## honking when one's on the road or nearly, within `honk_seconds` ahead (0: never). Returns
## the deer hit.
func _drive_through(seed_value: int, station: float, herd: int, mph: float, honk_seconds := 0.0) -> int:
	var root := Node3D.new()
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child(root)
	tree.current_scene = root  # (where a hit knocks the car's broken parts)
	var car := Car.new()
	root.add_child(car)
	car.setup(CarStats.preset("legend"), route)
	var run := Run.new()
	root.add_child(run)
	run.setup(car, RunTracker.new(route.start_station, route.finish_station, "Test car", ""))
	var traffic := Traffic.new()
	root.add_child(traffic)
	traffic.setup(route, car, run)
	var props := PropField.new()
	root.add_child(props)
	var deer := Deer.new()
	root.add_child(deer)
	deer.setup(route, car, run, props, traffic, seed_value)
	deer.set_physics_process(false)
	deer.spots.clear()
	deer.add_spot(station, 1.0 if seed_value % 2 == 0 else -1.0, herd, false)
	var speed := mph / Hud.MPH
	var s := station - 600.0
	var dt := 1.0 / 60.0
	while s < station + 60.0:
		s += speed * dt
		car.place_at(s, RouteData.LANE)
		car.linear_velocity = route.tangent_at(s) * speed
		car.horn = honk_seconds > 0.0 and deer.danger_ahead(s, speed * honk_seconds) < INF
		deer._physics_process(dt)
	var hits := deer.hits
	tree.current_scene = null
	root.free()
	return hits


func test_deer_are_an_obstacle_not_a_show() -> void:
	# They paced themselves to cross a second or more ahead of the car and waited at the
	# roadside if they couldn't: hold your speed and line and every one missed you. Now each
	# sets its pace as it breaks and runs: a car that holds on through herds of two or three
	# hits a deer in a good share of them, and one that leans on the horn as they come gets by.
	var spot := route.start_station + 3000.0
	var held := 0
	var honked := 0
	var herds := 0
	for seed_value in range(1, 21):
		for mph: float in [55.0, 70.0, 100.0]:
			var herd := 2 + seed_value % 2
			held += int(_drive_through(seed_value, spot, herd, mph) > 0)
			honked += int(_drive_through(seed_value, spot, herd, mph, 2.2) > 0)
			herds += 1
	check(held >= herds / 4 and held <= herds * 3 / 4,
		"holding on, a deer hit in %d of %d herds (a quarter to three quarters)" % [held, herds])
	check(honked == 0, "honking as they come, none (%d of %d)" % [honked, herds])
