extends "res://tests/test_case.gd"
## Your cattle's health (docs/COLLECTION_PLAN.md §4.4, item 19): shipping fever after the sale
## and what makes it likelier, what buyers pay for calves that've been looked after, the
## shots as they come home, the sick pulled and treated, the dead and the poor doers, the
## seasons' own (pinkeye, foot rot), the notebook reckoning it in, and the screens.

var market := CattleMarket.new()


func _lot(weight: float, vacc: int, weaned: bool, sources: int, head := 20) -> Lot:
	var lot := Lot.new()
	lot.kind = CattleMarket.FEEDER
	lot.sex = "steer"
	lot.weight = weight
	lot.head = head
	lot.quality = 0.5
	lot.vacc = vacc
	lot.weaned = weaned
	lot.sources = sources
	return lot


## A pen of `head` just home from the sale, off `lot` (unprocessed).
func _pen(lot: Lot, head: int, pasture := false) -> Pen:
	var pen: Pen = Pasture.new("North pasture", 400.0) if pasture else Pen.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in head:
		pen.cattle.append(Bovine.from_lot(lot, 300.0, rng))
	return pen


func test_the_risk() -> void:
	var clean := _lot(600.0, 2, true, 1)
	var risky := _lot(400.0, 0, false, 4)
	check_near(clean.sick_risk(), Health.BASE, 0.001, "double vacc, weaned, one farm: few get sick")
	check_near(risky.sick_risk(), Health.BASE + Health.NO_SHOTS[0] + Health.FRESH + Health.LIGHT[0][1] + Health.MIXED * 3, 0.001,
		"no shots, fresh weaned, light and off 4 farms: more than half (%.2f)" % risky.sick_risk())
	check(_lot(500.0, 1, true, 1).sick_risk() > _lot(600.0, 1, true, 1).sick_risk(), "the lighter, the likelier")
	check(_lot(600.0, 1, true, 1).sick_risk() > clean.sick_risk(), "one round of shots: some")
	var cow := _lot(1200.0, 0, false, 4)
	cow.kind = CattleMarket.COW
	check(cow.sick_risk() == Health.OTHER and cow.care() == "", "a cow: just the odd one")
	var death := Health.expected(risky.sick_risk())
	check(death.x > 0.035 and death.x < 0.05 and death.y > 20.0, "the risky ones: about 4%% die, $%.0f a head of vet" % death.y)
	check(Health.expected(clean.sick_risk()).x < 0.015, "the clean ones: about 1%")


func test_what_buyers_pay() -> void:
	var clean := _lot(500.0, 2, true, 1)
	var risky := _lot(500.0, 0, false, 4)
	check(clean.care_price() > 1.015 and clean.care_price() < 1.04, "double vacc, weaned: a premium (%.3f)" % clean.care_price())
	check(risky.care_price() < 0.97, "no shots, fresh weaned, mixed: a discount (%.3f)" % risky.care_price())
	check(_lot(800.0, 0, false, 4).care_price() == 1.0, "yearlings: it's not what they're bought on")
	check(_lot(675.0, 2, true, 1).care_price() < clean.care_price() and _lot(675.0, 2, true, 1).care_price() > 1.0, "fading out")
	check(clean.care() == "double vacc, weaned, one farm", clean.care())
	check(risky.care() == "no shots, fresh weaned, put together from 4 farms", risky.care())
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var average := 0.0
	var fresh_fall := 0
	var fresh_spring := 0
	for i in 4000:
		var lot := _lot(500.0, 1, true, 1)
		Lot.look_after(lot, rng, 1 + i % 365)
		average += lot.care_price() / 4000.0
		if not lot.weaned and i % 365 >= Lot.FALL_RUN.x and i % 365 < Lot.FALL_RUN.y:
			fresh_fall += 1
		elif not lot.weaned and i % 365 < 240:
			fresh_spring += 1
	check_near(average, 1.0, 0.004, "the average lot at the sale brings the week's price (%.4f)" % average)
	check(fresh_fall * 240.0 / 60.0 > fresh_spring * 1.5, "more fresh weaned calves in the fall run (%d, %d)" % [fresh_fall, fresh_spring])


func test_the_sale_bill() -> void:
	var sale := SaleDay.make("2026-12-10", market, 42)
	var again := SaleDay.make("2026-12-10", market, 42)
	var feeders := range(sale.lots.size()).filter(func(i: int): return sale.lots[i].kind == CattleMarket.FEEDER)
	check(feeders.size() > 10 and feeders.all(func(i: int): return sale.lots[i].care() == again.lots[i].care()), "the same whenever you look")
	var kinds := {}
	for i: int in feeders:
		kinds[sale.lots[i].vacc] = true
	check(kinds.size() == 3, "some with no shots, some vaccinated, some double vacc")
	var lot: Lot = sale.lots[feeders[0]]
	check(lot.care_price() != 1.0 or lot.weight >= Health.CARE_FADE.y, "and it's in what they're worth (%.3f)" % lot.care_price())


func test_shots_as_they_come_home() -> void:
	var farm := Farm.start("2026-12-10", market, 7)
	var none := Farm.start("2026-12-10", market, 7)
	none.process = false
	var cash := farm.cash
	var cash_none := none.cash
	var risky := _lot(420.0, 0, false, 3)
	farm.buy(risky, 330.0)
	none.buy(risky, 330.0)
	var a: Bovine = farm.pens[1].cattle[0]
	var b: Bovine = none.pens[1].cattle[0]
	check(a.vacc == 1 and b.vacc == 0, "vaccinated as they come home")
	check_near(a.sick_risk, b.sick_risk * Health.PROCESSED[0], 0.001, "it takes some of the risk off (%.2f, %.2f)" % [a.sick_risk, b.sick_risk])
	check_near((cash - farm.cash) - (cash_none - none.cash), Health.PROCESS * risky.head, 0.01, "$%d a head" % roundi(Health.PROCESS))
	check_near(a.fed - b.fed, Health.PROCESS, 0.01, "and it's into them")
	check(not a.weaned and not b.weaned, "the rest's as they came: fresh weaned")


func test_shipping_fever() -> void:
	var risky := _lot(400.0, 0, false, 4)
	var pen := _pen(risky, 1000)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var sick := 0
	var died := 0
	var poor := 0
	var vet := 0.0
	for w in Health.WEEKS + 2:
		var week := Health.week(pen, 15, rng)
		sick += week.sick
		died += week.died
		poor += week.poor
		vet += week.vet
		if w >= Health.WEEKS:
			check(week.sick == 0, "past the first weeks home: no more of it (week %d)" % (w + 1))
		for a: Bovine in pen.cattle:
			a.days += 7
	var r := risky.sick_risk()
	check(absf(sick / 1000.0 - r) < 0.05, "about %.0f%% got sick (%d)" % [r * 100.0, sick])
	check_near(vet, sick * Health.VET, 0.01, "each pulled and treated")
	check(died > sick * 0.03 and died < sick * 0.13, "a few died anyway (%d)" % died)
	check(pen.cattle.size() == 1000 - died, "and they're out of the pen")
	check(poor > sick * 0.06 and poor < sick * 0.2, "some never got over it (%d)" % poor)
	var doers := pen.cattle.filter(func(a: Bovine): return a.poor)
	check(doers.size() == poor and doers.all(func(a: Bovine): return a.quality < 0.5 - Health.POOR_LOOKS + 0.01), "poor doers: and they look it")
	var clean := _pen(_lot(600.0, 2, true, 1), 1000)
	var clean_sick := 0
	for w in Health.WEEKS:
		clean_sick += Health.week(clean, 15, rng).sick
		for a: Bovine in clean.cattle:
			a.days += 7
	check(clean_sick < sick / 5, "double vacc, weaned, one farm: few (%d)" % clean_sick)


func test_a_sick_one_loses_ground() -> void:
	var farm := Farm.start("2026-12-10", market, 7)
	var pen := farm.pens[0]
	var a: Bovine = pen.cattle[0]
	var b: Bovine = pen.cattle[1]
	b.potential = a.potential
	b.weight = a.weight
	for c: Bovine in pen.cattle:
		c.sick_risk = 0.0
	a.setback = Health.SICK_DAYS
	var wa := a.weight
	farm.to_sale = false
	farm.week()
	check(a.weight - wa < (b.weight - wa) * 0.75, "a sick week's on half its gain (%.1f, %.1f)" % [a.weight - wa, b.weight - wa])


func test_the_seasons() -> void:
	var lot := _lot(700.0, 2, true, 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var grass := _pen(lot, 1000, true)
	var pens := _pen(lot, 1000)
	for a: Bovine in grass.cattle + pens.cattle:
		a.sick_risk = 0.0
	var july := CattleMarket.day_of_year("2027-07-15")
	var on_grass := Health.week(grass, july, rng)
	check(on_grass.ailments.get("pinkeye", 0) > 15 and on_grass.ailments.get("pinkeye", 0) < 50, "pinkeye on summer grass: %s" % [on_grass.ailments])
	check(Health.week(pens, july, rng).ailments.is_empty(), "not in the pens")
	var april := CattleMarket.day_of_year("2027-04-08")
	var mud := Health.week(pens, april, rng)
	check(mud.ailments.get("foot rot", 0) > 5 and mud.ailments.get("foot rot", 0) < 30, "foot rot in the spring mud: %s" % [mud.ailments])
	check(Health.week(pens, CattleMarket.day_of_year("2027-01-14"), rng).ailments.is_empty(), "nothing in January")
	check(Farm.health_news(grass, on_grass).has("Pinkeye in North pasture: %d treated." % on_grass.ailments.pinkeye), "%s" % [Farm.health_news(grass, on_grass)])


func test_the_news() -> void:
	var pen := Pen.new()
	pen.name = "Pen 2"
	check(Farm.health_news(pen, {"sick": 6, "died": 1, "poor": 1, "vet": 240.0, "ailments": {}}) == [
		"Shipping fever in Pen 2: 6 pulled and treated ($240). One died. One never got over it: a poor doer."], "a bad week")
	check(Farm.health_news(pen, {"sick": 0, "died": 2, "poor": 0, "vet": 0.0, "ailments": {}}) == ["2 head died in Pen 2."], "just the odd one")
	check(Farm.health_news(pen, {"sick": 0, "died": 0, "poor": 0, "vet": 0.0, "ailments": {}}).is_empty(), "a quiet week: no news")
	var farm := Farm.start("2026-12-10", market, 7)
	farm.buy(_lot(400.0, 0, false, 4, 50), 330.0)
	farm.to_sale = false
	var head := farm.head()
	farm.week()
	check(farm.notes.any(func(n: String): return n.begins_with("Shipping fever in Pen 2: ")), "%s" % [farm.notes])
	check(farm.died == head - farm.head(), "the dead counted (%d)" % farm.died)


func test_selling_them_again() -> void:
	var farm := Farm.start("2026-12-10", market, 7)
	farm.buy(_lot(450.0, 1, false, 2, 30), 330.0)
	var pen := farm.pens[1]
	var fresh := Lot.of_cattle(pen.cattle)
	check(fresh.vacc == 2 and not fresh.weaned and fresh.sources <= 2, "processed: double vacc; not yet weaned a while (%s)" % fresh.care())
	for a: Bovine in pen.cattle:
		a.days = Health.WEANED_HOME
	var weaned := Lot.of_cattle(pen.cattle)
	check(weaned.weaned and weaned.care().begins_with("double vacc, weaned, "), weaned.care())
	check(weaned.care_price() > fresh.care_price(), "and they bring more for it")
	var mixed: Array = farm.pens[0].cattle.slice(0, 10) + pen.cattle.slice(0, 10)
	check(Lot.of_cattle(mixed).sources > weaned.sources, "two pens put together: off more farms")


func test_the_notebook_reckons_it_in() -> void:
	var clean := _lot(450.0, 2, true, 1)
	var risky := _lot(450.0, 0, false, 4)
	var p := Notebook.plan(clean, market, 337, 0.5)
	var q := Notebook.plan(risky, market, 337, 0.5)
	var price := market.price(CattleMarket.FEEDER, 337, 0.5, 450.0)
	check(q.break_even < p.break_even, "the risky calves are worth less to you ($%.2f, $%.2f)" % [q.break_even, p.break_even])
	var room: float = p.break_even - price * clean.care_price()
	var risky_room: float = q.break_even - price * risky.care_price()
	check(risky_room > room and risky_room < room + price * 0.04,
		"bought at what they bring, the cheap, risky ones leave a little more room, for the risk ($%.2f, $%.2f)" % [risky_room, room])


func test_on_the_screens() -> void:
	var menus := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menus)
	menus.setup("")
	menus.farm_game.farm_title.open(Menus._line(menus.farm_game.farm_title, "farm"))
	menus.farm_game.farm_title.accept()
	var farm := menus.farm_game.farm
	check(menus.farm_game.farm_menu.items[Menus._line(menus.farm_game.farm_menu, "rations")].text == "Feed and care", "Feed and care")
	menus.farm_game.farm_menu.open(Menus._line(menus.farm_game.farm_menu, "rations"))
	menus.farm_game.farm_menu.accept()
	var care := menus.farm_game.rations_menu
	var line := Menus._line(care, "care")
	check(care.items[line].value == "Shots and wormer, $12 a head" and farm.process, "shots as they come home")
	check(QaMenus._texts(care).any(func(t: String): return t.contains("double vacc, weaned")), "what they're worth")
	care.open(line)
	care.change(1)
	check(not farm.process and care.items[line].value == "Nothing", "▶: none")
	care.change(-1)
	check(farm.process, "◀: back on")
	care.back()
	menus.free()
	var ring := SaleRingScreen.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ring)
	ring.setup(9)
	ring.open()
	while ring.sale.lots[ring.index].kind != CattleMarket.FEEDER:
		ring.next_lot()
	ring._refresh()
	var text: String = ring._looks.text
	var care_ := ring.sale.lots[ring.index].care()
	ring.free()
	check(care_ != "" and text.ends_with(care_.substr(1) + "."), "the ring says how they've been looked after: %s" % text)
