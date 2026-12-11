extends "res://tests/test_case.gd"
## The Kalona hub (Menus.hub): where the game starts, with the driving game and the sale barn
## in it; and the records, kept by game (BarnRecords for the sale barn's).

const PATH := "user://test_barn_records.cfg"


func _menus(path := "") -> Menus:
	var menus := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menus)
	menus.setup(path)
	return menus


func test_the_games() -> void:
	var menus := _menus()
	var ids: Array = menus.hub.items.map(func(it): return it.id)
	check(ids.slice(0, 3) == ["driving", "farm", "duster"], "the games first: the driving game, your farm, the crop duster (%s)" % [ids])
	check(ids.has("records") and ids.has("settings"), "then the records and the settings")
	check(menus.driving.title.items.all(func(it): return it.id != "farm" and it.id != "barn"), "the farm's off the driving game's title screen")
	menus.hub.open()
	menus.hub.accept()
	check(menus.driving.title.visible and not menus.hub.visible, "Highways 1 & 22 opens the driving game's title screen")
	check(menus.driving.title.items[-1].id == "hub", "which ends with Back to Kalona")
	menus.driving.title.back()
	check(menus.driving.title.selected_id() == "hub", "Esc goes over to it")
	menus.driving.title.accept()
	check(menus.hub.visible and not menus.driving.title.visible and menus.hub.selected_id() == "driving", "and back to the hub, on the driving game")
	menus.hub.open(ids.find("duster"))
	menus.hub.accept()
	var title := menus.duster_title
	check(title.visible and not menus.hub.visible, "Crop dusting opens its start screen")
	title.accept()
	check(title.visible and title._subtitle.text.contains("airpark"), "with nothing to fly it (no main), the crop duster says where it flies from")
	var flew := []
	menus.fly.connect(func(day: String): flew.append(day))
	title.accept()
	title.open(Menus._line(title, "free"))
	title.accept()
	check(flew == [Challenge.today(), ""], "and with main there, it asks for today's job, or free jobs (%s)" % [flew])
	title.open(Menus._line(title, "back"))
	title.accept()
	check(menus.hub.visible and not title.visible and menus.hub.selected_id() == "duster", "Back to Kalona: the hub, on Crop dusting")
	menus.hub.back()
	check(menus.hub.selected_id() == ids[-1], "Esc on the hub: over to the last line")
	menus.free()


## Every game's screens count as a menu being up (main: no pausing, driving or touch pad under
## one), and close_all closes them all. The bank and How it works didn't, once.
func test_every_screen_counts() -> void:
	var menus := _menus()
	menus.close_all()
	check(not menus.any_open(), "none up")
	menus.farm_game.open_farm()
	for id: String in ["bank", "help", "rations", "hay", "sell", "move"]:
		menus.farm_game.farm_menu.open(Menus._line(menus.farm_game.farm_menu, id))
		menus.farm_game.farm_menu.accept()
		check(not menus.farm_game.farm_menu.visible and menus.any_open(), "%s: a menu's up" % id)
		menus.close_all()
		check(not menus.any_open() and menus.farm_game.screens().all(func(s: CanvasLayer): return not s.visible), "%s: closed with the rest" % id)
	for m: Menu in [menus.hub, menus.settings, menus.records, menus.driving.title, menus.driving.pause, menus.driving.daily,
			menus.duster_title, menus.job_card]:
		m.open()
		check(menus.any_open(), "%s: up" % m._title.text)
		menus.close_all()
		check(not m.visible and not menus.any_open(), "and closed")
	menus.free()


func test_records_by_game() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	check(BarnRecords.read(PATH).sales == 0 and BarnRecords.describe(PATH).begins_with("No sales yet"), "no sales yet")
	check(BarnRecords.add_sale(PATH, "2026-12-10", 1200.0, 40), "your first sale is your best")
	check(not BarnRecords.add_sale(PATH, "2026-12-17", -300.0, 25), "a worse one isn't")
	check(BarnRecords.add_sale(PATH, "2026-12-24", 2500.0, 52), "a better one is")
	var r := BarnRecords.read(PATH)
	check(r.sales == 3 and r.head == 117 and r.best_score == 2500.0 and r.best_date == "2026-12-24", "they add up: %s" % r)
	check(BarnRecords.describe(PATH) == "Best day: +$2,500 (Thursday, December 24)\n3 sales, 117 head bought", BarnRecords.describe(PATH))
	var menus := _menus(PATH)
	menus.hub.open(menus.hub.items.find_custom(func(it): return it.id == "records"))
	menus.hub.accept()
	check(menus.records.visible and menus.barn_records.text == BarnRecords.describe(PATH), "the records screen has the sale barn's")
	menus.records.back()
	check(menus.hub.visible and menus.hub.selected_id() == "records", "and goes back to the hub")
	check(not BarnRecords.add_sale("", "2026-12-10", 99999.0, 1) and BarnRecords.read("").sales == 0, "tests keep nothing")
	menus.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


func test_a_finished_sale_counts() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	var ring := SaleRingScreen.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ring)
	ring.setup(9)
	ring.records_path = PATH
	ring.open()
	while not ring.finished:
		ring.skip_ahead()
	check(ring.best_day and ring.result.ends_with("Your best day yet!"), "your first sale day: your best yet")
	check(BarnRecords.read(PATH).sales == 1, "and it's in the records")
	ring.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
