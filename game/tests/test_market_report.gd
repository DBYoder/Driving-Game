extends "res://tests/test_case.gd"
## The weekly market report (docs/COLLECTION_PLAN.md §4.3, item 16): MarketReport from how a
## Thursday went, the farm's latest, and its screen off the farm's start screen.

var market := CattleMarket.new()


func test_the_report_of_a_sale() -> void:
	var sale := SaleDay.make("2026-12-03", market, 99)
	var prices := []
	for lot: Lot in sale.lots:
		prices.append(market.price(lot.kind, sale.day, lot.quality, lot.weight, lot.sex, lot.holstein))
	prices[0] = 0.0  # (a no-sale)
	var report := MarketReport.of(sale, prices)
	var head := 0
	for lot: Lot in sale.lots:
		head += lot.head
	check(report.date == "2026-12-03" and report.receipts == head, "receipts: %d head" % report.receipts)
	var fat := 0
	for i in sale.lots.size():
		if sale.lots[i].kind == CattleMarket.FAT and not sale.lots[i].holstein and prices[i] > 0.0:
			fat += sale.lots[i].head
	var rows: Array = report.rows["Fat cattle"]
	check(rows.reduce(func(n, r): return n + r[0], 0) == fat, "the fat cattle's rows count the ones that sold (%d head)" % fat)
	check(range(rows.size()).all(func(i): return rows[i][1] <= rows[i][2] and (i == 0 or rows[i][2] <= rows[i - 1][1])),
		"each row low to high, the rows from the top down")
	for section: String in ["Feeder steers & bulls", "Feeder heifers"]:
		var bands: Array = report.rows.get(section, [])
		check(not bands.is_empty() and range(1, bands.size()).all(func(i): return bands[i][0] > bands[i - 1][0]),
			"%s by weight: %s" % [section, bands.map(func(b): return b[0])])
	check(report.rows["Bred cows & pairs"][0][0] <= report.rows["Bred cows & pairs"][0][1], "the bred cows, a head")
	check(report.tops.size() == 2 and report.tops[0].begins_with("Top steers: ") and report.tops[1].begins_with("Top heifers: "), "%s" % [report.tops])
	report.set_early(SaleDay.make("2026-12-10", market, 100))
	check(report.next_date == "2026-12-10" and report.early.size() == MarketReport.EARLY, "the next sale's biggest lots, consigned early")
	var lines := report.lines()
	check(lines[0] == "KALONA SALES BARN MARKET REPORT" and lines[1].begins_with("Thursday, December 3") and lines.has("FEEDER HEIFERS")
		and lines.has("EARLY CONSIGNMENTS FOR THURSDAY, DECEMBER 10"), "as the barn prints it")
	check(lines.any(func(l: String): return l.begins_with("500–600#   $")) and lines.any(func(l: String): return l.ends_with(" a head")),
		"feeders by weight band, bred cows a head")


func test_the_sale_as_it_goes_in_the_ring() -> void:
	var farm := Farm.start("2026-12-10", market, 7)
	var t0 := Time.get_ticks_msec()
	var sold := MarketReport.sold(farm.sale_on(farm.date, market), market, farm.sale_seed(farm.date))
	var took := Time.get_ticks_msec() - t0
	check(took < 3000, "a sale's worked out quickly (%d ms)" % took)
	check(sold.filter(func(p: float): return p > 0.0).size() > sold.size() * 0.8, "most lots sell")
	var ring := SaleRingScreen.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ring)
	ring.setup(3)
	ring.open("", farm)
	while not ring.finished:
		ring.skip_ahead()
	check(ring.prices == sold, "the same as in the ring, with you in the seats not bidding")
	check(farm.report != null and farm.report.date == farm.date and farm.market_report(market) == farm.report,
		"this Thursday's report, as it went")
	check(farm.report.next_date == Farm.shift(farm.date, 7), "with next Thursday's early consignments")
	ring.free()


func test_the_farms_latest() -> void:
	var farm := Farm.start("2026-12-10", market, 7)
	var report := farm.market_report(market)
	check(report.date == "2026-12-03" and report.receipts > 0, "before the sale: last Thursday's (%s)" % report.date)
	check(report.next_date == "2026-12-10" and report.early.size() == MarketReport.EARLY, "and this Thursday's early consignments")
	check(farm.market_report(market) == report, "worked out once")
	var early := farm.sale_on("2026-12-10", market).lots.map(func(l: Lot): return l.describe())
	check(report.early.all(func(e: String): return e in early), "the ones that'll come through the ring")
	farm.to_sale = false
	farm.week()
	check(farm.market_report(market).date == "2026-12-10", "a week on: that Thursday's, sale or no")


func test_the_report_screen() -> void:
	var menus := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menus)
	menus.setup("")
	seed(4)  # (the farm's seed is random: one whose sale had 500–600# steers)
	menus.farm_game.farm_title.open(Menus._line(menus.farm_game.farm_title, "report"))
	menus.farm_game.farm_title.accept()
	var report := menus.farm_game.farm.report
	check(menus.farm_game.report_menu.visible and not menus.farm_game.farm_title.visible and report != null, "Market report")
	check(menus.farm_game.report_menu._subtitle.text == "%s  ·  Receipts: %s head  ·  Corn: %s" % [Challenge.describe_date(report.date), Hud._fmt(report.receipts),
		MarketCycle.corn_text(menus.farm_game.farm.market.corn)], menus.farm_game.report_menu._subtitle.text)
	check(menus.farm_game.farm.market.corn * MarketCycle.CORN > 3.0 and menus.farm_game.farm.market.corn * MarketCycle.CORN < 6.0,
		"corn about its usual $4.30 (it moves week to week)")
	var texts := QaMenus._texts(menus.farm_game.report_menu)
	check(texts.has("FAT CATTLE") and texts.has("FEEDER STEERS & BULLS") and texts.has("500–600#"), "laid out like the barn's")
	check(texts.has("EARLY CONSIGNMENTS FOR %s" % Challenge.describe_date(report.next_date).to_upper()), "and the early consignments")
	menus.farm_game.report_menu.back()
	check(menus.farm_game.farm_title.visible and menus.farm_game.farm_title.selected_id() == "report", "Esc: back to the farm's start screen")
	menus.free()
