extends "res://tests/test_case.gd"
## Special sales (docs/COLLECTION_PLAN.md §4.2, item 27): the calendar, the Day-After-Thanksgiving
## Feeder Sale (feeders only, big weaned lots, buyers from all over, on the Friday, no hay
## sale), the fall bred cow sale, a load's premium, your farm's week and sale at Thanksgiving,
## the report, the store's board and the save.

var market := CattleMarket.new()


func test_the_calendar() -> void:
	check(SaleDay.special_on("2026-11-26") == SaleDay.THANKSGIVING and SaleDay.special_on("2027-11-25") == SaleDay.THANKSGIVING
		and SaleDay.special_on("2026-11-12") == SaleDay.BRED_SALE and SaleDay.special_on("2026-11-19") == ""
		and SaleDay.special_on("2026-12-10") == "", "Thanksgiving's the fourth Thursday in November; the bred cow sale, the second")
	for y in range(2026, 2040):
		var thursdays := []
		var date := SaleDay.thursday_from("%d-11-01" % y)
		while date.substr(5, 2) == "11":
			thursdays.append(SaleDay.special_on(date))
			date = Farm.shift(date, 7)
		check(thursdays[3] == SaleDay.THANKSGIVING and thursdays[1] == SaleDay.BRED_SALE and thursdays.count("") == thursdays.size() - 2,
			"%d: %s" % [y, thursdays])


func test_the_thanksgiving_sale() -> void:
	var sale := SaleDay.make("2026-11-26", market, 5)
	var head := 0
	for lot: Lot in sale.lots:
		head += lot.head
	check(sale.special == SaleDay.THANKSGIVING and sale.describe_date() == "Friday, November 27"
		and sale.name() == "Day-After-Thanksgiving Feeder Sale", "on the Friday: %s" % sale.describe_date())
	check(sale.lots.size() == 30 and sale.lots.all(func(l: Lot): return l.kind == CattleMarket.FEEDER) and head > 800 and head < 1800,
		"feeders only: %d lots, %d head" % [sale.lots.size(), head])
	check(sale.lots.all(func(l: Lot): return l.weaned and l.vacc >= 1 and l.sources == 1), "weaned, vaccinated, off one farm")
	check(sale.lots.filter(func(l: Lot): return sale.fits(l)).size() >= SaleDay.FITTING and sale.lots.any(func(l: Lot): return l.truckload()),
		"some on your order, and loads")
	check(not sale.sells(CattleMarket.FAT) and sale.sells(CattleMarket.FEEDER) and sale.segment(0) == "Feeder cattle", "no fat cattle")
	var usual := SaleDay.make("2026-12-10", market, 5)
	check(usual.special == "" and usual.name() == "" and usual.lots.size() == 44 and usual.describe_date() == "Thursday, December 10", "a Thursday's as it was")


func test_the_bred_cow_sale() -> void:
	var sale := SaleDay.make("2026-11-12", market, 5)
	check(sale.special == SaleDay.BRED_SALE and sale.lots.filter(func(l: Lot): return l.kind == CattleMarket.BRED).size() == 12
		and sale.describe_date() == "Thursday, November 12" and sale.sells(CattleMarket.FAT), "12 lots of bred cows, with the usual sale")


func test_a_load() -> void:
	var lot := Lot.new()
	lot.kind = CattleMarket.FEEDER
	lot.weight = 800.0
	lot.head = 59
	var some := lot.care_price()
	lot.head = 60
	check(lot.truckload() and is_equal_approx(lot.care_price(), some * (1.0 + SaleDay.LOAD_PREMIUM)), "60 head of 800#: a load, worth more")
	lot.kind = CattleMarket.FAT
	check(not lot.truckload(), "feeders only")


func test_buyers_from_all_over() -> void:
	var cast := Regular.cast(SaleDay.THANKSGIVING)
	check(cast[0].name == "Merle" and cast[0].order == 300 and Regular.cast()[0].order == 120, "Merle's buying for more feedlots")
	for when: String in ["2026-11-26", "2026-12-10"]:
		var sale := SaleDay.make(when, market, 9)
		var regulars := Regular.cast(sale.special)
		var crowd := Bidder.new()
		var shares := []
		for i in sale.lots.size():
			var worth: float = SaleRingScreen.size_up(sale, i, market, 9, regulars, crowd)[0]
			shares.append(crowd.limit / worth)
		var span: Vector2 = SaleDay.CROWD_SPECIAL if sale.special != "" else SaleDay.CROWD
		check(shares.all(func(x: float): return x >= span.x - 0.001 and x <= span.y + 0.001), "the crowd goes %s of what they're worth (%s)" % [span, when])


func test_your_farm_at_thanksgiving() -> void:
	var farm := Farm.start("2026-11-12", CattleMarket.new(), 7)
	farm.week()
	check(farm.notes.has("Next week: the Day-After-Thanksgiving Feeder Sale, Friday, November 27. Big lots of weaned calves, and order buyers from all over."),
		"%s" % [farm.notes])
	check(farm.hay_to_sale, "a hay sale this week")
	farm.week()
	check(farm.date == "2026-11-26" and not farm.hay_to_sale and farm.notes.any(func(n: String): return n.begins_with("This week's sale's the Day-After")),
		"Thanksgiving week: no hay sale")
	var fat := Bovine.new()
	fat.kind = CattleMarket.FEEDER
	fat.sex = "steer"
	fat.weight = 1300.0
	farm.pens[1].cattle.append(fat)
	farm.pens[0].sell = "one"
	farm.pens[1].sell = "one"
	var ring := SaleRingScreen.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ring)
	ring.setup(12)
	ring.open("", farm)
	var mine := ring.sale.lots.filter(func(l: Lot): return l.mine())
	check(mine.size() == 1 and mine[0].kind == CattleMarket.FEEDER and ring._when.text.begins_with("THANKSGIVING FEEDER SALE  ·  FRIDAY, NOVEMBER 27"),
		"your feeders in it, not your fat steer: %s" % ring._when.text)
	check(ring.regulars[0].order == 300, "Merle's big order")
	ring.step_out()
	check(ring.finished and farm.pens[0].sell == "" and farm.pens[1].sell == "one" and farm.pens[1].cattle.has(fat),
		"over: the fat steer's for next Thursday's")
	check(farm.report.lines()[1].begins_with("Day-After-Thanksgiving Feeder Sale, Friday, November 27  ·  Receipts:"), farm.report.lines()[1])
	ring.free()
	var menus := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menus)
	menus.setup("")
	menus.farm_game.open_farm()
	menus.farm_game.farm = farm
	farm.to_sale = true
	menus.farm_game._refresh_farm()
	menus.farm_game._refresh_hay()
	check(menus.farm_game.farm_menu.items[Menus._line(menus.farm_game.farm_menu, "sale")].text == "Go to the sale: the Day-After-Thanksgiving Feeder Sale"
		and menus.farm_game.hay_menu.items[Menus._line(menus.farm_game.hay_menu, "sale")].text == "No hay sale: it's Thanksgiving week", "the farm's screens")
	menus.free()


func test_the_report_and_the_board() -> void:
	var report := MarketReport.new()
	report.set_early(SaleDay.make("2026-11-26", market, 5))
	check(report.lines()[-1 - report.early.size()] == "EARLY CONSIGNMENTS FOR THE DAY-AFTER-THANKSGIVING FEEDER SALE, FRIDAY, NOVEMBER 27",
		report.lines()[-1 - report.early.size()])
	report.set_early(SaleDay.make("2026-12-10", market, 5))
	check(report.early_title() == "Thursday, December 10", report.early_title())
	var bill := CaseysInside.sale_bill(SaleDay.make("2026-11-26", market, 5))
	check(bill.begins_with("KALONA SALES BARN\nFriday, November 27\nDay-After-Thanksgiving Feeder Sale\n") and bill.ends_with("Lunchroom open")
		and not bill.contains("Hay sale"), bill)


func test_saved_midway() -> void:
	var farm := Farm.start("2026-11-26", CattleMarket.new(), 7)
	var fat := Bovine.new()
	fat.kind = CattleMarket.FEEDER
	fat.weight = 1300.0
	farm.pens[1].cattle.append(fat)
	farm.pens[0].sell = "one"
	farm.pens[1].sell = "one"
	farm.sale_lot = 5
	var back := FarmSave.unpack(bytes_to_var(var_to_bytes(FarmSave.pack(farm))), CattleMarket.new())
	check(not back.to_sale and back.pens[0].sell == "" and back.pens[1].sell == "one" and not back.hay_to_sale,
		"a Thanksgiving sale left midway: over, and the fat steer still to sell")
