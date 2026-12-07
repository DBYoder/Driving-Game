extends "res://tests/test_case.gd"
## Hay and the 11 AM hay sale (docs/COLLECTION_PLAN.md §4.4, item 18): hay prices, the kinds
## and what they're worth to the cattle, the pens fed out of your barn, bought in when it's
## out, the hay ground cut against the forecast, the hay sale and its screens.

var market := CattleMarket.new()


func test_hay_prices() -> void:
	for kind: String in MarketData.HAY:
		var span: Array = MarketData.HAY[kind]
		check_near(CattleMarket.hay_price(kind, CattleMarket.HAY_REPORT_DAY, 0.0), span[0], 0.01, "%s: the report's low" % kind)
		check_near(CattleMarket.hay_price(kind, CattleMarket.HAY_REPORT_DAY, 1.0), span[1], 0.01, "and its high")
	var july := CattleMarket.hay_price("grass", 200, 0.5)
	var march := CattleMarket.hay_price("grass", 75, 0.5)
	check(march > july * 1.15, "cheap at haying ($%.0f), dear by March ($%.0f)" % [july, march])
	check(SaleRingScreen.price_text(85.4, CattleMarket.HAY) == "$85 a bale", "by the bale")


func test_the_kinds_of_hay() -> void:
	check_near(Hay.of("grass", 10, 0.5, 70.0).feed_value(), 1.0, 0.001, "average grass hay: what the rations are reckoned on")
	check(Hay.of("alfalfa", 10, 0.8, 0.0).feed_value() > 1.1, "good alfalfa-grass feeds better")
	check(Hay.of("stalks", 10, 0.5, 0.0).feed_value() < 0.75, "cornstalks, a lot worse")
	var h := Hay.of("alfalfa", 24, 0.6, 0.0)
	h.cutting = 2
	check(h.describe() == "24 bales of alfalfa-grass, 2nd cutting, good", h.describe())
	h.rained = true
	h.quality = 0.3
	check(h.describe_kind() == "Alfalfa-grass, 2nd cutting, fair, rained on", h.describe_kind())
	check(Hay.grade(0.1) == "utility" and Hay.grade(0.9) == "premium", "graded like the hay reports")
	var lot := HaySale.make("2026-12-10", 5).lots[0]
	check(lot.describe() == lot.hay.describe() and lot.describe().begins_with("%d bale" % lot.head), "a hay lot: %s" % lot.describe())
	check_near(Hay.bales_for(Hay.BALE * (1.0 - Hay.WASTE)), 1.0, 0.001, "a bale feeds 1,000 lb, less what's wasted")


func test_feeding_your_hay() -> void:
	var farm := Farm.start("2026-12-10", market, 7)
	var had := farm.bales()
	var rate := farm.hay_a_week()
	check(rate > 1.5 and rate < 2.5, "32 calves on hay & corn: about 2 bales a week (%.2f)" % rate)
	farm.to_sale = false
	farm.week()
	check_near(had - farm.bales(), rate, rate * 0.05, "a week's hay out of the barn")
	check(farm.last_bought_in == 0.0 and not farm.notes.any(func(n: String): return n.contains("hay")), "plenty left: no news (%s)" % [farm.notes])
	var good := Farm.start("2026-12-10", market, 7)
	var poor := Farm.start("2026-12-10", market, 7)
	for f: Farm in [good, poor]:
		f.pens[0].ration = "hay"
	good.hay = [Hay.of("alfalfa", 100, 0.9, 110.0)]
	poor.hay = [Hay.of("stalks", 100, 0.3, 40.0)]
	good.week()
	poor.week()
	check(good.pens[0].last_gain > poor.pens[0].last_gain + 0.5, "on hay alone, good alfalfa (%s a day) beats cornstalks (%s)" % [
		Farm._lb(good.pens[0].last_gain), Farm._lb(poor.pens[0].last_gain)])
	check(good.pens[0].last_cost > poor.pens[0].last_cost, "and costs more")


func test_out_of_hay() -> void:
	var farm := Farm.start("2026-12-10", market, 7)
	var own := Farm.start("2026-12-10", market, 7)
	farm.hay.clear()
	farm.week()
	own.week()
	check_near(farm.last_bought_in, own.hay_a_week(), 0.2, "out of hay: what they eat's bought in (%.1f bales)" % farm.last_bought_in)
	check(farm.notes.any(func(n: String): return n.begins_with("Out of hay: 2 bales bought in, at $")), "%s" % [farm.notes])
	check(farm.pens[0].last_cost > own.pens[0].last_cost, "dearer than your own (bought in and delivered)")
	var low := Farm.start("2026-12-10", market, 7)
	low.hay[0].bales = 4.0
	low.week()
	check(low.notes.any(func(n: String): return n.begins_with("Hay's getting low: 2 bales, ")), "%s" % [low.notes])


func test_the_hay_ground() -> void:
	var field := HayField.new()
	check(not field.can_cut(15) and field.bales_now() == 0, "nothing to cut in January")
	var day := 1
	while not (field.can_cut(day) and field.standing >= HayField.PRIME):
		field.grow(day)
		day += 7
	check(day > 120 and day < 160, "first cutting at its best in late May or June (day %d)" % day)
	var expect := floori((field.standing - HayField.STUBBLE) * field.acres * (1.0 - HayField.LOSS) / Hay.BALE)
	check(field.bales_now() == expect and expect > 50 and expect < 80, "%d bales standing" % expect)
	var quality := field.quality_now()
	var dry := field.cut(false)
	check(dry.bales == expect and is_equal_approx(dry.quality, quality) and quality > 0.6 and dry.cutting == 1 and dry.made, dry.describe())
	check_near(dry.cost * dry.bales, HayField.MOW * field.acres + HayField.BALING * expect, 0.01, "the custom work: $%.0f a bale" % dry.cost)
	check(field.standing == HayField.STUBBLE and not field.can_cut(day), "cut: just the stubble")
	var wet := HayField.new()
	wet.standing = 3000.0
	var bales := wet.bales_now()
	var rained := wet.cut(true)
	check(rained.bales == floori(bales * (1.0 - HayField.RAIN_LOSS)) and rained.quality < HayField.BEST - 0.25 and rained.rained,
		"rained on: %s" % rained.describe())
	var late := HayField.new()
	late.standing = 4800.0
	check(late.quality_now() < HayField.BEST - 0.3 and late.bales_now() > expect, "let go past its bloom: more hay, coarser")
	check_near(field.grow(day), HayField.RENT * field.acres / 52.0, 0.001, "the week's rent")


func test_cutting_on_the_farm() -> void:
	var farm := Farm.start("2026-12-10", market, 7)
	check(farm.cut_hay() == null, "nothing to cut in December")
	farm.set_date("2027-05-27")
	farm.hay_field.standing = 3000.0
	farm.rain_chance = 0.0
	var cash := farm.cash
	var bales := farm.bales()
	var h := farm.cut_hay()
	check(h != null and not h.rained and farm.hay.has(h) and is_equal_approx(farm.bales(), bales + h.bales), "cut, and into the barn")
	check_near(farm.cash, cash - h.cost * h.bales, 0.01, "the custom work paid for")
	farm.hay_field.standing = 3000.0
	farm.rain_chance = 1.0
	check(farm.cut_hay().rained, "showers forecast: rained on")
	var ready := Farm.start("2027-05-06", market, 7)
	ready.hay_field.standing = 1400.0
	ready.week()
	check(ready.notes.any(func(n: String): return n.begins_with("The hay ground's ready to cut: about")), "%s" % [ready.notes])


func test_the_forecast() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var june := 0.0
	for i in 400:
		var c := HayField.forecast(170, rng)
		check(c >= 0.05 and c <= 0.8, "a chance: %.2f" % c)
		june += c / 400.0
	check_near(june, HayField.RAIN[5], 0.03, "June's: about %.0f%%" % (HayField.RAIN[5] * 100.0))
	check(HayField.describe_forecast(0.1) == "dry (10% chance of rain on hay that's down)", HayField.describe_forecast(0.1))
	check(HayField.describe_forecast(0.55).begins_with("showers likely"), "showers likely")


func test_the_hay_sale() -> void:
	var sale := HaySale.make("2026-12-10", 42)
	var again := HaySale.make("2026-12-10", 42)
	check(sale.lots.size() == again.lots.size() and range(sale.lots.size()).all(func(i): return sale.lots[i].describe() == again.lots[i].describe()),
		"the same lots whenever you look")
	check(sale.lots.all(func(l: Lot): return l.kind == CattleMarket.HAY and l.hay != null and l.head >= 4 and l.head <= 40), "round bales, 4 to 40 a lot")
	var december := 0
	var june := 0
	for s in 20:
		december += HaySale.make("2026-12-10", s).lots.size()
		june += HaySale.make("2027-06-10", s).lots.size()
	check(december > june * 1.5, "more hay to sell in the winter (%d lots) than June (%d)" % [december, june])
	var sold := 0
	for i in sale.lots.size():
		var a := Auction.new(sale.lots[i], sale.bidders(i), sale.worth(i), sale.auction_seed(i))
		while not a.over():
			a.tick(0.1)
		if a.state == Auction.State.SOLD:
			sold += 1
			check(absf(a.bid / sale.worth(i) - 1.0) < 0.15, "lot %d: $%.0f, worth $%.0f" % [i + 1, a.bid, sale.worth(i)])
			check(is_equal_approx(a.bid, roundf(a.bid)), "in whole dollars a bale")
	check(sold >= sale.lots.size() - 1, "they sell (%d of %d)" % [sold, sale.lots.size()])


func test_the_hay_screens() -> void:
	var menus := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menus)
	menus.setup("")
	menus.farm_title.open(Menus._line(menus.farm_title, "farm"))
	menus.farm_title.accept()
	var farm := menus.farm
	check(menus.farm_menu.items[Menus._line(menus.farm_menu, "hay")].text == "Hay: 28 bales", menus.farm_menu.items[2].text)
	menus.farm_menu.open(Menus._line(menus.farm_menu, "hay"))
	menus.farm_menu.accept()
	var hay := menus.hay_menu
	var texts := QaMenus._texts(hay)
	check(hay.visible and texts.has("In your barn") and texts.has("Grass hay, good"), "the hay in your barn")
	check(texts.any(func(t: String): return t.begins_with("Hay ground, 30 acres (rented)")), "and the hay ground")
	check(hay._subtitle.text.contains("This week's forecast: "), hay._subtitle.text)
	check(hay.items[0].text == "Nothing to cut yet", hay.items[0].text)
	hay.open(0)
	hay.accept()
	check(hay._subtitle.text == "The hay ground's not growing: nothing to cut till the spring.", hay._subtitle.text)
	hay.open(Menus._line(hay, "sale"))
	hay.accept()
	var screen := menus.hay_sale
	check(screen.visible and not hay.visible and screen.index == 0 and screen.sale.date == farm.date, "the hay sale, lot 1")
	var lot := screen.auction.lot
	var cash := farm.cash
	var bales := farm.bales()
	var t := 0.0
	while not screen.auction.over() and t < 300.0:
		if screen.auction.high != screen.you:
			screen.bid()
		screen._process(0.1)
		t += 0.1
	screen._process(0.1)
	check(screen.auction.high == screen.you and screen.result.begins_with("Yours: %d bales at $" % lot.head), screen.result)
	check(is_equal_approx(farm.bales(), bales + lot.head) and is_equal_approx(farm.cash, cash - screen.auction.bid * lot.head),
		"into your barn, paid for")
	while not screen.finished:
		screen.let_go()
	check(not farm.hay_to_sale and screen.result.begins_with("That's the hay sale. You bought %d bales" % lot.head), screen.result)
	screen.close()
	check(hay.visible and hay.selected_id() == "sale" and hay.items[1].text == "Hay sale's over till next Thursday", "Esc: back to the hay")
	hay.back()
	check(menus.farm_menu.visible and menus.farm_menu.selected_id() == "hay", "and the farm")
	menus.free()
