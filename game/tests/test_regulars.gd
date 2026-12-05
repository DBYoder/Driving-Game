extends "res://tests/test_case.gd"
## The regulars (Regular): made-up buyers, each with a job: the kinds they buy, their money
## and order, their eye for cattle, and their tells.

var market := CattleMarket.new()


static func _lot(kind: String, weight := 600.0, sex := "steer", head := 10, quality := 0.5) -> Lot:
	var lot := Lot.new()
	lot.kind = kind
	lot.weight = weight
	lot.sex = sex
	lot.head = head
	lot.quality = quality
	return lot


static func _regular(who: String) -> Regular:
	for r: Regular in Regular.cast():
		if r.name == who:
			r.start_day()
			return r
	return null


func test_each_buys_their_own_kind() -> void:
	var rng := RandomNumberGenerator.new()
	var merle := _regular("Merle")
	var doug := _regular("Doug")
	var amos := _regular("Amos")
	check(merle.wants(_lot(CattleMarket.FEEDER, 650.0)) and not merle.wants(_lot(CattleMarket.COW, 1300.0)), "the order buyer's after feeders, not cull cows")
	check(not merle.wants(_lot(CattleMarket.FEEDER, 350.0)) and not merle.wants(_lot(CattleMarket.FEEDER, 650.0, "bull")), "of his order's weights, no bulls")
	check(doug.wants(_lot(CattleMarket.FAT, 1450.0)) and doug.wants(_lot(CattleMarket.COW, 1300.0)) and not doug.wants(_lot(CattleMarket.FEEDER)),
		"the packer buyer's after fat cattle and cows, not feeders")
	check(amos.wants(_lot(CattleMarket.BRED, 1300.0, "heifer", 3)) and not amos.wants(_lot(CattleMarket.BRED, 1300.0, "heifer", 30)), "the farmer buys a few bred cows, not a pen full")
	doug.appraise(_lot(CattleMarket.FEEDER), market, 337, rng)
	check(doug.limit == 0.0 and doug.status(Auction.new(_lot(CattleMarket.FEEDER), [doug] as Array[Bidder], 300.0)) == "not buying", "and sits out the rest")
	var names := {}
	for r: Regular in Regular.cast():
		check(not names.has(r.number), "%s's buyer number is theirs alone" % r.name)
		names[r.number] = true


func test_they_pay_about_what_its_worth() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for r: Regular in Regular.cast():
		r.start_day()
		var kind: String = r.kinds[0]
		var lot := _lot(kind, (r.weights.x + minf(r.weights.y, 1500.0)) * 0.5 if kind == CattleMarket.FEEDER else 1300.0, "steer", mini(r.most_head, 5))
		var share := 0.0
		var n := 0
		for i in 400:
			lot.quality = rng.randf()
			r.lots_waited = 0  # (no keenness from a waiting order)
			r.appraise(lot, market, 337, rng)
			if r.limit > 0.0:
				share += r.limit / (market.price(lot.kind, 337, lot.quality, lot.weight, lot.sex) * lot.care_price())
				n += 1
		share /= maxi(n, 1)
		check(n > 0 and share > 0.93 and share < 1.02, "%s goes to about what they're worth (%.3f)" % [r.name, share])
		check(r.interest < 1.0 or n == 400, "%s's after every lot of their kind" % r.name)


func test_an_order_fills() -> void:
	var rng := RandomNumberGenerator.new()
	var merle := _regular("Merle")
	var lot := _lot(CattleMarket.FEEDER, 700.0, "steer", 60)
	merle.appraise(lot, market, 337, rng)
	var first := merle.limit
	for i in 10:
		merle.appraise(_lot(CattleMarket.FEEDER, 700.0, "steer", 60), market, 337, rng)
	lot.quality = 0.5
	merle.eye = 0.0
	merle.appraise(lot, market, 337, rng)
	var keen := merle.limit
	merle.lots_waited = 0
	merle.appraise(lot, market, 337, rng)
	check(keen > merle.limit, "the longer his order waits, the keener he gets")
	merle.bought(lot, 300.0)
	merle.bought(lot, 300.0)
	check(merle.wanted == 0 and not merle.wants(lot), "two loads and his order's filled: he's done")
	check(first > 0.0 and merle.money < 450000.0 - 2 * lot.total(300.0) + 1.0, "and it's cost him")


func test_no_more_than_they_have() -> void:
	var rng := RandomNumberGenerator.new()
	var amos := _regular("Amos")
	var lot := _lot(CattleMarket.BRED, 1300.0, "heifer", 8)
	amos.appraise(lot, market, 337, rng)
	amos.money = 10000.0
	var a := Auction.new(lot, [amos] as Array[Bidder], amos.limit / amos.open_share)
	check(amos.answer(a, rng) == INF, "8 bred cows at $%.0f a head is more than his $10,000" % a.ask)


func test_the_tells() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var lot := _lot(CattleMarket.FEEDER, 700.0)
	var waits := func(r: Regular, ask_share: float) -> float:
		r.limit = 300.0
		var a := Auction.new(lot, [r] as Array[Bidder], 300.0)
		a.state = Auction.State.BIDDING
		a.ask = 300.0 * ask_share
		var total := 0.0
		for i in 200:
			total += r.answer(a, rng)
		return total / 200.0
	var merle := _regular("Merle")
	var doug := _regular("Doug")
	check(waits.call(merle, 0.99) > waits.call(merle, 0.8) * 1.8, "Merle's slower to answer near his limit")
	check(absf(waits.call(doug, 0.99) - waits.call(doug, 0.8)) < 0.05, "Doug answers just as fast at his limit: no tell")
	merle.limit = 300.0
	var a := Auction.new(lot, [merle] as Array[Bidder], 300.0)
	a.state = Auction.State.BIDDING
	a.bid = 297.0
	check(merle.tell(a) == "Merle taps his pen on the rail.", "near it, his habit: %s" % merle.tell(a))
	a.bid = 250.0
	a.took_after = 0.1
	check(merle.tell(a) == "", "nowhere near it, nothing")
	doug.limit = 300.0
	a.bid = 299.0
	check(doug.tell(a) == "", "Doug never shows a thing")


func test_outbid_her_and_she_remembers() -> void:
	var rng := RandomNumberGenerator.new()
	var jolene := _regular("Jolene")
	var you := Bidder.new()
	you.you = true
	var lot := _lot(CattleMarket.FEEDER, 450.0, "heifer", 8)
	var a := Auction.new(lot, [you, jolene] as Array[Bidder], 350.0)
	jolene.limit = 340.0
	check(a.take(jolene) and a.take(you), "she starts them, you take it off her")
	check(jolene.sore, "she's sore")
	check(is_equal_approx(jolene.most(a), 340.0 * 1.07), "and goes 7%% further against you now (%.2f)" % jolene.most(a))
	var other := Bidder.new()
	a.take(other)
	check(is_equal_approx(jolene.most(a), 340.0), "not against anybody else")
	jolene.start_day()
	check(not jolene.sore, "by next Thursday she's over it")


func test_a_sale_with_the_regulars() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var cast := Regular.cast()
	for r: Regular in cast:
		r.start_day()
	var sold := 0
	var to := {}
	for i in 150:
		var lot := Lot.random(rng, i + 1)
		var worth := market.price(lot.kind, 337, lot.quality, lot.weight, lot.sex, lot.holstein)
		var bidders: Array[Bidder] = []
		for r: Regular in cast:
			r.appraise(lot, market, 337, rng)
			bidders.append(r)
		var crowd := Bidder.new()
		crowd.number = 200
		crowd.limit = worth * rng.randf_range(0.85, 0.97)
		bidders.append(crowd)
		var a := Auction.new(lot, bidders, worth, i)
		var t := 0.0
		while not a.over() and t < 120.0:
			a.tick(1.0 / 30.0)
			t += 1.0 / 30.0
		check(a.over(), "lot %d ends" % lot.number)
		if a.state == Auction.State.SOLD:
			sold += 1
			if a.high is Regular:
				var r := a.high as Regular
				check(a.bid <= r.limit * (1.0 + r.grudge) + 0.001 and r.money >= lot.total(a.bid) - 0.01, "lot %d: %s within limit and money" % [lot.number, r.name])
				check(lot.kind in r.kinds, "lot %d: %s buys their kind" % [lot.number, r.name])
				r.bought(lot, a.bid)
				to[r.name] = to.get(r.name, 0) + 1
	check(sold > 135, "nearly every lot sells (%d of 150)" % sold)
	check(to.get("Merle", 0) > 3 and to.get("Doug", 0) > 10, "the order buyer and the packer buyer both buy (%s)" % str(to))
