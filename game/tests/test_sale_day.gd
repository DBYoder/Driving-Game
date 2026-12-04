extends "res://tests/test_case.gd"
## A Thursday at the sale barn (SaleDay): the lots in the barn's order of sale, your order and
## the lots that fit it, and the clock.

var market := CattleMarket.new()


func test_the_order_of_sale() -> void:
	for seed_value in [1, 2, 3]:
		var sale := SaleDay.make("2026-12-10", market, seed_value)
		var count := 0
		for kind: String in SaleDay.LOTS:
			count += SaleDay.LOTS[kind]
		check(sale.lots.size() == count, "%d lots" % sale.lots.size())
		var last := -1
		for i in sale.lots.size():
			var lot := sale.lots[i]
			check(lot.number == i + 1, "numbered in order")
			var at := -1
			for s in SaleDay.SEGMENTS.size():
				if lot.kind in SaleDay.SEGMENTS[s][0]:
					at = s
			check(at >= last, "lot %d (%s) in the order of sale" % [lot.number, lot.kind])
			last = at
		check(sale.segment(0) == "Fat cattle" and sale.segment(sale.lots.size() - 1) == "Market bulls & cows",
			"fat cattle first, the bulls and cows last")


func test_your_order() -> void:
	var orders := {}
	for seed_value in range(1, 30):
		var sale := SaleDay.make("2026-12-10", market, seed_value)
		var o := sale.order
		orders[sale.describe_order()] = true
		check(o.head >= 30 and o.head <= 60 and o.weights.y - o.weights.x == 150.0 and o.weights.x >= 400.0, "an order: %s" % sale.describe_order())
		var fitting := sale.lots.filter(func(l): return sale.fits(l))
		var head := 0
		for lot: Lot in fitting:
			head += lot.head
		check(fitting.size() >= SaleDay.FITTING, "%d lots fit it (at least %d)" % [fitting.size(), SaleDay.FITTING])
		check(head >= o.head * 0.8, "with about enough head to fill it (%d for %d)" % [head, o.head])
		check(fitting.all(func(l): return l.kind == CattleMarket.FEEDER), "only feeders fit")
		var cost := 0.0
		for lot: Lot in fitting:
			cost += lot.total(market.price(lot.kind, sale.day, 0.5, lot.weight, lot.sex)) / lot.head
		cost *= o.head / float(fitting.size())
		check(o.budget > cost * 0.8 and o.budget < cost * 1.25, "a budget about what it'll take ($%d, about $%d)" % [o.budget, cost])
	check(orders.size() > 10, "orders differ from sale to sale")
	var sale := SaleDay.make("2026-12-10", market, 5)
	sale.order = {"sexes": ["heifer"], "weights": Vector2(500.0, 650.0), "head": 40, "budget": 100000.0}
	var lot := Lot.new()
	lot.sex = "heifer"
	lot.weight = 650.0
	check(sale.fits(lot), "a 650# heifer fits 500–650# heifers")
	lot.weight = 655.0
	check(not sale.fits(lot), "a 655# one doesn't")
	lot.weight = 600.0
	lot.sex = "steer"
	check(not sale.fits(lot), "nor a steer")
	check(sale.describe_order() == "40 head of 500–650# heifers", sale.describe_order())


func test_the_same_sale_twice() -> void:
	var a := SaleDay.make("2026-12-10", market, 77)
	var b := SaleDay.make("2026-12-10", market, 77)
	check(a.describe_order() == b.describe_order() and a.lots.size() == b.lots.size()
		and range(a.lots.size()).all(func(i): return a.lots[i].describe() == b.lots[i].describe()), "a seed's sale is the same every time")


func test_the_clock() -> void:
	var sale := SaleDay.make("2026-12-10", market, 3)
	check(sale.clock(0) == "9:00 AM", "the sale starts at 9:00 AM (%s)" % sale.clock(0))
	var end := sale.clock(sale.lots.size())
	check(end.ends_with("AM") or end.begins_with("12:") or end.begins_with("1:"), "and it's over by about lunch (%s)" % end)
	var last := -1.0
	for i in sale.lots.size():
		var parts := sale.clock(i).split(" ")
		var hm := parts[0].split(":")
		var minutes := (int(hm[0]) % 12 + (12 if parts[1] == "PM" else 0)) * 60 + int(hm[1])
		check(minutes >= last, "the clock runs forward (%s)" % sale.clock(i))
		last = minutes


func test_thursdays() -> void:
	check(SaleDay.thursday_from("2026-12-04") == "2026-12-10", "Friday, Dec 4: next Thursday's sale is Dec 10")
	check(SaleDay.thursday_from("2026-12-10") == "2026-12-10", "a Thursday's own")
	check(SaleDay.thursday_from("2026-12-30") == "2026-12-31", "and over the month's end")
	check(SaleDay.thursday_from("2026-12-31") == "2026-12-31", "on the year's last day")
	check(SaleDay.make("2026-12-10", market, 1).describe_date() == "Thursday, December 10", "Thursday, December 10")
