extends "res://tests/test_case.gd"
## Your notebook (Notebook): the plan for the lot in the ring, what they'd bring when you're
## done, your break-even and your top bid.

var market := CattleMarket.new()


static func _lot(kind: String, weight: float, sex := "steer", quality := 0.5) -> Lot:
	var lot := Lot.new()
	lot.kind = kind
	lot.weight = weight
	lot.sex = sex
	lot.quality = quality
	lot.head = 10
	return lot


func test_break_even_is_break_even() -> void:
	for w: float in [350.0, 500.0, 650.0, 800.0]:
		for sex: String in CattleMarket.SEXES:
			var p := Notebook.plan(_lot(CattleMarket.FEEDER, w, sex), market, 337, 0.5)
			check(p.ok, "a plan for %d# %ss" % [w, sex])
			check_near(Notebook.profit(p, p.break_even), 0.0, 0.01, "%d# %ss: at break-even you make nothing" % [w, sex])
			check_near(Notebook.profit(p, p.top), Notebook.PROFIT, 0.01, "at your top, what you wanted to make")
			check(p.top < p.break_even and Notebook.profit(p, p.break_even + 10.0) < 0.0, "pay more and you lose")
			check(p.sell_weight > w and p.sell_weight <= Notebook.HEAVIEST[sex] + Notebook.LEAST and p.days > 30 and p.days < 150,
				"%d# %ss: fed to %d# in %d days" % [w, sex, p.sell_weight, p.days])


func test_a_fair_plan() -> void:
	# At the middle of the market, growing cattle about breaks even: the light ones leave a little
	# room, the heavy ones (where the price slide flattens out the gain's worth) a little less.
	var edges := []
	for w: float in [400.0, 550.0, 700.0]:
		var lot := _lot(CattleMarket.FEEDER, w)
		var p := Notebook.plan(lot, market, 337, 0.5)
		var today := market.price(CattleMarket.FEEDER, 337, 0.5, w) * lot.care_price()  # (it's had its shots, weaned)
		check(p.break_even > today * 0.95 and p.break_even < today * 1.12,
			"%d# steers: break-even $%.2f, about what they're bringing ($%.2f)" % [w, p.break_even, today])
		edges.append(p.break_even / today)
	check(edges[0] > edges[2], "light calves leave more room than heavy feeders (%s)" % str(edges))
	var fall := Notebook.plan(_lot(CattleMarket.FEEDER, 450.0), market, 305, 0.5)
	var spring := Notebook.plan(_lot(CattleMarket.FEEDER, 450.0), market, 105, 0.5)
	var fall_edge: float = fall.break_even / market.price(CattleMarket.FEEDER, 305, 0.5, 450.0)
	var spring_edge: float = spring.break_even / market.price(CattleMarket.FEEDER, 105, 0.5, 450.0)
	check(fall_edge > spring_edge, "calves bought in the fall run leave more room than calves bought in spring (%.3f, %.3f)" % [fall_edge, spring_edge])
	var good := Notebook.plan(_lot(CattleMarket.FEEDER, 550.0), market, 337, 0.8)
	var plain := Notebook.plan(_lot(CattleMarket.FEEDER, 550.0), market, 337, 0.1)
	check(good.break_even > plain.break_even, "good calves are worth paying more for")


func test_bulls_are_cut_and_sold_as_steers() -> void:
	var bull := Notebook.plan(_lot(CattleMarket.FEEDER, 750.0, "bull"), market, 337, 0.5)
	var steer := Notebook.plan(_lot(CattleMarket.FEEDER, 750.0, "steer"), market, 337, 0.5)
	check(bull.sell_price == steer.sell_price and bull.days > steer.days, "a bull calf goes back as a steer, a little later")
	check(bull.break_even > market.price(CattleMarket.FEEDER, 337, 0.5, 750.0, "bull"), "so there's room in buying bulls")


func test_thin_cows_and_the_rest() -> void:
	var thin := Notebook.plan(_lot(CattleMarket.COW, 1150.0, "", 0.2), market, 320, 0.2)
	check(thin.ok and thin.sell_weight == 1300.0, "a thin cow's fed up 150#")
	check(Notebook.profit(thin, market.price(CattleMarket.COW, 320, 0.2)) > 0.0, "and from the fall's cheap cows to spring's dearer ones, it pays")
	check(not Notebook.plan(_lot(CattleMarket.COW, 1400.0), market, 320, 0.8).ok, "a fleshy one's got nothing to put on")
	for kind: String in [CattleMarket.FAT, CattleMarket.BULL, CattleMarket.BRED]:
		var p := Notebook.plan(_lot(kind, 1400.0), market, 320, 0.5)
		check(not p.ok and String(p.why) != "", "%s: no plan yet (%s)" % [kind, p.why])
		check(Notebook.profit(p, 200.0) == 0.0, "and nothing to make")


func test_what_you_can_see() -> void:
	var lot := _lot(CattleMarket.FEEDER, 500.0)
	for q: float in [0.0, 0.1, 0.3, 0.5, 0.7, 0.9, 1.0]:
		lot.quality = q
		var g := lot.guess()
		check(absf(g - q) < 0.2, "looking %s, you'd guess about right (%.2f for %.2f)" % [lot.looks(), g, q])
	check(Notebook.date(337) == "Dec 3" and Notebook.date(1) == "Jan 1", "dates as the notebook writes them")


func test_on_the_ring_screen() -> void:
	var ring := SaleRingScreen.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ring)
	ring.setup(8)
	ring.open()
	var with_plans := 0
	var feeders := 0
	for i in 30:  # (the fat cattle, the bred cows, and into the feeders)
		feeders += int(ring.auction.lot.kind == CattleMarket.FEEDER)
		check(ring._guide.text.begins_with("This week, most cattle like these bring"), "what cattle like these bring")
		if ring.plan.ok:
			with_plans += 1
			check(ring._plan_text.text.contains("Break-even today: ") and ring._top.text.begins_with("Your top:  $"), "the plan and your top")
		else:
			check(ring._plan_text.text == ring.plan.why and ring._top.text == "", "or why there's no plan")
		ring.next_lot()
	check(feeders > 10 and with_plans >= feeders * 0.8, "most feeders get a plan (%d of %d)" % [with_plans, feeders])
	ring.free()
