extends "res://tests/test_case.gd"
## The sale ring's screen (SaleRingScreen), off the title screen for now: a lot at a time,
## one button to bid, and how you did.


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


func test_off_the_title_screen() -> void:
	var menus := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menus)
	menus.setup("")
	var ids: Array = menus.title.items.map(func(it): return it.id)
	check(ids.find("barn") == ids.find("practice") + 1, "Kalona Sales Barn, under Practice")
	menus.title.open(ids.find("barn"))
	menus.title.accept()
	check(menus.barn.visible and not menus.title.visible and menus.any_open(), "it opens the ring, over the title screen")
	check(menus.barn.auction != null and not menus.barn.auction.over(), "with a lot in the ring")
	_press(menus.barn, "menu_back")
	check(menus.title.visible and not menus.barn.visible and menus.title.selected_id() == "barn", "Esc goes back to the title, on its line")
	menus.free()


func test_a_lot_through_the_ring() -> void:
	var ring := _ring()
	ring.open()
	var a := ring.auction
	check(ring.visible and a.lot.number == 1, "lot 1 comes in")
	check(ring._lot.text.contains(a.lot.describe()) and ring._board.text.begins_with("HEAD %d" % a.lot.head), "what it is, on the board")
	check(ring.chant(a).begins_with("Who'll start 'em"), "he asks for a start: %s" % ring.chant(a))
	# Let the other buyer start them, then nod at everything until they're yours.
	var t := 0.0
	while not a.over() and t < 120.0:
		if a.state == Auction.State.BIDDING and a.high != ring.you:
			_press(ring, "menu_accept")
		ring._process(1.0 / 30.0)
		t += 1.0 / 30.0
	check(a.state == Auction.State.SOLD and a.high == ring.you, "you get them")
	check(ring.chant(a).begins_with("SOLD!") and ring.chant(a).contains("to you"), "sold, to you")
	check(ring.bought == 1 and ring.result.begins_with("Yours at"), "and it's in the tally: %s" % ring.result)
	check(ring._next.visible and ring._bid.disabled, "Next lot, no more bidding")
	_press(ring, "menu_accept")
	check(ring.auction != a and ring.auction.lot.number == 2 and ring.result == "", "Enter brings in the next lot")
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
