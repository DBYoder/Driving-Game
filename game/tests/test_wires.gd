extends "res://tests/test_case.gd"
## Wires and tree crowns (docs/BACKLOG.md A13): the power lines' spans (PowerLines.spans_near,
## crossing, wires_at), what the crop duster flies into (Airspace: the wires, banked or level,
## and the trees' crowns) and flying under a span, paid on the job card.

const DT := 1.0 / 60.0


## Three poles 46 m apart up the z axis (crossarms across it, along x), on flat ground.
func _lines() -> PowerLines:
	var lines := PowerLines.new()
	for z: float in [0.0, 46.0, 92.0]:
		lines.poles.append(Transform3D(Basis(Vector3.RIGHT, Vector3.UP, Vector3.RIGHT.cross(Vector3.UP)), Vector3(0.0, 0.0, z)))
	return lines


func test_the_spans() -> void:
	var lines := _lines()
	check(lines.strung(0) and lines.strung(1) and not lines.strung(2), "pole to pole, the last strung to nothing")
	var near := lines.spans_near(5.0, 30.0)
	check(near.has(0) and near.has(1) and near.size() == 2, "the spans near: %s" % [near])
	var c := lines.crossing(0, Vector3(-20, 5, 23), Vector3(20, 5, 23))
	check(c.is_equal_approx(Vector2(0.5, 0.5)), "crossing the first span at its middle: %s" % c)
	check(lines.crossing(0, Vector3(-20, 5, 50), Vector3(20, 5, 50)).x < 0.0, "past its pole: not across it")
	check(lines.crossing(0, Vector3(-20, 5, 23), Vector3(-10, 5, 23)).x < 0.0, "short of it: not yet")
	var middle := lines.wires_at(0, 0.5)
	var end := lines.wires_at(0, 0.0)
	check_near(end.x, PowerLines.HEIGHT - 0.75, 0.01, "the crossarm's wires at the pole")
	check_near(end.y, PowerLines.HEIGHT + 0.05, 0.01, "the top wire")
	check_near(end.x - middle.x, PowerLines.SAG, 0.01, "sagging in the middle")
	lines.free()


func test_into_the_wires_or_under() -> void:
	var lines := _lines()
	var air := Airspace.new(null, lines)
	var under := []
	air.flew_under.connect(func(i: int): under.append(i))
	var level := Vector3.BACK  # (flying east, the right wing's to the south)
	check(air.check(Vector3(-0.5, 4, 23), Vector3(0.5, 4, 23), level) == "" and under == [0], "low and level: under the wires")
	check(air.check(Vector3(-0.5, 9.5, 23), Vector3(0.5, 9.5, 23), level) == "Flew into the wires", "at their height: into them")
	check(air.check(Vector3(-0.5, 8.0, 23), Vector3(0.5, 8.0, 23), level) == "Flew into the wires", "the fin just under them: into them")
	under.clear()
	check(air.check(Vector3(-0.5, 13, 23), Vector3(0.5, 13, 23), level) == "" and under.is_empty(), "over them: nothing")
	var banked := Vector3(0.0, sin(deg_to_rad(60.0)), cos(deg_to_rad(60.0)))
	check(air.check(Vector3(-0.5, 6, 23), Vector3(0.5, 6, 23), level) == "", "level at 6 m: under")
	check(air.check(Vector3(-0.5, 6, 23), Vector3(0.5, 6, 23), banked) == "Flew into the wires", "banked 60° at 6 m: a wingtip in them")
	under.clear()
	check(air.check(Vector3(-40, 9.5, 23), Vector3(40, 9.5, 23), level) == "" and under.is_empty(), "put back somewhere (a jump), not flown")
	lines.free()


func test_the_plane_into_the_wires() -> void:
	var lines := _lines()
	var plane := CropDuster.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(plane)
	plane.ground_height = func(_p: Vector3) -> float: return 0.0
	plane.airspace = Airspace.new(null, lines)
	plane.place_in_air(Vector3(-60, 9.8, 23), Vector3.RIGHT, 45.0)
	plane.throttle = 0.7
	for i in 120:
		plane.step(DT)
	check(plane.wrecked == "Flew into the wires" and absf(plane.global_position.x) < 2.0, "flown at them: \"%s\" at x %.1f" % [plane.wrecked, plane.global_position.x])
	var low := CropDuster.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(low)
	low.ground_height = func(_p: Vector3) -> float: return 0.0
	low.airspace = Airspace.new(null, lines)
	var under := []
	low.airspace.flew_under.connect(func(i: int): under.append(i))
	low.place_in_air(Vector3(-60, 4.5, 23), Vector3.RIGHT, 45.0)
	low.throttle = 0.7
	for i in 120:
		low.step(DT)
	check(low.wrecked == "" and low.global_position.x > 30.0 and under == [0], "under them: on through (\"%s\", %s)" % [low.wrecked, under])
	var rolling := CropDuster.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(rolling)
	rolling.ground_height = func(_p: Vector3) -> float: return 0.0
	rolling.airspace = low.airspace
	under.clear()
	rolling.place_on_ground(Vector3(-10, 0, 23), Vector3.RIGHT)
	rolling.velocity = Vector3(15.0, 0.0, 0.0)
	for i in 120:
		rolling.step(DT)
	check(rolling.on_ground and rolling.global_position.x > 3.0 and under.is_empty(),
		"rolled under them on its wheels: no bonus (x %.0f, %s)" % [rolling.global_position.x, under])
	plane.free()
	low.free()
	rolling.free()
	lines.free()


func test_the_crowns() -> void:
	var hw22 := RouteData.load_from(Routes.dir("highway22"))
	var air := Airspace.new(hw22, null)
	var trees := hw22.trees
	var k := -1
	for i in trees.size() / 5:
		if trees[i * 5 + 2] > 14.0 and Scenery.crown_radius(trees, i) > 4.0 and trees[i * 5 + 4] < 0.5 \
				and not is_nan(hw22.terrain.height_at(trees[i * 5], trees[i * 5 + 1])):
			k = i
			break
	check(k >= 0, "a big broadleaf tree on Highway 22")
	if k < 0:
		return
	var x := trees[k * 5]
	var z := trees[k * 5 + 1]
	var height := trees[k * 5 + 2]
	var r := Scenery.crown_radius(trees, k)
	var ground := hw22.terrain.height_at(x, z)
	var level := Vector3.BACK  # (flying east, the right wing's to the south)
	var through := func(y: float, off: float) -> String:
		return air.check(Vector3(x - 0.5, ground + y, z + off), Vector3(x + 0.5, ground + y, z + off), level)
	check(through.call(height * 0.65, 0.0) == "Flew into a tree", "through its crown (%.0f m tall, %.1f m across)" % [height, r * 2.0])
	check(through.call(height + 2.0, 0.0) == "", "2 m over its top: clear")
	check(through.call(height * 0.15, CropDuster.WINGSPAN / 2.0 + 0.6) == "", "under its crown, the wing past its trunk: clear (the trunk's a body)")
	check(through.call(height * 0.65, r + CropDuster.WINGSPAN / 2.0 + 1.0) == "", "a wingspan off its side: clear")
	check(through.call(height * 0.65, r * 0.4 + CropDuster.WINGSPAN / 2.0) == "Flew into a tree", "a wingtip into its side")


func test_paid_for_under_the_wires() -> void:
	var o := WorkOrder.new(Rect2(0, 0, 100, 200), Fields.SOYBEANS, "Test's west 20")
	var before: float = o.pay().total
	o.under[12] = true
	o.under[40] = true
	var pay := o.pay()
	check(pay.bonus == 2.0 * WorkOrder.UNDER_BONUS and absf(pay.total - before - pay.bonus) < 0.01, "two spans under: %s" % pay)
	var menus := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menus)
	menus.setup("")
	menus.open_job_card(o, false)
	var text := ""
	var stack: Array[Node] = [menus.job_card]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Label:
			text += (n as Label).text + "\n"
		stack.append_array(n.get_children())
	check(text.contains("Under the wires: 2 at $50") and text.contains("$100"), "on the job card")
	menus.job_card.close()
	menus.free()
