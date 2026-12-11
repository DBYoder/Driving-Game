extends "res://tests/test_case.gd"
## The market over the years on your farm (docs/COLLECTION_PLAN.md §4.4, item 23): the cattle
## cycle, corn and what it costs the rations, a drought year, the news, the farm's market
## going with it all (and saved with it), and the daily sale left as it was.


func _cycle(seed_: int) -> MarketCycle:
	var cycle := MarketCycle.new()
	cycle.seed_value = seed_
	cycle.weather = FarmWeather.new()
	cycle.weather.seed_value = seed_
	return cycle


## A seed whose farm has a drought year after START, and the year.
func _dry() -> Array:
	for s in range(1, 200):
		var weather := FarmWeather.new()
		weather.seed_value = s
		for y in range(2027, 2040):
			if weather.week("%d-07-01" % y).year == "drought":
				return [s, y]
	return [0, 0]


func test_the_first_week() -> void:
	var cycle := _cycle(7)
	var w := cycle.week(MarketCycle.START)
	check(w.level == 1.0 and w.corn == MarketCycle.CORN and w.hay == 1.0 and w.factors.get(CattleMarket.FEEDER, 1.0) == 1.0,
		"the reports' prices, to start: %s" % [w])
	check(w.news.is_empty() and not w.drought and cycle.week("2026-11-01") == w, "no news; and before it, the same")
	var later := cycle.week("2031-06-05")
	check(_cycle(7).week("2031-06-05") == later and _cycle(8).week("2031-06-05").level != later.level,
		"the same whenever you look, off the farm's seed")
	check(MarketCycle.index("2026-12-17") == 1 and MarketCycle.index("2027-12-09") == 52, "weeks from Dec 10")
	check(MarketCycle.corn_text(1.0) == "$4.30 a bushel", MarketCycle.corn_text(1.0))


func test_the_cattle_cycle() -> void:
	check(is_equal_approx(MarketCycle.cycle(0.0), 1.0), "1 at the start")
	check(MarketCycle.cycle(MarketCycle.TOP) > 1.0 and MarketCycle.cycle(MarketCycle.TOP + MarketCycle.YEARS / 2.0) < 1.0 - MarketCycle.SWING,
		"on its way up now; down most of a third at the bottom")
	for s in [7, 12345, 999]:
		var cycle := _cycle(s)
		var years: Array[float] = []
		for y in 20:
			var total := 0.0
			for k in 52:
				total += cycle.week(Farm.shift(MarketCycle.START, 7 * (52 * y + k))).level
			years.append(total / 52.0)
		var first := years.slice(0, 11)
		var low := years.find(first.min())
		check(first.max() - first.min() > 0.15 and low >= 3 and low <= 9, "seed %d: down to %.2f in year %d" % [s, first.min(), low])
		check(years.min() > 0.6 and years.max() < 1.2, "within reason: %.2f to %.2f" % [years.min(), years.max()])
		var back := years.slice(low + 3, low + 8)
		check(back.max() > first.min() + 0.1, "and back up after: %s" % [back])
		var steps := 0.0
		for i in 51:
			steps = maxf(steps, absf(cycle.week(Farm.shift(MarketCycle.START, 7 * (i + 1))).level - cycle.week(Farm.shift(MarketCycle.START, 7 * i)).level))
		check(steps < 0.04, "week to week, a little at a time (at most %.3f)" % steps)


func test_corn() -> void:
	var cycle := _cycle(12345)
	var lo := INF
	var hi := 0.0
	var dear := 0
	for i in 52 * 20:
		var w := cycle.week(Farm.shift(MarketCycle.START, 7 * i))
		lo = minf(lo, w.corn)
		hi = maxf(hi, w.corn)
		if w.corn > 5.0 and not w.drought and w.news.is_empty():
			dear += 1
	check(lo >= MarketCycle.CORN / MarketCycle.CORN_MOST and hi <= MarketCycle.CORN * MarketCycle.CORN_MOST * MarketCycle.DROUGHT.corn,
		"corn wanders, within bounds: $%.2f to $%.2f" % [lo, hi])
	check(hi - lo > 1.0 and dear > 0, "but it does wander")
	var market := CattleMarket.new()
	var plain := market.price(CattleMarket.FEEDER, 100.0, 0.5, 550.0)
	market.set_week({"level": 1.0, "factors": {CattleMarket.FEEDER: 1.0 - MarketCycle.CORN_FEEDERS}, "corn": MarketCycle.CORN + 1.0, "hay": 1.0})
	check(is_equal_approx(market.price(CattleMarket.FEEDER, 100.0, 0.5, 550.0), plain * (1.0 - MarketCycle.CORN_FEEDERS))
		and is_equal_approx(market.corn, 5.3 / 4.3), "a dollar on corn: the feeders 4% down")
	check(Growth.day_cost(600.0, "finisher", Growth.HAY_IN, 1.25) > Growth.day_cost(600.0, "finisher") * 1.1
		and Growth.day_cost(600.0, "grass", Growth.HAY_IN, 1.25) == Growth.day_cost(600.0, "grass"), "the rations' grain costs more; grass doesn't")
	var hay_more := Growth.day_cost(600.0, "grower", Growth.HAY_IN, 1.25) / Growth.day_cost(600.0, "grower")
	var corn_more := Growth.day_cost(600.0, "finisher", Growth.HAY_IN, 1.25) / Growth.day_cost(600.0, "finisher")
	check(hay_more < corn_more and Growth.day_cost(600.0, "hay", Growth.HAY_IN, 1.25) == Growth.day_cost(600.0, "hay"),
		"less, the more of it's hay (none on hay alone): %.3f, %.3f" % [hay_more, corn_more])
	var lot := Lot.new()
	lot.head = 20
	lot.weight = 500.0
	lot.sex = "steer"
	var cheap := Notebook.plan(lot, CattleMarket.new(), 344.0, 0.5, Growth.FEEDING)
	var dearer := CattleMarket.new()
	dearer.corn = 1.25
	var plan := Notebook.plan(lot, dearer, 344.0, 0.5, Growth.FEEDING)
	check(plan.ok and cheap.ok and plan.top < cheap.top, "the notebook pays less for calves to feed dear corn: %s vs %s" % [plan.top, cheap.top])


func test_a_drought() -> void:
	var found := _dry()
	var cycle := _cycle(found[0])
	var y: int = found[1]
	check(y > 0, "a drought year: %d (seed %d)" % [y, found[0]])
	check(cycle.drought_on("%d-06-25" % y) == "" and cycle.drought_on("%d-08-12" % y) == str(y)
		and cycle.drought_on("%d-02-10" % (y + 1)) == str(y) and cycle.drought_on("%d-04-07" % (y + 1)) == "", "from July through March")
	var first := ""
	var date := Farm.shift(MarketCycle.START, 7 * MarketCycle.index("%d-07-01" % y))
	while first == "":
		if cycle.drought_on(date) != "":
			first = date
		date = Farm.shift(date, 7)
	var w := cycle.week(first)
	check(w.drought and w.news.has(MarketCycle.DROUGHT_NEWS) and not cycle.week(Farm.shift(first, 7)).news.has(MarketCycle.DROUGHT_NEWS),
		"news the first week (%s)" % first)
	check(w.factors[CattleMarket.COW] <= MarketCycle.DROUGHT[CattleMarket.COW] * 1.03 and w.hay == MarketCycle.DROUGHT.hay, "cows off, hay up: %s" % [w])
	var dry := CattleMarket.new()
	dry.set_week(w)
	check(dry.drought and is_equal_approx(dry.hay("grass", 200.0, 0.5), CattleMarket.hay_price("grass", 200.0, 0.5) * MarketCycle.DROUGHT.hay), "the hay's dear")
	var sale := SaleDay.make(first, dry, 77)
	var usual := SaleDay.make(first, CattleMarket.new(), 77)
	var cows := func(s: SaleDay): return s.lots.filter(func(l: Lot): return l.kind == CattleMarket.COW).size()
	check(cows.call(sale) == cows.call(usual) + SaleDay.DRY_COWS, "more cows at the sale: %d" % cows.call(sale))
	var weight := func(s: SaleDay):
		var total := 0.0
		for l: Lot in s.lots:
			if l.kind == CattleMarket.FEEDER and not s.fits(l):
				total += l.weight
		return total
	check(weight.call(sale) < weight.call(usual) * 0.95, "the calves come light")
	check(sale.lots[-1].number == sale.lots.size() and sale.order.weights == usual.order.weights and sale.order.head == usual.order.head,
		"numbered; your order the same")


func test_the_news() -> void:
	var cycle := _cycle(7)
	check(cycle.events(2026).is_empty(), "none the first year")
	var count := {}
	for y in range(2027, 2227):
		for e: Array in cycle.events(y):
			var year_start := MarketCycle.index("%d-01-01" % y)
			check(e[0] > year_start and e[0] + e[1] <= year_start + 54, "within its year")
			count[e[3]] = count.get(e[3], 0) + 1
	for e: Array in MarketCycle.EVENTS:
		var n: int = count.get(e[4], 0)
		check(n > 200 * e[1] * 0.4 and n < 200 * e[1] * 2.0, "%s: %d in 200 years" % [e[0], n])
	check(_cycle(7).events(2031) == cycle.events(2031), "the same whenever you look")
	var fire: Array = MarketCycle.EVENTS[1]
	var test := _cycle(5)
	test._events[2027] = [[MarketCycle.index("2027-03-04"), fire[2], fire[3], fire[4]]]
	var before := test.week("2027-02-25")
	var w := test.week("2027-03-04")
	check(w.news.has(fire[4]) and is_equal_approx(w.factors[CattleMarket.FAT], 0.9) and not before.factors.has(CattleMarket.FAT),
		"a packing plant burns: fat cattle down 10%")
	var last := test.week(Farm.shift("2027-03-04", 7 * (fire[2] - 1)))
	var after := test.week(Farm.shift("2027-03-04", 7 * fire[2]))
	check(last.factors.has(CattleMarket.FAT) and not after.factors.has(CattleMarket.FAT) and last.news.is_empty(), "for %d weeks" % fire[2])


func test_the_farm() -> void:
	var market := CattleMarket.new()
	var farm := Farm.start("2026-12-10", market, 7)
	check(market.level == 1.0 and market.corn == 1.0 and farm.cycle.seed_value == 7 and farm.cycle.weather == farm.weather, "the farm's market")
	var fire: Array = MarketCycle.EVENTS[1]
	farm.cycle._events[2027] = [[MarketCycle.index("2027-01-07"), fire[2], fire[3], fire[4]]]
	for i in 4:
		farm.week()
	check(farm.date == "2027-01-07" and farm.notes.has(fire[4]), "the news in the week's notes: %s" % [farm.notes])
	var w := farm.cycle.week(farm.date)
	check(market.level == w.level and market.factors == w.factors and is_equal_approx(market.corn * MarketCycle.CORN, w.corn), "this week's prices")
	var pen := farm.pens[0]
	var cost := Growth.day_cost(pen.weight(), pen.ration, Growth.HAY_IN, market.corn)
	check(farm.hay_in_price() == market.hay("grass", farm.day, 0.5) + Farm.DELIVERY and cost > 0.0, "the hay and the rations at this week's")
	farm.cash += 10000000.0
	var ring := SaleRingScreen.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ring)
	ring.setup(12)
	ring.open("", farm)
	check(ring.market == market, "your Thursday's at your farm's prices")
	ring.close()
	ring.open(Challenge.today())
	check(ring.market != market and ring.market.level == 1.0 and ring.market.factors.is_empty(), "the daily sale's as it was")
	ring.free()
	var hay := farm.hay_sale_on(farm.date)
	check(hay.level == market.hay_level, "the hay sale too")
	var saved := Farm.start("2026-12-10", CattleMarket.new(), 31)
	for i in 30:
		saved.week()
	var back := FarmSave.unpack(bytes_to_var(var_to_bytes(FarmSave.pack(saved))), CattleMarket.new())
	check(back.market.level == saved.market.level and back.market.factors == saved.market.factors and back.market.corn == saved.market.corn
		and back.cycle.seed_value == 31 and back.cycle.weather == back.weather and back.market.level != 1.0, "saved with the farm")
	for i in 3:
		saved.week()
		back.week()
	check(back.market.level == saved.market.level and back.cash == saved.cash and back.notes == saved.notes, "and carries on the same")


func test_the_screens() -> void:
	var menus := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menus)
	menus.setup("")
	menus.farm_game.open_farm()
	menus.farm_game.farm.market.corn = 1.5
	var report := menus.farm_game.farm.market_report(menus.farm_game.market)
	menus.farm_game.farm_menu.close()
	menus.farm_game.open_report()
	check(menus.farm_game.report_menu._subtitle.text.ends_with("Corn: $6.45 a bushel") and report != null, menus.farm_game.report_menu._subtitle.text)
	menus.free()
