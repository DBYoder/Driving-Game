extends "res://tests/test_case.gd"
## The sale ring's screen (SaleRingScreen), off the Kalona hub: a Thursday's lots
## in the order of sale, one button to bid, your order to fill, and how you did.


func _ring() -> SaleRingScreen:
	var ring := SaleRingScreen.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ring)
	ring.setup(12)
	return ring


func _press(ring: SaleRingScreen, action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	ring._unhandled_input(e)


func test_off_the_hub() -> void:
	var menus := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menus)
	menus.setup("")
	var ids: Array = menus.hub.items.map(func(it): return it.id)
	check(ids.find("farm") == ids.find("driving") + 1, "Your farm, under the driving game")
	menus.hub.open(ids.find("farm"))
	menus.hub.accept()
	check(menus.farm_game.farm_title.visible and menus.farm_game.farm_title.selected_id() == "farm", "it opens the farm's start screen")
	menus.farm_game.farm_title.move(1)
	check(menus.farm_game.farm_title.selected_id() == "sale", "▼ to Sale day at the barn")
	menus.farm_game.farm_title.accept()
	check(menus.farm_game.barn.visible and not menus.hub.visible and not menus.farm_game.farm_title.visible and menus.any_open(), "Sale day opens the ring")
	check(menus.farm_game.barn.auction != null and not menus.farm_game.barn.auction.over(), "with a lot in the ring")
	check(not menus.farm_game.farm_view.visible and menus.get_viewport().disable_3d, "the ring's drawn, not the farm")
	_press(menus.farm_game.barn, "menu_back")
	check(menus.farm_game.farm_title.visible and not menus.farm_game.barn.visible and menus.farm_game.farm_title.selected_id() == "sale", "Esc goes back to the farm's start screen")
	check(menus.farm_game.farm_view.visible, "over the farm")
	menus.farm_game.farm_title.back()
	check(menus.hub.visible and menus.hub.selected_id() == "farm" and not menus.farm_game.farm_view.visible and not menus.get_viewport().disable_3d,
		"and Esc again to the hub, on its line, the Casey's drawn again")
	menus.free()


func test_a_lot_through_the_ring() -> void:
	var ring := _ring()
	ring.open()
	var a := ring.auction
	check(ring.visible and a.lot.number == 1 and a.lot.kind == CattleMarket.FAT, "the fat cattle come in first, lot 1")
	check(ring._when.text.contains("9:00 AM") and ring._when.text.contains("FAT CATTLE"), "at nine o'clock: %s" % ring._when.text)
	check(ring._lot.text.contains(a.lot.describe()) and ring._board.text.begins_with("HEAD %d" % a.lot.head), "what it is, on the board")
	check(ring.chant(a).begins_with("Who'll start 'em"), "he asks for a start: %s" % ring.chant(a))
	check(not ring.live() and ring._fit.text.begins_with("Going by fast"), "they're not on your order, so they go by fast")
	_press(ring, "menu_right")
	a = ring.auction
	check(ring.sale.fits(a.lot) and ring.live() and a.lot.number > 1 and not a.over(), "→ skips to the first lot on your order (lot %d)" % a.lot.number)
	check(ring._fit.text == "Your order's after these." and ring.money == ring.sale.order.budget and ring.bought == 0,
		"and you've bought nothing on the way")
	# Let the other buyer start them, then nod at everything until they're yours.
	var t := 0.0
	while not a.over() and t < 120.0:
		if a.state == Auction.State.BIDDING and a.high != ring.you:
			_press(ring, "menu_accept")
		ring._process(1.0 / 30.0)
		t += 1.0 / 30.0
	check(a.state == Auction.State.SOLD and a.high == ring.you, "you get them")
	check(ring.chant(a).begins_with("SOLD!") and ring.chant(a).contains("to you"), "sold, to you")
	check(ring.bought == 1 and ring.filled == a.lot.head and ring.result.begins_with("Yours at"), "and it's in the tally: %s" % ring.result)
	check_near(ring.money, ring.sale.order.budget - a.lot.total(a.bid), 0.01, "paid for out of your budget")
	check(ring._next.visible and ring._bid.disabled, "Next lot, no more bidding")
	var number := a.lot.number
	_press(ring, "menu_accept")
	check(ring.auction != a and ring.auction.lot.number == number + 1 and ring.result == "", "Enter brings in the next lot")
	ring.free()


func test_more_than_you_have() -> void:
	var ring := _ring()
	ring.open()
	ring.money = 100.0
	ring._refresh()
	check(not ring.can_afford() and ring._bid.disabled and ring._over.text.contains("more than you've got"), "no bidding past your budget")
	_press(ring, "menu_accept")
	check(ring.auction.high != ring.you and ring.watching, "a nod you can't pay for doesn't count (but it slows them down)")
	ring.free()


func test_the_whole_sale() -> void:
	var ring := _ring()
	ring.open()
	var sale := ring.sale
	# Buy every lot on your order you can, at any price.
	var lots := 0
	while not ring.finished and lots < 100:
		lots += 1
		var a := ring.auction
		if sale.fits(a.lot):
			var t := 0.0
			while not a.over() and t < 120.0:
				if a.high != ring.you and ring.can_afford():
					ring.bid()
				ring._process(0.1)
				t += 0.1
		ring.skip_ahead()
	check(ring.finished and ring.index == sale.lots.size(), "the sale runs to its last lot (%d)" % ring.index)
	check(ring.filled > 0 and ring.money >= -0.01 and ring.money < sale.order.budget, "you bought %d head, and never more than you had" % ring.filled)
	var short := maxi(sale.order.head - ring.filled, 0)
	check_near(ring.score, ring.margin - SaleDay.SHORT * short, 0.01, "your day: what they'll make, less what you're short")
	check(ring.result.begins_with("That's the sale.") and ring._board.text == "SALE'S OVER" and ring._next.text == "New sale",
		"and how you did: %s" % ring.result)
	_press(ring, "menu_accept")
	check(not ring.finished and ring.sale != sale and ring.index == 0 and ring.money == ring.sale.order.budget, "Enter starts a new sale")
	ring.free()


func test_let_them_go() -> void:
	var ring := _ring()
	ring.open()
	var t := 0.0
	while not ring.auction.over() and t < 120.0:
		ring._process(1.0 / 30.0)
		t += 1.0 / 30.0
	check(ring.auction.over() and ring.bought == 0 and ring.margin == 0.0, "sit on your hands and you buy nothing")
	check(ring.result.contains(" got them at ") or ring.result.begins_with("No sale"), "somebody else gets them: %s" % ring.result)
	ring.free()


func test_the_regulars_in_the_seats() -> void:
	var ring := _ring()
	ring.open()
	check(ring.regulars.size() == 5 and ring._seats.text.begins_with("Merle: "), "the regulars, in the seats: %s" % ring._seats.text)
	var tells := 0
	var regulars_bought := 0
	for i in 40:
		var t := 0.0
		while not ring.auction.over() and t < 120.0:
			ring._process(1.0 / 30.0)
			tells += int(ring._tell.text != "")
			t += 1.0 / 30.0
		regulars_bought += int(ring.auction.high is Regular)
		ring.next_lot()
	check(regulars_bought > 10, "they buy plenty (%d of 40 lots)" % regulars_bought)
	check(tells > 0, "and give themselves away now and then")
	check(ring.regulars[0].wanted < ring.regulars[0].order or ring.regulars[1].money < 600000.0, "and spend their money")
	ring.free()
