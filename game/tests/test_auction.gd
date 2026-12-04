extends "res://tests/test_case.gd"
## The sale ring (Auction): the auctioneer comes down to a start, climbs in steps that
## shrink as the bidding slows, and sells to whoever's left; you bid with one button.


static func _bidder(number: int, limit: float, you := false) -> Bidder:
	var b := Bidder.new()
	b.number = number
	b.limit = limit
	b.you = you
	return b


static func _lot(kind := CattleMarket.FEEDER) -> Lot:
	var lot := Lot.new()
	lot.kind = kind
	lot.head = 10
	lot.weight = 550.0
	return lot


## Runs it to the end (or a long while), in frames; returns the asks he made, in order.
## `you` nod at any ask up to `your_limit`, once somebody's started them (or, `eager`, as
## soon as he's down to it).
static func _run(a: Auction, you: Bidder = null, your_limit := 0.0, eager := false) -> Array:
	var asks := [a.ask]
	var t := 0.0
	while not a.over() and t < 300.0:
		if you and a.high != you and a.ask <= your_limit and (eager or a.state == Auction.State.BIDDING):
			a.take(you)
		a.tick(1.0 / 30.0)
		t += 1.0 / 30.0
		if a.ask != asks[-1]:
			asks.append(a.ask)
	return asks


func test_it_sells_to_the_one_who_wants_them_most() -> void:
	var low := _bidder(11, 300.0)
	var high := _bidder(22, 318.0)
	var a := Auction.new(_lot(), [low, high] as Array[Bidder], 310.0, 7)
	var asks := _run(a)
	check(a.state == Auction.State.SOLD and a.high == high, "sold to buyer 22")
	check(a.bid <= high.limit and a.bid >= low.limit - 5.0, "for about what the other would go to: $%.2f" % a.bid)
	check(a.time < 40.0, "in well under a minute (%.0f s)" % a.time)
	check(asks[0] > 310.0, "he opens above what they're worth ($%.2f)" % asks[0])
	var started := false
	var last: float = asks[0]
	for p: float in asks:
		if p > last:
			started = true
		check(started or p <= last, "coming down to a start, only down")
		last = p


func test_the_steps_come_down_as_it_slows() -> void:
	var a := Auction.new(_lot(), [_bidder(11, 300.0), _bidder(22, 300.0)] as Array[Bidder], 310.0, 3)
	var steps := []
	var t := 0.0
	while not a.over() and t < 120.0:
		var before := a.step
		a.tick(1.0 / 30.0)
		if a.step != before:
			steps.append(Auction.STEPS[CattleMarket.FEEDER][a.step])
		check(a.going == 0 or a.step == Auction.STEPS[CattleMarket.FEEDER].size() - 1, "going only at the smallest step")
		t += 1.0 / 30.0
	check(steps == [2.0, 1.0, 0.5], "$5, then $2, $1, 50¢ (%s)" % str(steps))
	check(a.state == Auction.State.SOLD and a.bid <= 300.0, "sold at no more than they'd both go to")


func test_no_sale_if_nobody_starts_them() -> void:
	var a := Auction.new(_lot(), [_bidder(11, 150.0)] as Array[Bidder], 310.0)
	_run(a)
	check(a.state == Auction.State.NO_SALE and a.high == null, "nobody'd go near what they're worth: no sale")


func test_you_bid_with_one_button() -> void:
	var you := _bidder(52, 0.0, true)
	var rival := _bidder(11, 300.0)
	var a := Auction.new(_lot(), [you, rival] as Array[Bidder], 310.0, 5)
	_run(a, you, 320.0)
	check(a.state == Auction.State.SOLD and a.high == you, "you keep nodding, you get them")
	check(a.bid > rival.limit and a.bid <= rival.limit + 5.0, "for a step over where the other quit ($%.2f)" % a.bid)
	var b := Auction.new(_lot(), [you, rival] as Array[Bidder], 310.0, 5)
	_run(b, you, 280.0)
	check(b.high == rival, "quit first and they're the other buyer's")
	var eager := Auction.new(_lot(), [you, rival] as Array[Bidder], 310.0, 5)
	_run(eager, you, 320.0, true)
	check(eager.high == you and eager.bid > a.bid, "jump in while he's still coming down and you pay his ask ($%.2f)" % eager.bid)
	var c := Auction.new(_lot(), [you, rival] as Array[Bidder], 310.0, 5)
	check(c.take(you), "you can start them")
	var standing := c.bid
	check(not c.take(you) and c.bid == standing, "but you don't bid against yourself")


func test_by_the_head() -> void:
	var a := Auction.new(_lot(CattleMarket.BRED), [_bidder(11, 2600.0), _bidder(22, 2750.0)] as Array[Bidder], 2650.0, 9)
	var asks := _run(a)
	check(asks.all(func(p): return fmod(p, 5.0) == 0.0), "bred cows go by the head, in whole dollars")
	check(a.high.number == 22 and a.bid >= 2500.0 and a.bid <= 2750.0, "sold at $%.0f a head" % a.bid)


func test_a_sale_barns_worth_of_lots() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 47
	var market := CattleMarket.new()
	var sold := 0
	for i in 300:
		var lot := Lot.random(rng, i + 1)
		var worth := market.price(lot.kind, 337, 0.5, lot.weight, lot.sex, lot.holstein)
		var bidders: Array[Bidder] = []
		for n in 1 + rng.randi() % 4:
			bidders.append(_bidder(10 + n, worth * rng.randf_range(0.8, 1.1)))
		var a := Auction.new(lot, bidders, worth, i)
		_run(a)
		check(a.over(), "lot %d ends" % lot.number)
		if a.state == Auction.State.SOLD:
			sold += 1
			check(a.bid <= a.high.limit + 0.001, "lot %d: nobody pays over their limit" % lot.number)
			var others := bidders.filter(func(b): return b != a.high).map(func(b): return b.limit)
			var second: float = others.max() if not others.is_empty() else 0.0
			check(a.bid >= minf(second, a.high.limit * a.high.open_share) - Auction.STEPS[lot.kind][0] - 0.001,
				"lot %d: no cheaper than the runner-up would go, give or take a step ($%.2f, $%.2f)" % [lot.number, a.bid, second])
		check(lot.describe() != "" and lot.total(100.0) > 0.0, "lot %d: %s" % [lot.number, lot.describe()])
	check(sold > 270, "nearly all sell (%d of 300)" % sold)
