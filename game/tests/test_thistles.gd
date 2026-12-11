extends "res://tests/test_case.gd"
## Thistles in the pastures (docs/BACKLOG.md A22): how they spread and what they cost the
## grass, spraying them by the season, the farm's week and its news, the Pastures screen,
## and the save.

var market := CattleMarket.new()


## A pasture with no cattle on it, `thistles` of it in them.
func _pasture(thistles := Pasture.THISTLE_START, condition := 1.0) -> Pasture:
	var p := Pasture.new("North pasture", 40.0)
	p.grass = 1500.0
	p.thistles = thistles
	p.condition = condition
	return p


## A year of weeks grazed (no cattle) from January 7: the thistles at its end.
func _a_year(p: Pasture) -> float:
	var day := CattleMarket.day_of_year("2027-01-07")
	for w in 52:
		p.graze(day + w * 7)
		p.condition = minf(p.condition, 1.0)
	return p.thistles


func test_they_spread() -> void:
	var p := _pasture()
	var april := CattleMarket.day_of_year("2027-04-01")
	var jan := CattleMarket.day_of_year("2027-01-07")
	p.graze(jan)
	check_near(p.thistles, Pasture.THISTLE_START, 0.0001, "not in the winter")
	var one := _a_year(_pasture())
	check(one > 0.14 and one < 0.25, "let be a summer: from %d%% to %d%%" % [roundi(Pasture.THISTLE_START * 100.0), roundi(one * 100.0)])
	var q := _pasture()
	_a_year(q)
	_a_year(q)
	var three := _a_year(q)
	check(three > 0.45 and three <= Pasture.THISTLE_MOST, "three summers: most of it (%d%%)" % roundi(three * 100.0))
	var thin := _pasture(Pasture.THISTLE_START, 0.5)
	var day := CattleMarket.day_of_year("2027-05-06")
	var healthy := _pasture()
	thin.graze(day)
	healthy.graze(day)
	check(thin.thistles > healthy.thistles + (healthy.thistles - Pasture.THISTLE_START) * 0.4, "faster where it's overgrazed (%.4f, %.4f)" % [thin.thistles, healthy.thistles])
	var clean := _pasture(0.0)
	var bad := _pasture(0.4)
	check_near(bad.growth(april + 30), clean.growth(april + 30) * 0.6, 0.01, "40% thistles: 40% less grass")
	check(Pasture.thistles_text(0.05) == "a few thistles, about 5% of it" and Pasture.thistles_text(0.15).begins_with("thistles spreading")
		and Pasture.thistles_text(0.4).begins_with("bad with thistles") and Pasture.thistles_text(0.001).ends_with("about 1% of it"), "described")


func test_spraying_by_the_season() -> void:
	check(Pasture.kill(CattleMarket.day_of_year("2027-01-15")) == 0.0, "January: they're down, nothing to spray")
	check(Pasture.kill(CattleMarket.day_of_year("2027-04-20")) == Pasture.KILL_ROSETTE, "April: rosettes")
	check(Pasture.kill(CattleMarket.day_of_year("2027-07-15")) == Pasture.KILL_BOLTED, "July: bolted, in flower")
	check(Pasture.kill(CattleMarket.day_of_year("2027-09-20")) == Pasture.KILL_ROSETTE, "September: rosettes again")
	check(Pasture.kill(CattleMarket.day_of_year("2027-12-02")) == 0.0, "December: nothing")
	var p := _pasture(0.3)
	check(p.spray(CattleMarket.day_of_year("2027-01-15"), "2027-01-14") == 0.0 and p.thistles == 0.3 and p.sprayed_on == "", "not in the winter")
	check_near(p.spray(CattleMarket.day_of_year("2027-04-22"), "2027-04-22"), 0.27, 0.0001, "the spring: 90% of them")
	check_near(p.thistles, 0.03, 0.0001, "3% left")
	check(p.sprayed_on == "2027-04-22", "when")
	p.spray(CattleMarket.day_of_year("2027-09-23"), "2027-09-23")
	check_near(p.thistles, Pasture.THISTLE_SEED, 0.0001, "never under the seed in the ground")
	var summer := _pasture(0.3)
	summer.spray(CattleMarket.day_of_year("2027-07-15"), "2027-07-15")
	check_near(summer.thistles, 0.15, 0.0001, "in flower, half of them")
	var few := _pasture(0.005)
	few.spray(CattleMarket.day_of_year("2027-04-22"), "2027-04-22")
	check(few.thistles <= 0.005, "a spray never brings more")
	check_near(p.spray_cost(true), 40.0 * (Pasture.HIRE + Pasture.PRODUCT), 0.01, "hired: the rig and the 2,4-D ($%.0f)" % p.spray_cost(true))
	check_near(p.spray_cost(false), 40.0 * Pasture.PRODUCT, 0.01, "yourself: the 2,4-D ($%.0f)" % p.spray_cost(false))
	var sprayed := _pasture()
	sprayed.thistles = 0.2
	sprayed.spray(CattleMarket.day_of_year("2027-04-22"), "2027-04-22")
	var left := _a_year(sprayed)
	check(left < 0.12, "sprayed in the spring, a year on there's fewer than the start's twice (%d%%)" % roundi(left * 100.0))


func test_the_farm_sprays_them() -> void:
	var farm := Farm.start("2027-04-22", market, 7)
	var north := farm.pastures()[0] as Pasture
	check(north.thistles == Pasture.THISTLE_START, "a new farm's: a few")
	var cash := farm.cash
	north.thistles = 0.2
	var cleared := farm.spray_pasture(north)
	check_near(cleared, 0.18, 0.0001, "sprayed")
	check_near(farm.cash, cash - north.spray_cost(true), 0.01, "hired: paid for")
	check(farm.spray_pasture(north) == 0.0 and farm.cash == cash - north.spray_cost(true), "once a week")
	var creek := farm.pastures()[1] as Pasture
	cash = farm.cash
	farm.spray_pasture(creek, false)
	check_near(farm.cash, cash - creek.spray_cost(false), 0.01, "with your own drone: the 2,4-D")
	var winter := Farm.start("2026-12-10", market, 7)
	cash = winter.cash
	check(winter.spray_pasture(winter.pastures()[0] as Pasture) == 0.0 and winter.cash == cash, "December: nothing to spray, nothing paid")


func test_the_weeks_news() -> void:
	var farm := Farm.start("2027-05-06", market, 7)
	var north := farm.pastures()[0] as Pasture
	north.thistles = 0.199
	farm.to_sale = false
	farm.week()
	check(farm.notes.any(func(n: String): return n.begins_with("The thistles are spreading in North pasture: about 2")), "%s" % [farm.notes])
	check(not farm.notes.any(func(n: String): return n.contains("Creek pasture") and n.contains("thistles")), "the creek pasture's still a few")
	north.thistles = 0.299
	farm.week()
	check(farm.notes.any(func(n: String): return n.begins_with("The county weed commissioner's sent a notice: the thistles in North pasture")),
		"past 30%%: the county weed commissioner (%s)" % [farm.notes])
	farm.week()
	check(not farm.notes.any(func(n: String): return n.contains("weed commissioner")), "once")
	var fall := Farm.start("2027-09-02", market, 7)
	(fall.pastures()[0] as Pasture).thistles = 0.12
	fall.to_sale = false
	fall.week()
	check(fall.notes.any(func(n: String): return n == "The thistles in North pasture are rosettes again: the fall's a good time to spray them."),
		"September: rosettes again (%s)" % [fall.notes])
	fall.week()
	check(not fall.notes.any(func(n: String): return n.contains("rosettes again")), "said once")


func test_the_pastures_screen() -> void:
	var menus := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menus)
	menus.setup("")
	var game := menus.farm_game
	game.farm_title.open(Menus._line(game.farm_title, "farm"))
	game.farm_title.accept()
	game.farm_menu.open(Menus._line(game.farm_menu, "move"))
	game.farm_menu.accept()
	check(QaMenus._texts(game.move_menu).has("Thistles") and QaMenus._texts(game.move_menu).has("5%"), "Move cattle's pastures: their thistles")
	game.move_menu.open(Menus._line(game.move_menu, "pastures"))
	game.move_menu.accept()
	var screen := game.pastures_menu
	screen.open(Menus._line(screen, "spray0"))
	check(screen.visible and screen._subtitle.text.ends_with("The thistles are down for the winter, nothing to spray"), screen._subtitle.text)
	check(screen.items[1].text == "North pasture: nothing to spray till the spring", screen.items[1].text)
	var texts := QaMenus._texts(screen)
	check(texts.has("North pasture, 40 acres (rented)") and texts.has("5%") and texts.has("never"), "the card: each pasture, its thistles, never sprayed")
	check(texts.any(func(t: String): return t.contains("noxious weeds under Iowa's weed law") and t.contains("$10.50 an acre")), "how it's done, and the prices")
	var cash := game.farm.cash
	screen.accept()
	check(game.farm.cash == cash and screen._subtitle.text.begins_with("The thistles are down for the winter"), "pressed in December: nothing")
	var farm := game.farm
	farm.set_date("2027-04-22")
	var north := farm.pastures()[0] as Pasture
	north.thistles = 0.2
	game.open_pastures(Menus._line(screen, "spray0"))
	check(screen._subtitle.text.ends_with("The thistles are rosettes: a spray kills most of them"), screen._subtitle.text)
	check(screen.items[1].text == "Hire North pasture sprayed: %s" % SaleRingScreen._money(north.spray_cost(true)), screen.items[1].text)
	screen.accept()
	check(screen._subtitle.text == "North pasture sprayed, for %s: about 20%% of it was thistles, about 2%% now." % SaleRingScreen._money(north.spray_cost(true)),
		screen._subtitle.text)
	check(screen.items[1].text == "North pasture: sprayed this week" and QaMenus._texts(screen).has("April 22"),
		"sprayed this week, and when")
	cash = farm.cash
	screen.accept()
	check(farm.cash == cash and screen._subtitle.text == "North pasture's been sprayed this week.", "not again")
	farm.set_date("2027-07-15")
	game.open_pastures(Menus._line(screen, "spray0"))
	check(screen._subtitle.text.ends_with("bolted and in flower: a spray kills about half"), screen._subtitle.text)
	var tall := screen._panel.get_combined_minimum_size().y
	check(tall <= 720.0, "fits 720 high (%d)" % tall)
	screen.back()
	check(game.move_menu.visible and game.move_menu.selected_id() == "pastures", "Esc: back to Move cattle")
	north.thistles = 0.12
	game.move_menu.back()
	check(QaMenus._texts(game.farm_menu).any(func(t: String): return t.begins_with("Grass:") and t.contains("resting, thistles 12%")),
		"past a tenth, the farm's screen says so")
	menus.free()


func test_saved() -> void:
	var farm := Farm.start("2027-04-22", market, 7)
	var north := farm.pastures()[0] as Pasture
	north.thistles = 0.2
	farm.spray_pasture(north)
	var back := FarmSave.unpack(bytes_to_var(var_to_bytes(FarmSave.pack(farm))), CattleMarket.new())
	var b := back.pastures()[0] as Pasture
	check_near(b.thistles, north.thistles, 0.00001, "the thistles")
	check(b.sprayed_on == "2027-04-22", "and when it was sprayed")
	var old := FarmSave.pack(farm)
	for pen: Dictionary in old.pens:
		(pen.vars as Dictionary).erase("thistles")
		(pen.vars as Dictionary).erase("sprayed_on")
	var from_old := FarmSave.unpack(old, CattleMarket.new())
	check(from_old != null and (from_old.pastures()[0] as Pasture).thistles == Pasture.THISTLE_START, "a farm saved before them: a few")
