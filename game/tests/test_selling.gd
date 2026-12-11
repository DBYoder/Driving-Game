extends "res://tests/test_case.gd"
## Selling your own (docs/COLLECTION_PLAN.md §4.3, item 15): your pens sorted into lots
## (Farm.sort_out(), Lot.of_cattle()), what buyers make of an even lot, your floor, the
## no-sale, and your lots through Thursday's ring.

var market := CattleMarket.new()


## `head` of them at `weights` (spread evenly between), `sex`, all of a `quality`.
func _cattle(head: int, weights: Vector2, sex := "steer", quality := 0.5) -> Array:
	var out := []
	for i in head:
		var a := Bovine.new()
		a.sex = sex
		a.quality = quality
		a.weight = lerpf(weights.x, weights.y, i / maxf(head - 1.0, 1.0))
		a.paid = 1500.0
		a.fed = 100.0
		out.append(a)
	return out


func test_sorting_into_lots() -> void:
	var cattle := _cattle(10, Vector2(500.0, 700.0)) + _cattle(7, Vector2(450.0, 600.0), "heifer")
	cattle.shuffle()
	var apart := Farm.sort_out(cattle, false)
	check(apart.size() == 2 and apart.all(func(g: Array): return g.all(func(a: Bovine): return a.sex == g[0].sex)),
		"steers and heifers sell apart")
	var sorted := Farm.sort_out(cattle, true)
	check(sorted.size() == 4, "sorted: each split again (%d lots)" % sorted.size())
	check(sorted[0].size() == 5 and sorted[1].size() == 5 and sorted[0][-1].weight <= sorted[1][0].weight,
		"the steers' lighter half, then the heavier")
	check(sorted[2].size() == 3 and sorted[3].size() == 4, "seven heifers: three and four")
	var cows := _cattle(3, Vector2(1200.0, 1300.0))
	for a: Bovine in cows:
		a.kind = CattleMarket.COW
	check(Farm.sort_out(cows + _cattle(4, Vector2(600.0, 620.0)), false).size() == 2, "cows apart from the calves")


func test_an_even_lot_brings_more() -> void:
	var even := Lot.of_cattle(_cattle(20, Vector2(600.0, 640.0)))
	check(even.head == 20 and is_equal_approx(even.weight, 620.0) and even.kind == CattleMarket.FEEDER and even.sex == "steer",
		"20 steers, averaging 620#")
	check(not even.uneven() and even.mine() and even.quality > 0.5, "an even lot, and a good number: up the range (%.3f)" % even.quality)
	check(is_equal_approx(even.into(), 20 * 1600.0), "what's in them: paid and fed")
	var uneven := Lot.of_cattle(_cattle(20, Vector2(450.0, 750.0)))
	check(uneven.uneven() and uneven.quality < even.quality - 0.2, "weights all over: down the range (%.3f)" % uneven.quality)
	check(uneven.looks().ends_with(", but uneven in weight"), "and buyers see it: %s" % uneven.looks())
	var two := Lot.of_cattle(_cattle(2, Vector2(600.0, 610.0)))
	var ten := Lot.of_cattle(_cattle(10, Vector2(600.0, 610.0)))
	check(two.quality < ten.quality and is_equal_approx(ten.quality, 0.5), "two head bring less than ten (%.3f, %.3f)" % [two.quality, ten.quality])
	var forty := Lot.of_cattle(_cattle(40, Vector2(600.0, 640.0)))
	check(is_equal_approx(forty.quality, 0.5 + Lot.BIG_BONUS), "and forty, more (%.3f)" % forty.quality)
	var fleshy := _cattle(20, Vector2(600.0, 640.0))
	for a: Bovine in fleshy:
		a.flesh = 7.5
	check(Lot.of_cattle(fleshy).quality < even.quality, "fleshy ones still docked")
	var colors := _cattle(10, Vector2(600.0, 610.0))
	colors[3].breed = "Hereford"
	check(Lot.of_cattle(colors).breed == "mixed" and Lot.of_cattle(colors).describe() == "10 mixed steers, 605#", Lot.of_cattle(colors).describe())


func test_consigning_a_pen() -> void:
	var farm := Farm.start("2026-12-10", market, 7)
	check(farm.consign(market).is_empty() and farm.selling() == 0, "nothing to sell till you say")
	farm.pens[0].sell = "one"
	var lots := farm.consign(market)
	check(lots.size() == 1 and lots[0].head == Farm.START[0] and lots[0].from == "Pen 1" and lots[0].cut == "" and lots[0].floor == 0.0,
		"pen 1 as they are: one lot, no floor")
	check(farm.selling() == Farm.START[0], "32 head to sell")
	farm.pens[0].sell = "sorted"
	farm.floor_share = 0.95
	lots = farm.consign(market)
	check(lots.size() == 2 and lots[0].cut == "bottoms" and lots[1].cut == "tops" and lots[0].weight < lots[1].weight,
		"sorted: the bottoms and the tops")
	check(lots[0].spread < Lot.of_cattle(farm.pens[0].cattle).spread, "each more even than the pen")
	var worth := market.price(lots[1].kind, farm.day, lots[1].quality, lots[1].weight, lots[1].sex)
	check(absf(lots[1].floor - 0.95 * worth) <= 0.125 + 0.001, "your floor: 95%% of what they're worth (%.2f of %.2f)" % [lots[1].floor, worth])
	check(Farm.floor_name(0.0) == "None: they'll sell" and Farm.floor_name(0.9) == "90% of what they're worth"
		and Farm.floor_name(1.0) == "What they're worth", "the floors' names")


func test_sold_and_no_sale() -> void:
	var farm := Farm.start("2026-12-10", market, 7)
	farm.pens[0].sell = "sorted"
	var lots := farm.consign(market)
	var cash := farm.cash
	var fee := farm.no_sale(lots[0])
	check(is_equal_approx(fee, (Farm.NO_SALE_FEE + 2.0 * Farm.TRUCKING) * lots[0].head) and farm.cash == cash - fee and farm.head() == Farm.START[0],
		"no sale: they stay, at the barn's fee and the trucking there and back ($%d)" % fee)
	cash = farm.cash
	var net := farm.sold(lots[1], 300.0)
	var gross := 300.0 * lots[1].head * lots[1].weight / 100.0
	check(is_equal_approx(net, gross * (1.0 - Notebook.COMMISSION) - (Notebook.CHECKOFF + Farm.YARDAGE + Farm.TRUCKING) * lots[1].head),
		"what they brought, less the commission, the yardage, the checkoff and the trucking")
	check(is_equal_approx(farm.bank.fees.commission, gross * Notebook.COMMISSION) and farm.bank.fees.yardage == Farm.YARDAGE * lots[1].head
		and farm.bank.fees["no-sale"] == Farm.NO_SALE_FEE * lots[0].head, "the fees kept for the year: %s" % farm.bank.fees)
	check(is_equal_approx(farm.cash, cash + net) and farm.head() == Farm.START[0] - lots[1].head
		and not farm.pens[0].cattle.any(func(a): return a in lots[1].cattle), "out of the pens, the money in the bank")
	farm.sale_over()
	check(not farm.to_sale and farm.pens[0].sell == "", "after the sale: nothing marked to sell")


func test_a_floor_in_the_auction() -> void:
	for floor_: float in [0.0, 290.0]:
		var lot := Lot.new()
		lot.head = 10
		var buyer := Bidder.new()
		buyer.number = 101
		buyer.limit = 280.0
		var bidders: Array[Bidder] = [buyer]
		var a := Auction.new(lot, bidders, 300.0, 3)
		a.floor = floor_
		var t := 0
		while not a.over() and t < 10000:
			a.tick(0.05)
			t += 1
		if floor_ > 0.0:
			check(a.state == Auction.State.NO_SALE and a.high == buyer and a.bid <= 280.0, "the bidding stops at %.2f, under the floor: no sale" % a.bid)
		else:
			check(a.state == Auction.State.SOLD and a.high == buyer, "without one, sold at %.2f" % a.bid)


func test_selling_in_the_ring() -> void:
	var ring := SaleRingScreen.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ring)
	ring.setup(12)
	var farm := Farm.start("2026-12-10", market, 7)
	farm.pens[0].sell = "sorted"
	ring.open("", farm)
	var mine := ring.sale.lots.filter(func(l: Lot): return l.mine())
	check(mine.size() == 2, "your two lots in the sale")
	check(ring.regulars.all(func(r: Regular): return r.wanted == r.order) and ring.regulars[0].wanted == 120,
		"the regulars with their orders to fill (Merle's after 120 head)")
	check(range(ring.sale.lots.size()).all(func(i): return ring.sale.lots[i].number == i + 1), "every lot numbered in order")
	check(mine.all(func(l: Lot): return ring.sale.segment(l.number - 1) == "Feeder cattle"), "yours with the feeders")
	(mine[0] as Lot).floor = 9999.0  # (the bottoms won't make it)
	var head := farm.head()
	var cash := farm.cash
	for lot: Lot in mine:
		while not ring.finished and ring.auction.lot != lot:
			ring.skip_ahead()
		check(ring.auction.lot == lot and ring.live() and not ring.can_afford() and ring._bid.text == "YOURS" and ring._bid.disabled,
			"lot %d's yours: live, and no bidding on your own" % lot.number)
		check(ring._fit.text == "Your own: the %s of Pen 1." % lot.cut and ring._plan_text.text.begins_with("In them: "), ring._fit.text)
		var t := 0.0
		while not ring.auction.over() and t < 300.0:
			ring._process(1.0 / 20.0)
			t += 1.0 / 20.0
	check(ring.passed == 1 and farm.head() == head - (mine[1] as Lot).head, "the bottoms home again, the tops sold")
	check(ring.head_sold == (mine[1] as Lot).head
		and is_equal_approx(farm.cash, cash + ring.sold_net - (Farm.NO_SALE_FEE + 2.0 * Farm.TRUCKING) * (mine[0] as Lot).head),
		"the tops' money in, the no-sale fee and the trucking out")
	check(ring.result.begins_with("Sold to "), ring.result)
	while not ring.finished:
		ring.skip_ahead()
	check(ring.result.contains("You sold %d head for" % ring.head_sold) and ring.result.contains("One of your lots didn't sell"), ring.result)
	check(not farm.to_sale and farm.pens[0].sell == "", "the sale's over: nothing marked to sell")
	ring.free()


func test_a_lot_that_doesnt_sell() -> void:
	var ring := SaleRingScreen.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ring)
	ring.setup(5)
	var farm := Farm.start("2026-12-10", market, 3)
	farm.pens[0].sell = "one"
	ring.open("", farm)
	var lot: Lot = ring.sale.lots.filter(func(l: Lot): return l.mine())[0]
	lot.floor = 9999.0
	while ring.auction.lot != lot:
		ring.skip_ahead()
	var t := 0.0
	while not ring.auction.over() and t < 300.0:
		ring._process(1.0 / 20.0)
		t += 1.0 / 20.0
	check(ring.auction.state == Auction.State.NO_SALE and ring.chant(ring.auction).ends_with("no sale. Pass 'em out."), ring.chant(ring.auction))
	check(ring.result.begins_with("No sale at ") and ring.result.contains("under your floor of $9999.00"), ring.result)
	check(farm.head() == Farm.START[0], "all home again")
	ring.free()


func test_the_sell_screen() -> void:
	var menus := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menus)
	menus.setup("")
	menus.farm_game.open_farm()
	check(menus.farm_game.farm_menu.items[Menus._line(menus.farm_game.farm_menu, "sell")].text == "Cattle to sell: none", "nothing to sell yet")
	menus.farm_game.farm_menu.open(Menus._line(menus.farm_game.farm_menu, "sell"))
	menus.farm_game.farm_menu.accept()
	var sell := menus.farm_game.sell_menu
	check(sell.visible and not menus.farm_game.farm_menu.visible and sell._subtitle.text.begins_with("For this Thursday's sale"), "Cattle to sell")
	check(sell.items[0].text.begins_with("Pen 1 (32 Angus steers, ") and sell.items[0].value == "Keep them", sell.items[0].text)
	check(sell.items[1].value == "—", "an empty pen: nothing to sell")
	sell.open(0)
	sell.change(1)
	check(menus.farm_game.farm.pens[0].sell == "one" and sell.items[0].value == "Sell as they are", "▶: sell them")
	sell.change(1)
	check(menus.farm_game.farm.pens[0].sell == "sorted" and sell.items[0].value == "Sell, sorted", "▶: sorted")
	check(QaMenus._texts(sell).has("Pen 1 steers, bottoms") and QaMenus._texts(sell).has("Pen 1 steers, tops"), "the lots they'd make")
	sell.open(Menus._line(sell, "floor"))
	sell.change(1)
	check(menus.farm_game.farm.floor_share == 0.9 and sell.items[Menus._line(sell, "floor")].value == "90% of what they're worth", "▶: your floor")
	sell.open(Menus._line(sell, "done"))
	sell.accept()
	check(menus.farm_game.farm_menu.visible and menus.farm_game.farm_menu.selected_id() == "sell"
		and menus.farm_game.farm_menu.items[Menus._line(menus.farm_game.farm_menu, "sell")].text == "Cattle to sell: 32 head", "Done: back to the farm")
	menus.farm_game.farm_menu.open(Menus._line(menus.farm_game.farm_menu, "sale"))
	menus.farm_game.farm_menu.accept()
	check(menus.farm_game.barn.visible and menus.farm_game.barn.sale.lots.filter(func(l: Lot): return l.mine()).size() == 2, "the sale, with your lots")
	menus.farm_game.barn.close()
	menus.farm_game.farm_menu.open(Menus._line(menus.farm_game.farm_menu, "sell"))
	menus.farm_game.farm_menu.accept()
	sell.open(0)
	sell.change(1)
	check(menus.farm_game.farm.pens[0].sell == "sorted" and sell._subtitle.text.begins_with("The sale's under way"), "too late, once it's started")
	menus.free()
