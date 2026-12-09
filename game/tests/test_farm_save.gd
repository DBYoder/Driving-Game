extends "res://tests/test_case.gd"
## The career save (docs/COLLECTION_PLAN.md §4.5, item 22): the farm written and read back
## carries on exactly as it would have; a sale left midway is over; the file next to the
## records; one it can't read; the milestones; losing the farm to the bank; and the menus
## (read back, saved, started over, on the records screen).

const DIR := "user://test_farm_save"

var market := CattleMarket.new()


## A farm a few weeks on: cattle bought, some out on grass, hay bought, a sale gone to.
func _farm_a_while() -> Farm:
	var farm := Farm.start("2026-12-10", market, 7)
	var lot := Lot.new()
	lot.head = 25
	lot.weight = 480.0
	lot.sex = "heifer"
	lot.vacc = 0
	lot.weaned = false
	lot.sources = 3
	farm.buy(lot, 340.0)
	farm.move(farm.pens[1], farm.pastures()[0])
	var bale := Lot.new()
	bale.head = 20
	bale.hay = Hay.of("alfalfa", 20, 0.7, 0.0)
	farm.buy_hay(bale, 110.0)
	for i in 3:
		farm.week()
	farm.pens[0].sell = "sorted"
	var lots := farm.consign(market)
	farm.sold(lots[1], 330.0)
	farm.no_sale(lots[0])
	farm.sale_over()
	farm.market_report(market)
	return farm


func _again(farm: Farm) -> Farm:
	return FarmSave.unpack(bytes_to_var(var_to_bytes(FarmSave.pack(farm))), CattleMarket.new())


func test_read_back_it_carries_on() -> void:
	var farm := _farm_a_while()
	var back := _again(farm)
	check(back.date == farm.date and back.day == farm.day and back.cash == farm.cash and back.seed_value == farm.seed_value,
		"the date, the money, the seed (%s, %s)" % [back.date, back.cash])
	check(back.pens.size() == farm.pens.size() and back.pastures().size() == 2 and back.head() == farm.head(), "the pens and pastures, %d head" % back.head())
	for i in farm.pens.size():
		var a := farm.pens[i]
		var b := back.pens[i]
		check(b.name == a.name and b.ration == a.ration and b.cattle.size() == a.cattle.size() and (b is Pasture) == (a is Pasture),
			"%s: %s" % [b.name, b.describe()])
		for k in a.cattle.size():
			if FarmSave._vars(a.cattle[k]) != FarmSave._vars(b.cattle[k]):
				check(false, "%s's head %d the same" % [a.name, k])
				break
	check(FarmSave._vars(back.pastures()[0]) == FarmSave._vars(farm.pastures()[0]), "the grass")
	check(back.hay.size() == farm.hay.size() and is_equal_approx(back.bales(), farm.bales()) and back.hay[-1].kind == "alfalfa", "the hay in the barn")
	check(FarmSave._vars(back.hay_field) == FarmSave._vars(farm.hay_field), "the hay ground")
	check(FarmSave._vars(back.bank) == FarmSave._vars(farm.bank) and back.bank.fees.has("no-sale"), "the bank: %s" % [back.bank.fees])
	check(back.notes == farm.notes and back.notes is Array[String], "the week's notes")
	check(back.report != null and back.report.date == farm.report.date and back.report.lines() == farm.report.lines(), "the market report")
	check(back.weather.week(back.date) == farm.weather.week(farm.date), "the weather")
	check(back.started == "2026-12-10" and back.weeks == 3, "started Dec 10, 3 weeks fed")
	for i in 6:
		farm.week()
		back.week()
	check(back.cash == farm.cash and back.head() == farm.head() and back.notes == farm.notes and back.died == farm.died,
		"six weeks on, it's gone exactly the same: %s vs %s" % [back.cash, farm.cash])
	check(back.pens.all(func(p: Pen): return is_equal_approx(p.weight(), farm.pens[back.pens.find(p)].weight())), "the same weights")


func test_a_sale_left_midway() -> void:
	var farm := Farm.start("2026-12-10", market, 7)
	farm.pens[0].sell = "one"
	var ring := SaleRingScreen.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ring)
	ring.setup(12)
	ring.open("", farm)
	ring.next_lot()
	ring.next_lot()
	check(farm.sale_lot == 3, "the ring's on lot 3")
	var back := _again(farm)
	check(not back.to_sale and back.pens[0].sell == "", "read back, the sale went on without you")
	ring.free()
	var hay := HaySaleScreen.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(hay)
	hay.setup()
	hay.open(farm)
	check(farm.hay_lot == 1 and _again(farm).hay_to_sale == false, "and the hay sale")
	hay.free()
	farm.week()
	check(farm.sale_lot == 0 and farm.hay_lot == 0 and _again(farm).to_sale, "a week on, the next ones are to go to")


func test_the_file() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var path := FarmSave.path_for(DIR.path_join("records.cfg"))
	check(path == DIR.path_join("barn_farm.sav") and FarmSave.path_for("") == "", "beside the records (%s)" % path)
	var farm := _farm_a_while()
	check(FarmSave.save(farm, path) and FarmSave.exists(path) and not FileAccess.file_exists(path + ".tmp"), "saved")
	var back := FarmSave.load_farm(path, CattleMarket.new())
	check(back != null and back.date == farm.date and back.cash == farm.cash, "and read back")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_var({"version": FarmSave.VERSION + 1})
	file.close()
	check(FarmSave.load_farm(path, CattleMarket.new()) == null, "one from another version: none")
	file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string("not a farm")
	file.close()
	check(FarmSave.load_farm(path, CattleMarket.new()) == null, "nor one it can't read")
	FarmSave.erase(path)
	check(not FarmSave.exists(path) and FarmSave.load_farm(path, market) == null and not FarmSave.save(farm, ""), "gone; and none in the tests")
	DirAccess.remove_absolute(DIR)


func test_the_milestones() -> void:
	var farm := Farm.start("2026-12-10", market, 7)
	farm.cash += 100000.0
	farm.week()
	check(farm.goal == 1 and farm.notes.any(func(n: String): return n.contains("past $100,000. Next, $250,000.")), "%s" % [farm.notes])
	check(farm.best_worth == farm.net_worth() and farm.best_worth > 100000.0, "your best: %s" % farm.best_worth)
	farm.cash -= 50000.0
	farm.week()
	check(farm.goal == 1 and farm.best_worth > farm.net_worth(), "a milestone's passed once; your best stays")


func test_lost_to_the_bank() -> void:
	var farm := Farm.start("2026-12-10", market, 7)
	for pen: Pen in farm.pens:
		pen.cattle.clear()
	farm.bank.over_weeks = Bank.CALL_WEEKS - 1
	farm.cash = -farm.bank.line - 50000.0
	farm.week()
	check(farm.lost and farm.notes[0].begins_with("The bank's taken it all"), farm.notes[0])


func test_the_menus() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var records := DIR.path_join("records.cfg")
	var path := FarmSave.path_for(records)
	FarmSave.erase(path)
	var menus := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menus)
	menus.setup(records)
	menus.farm_game.open_farm()
	var farm := menus.farm_game.farm
	check(FarmSave.exists(path), "the farm's screen saves it")
	menus.farm_game._on_farm("week")
	check(FarmSave.load_farm(path, CattleMarket.new()).date == farm.date, "a week on, saved again (%s)" % farm.date)
	check(menus.farm_game.farm_record().begins_with("\nYour farm: 1 week since Thursday, December"), menus.farm_game.farm_record())
	menus.free()
	var again := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(again)
	again.setup(records)
	again.farm_game.open_farm()
	check(again.farm_game.farm.date == farm.date and again.farm_game.farm.seed_value == farm.seed_value and again.farm_game.farm.cash == farm.cash, "read back the next time")
	again.farm_game.farm_menu.close()
	again.farm_game.farm_title.open(Menus._line(again.farm_game.farm_title, "new"))
	again.farm_game.farm_title.accept()
	check(again.farm_game.farm_title.visible and again.farm_game.farm.date == farm.date and again.farm_game.farm_title._subtitle.text.begins_with("Press again"),
		"Start a new farm: once, it asks")
	again.farm_game.farm_title.move(1)
	check(again.farm_game.farm_title._subtitle.text.begins_with(Challenge.describe_date(farm.date)), "moving off, it doesn't: %s" % again.farm_game.farm_title._subtitle.text)
	again.farm_game.farm_title.move(-1)
	again.farm_game.farm_title.accept()
	again.farm_game.farm_title.accept()
	check(again.farm_game.farm_menu.visible and again.farm_game.farm.weeks == 0 and again.farm_game.farm != null and FarmSave.load_farm(path, CattleMarket.new()).weeks == 0,
		"twice: a new farm, saved over the old one")
	again.farm_game.farm.lost = true
	var date := again.farm_game.farm.date
	again.farm_game._on_farm("week")
	check(again.farm_game.farm.date == date and again.farm_game.farm_menu._subtitle.text.begins_with("The bank's taken the farm"), "a farm that's lost goes nowhere")
	again.free()
	FarmSave.erase(path)
	DirAccess.remove_absolute(DIR)
