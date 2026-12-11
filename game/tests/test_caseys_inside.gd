extends "res://tests/test_case.gd"
## Inside the Casey's (scripts/world/caseys_inside.gd), where the hub is: its floor over the
## lot's concrete, the camera framing each line's thing right of the menu panel, the sale
## bill and the top scores on the board; and main's choice of the hub's route.

const Main := preload("res://scripts/main.gd")
const PATH := "user://test_caseys_records.cfg"

var hw22 := RouteData.load_from(Routes.dir("highway22"))


func _store() -> Array:
	var landmarks := Landmarks.new()
	landmarks.setup(hw22)
	var inside := CaseysInside.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(inside)
	inside.setup(landmarks.caseys)
	return [landmarks, inside]


func test_the_floor_is_over_the_lot() -> void:
	var made := _store()
	var landmarks: Landmarks = made[0]
	var inside: CaseysInside = made[1]
	check(not landmarks.caseys.is_empty(), "Highway 22's landmarks have the Casey's")
	var low := INF
	for i in 27:
		for j in 14:
			var p := inside.global_transform * Vector3(-13.0 + i, CaseysInside.FLOOR, -6.5 + j)
			low = minf(low, p.y - (hw22.terrain.height_at(p.x, p.z) + 0.07))
	check(low > 0.0, "the lot's concrete stays under the floor everywhere inside (%.2f m clear)" % low)
	inside.free()
	landmarks.free()


func test_each_line_frames_its_thing() -> void:
	var made := _store()
	var landmarks: Landmarks = made[0]
	var inside: CaseysInside = made[1]
	var aspect := inside.get_viewport().get_visible_rect().size.aspect()
	for id: String in CaseysInside.POSES:
		inside.frame(id, true)
		var pose: Array = CaseysInside.POSES[id]
		var eye: Vector3 = pose[0]
		check(absf(eye.x) < inside.width / 2.0 - 0.3 and absf(eye.z) < inside.depth / 2.0 - 0.3
			and eye.y > 1.0 and eye.y < CaseysInside.CEILING, "%s: the camera's in the store" % id)
		var at := inside.camera.global_transform.affine_inverse() * (inside.global_transform * Vector3(pose[1]))
		var half := atan(tan(deg_to_rad(inside.camera.fov) / 2.0) * aspect)
		var across := atan2(at.x, -at.z)
		check(at.z < 0.0 and across > 0.05 and across < half * 0.8,
			"%s: its thing's in view, right of the menu panel (%.0f° of %.0f°)" % [id, rad_to_deg(across), rad_to_deg(half)])
	inside.frame("nothing", true)
	check(inside.camera.fov == CaseysInside.POSES.driving[2], "an unknown line: the map rack")
	inside.free()
	landmarks.free()


func test_the_board() -> void:
	var bill := CaseysInside.sale_bill(SaleRingScreen.daily_sale("2026-12-10", CattleMarket.new()))
	check(bill.begins_with("KALONA SALES BARN\nThursday, December 10\nCattle at 9:00 AM"), bill.left(60))
	var lots := 0
	for line: String in bill.split("\n"):
		lots += 1 if line.ends_with("#") else 0
	check(lots >= 6 and lots <= 10, "the early consignments: the biggest feeders, fats, bred cows and cows (%d)" % lots)
	check(bill.ends_with("Lunchroom open"), "and the hay sale")
	check(CaseysInside.top_scores("") == "TOP SCORES\nNobody yet. Be the first.", "no records yet")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	var cfg := ConfigFile.new()
	var key := Routes.records_key(CarStats.preset(CarStats.CARS[0]).display_name, "highway22")
	cfg.set_value("best_scores", key, 12345)
	cfg.set_value("best_times", key, 400.5)
	cfg.save(PATH)
	BarnRecords.add_sale(PATH, "2026-12-10", 2500.0, 52)
	var scores := CaseysInside.top_scores(PATH)
	check(scores.contains("6:40.5") and scores.contains("12,345"), "the best run on Highway 22: %s" % scores)
	check(scores.split("\n").size() == 3 and scores.ends_with("Sale barn: +$2,500"), "and the best sale day: %s" % scores)
	var made := _store()
	var inside: CaseysInside = made[1]
	inside.refresh(PATH, "2026-12-10")
	check(inside._bill.text == bill and inside._scores.text == scores, "pinned up on the board")
	inside.free()
	(made[0] as Landmarks).free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


func test_the_hub_is_in_kalona() -> void:
	check(Main.hub_route("highway1") == "highway22", "Highway 1's world hasn't the Casey's: the hub's on Highway 22")
	check(Main.hub_route("highway22") == "highway22" and Main.hub_route("highway22_east") == "highway22_east",
		"either way on Highway 22's the same town")
	check(Main._boots_to_hub({}), "the game starts at the hub")
	for opt: String in ["title", "garage", "challenge", "car", "screenshot"]:
		check(not Main._boots_to_hub({opt: true}), "but not with --%s" % opt)
