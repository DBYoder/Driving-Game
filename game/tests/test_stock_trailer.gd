extends "res://tests/test_case.gd"
## The pickup and the stock trailer it pulls on the haul (docs/BACKLOG.md A8: StockTrailer).

const L := StockTrailer.REACH


func test_the_ball_is_in_the_bed() -> void:
	var stats := CarStats.preset("pickup")
	var h := StockTrailer.hitch_of(stats)
	check_near(h.y - CarModel.ground_y(stats), StockTrailer.HITCH_Y, 0.01, "the ball's as high as the coupler")
	check(h.z > 0.8 and h.z < stats.wheelbase / 2.0, "just ahead of the rear axle (%.2f m back)" % h.z)
	var bed: Array = CarModel.SHAPES.pickup.bed
	var neck_front := h.z - (-StockTrailer.NECK - L)
	check(neck_front > -stats.body_size.z / 2.0 + float(bed[0]) + 0.3, "the neck's front clears the cab (%.2f m back)" % neck_front)


func test_it_follows_the_ball() -> void:
	var axle := Vector3(0.0, 0.0, L)
	for i in 100:
		axle = StockTrailer.drag(axle, Vector3(0.0, 1.1, -i * 0.2), Vector3.FORWARD)
	check(absf(axle.x) < 0.001 and absf(axle.z - (L - 99 * 0.2)) < 0.01, "pulled straight, it comes straight behind")
	# Round a 12 m circle: it cuts inside the ball's (off-tracking).
	var r := 12.0
	axle = Vector3(r, 0.0, L)
	for i in 800:
		var a := i * 0.005
		axle = StockTrailer.drag(axle, Vector3(r * cos(a), 0.0, -r * sin(a)), Vector3.FORWARD)
	check_near(Vector2(axle.x, axle.z).length(), sqrt(r * r - L * L), 0.3, "round a corner it cuts inside")
	# Backing up straight, it's pushed straight back; a little off, it swings further off.
	axle = Vector3(0.0, 0.0, L)
	for i in 50:
		axle = StockTrailer.drag(axle, Vector3(0.0, 0.0, i * 0.1), Vector3.FORWARD)
	check(absf(axle.x) < 0.001 and absf(axle.z - (L + 4.9)) < 0.01, "backed straight, straight back")
	axle = Vector3(0.3, 0.0, L)
	for i in 50:
		axle = StockTrailer.drag(axle, Vector3(0.0, 0.0, i * 0.1), Vector3.FORWARD)
	check(axle.x > 0.5, "backed a little crooked, it swings further off (%.2f m)" % axle.x)


## A pickup on a flat slab with the trailer hooked on, and `poles` (x, z) standing about.
func _rig(poles: Array = []) -> Array:
	var root := Node3D.new()
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child(root)
	var ground := StaticBody3D.new()
	ground.collision_layer = 1 << (Car.WORLD_LAYER - 1)
	var slab := CollisionShape3D.new()
	slab.shape = BoxShape3D.new()
	(slab.shape as BoxShape3D).size = Vector3(400.0, 1.0, 400.0)
	slab.position = Vector3(0.0, -0.5, 0.0)
	ground.add_child(slab)
	for p: Vector2 in poles:
		var pole := CollisionShape3D.new()
		pole.shape = CylinderShape3D.new()
		(pole.shape as CylinderShape3D).radius = 0.15
		(pole.shape as CylinderShape3D).height = 8.0
		pole.position = Vector3(p.x, 4.0, p.y)
		ground.add_child(pole)
	root.add_child(ground)
	var car := Car.new()
	root.add_child(car)
	car.setup(CarStats.preset("pickup"), RouteData.load_from("res://data/routes/highway1"))
	car.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, -CarModel.ground_y(car.stats), 0.0))
	var trailer := StockTrailer.new()
	root.add_child(trailer)
	trailer.hook(car)
	return [root, car, trailer]


func test_it_hooks_on_behind() -> void:
	var rig := _rig()
	var car: Car = rig[1]
	var trailer: StockTrailer = rig[2]
	var ball := car.global_transform * trailer.hitch
	var coupler := trailer.global_transform * Vector3(0.0, StockTrailer.HITCH_Y, -L)
	check(coupler.distance_to(ball) < 0.05, "its coupler's on the ball (%.3f m off)" % coupler.distance_to(ball))
	check(absf(trailer.global_position.y) < 0.02 and trailer.global_position.z > car.global_position.z + 5.0,
		"on the ground behind (%s)" % trailer.global_position)
	check(absf(trailer.global_basis.y.y - 1.0) < 0.001, "level")
	(rig[0] as Node).free()


func test_it_jackknifes_only_so_far() -> void:
	var rig := _rig()
	var car: Car = rig[1]
	var trailer: StockTrailer = rig[2]
	var knocks: Array[float] = []
	trailer.struck.connect(func(d: float): knocks.append(d))
	car.linear_velocity = Vector3(0.0, 0.0, -2.0)
	for i in 60:  # (swung round on the spot: never in life, but it's the stop that's being looked at)
		car.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(i * 3.0)), car.global_position)
		trailer._physics_process(1.0 / 60.0)
	check_near(absf(trailer.hitch_angle), StockTrailer.MAX_ANGLE, 0.001, "it stops at the bed's side")
	check(knocks.size() == 1 and knocks[0] == StockTrailer.JACKKNIFE, "and knocks the once (%s)" % [knocks])
	(rig[0] as Node).free()


func test_it_runs_into_things() -> void:
	var clear := _rig()
	(clear[1] as Car).linear_velocity = Vector3(0.0, 0.0, -4.0)
	(clear[2] as StockTrailer)._physics_process(1.0 / 60.0)
	check(not (clear[2] as StockTrailer).blocked, "the ground's not in its way")
	(clear[0] as Node).free()
	var rig := _rig([Vector2(StockTrailer.WIDTH / 2.0, 6.5)])  # (a pole on the line of its right side)
	var car: Car = rig[1]
	var trailer: StockTrailer = rig[2]
	var knocks: Array[float] = []
	trailer.struck.connect(func(d: float): knocks.append(d))
	for i in 3:
		car.linear_velocity = Vector3(0.0, 0.0, -4.0 if i == 0 else -3.0)
		trailer._physics_process(1.0 / 60.0)
	check(trailer.blocked, "it's up against the pole")
	check(knocks.size() == 1 and is_equal_approx(knocks[0], StockTrailer.HIT.x + StockTrailer.HIT.y * 4.0), "a knock, the once (%s)" % [knocks])
	check(car.linear_velocity.length() <= StockTrailer.CRAWL + 0.01, "the rig's held to a crawl")
	(rig[0] as Node).free()


func test_cattle_in_it() -> void:
	var trailer := StockTrailer.new()
	trailer._build()
	trailer.load_cattle(16, 560.0, ["Angus", "Hereford"])
	var shown := 0
	for node in trailer._cattle.get_children():
		var mm := (node as MultiMeshInstance3D).multimesh
		shown += mm.instance_count
		for i in mm.instance_count:
			var p := mm.get_instance_transform(i).origin
			check(absf(p.x) < StockTrailer.WIDTH / 2.0 - 0.3 and p.z > StockTrailer.BOX.x and p.z < StockTrailer.BOX.y,
				"inside the box: %s" % p)
	check(shown == StockTrailer.MAX_SHOWN and trailer._cattle.get_child_count() == 2, "%d head, two colors" % shown)
	trailer.free()
