extends "res://tests/test_case.gd"
## Grass and pastures (docs/COLLECTION_PLAN.md §4.4, item 17): the grass growing by the
## season, the cattle grazing it, overgrazing and resting it, the rent, moving cattle out to
## grass and back, and the screens.

var market := CattleMarket.new()


## A pasture of `acres` with `grass` lb an acre standing and `head` steers of `weight` on it.
func _pasture(acres: float, grass: float, head: int, weight := 600.0) -> Pasture:
	var p := Pasture.new("North pasture", acres)
	p.grass = grass
	for i in head:
		var a := Bovine.new()
		a.sex = "steer"
		a.weight = weight
		p.cattle.append(a)
	return p


func test_the_grass_by_the_month() -> void:
	var p := _pasture(40.0, 1500.0, 0)
	var may := CattleMarket.day_of_year("2027-05-15")
	check(p.growth(may) > 50.0 and p.growth(may) <= 55.0, "the spring flush in May: %.0f lb an acre a day" % p.growth(may))
	check(p.growth(CattleMarket.day_of_year("2027-07-20")) < p.growth(may) * 0.5, "the summer slump")
	check(p.growth(CattleMarket.day_of_year("2027-09-15")) > p.growth(CattleMarket.day_of_year("2027-07-20")), "the fall's regrowth")
	check(p.growth(CattleMarket.day_of_year("2027-01-15")) == 0.0, "nothing in the winter")
	var year := 0.0
	for d in range(1, 366):
		year += p.growth(d)
	check(year > 4500.0 and year < 6500.0, "about 5,500 lb an acre a year (%.0f)" % year)
	check(Pasture.growing(may) and not Pasture.growing(CattleMarket.day_of_year("2027-01-15")), "growing in May, not in January")
	check(Growth.energy("grass", may).y > Growth.energy("grass", CattleMarket.day_of_year("2027-01-15")).y * 1.5,
		"May's grass is worth far more than what's standing in January")


func test_grazing_in_may() -> void:
	var p := _pasture(40.0, 1800.0, 30)
	var may := CattleMarket.day_of_year("2027-05-06")
	var weight := p.weight()
	var cost := p.graze(may)
	check(p.last_gain > 1.8 and p.last_gain < 3.0, "they do well on May's grass: %.2f lb a day" % p.last_gain)
	check_near(p.weight(), weight + p.last_gain * 7.0, 0.01, "and put it on")
	check_near(cost, Pasture.RENT * 40.0 / 52.0 + Growth.GRASS_KEEP * 30 * 7, 0.01, "the rent and their keep, no feed bill")
	check(p.cost_of_gain() < 0.6, "cheap gain: $%.2f a lb" % p.cost_of_gain())
	check(p.last_grown > p.last_grazed and p.grass > 1800.0 and not p.hurt, "it grew more than they ate (%.0f, %.0f)" % [p.last_grown, p.last_grazed])
	check(p.weeks_left(may) == INF and Pasture.weeks_text(INF) == "it grows more than they eat", "it keeps up with them")


func test_short_grass() -> void:
	var p := _pasture(4.0, 900.0, 40)
	var plenty := _pasture(40.0, 1800.0, 40)
	var july := CattleMarket.day_of_year("2027-07-15")
	check(p.weeks_left(july) < 1.0 and Pasture.weeks_text(p.weeks_left(july)) == "less than a week", "40 head on 4 acres: running out")
	p.graze(july)
	plenty.graze(july)
	check(p.grass <= Pasture.BARE + 50.0, "grazed to the dirt: %.0f lb an acre" % p.grass)
	check(p.last_gain < plenty.last_gain - 0.5, "short of grass, they gain less: %.2f, %.2f" % [p.last_gain, plenty.last_gain])
	check(p.hurt and p.condition < 1.0, "overgrazed: it'll grow less (%.3f)" % p.condition)
	var condition := p.condition
	p.cattle.clear()
	p.grass = 1500.0
	p.graze(CattleMarket.day_of_year("2027-05-06"))
	check(p.condition > condition, "rested in the growing season, it mends")


func test_the_winter() -> void:
	var p := _pasture(40.0, 1400.0, 0)
	p.graze(CattleMarket.day_of_year("2027-01-07"))
	check_near(p.grass, 1400.0 * pow(1.0 - Pasture.WEATHER, 7), 0.5, "not growing: what's standing weathers away")
	var q := _pasture(40.0, 1400.0, 30, 560.0)
	q.graze(CattleMarket.day_of_year("2027-01-07"))
	check(q.last_gain < 1.0, "and it's poor feed: %.2f lb a day" % q.last_gain)


func test_the_rent() -> void:
	var farm := Farm.start("2026-12-10", market, 7)
	farm.pens[0].cattle.clear()
	var cash := farm.cash
	farm.week()
	check_near(farm.cash, cash - Pasture.RENT * 80.0 / 52.0 - HayField.RENT * farm.hay_field.acres / 52.0 - farm.bank.last_interest, 0.01,
		"the pastures' and the hay ground's rent, with nothing on them (and the interest)")
	check(farm.notes.any(func(n: String): return n.begins_with("The feed, their keep and the rent")), "%s" % [farm.notes])


func test_moving_cattle() -> void:
	var farm := Farm.start("2026-12-10", market, 7)
	var pen := farm.pens[0]
	var north := farm.pastures()[0] as Pasture
	var heaviest := pen.weights().y
	check(farm.move(pen, pen) == 0, "nowhere")
	north.acres = 20.0
	check(farm.move(pen, north) == 20 and pen.cattle.size() == 12 and north.room() == 0, "as many as there's room for")
	check(north.weights().y == heaviest and north.weights().x >= pen.weights().y, "the heavier first")
	check(farm.move(pen, farm.pastures()[1]) == 12 and pen.cattle.is_empty(), "the rest to the other")
	check(farm.room() == Farm.PENS * Pen.ROOM, "the pens empty: room for what you buy")
	var bought := Lot.new()
	bought.head = 10
	bought.weight = 500.0
	bought.sex = "steer"
	check(farm.buy(bought, 350.0) == 10 and farm.pens[0].cattle.size() == 10 and farm.pastures().all(func(p: Pen): return p.cattle.size() in [20, 12]),
		"what you buy comes home to a pen")
	check(farm.move(north, farm.pens[1]) == 20 and north.cattle.is_empty(), "and back off grass")


func test_a_week_on_grass() -> void:
	var farm := Farm.start("2027-05-06", market, 7)
	var north := farm.pastures()[0] as Pasture
	north.grass = 1800.0
	farm.move(farm.pens[0], north)
	farm.to_sale = false
	farm.week()
	check(north.last_gain > 1.8 and farm.head() == Farm.START[0], "a week on grass: %.2f lb a day" % north.last_gain)
	check(not farm.notes.any(func(n: String): return n.contains("running short") or n.contains("overgrazed")), "plenty: no news")
	north.grass = 700.0
	north.acres = 5.0
	farm.week()
	check(farm.notes.any(func(n: String): return n.begins_with("North pasture's running short")), "%s" % [farm.notes])
	check(farm.notes.any(func(n: String): return n.begins_with("North pasture's overgrazed")), "%s" % [farm.notes])


func test_plans_on_grass() -> void:
	var ring := SaleRingScreen.new()
	ring.farm = Farm.start("2027-05-06", market, 7)
	ring.day = ring.farm.day
	check(ring._rations() == ["grower", "finisher", "grass"], "in May, with room on grass: plans on grass too")
	ring.day = CattleMarket.day_of_year("2026-12-10")
	check(ring._rations() == Growth.FEEDING, "in December, not")
	ring.day = ring.farm.day
	for p: Pen in ring.farm.pastures():
		(p as Pasture).acres = 0.0
	check(ring._rations() == Growth.FEEDING, "nor with no room on grass")
	ring.free()


func test_the_move_screen() -> void:
	var menus := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menus)
	menus.setup("")
	menus.farm_game.farm_title.open(Menus._line(menus.farm_game.farm_title, "farm"))
	menus.farm_game.farm_title.accept()
	var farm := menus.farm_game.farm
	check(QaMenus._texts(menus.farm_game.farm_menu).any(func(t: String): return t.begins_with("Grass:") and t.contains("North pasture: 1,400 lb an acre, resting")),
		"the farm screen's grass")
	menus.farm_game.farm_menu.open(Menus._line(menus.farm_game.farm_menu, "move"))
	menus.farm_game.farm_menu.accept()
	var move := menus.farm_game.move_menu
	check(move.visible and move.items[0].value.begins_with("Pen 1,") and move.items[1].value.begins_with("North pasture,"), "Pen 1 out to the north pasture")
	check(move.items[0].value == "Pen 1, 32 Angus steers" and move.items[1].value == "North pasture, room for 40", move.items[1].value)
	var texts := QaMenus._texts(move)
	check(texts.has("North pasture, 40 acres (rented)") and texts.any(func(t: String): return t.begins_with("Moving Pen 1: 32 head to North pasture")),
		"the pastures, and what the move'd do")
	move.change(1)
	check(move.items[0].value.begins_with("Pen 1,"), "from: Pen 1's the only one with cattle")
	move.open(1)
	move.change(1)
	check(move.items[1].value.begins_with("Creek pasture,"), "▶: to the creek pasture instead")
	move.change(-1)
	move.open(Menus._line(move, "go"))
	move.accept()
	check(farm.pens[0].cattle.is_empty() and farm.pastures()[0].cattle.size() == Farm.START[0], "Move them")
	check(move._subtitle.text == "32 head from Pen 1 to North pasture." and move.items[0].value.begins_with("North pasture,"), move._subtitle.text)
	move.back()
	check(menus.farm_game.farm_menu.visible and menus.farm_game.farm_menu.selected_id() == "move", "Esc: back to the farm")
	check(QaMenus._texts(menus.farm_game.farm_menu).any(func(t: String): return t.contains("North pasture: 1,400 lb an acre, about")), "grazing it")
	menus.farm_game.farm_menu.open(Menus._line(menus.farm_game.farm_menu, "sell"))
	menus.farm_game.farm_menu.accept()
	check(menus.farm_game.sell_menu.items[4].text.begins_with("North pasture (32 Angus steers"), "they sell from the pasture")
	menus.free()
