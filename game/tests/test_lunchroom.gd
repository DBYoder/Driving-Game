extends "res://tests/test_case.gd"
## The Lunchroom (docs/COLLECTION_PLAN.md §4.3, item 26): rumors ahead of the market's news, a
## dry spring, corn and the cattle cycle, the regulars' orders, the seasons and small talk, a
## visit with pie, stepping out of the ring (the rest of that part of the sale going by), and
## the Lunchroom's screen.

var market := CattleMarket.new()


func _farm(seed_ := 7) -> Farm:
	return Farm.start("2026-12-10", CattleMarket.new(), seed_)


## A week as MarketCycle makes it, at `level`, corn at `corn` $ a bushel.
func _week(level: float, corn: float) -> Dictionary:
	return {"level": level, "factors": {}, "corn": corn, "hay": 1.0, "news": [], "drought": false}


func _says(lines: Array[String], what: String) -> bool:
	return lines.any(func(l: String): return l.contains(what))


func test_rumors_ahead_of_the_news() -> void:
	var farm := _farm(5)
	var border: Array = MarketCycle.EVENTS[0]
	farm.cycle._events[2027] = [[MarketCycle.index("2027-03-04"), border[2], border[3], border[4]]]
	farm.cycle._events[2028] = []
	var rumor: String = Lunchroom.RUMORS.border[1]
	farm.set_date("2027-02-11")
	check(_says(Lunchroom.market_talk(farm), rumor), "three weeks before the news")
	farm.set_date("2027-02-04")
	check(not _says(Lunchroom.market_talk(farm), rumor), "not four")
	farm.set_date("2027-03-04")
	check(not _says(Lunchroom.market_talk(farm), rumor) and farm.cycle.week("2027-03-04").news.has(border[4]), "not once it's the news")
	for e: Array in MarketCycle.EVENTS:
		check(Lunchroom.RUMORS.has(e[0]), "a rumor for %s" % e[0])


func test_a_dry_spring() -> void:
	var found := [0, 0]
	for s in range(1, 200):
		var weather := FarmWeather.new()
		weather.seed_value = s
		for y in range(2027, 2040):
			if found[0] == 0 and weather.week("%d-07-01" % y).year == "drought" and weather.week("%d-07-01" % (y + 1)).year != "drought":
				found = [s, y]
	var farm := _farm(found[0])
	var y: int = found[1]
	var dry: String = Lunchroom.DRY[1]
	farm.set_date("%d-05-20" % y)
	check(_says(Lunchroom.market_talk(farm), dry), "a drought coming: talked of in May (%d, seed %d)" % [y, found[0]])
	farm.set_date("%d-03-04" % y)
	check(not _says(Lunchroom.market_talk(farm), dry), "not in March")
	farm.set_date("%d-05-20" % (y + 1))
	check(not _says(Lunchroom.market_talk(farm), dry), "not the next year")


func test_corn_and_the_cycle() -> void:
	var farm := _farm()
	var cycle := farm.cycle
	cycle._events[2027] = []
	var rising := func(i: int): return _week(1.0 + 0.003 * i, MarketCycle.CORN * (1.0 + 0.02 * i))
	var flat := func(_i: int): return _week(1.0, MarketCycle.CORN)
	var falling := func(i: int): return _week(1.0 - 0.003 * i, MarketCycle.CORN * (1.0 - 0.02 * i))
	var said := []
	for shape: Callable in [rising, flat, falling]:
		cycle._weeks = []
		for i in 30:
			cycle._weeks.append(shape.call(i))
		said.append(Lunchroom.market_talk(farm))
	check(_says(said[0], Lunchroom.CORN_UP % "$4.30 a bushel") and _says(said[0], Lunchroom.CYCLE_UP), "corn and cattle going up: %s" % [said[0]])
	check(said[1].is_empty(), "nothing to say: %s" % [said[1]])
	check(_says(said[2], Lunchroom.CORN_DOWN % "$4.30 a bushel") and _says(said[2], Lunchroom.CYCLE_DOWN), "and down: %s" % [said[2]])


func test_the_regulars() -> void:
	var sale := SaleDay.make("2026-12-10", market, 3)
	var regulars := Regular.cast()
	for r: Regular in regulars:
		r.start_day()
	var feeders := range(sale.lots.size()).filter(func(i: int): return sale.lots[i].kind == CattleMarket.FEEDER)
	var talk := Lunchroom.sale_talk(sale, feeders[0], regulars)
	check(talk.has("Merle's neighbor: \"Merle's still got 120 head to buy. He'll go hard on what's left.\"")
		and _says(talk, "Jolene's still got 40 head to buy. She'll"), "%s" % [talk])
	check(not _says(talk, "Online") and not _says(talk, "Doug") and not _says(talk, "Amos"), "nobody else's news")
	regulars[0].wanted = 0
	regulars[2].wanted = 10
	regulars[2].money = 5000.0
	talk = Lunchroom.sale_talk(sale, feeders[0], regulars)
	check(talk.has("Merle's neighbor: \"Merle's filled his order: he's done buying for the day.\"")
		and talk.has("Jolene's neighbor: \"Jolene's about spent out for the day.\""), "%s" % [talk])
	check(Lunchroom.sale_talk(sale, feeders[-1] + 1, regulars).is_empty(), "the feeders gone by: nothing about them")


func test_the_seasons_and_small_talk() -> void:
	check(Lunchroom.season_talk("2027-09-02").size() == 2 and Lunchroom.season_talk("2027-11-04").is_empty(), "the fall run; nothing in November")
	var feb := Lunchroom.small_talk("2027-02-11")
	check(_says(feb, "more sunrises") and not _says(feb, "beans") and _says(feb, "They've got %s pie today" % Lunchroom.pie("2027-02-11")),
		"February's: %s" % [feb])
	for d in 365:
		var date := Farm.shift("2027-01-01", d)
		var pie := Lunchroom.pie(date)
		var month := int(date.substr(5, 2))
		if (pie == "pumpkin" and month < 10) or (pie == "rhubarb" and not month in [5, 6]):
			check(false, "%s pie on %s" % [pie, date])
			break
	check(Lunchroom.special("2027-02-11") in Lunchroom.SPECIALS and Lunchroom.special("2027-02-11") == Lunchroom.special("2027-02-11"), "the special")


func test_a_visit() -> void:
	var farm := _farm()
	var sale := farm.sale_on(farm.date, farm.market)
	var regulars := Regular.cast()
	for r: Regular in regulars:
		r.start_day()
	var room := Lunchroom.visit(sale, 12, regulars, farm, 99)
	check(room.overheard().size() == Lunchroom.FIRST and room.lines.size() > Lunchroom.FIRST + 3 and room.more(), "%s" % [room.lines])
	check(room.lines == Lunchroom.visit(sale, 12, regulars, farm, 99).lines, "the same visit, the same talk")
	var small := Lunchroom.small_talk(sale.date)
	check(not small.any(func(w: String): return room.lines[0].ends_with(": \"%s\"" % w))
		and small.any(func(w: String): return room.lines[1].ends_with(": \"%s\"" % w)), "what matters first, then small talk")
	for i in range(1, room.lines.size()):
		if room.lines[i].get_slice(":", 0) == room.lines[i - 1].get_slice(":", 0) and small.any(func(w: String): return room.lines[i].contains(w)):
			check(false, "the same one talking again: %s" % room.lines[i])
			break
	check(Lunchroom.special("2026-11-26") == "turkey sandwiches" and Lunchroom.pie("2026-11-26") == "pumpkin", "Thanksgiving's")
	var paid := room.order("pie")
	check(paid == 5.0 and room.overheard().size() == Lunchroom.FIRST + 1
		and room.said == "You have %s pie with ice cream ($5.00)." % Lunchroom.pie(sale.date), room.said)
	while room.more():
		room.order("coffee")
	room.order("coffee")
	check(room.said.ends_with(Lunchroom.NOTHING) and room.overheard() == room.lines, room.said)
	check(room.item_name("special") == "The special: " + Lunchroom.special(sale.date) and room.spent > 5.0, room.item_name("special"))


func test_stepping_out() -> void:
	var farm := _farm()
	var ring := SaleRingScreen.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ring)
	ring.setup(12)
	ring.open("", farm)
	var stepped := [0]
	ring.stepped_out.connect(func(): stepped[0] += 1)
	check(ring.sale.segment(ring.index) == "Fat cattle" and ring.can_step_out() and ring._lunch.visible and not ring._lunch.disabled, "the Lunchroom's open")
	ring.auction.high = ring.you
	check(not ring.can_step_out(), "not with the bid")
	ring.auction.high = null
	ring.step_out()
	var fats := ring.sale.lots.filter(func(l: Lot): return l.kind == CattleMarket.FAT).size()
	check(stepped[0] == 1 and not ring.visible and ring.index == fats and ring.sale.segment(ring.index) == "Bred cows & pairs"
		and not ring.auction.over() and ring.auction.time == 0.0, "out: the fat cattle sell, the bred cows next (lot %d)" % ring.index)
	check(ring.prices.slice(0, fats).filter(func(p: float): return p > 0.0).size() >= fats / 2, "the fat cattle sold without you")
	ring.back_in()
	check(ring.visible, "back in")
	while ring.sale.segment(ring.index) != "Market bulls & cows":
		ring.step_out()
	ring.step_out()
	check(ring.finished and not ring.can_step_out() and stepped[0] == 4, "out in the last part: the sale's over when you're back")
	ring.free()


func test_the_screen() -> void:
	var menus := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menus)
	menus.setup("")
	menus.farm_game.open_farm()
	var farm := menus.farm_game.farm
	menus.farm_game._on_farm("sale")
	check(menus.farm_game.barn.visible and menus.farm_game.barn.farm == farm, "at the sale")
	menus.farm_game.barn.step_out()
	var room := menus.farm_game.lunch
	var texts := QaMenus._texts(menus.farm_game.lunch_menu)
	check(menus.farm_game.lunch_menu.visible and not menus.farm_game.barn.visible and texts.has(room.lines[0]) and texts.has(room.lines[1])
		and not texts.has(room.lines[2]), "the Lunchroom: what you overhear")
	var special: String = menus.farm_game.lunch_menu.items[Menus._line(menus.farm_game.lunch_menu, "special")].text
	check(special == "The special: %s   $9.50" % Lunchroom.special(farm.date) and texts.any(func(t: String): return t.ends_with("the bred cows & pairs are next in the ring.")),
		"the board, and what's next in the ring")
	var cash := farm.cash
	menus.farm_game.lunch_menu.open(Menus._line(menus.farm_game.lunch_menu, "pie"))
	menus.farm_game.lunch_menu.accept()
	texts = QaMenus._texts(menus.farm_game.lunch_menu)
	check(is_equal_approx(farm.cash, cash - 5.0) and texts.has(room.lines[2]) and texts.has(room.said), "pie: $5, and you hear a little more")
	menus.farm_game.lunch_menu.back()
	check(not menus.farm_game.lunch_menu.visible and menus.farm_game.barn.visible, "Esc: back to the ring")
	menus.free()
