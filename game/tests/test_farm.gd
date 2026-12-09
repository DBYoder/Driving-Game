extends "res://tests/test_case.gd"
## Your farm (docs/COLLECTION_PLAN.md §4.4, item 14): cattle growing on a ration (Growth),
## your pens (Farm, Pen, Bovine), the week between sales, the notebook planning on your
## rations, and the ring buying into your pens.

var market := CattleMarket.new()


func _lot(head: int, weight: float, sex := "steer", kind := CattleMarket.FEEDER, quality := 0.5) -> Lot:
	var lot := Lot.new()
	lot.kind = kind
	lot.head = head
	lot.weight = weight
	lot.sex = sex
	lot.quality = quality
	return lot


func test_growth_on_a_ration() -> void:
	var oct := 288
	var jan := 15
	var grower := Growth.day_gain(600.0, "steer", "grower", oct)
	check(grower > 2.0 and grower < 2.8, "a 600# steer on hay & corn in October: %.2f lb a day" % grower)
	var finisher := Growth.day_gain(900.0, "steer", "finisher", oct)
	check(finisher > 3.0 and finisher < 4.0, "a 900# one on corn & distillers: %.2f" % finisher)
	var hay := Growth.day_gain(600.0, "steer", "hay", jan)
	check(hay > 0.3 and hay < 1.0, "and on grass hay in January, next to nothing: %.2f" % hay)
	for r: String in Growth.ORDER:
		check(Growth.day_gain(600.0, "steer", r, jan) < Growth.day_gain(600.0, "steer", r, 196), "%s: less in the cold" % r)
		check(Growth.day_gain(600.0, "heifer", r, oct) < Growth.day_gain(600.0, "steer", r, oct), "%s: a heifer puts on less" % r)
		check(Growth.day_gain(600.0, "steer", r, oct, 1.15) > Growth.day_gain(600.0, "steer", r, oct), "%s: one with the knack, more" % r)
	check(Growth.day_gain(600.0, "steer", "hay", oct) < Growth.day_gain(600.0, "steer", "grower", oct)
		and Growth.day_gain(600.0, "steer", "grower", oct) < Growth.day_gain(600.0, "steer", "finisher", oct), "the richer the ration, the more")
	var cost := Growth.day_cost(600.0, "grower") / grower
	check(cost > 0.6 and cost < 1.0, "at about what it costs round here: $%.2f a lb" % cost)
	check(Growth.temperature(15) < 25.0 and Growth.temperature(196) > 70.0, "Iowa's cold in January and hot in July")
	var steps := Growth.project(550.0, "steer", "grower", 344, [100.0, 200.0, 300.0])
	check(steps.size() == 3 and steps[0][0] < steps[1][0] and steps[1][0] < steps[2][0], "putting on 100, 200, 300 lb takes longer each")
	check(steps[1][0] > 70 and steps[1][0] < 110, "200 lb on a 550# calf in the winter: %d days" % steps[1][0])
	check(Growth.project(550.0, "steer", "hay", 15, [400.0]).is_empty(), "never 400 lb on hay in a year")


func test_flesh() -> void:
	check(Growth.flesh_after(Growth.FLESH_START, "grower", 90.0) == Growth.FLESH_START, "hay & corn holds a feeder's flesh")
	var fleshy := Growth.flesh_after(Growth.FLESH_START, "finisher", 60.0)
	check(fleshy > 6.5 and Growth.fleshy(fleshy) > 0.05, "corn & distillers puts it on (%.1f), and feeder buyers dock it" % fleshy)
	check(Growth.flesh_after(Growth.FLESH_START, "hay", 400.0) == Growth.THIN, "grass hay takes it off, to thin")
	check(Growth.fleshy(Growth.FLESH_START) == 0.0, "no dock at a sale's usual flesh")
	var a := Bovine.from_lot(_lot(1, 600.0), 300.0, RandomNumberGenerator.new())
	var before := a.worth(market, 300)
	a.flesh = 7.5
	check(a.worth(market, 300) < before, "a fleshy feeder's worth less")


func test_the_farm_starts() -> void:
	var farm := Farm.start("2026-12-10", market, 7)
	check(farm.date == "2026-12-10" and farm.day == 344 and farm.to_sale, "on a Thursday, sale day")
	check(farm.drylots().size() == Farm.PENS and farm.pens[0].cattle.size() == Farm.START[0], "four pens, a pen of calves")
	check(farm.pens.size() == Farm.PLACES and farm.pastures().size() == 2 and farm.pastures().all(func(p: Pen): return p.cattle.is_empty()),
		"and two pastures, resting")
	check(farm.head() == Farm.START[0] and farm.room() == Farm.PENS * Pen.ROOM - Farm.START[0], "and room for more")
	var w := farm.pens[0].weight()
	check(w > 560.0 and w < 600.0, "a week on feed already: %.0f#" % w)
	check(farm.cash < 0.0 and farm.cash > Farm.CASH - 80000.0, "paid for, some of it on the loan: %s" % farm.cash)
	check(farm.bank.line == Bank.LEVERAGE * Farm.CASH and farm.spendable() > 100000.0, "a line of %s on your own money" % farm.bank.line)
	check(farm.pens[0].describe() == "32 Angus steers" and not farm.notes.is_empty(), "%s: %s" % [farm.pens[0].describe(), farm.notes])


func test_buying_into_the_pens() -> void:
	var farm := Farm.start("2026-12-10", market, 7)
	var cash := farm.cash
	check(farm.buy(_lot(20, 450.0, "bull"), 380.0) == 20, "20 bull calves")
	check(farm.pens[1].cattle.size() == 20, "into a pen of their own")
	check(farm.pens[1].cattle.all(func(a: Bovine): return a.sex == "steer" and a.setback == Growth.CUT), "cut on the way home: steers, set back a while")
	var paid := 0.0
	for a: Bovine in farm.pens[1].cattle:
		paid += a.paid
	check_near(farm.cash, cash - paid - (Health.PROCESS + Farm.TRUCKING) * 20, 0.01, "paid for, trucked home and processed as they came home")
	check(paid > 20 * 4.5 * 380.0 * 0.9 and paid < 20 * 4.5 * 380.0 * 1.1, "about 20 × 450# × $380 (%.0f)" % paid)
	check(farm.buy(_lot(Pen.ROOM, 500.0), 350.0) == Pen.ROOM and farm.pens[2].cattle.size() == Pen.ROOM, "a pen's worth, into the next empty one")
	check(farm.buy(_lot(Pen.ROOM, 500.0), 350.0) == Pen.ROOM, "and another")
	var left := farm.room()
	cash = farm.cash
	check(farm.buy(_lot(left + 1, 500.0), 350.0) == 0 and farm.cash == cash and farm.room() == left, "no room for them all: no sale")
	check(farm.buy(_lot(left, 500.0), 350.0) == left and farm.room() == 0, "room for them all, spread over the pens with room")


func test_a_week() -> void:
	var farm := Farm.start("2026-12-10", market, 7)
	var pen := farm.pens[0]
	var w := pen.weight()
	var cash := farm.cash
	var had := farm.bales()
	farm.weather.set_week(farm.date, {"temp": 22.0, "rain": 0.1, "snow": 1.0})  # (a cold week, not a snap: no straw)
	farm.to_sale = false
	farm.week()
	check(farm.date == "2026-12-17" and farm.day == 351 and farm.to_sale, "on to next Thursday, sale day again")
	check(pen.last_gain > 1.5 and pen.last_gain < 2.6 and absf(pen.weight() - w - pen.last_gain * 7.0) < 0.01,
		"they gained %.2f lb a day" % pen.last_gain)
	var rent := Pasture.RENT * 80.0 / 52.0 + HayField.RENT * farm.hay_field.acres / 52.0
	var own_hay := (had - farm.bales()) * float(Farm.START_HAY[3])  # (paid for already)
	check(own_hay > 0.0 and farm.last_bought_in == 0.0, "fed out of your own hay (%.1f bales)" % (had - farm.bales()))
	var interest := -cash * Bank.RATE * 7.0 / 365.0
	check(interest > 0.0 and is_equal_approx(farm.bank.last_interest, interest), "a week's interest on the loan: $%.2f" % interest)
	check_near(farm.cash, cash - pen.last_cost + own_hay - rent - interest, 5.0,
		"and the feed's paid for (%.0f, with your own hay), the rent and the interest" % pen.last_cost)
	check(pen.cost_of_gain() > 0.7 and pen.cost_of_gain() < 1.2, "$%.2f a lb" % pen.cost_of_gain())
	check(not farm.notes.any(func(n: String): return n.begins_with("Pen 1")), "a pen doing well's no news: %s" % [farm.notes])
	check(Farm.shift("2026-12-31", 7) == "2027-01-07", "a week on, into the new year")
	check(farm.notes.any(func(n: String): return n.contains("A cold week")), "a cold week in December: %s" % [farm.notes])
	var on_grower := pen.last_gain
	pen.ration = "hay"
	farm.week()
	check(pen.last_gain < on_grower * 0.5 and farm.notes.any(func(n: String): return n.contains("barely gaining")), "on hay, they barely gain: %s" % [farm.notes])
	pen.ration = "finisher"
	for i in 8:
		farm.week()
	check(pen.flesh() > Growth.FLESHY and farm.notes.any(func(n: String): return n.contains("fleshy")), "on corn & distillers, they get fleshy: %s" % [farm.notes])
	check(farm.date == "2027-02-18" and farm.day == 49, "into the new year")
	check(farm.worth(market) > 0.0 and farm.into() > 0.0, "worth %.0f today, %.0f in them" % [farm.worth(market), farm.into()])


func test_the_notebook_on_your_rations() -> void:
	var lot := _lot(10, 550.0)
	var p := Notebook.plan(lot, market, 344, 0.5, Growth.FEEDING)
	check(p.ok and p.ration == "grower", "a calf to go back as a feeder: on hay & corn (%s)" % p.get("ration", "?"))
	var steps := Growth.project(550.0, "steer", p.ration, 344, [p.sell_weight - 550.0])
	check(p.days == steps[0][0], "as long as your ration takes (%d days)" % p.days)
	check_near(Notebook.profit(p, p.break_even), 0.0, 0.01, "at break-even you make nothing")
	var summer := Notebook.plan(lot, market, 196, 0.5, Growth.FEEDING)
	var winter_cost: float = Growth.project(550.0, "steer", "grower", 15, [200.0])[0][1]
	var summer_cost: float = Growth.project(550.0, "steer", "grower", 196, [200.0])[0][1]
	check(winter_cost > summer_cost, "the cold costs: 200 lb for $%.0f in January, $%.0f in July" % [winter_cost, summer_cost])
	check(summer.ok, "a plan in July too")
	var cow := Notebook.plan(_lot(3, 1150.0, "heifer", CattleMarket.COW, 0.2), market, 320, 0.2, Growth.FEEDING)
	check(cow.ok and cow.has("ration"), "a thin cow, fed up on your rations")
	check(not Notebook.plan(_lot(3, 1500.0, "steer", CattleMarket.FAT), market, 320, 0.5, Growth.FEEDING).ok, "fat cattle: nothing to feed")
	var feedlot := Notebook.plan(lot, market, 344, 0.5)
	check(feedlot.ok and not feedlot.has("ration"), "buying for an order, the feedlot's plan as before")


func test_the_ring_for_your_farm() -> void:
	var ring := SaleRingScreen.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ring)
	ring.setup(12)
	var farm := Farm.start("2026-12-10", market, 7)
	ring.open("", farm)
	check(ring.farm == farm and ring.sale.date == farm.date and ring.money == farm.spendable(), "this Thursday's sale, on your line")
	check(ring._order.text.begins_with("Buying for your farm: room for %d" % farm.room()), ring._order.text)
	ring.next_lot()
	ring.close()
	ring.open("", farm)
	check(ring.index == 1, "back to the sale: it carries on")
	ring.close()
	farm.week()
	ring.open("", farm)
	check(ring.sale.date == farm.date and ring.index == 0, "but a week on, it's the next Thursday's (%s)" % ring.sale.date)
	ring.skip_ahead()
	while ring.auction.lot.kind == CattleMarket.BRED:  # (bred cows you'd keep for their calves: Herd)
		check(ring._wants and ring.plan.calf and ring._fit.text == "You could keep these for their calves.", ring._fit.text)
		ring.skip_ahead()
	var a := ring.auction
	check(ring._wants and ring.plan.ok and ring.plan.has("ration") and ring._fit.text == "You could feed these.",
		"→ skips to a lot you could feed (lot %d: %s)" % [a.lot.number, a.lot.describe()])
	var head := farm.head()
	var t := 0.0
	while not a.over() and t < 120.0:
		if a.state == Auction.State.BIDDING and a.high != ring.you:
			ring.bid()
		ring._process(1.0 / 30.0)
		t += 1.0 / 30.0
	check(a.high == ring.you and farm.head() == head + a.lot.head, "yours, and into your pens (%d head)" % farm.head())
	check(ring.money == farm.spendable() and ring.result.ends_with("They're in your pens."), ring.result)
	farm.pens[0].cattle.resize(0)
	for pen: Pen in farm.pens:  # (full up)
		while pen.room() > 0:
			pen.cattle.append(Bovine.new())
	ring.next_lot()
	check(not ring.can_afford() and (ring.auction.over() or ring._over.text == "No room in your pens for these."), "no room, no bidding")
	while not ring.finished:
		ring.skip_ahead()
	check(not farm.to_sale and ring.result.begins_with("That's the sale. You bought") and ring._next.text == "Back to the farm", ring.result)
	ring._again()
	check(not ring.visible, "and back to the farm")
	ring.free()


func test_the_farm_screen() -> void:
	var menus := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menus)
	menus.setup("")
	menus.farm_game.farm_title.open(Menus._line(menus.farm_game.farm_title, "farm"))
	menus.farm_game.farm_title.accept()
	check(menus.farm_game.farm_menu.visible and menus.farm_game.farm != null and menus.farm_game.farm.head() == Farm.START[0], "Your farm, with its calves")
	menus.farm_game.farm_menu.open(Menus._line(menus.farm_game.farm_menu, "rations"))
	menus.farm_game.farm_menu.accept()
	var rations := menus.farm_game.rations_menu
	check(rations.visible and not menus.farm_game.farm_menu.visible, "Feed and care")
	check(rations.items[0].text == "Pen 1 (32 Angus steers)" and rations.items[0].value == "Hay & corn", "pen 1, on hay & corn")
	check(rations.items.size() == Farm.PENS + 4, "the pens (not the pastures: they're on grass), the shots, the straw and BQA")
	var texts := QaMenus._texts(rations)
	check(texts.has("Grass hay") and texts.any(func(t: String): return t.contains(" a lb")), "what each ration'd do for them")
	rations.open(0)
	rations.change(1)
	check(menus.farm_game.farm.pens[0].ration == "finisher" and rations.items[0].value == "Corn & distillers", "▶ changes its ration")
	rations.back()
	check(menus.farm_game.farm_menu.visible and menus.farm_game.farm_menu.selected_id() == "rations", "Esc: back to the farm")
	var date := menus.farm_game.farm.date
	menus.farm_game.farm_menu.open(Menus._line(menus.farm_game.farm_menu, "week"))
	menus.farm_game.farm_menu.accept()
	check(menus.farm_game.farm.date != date and menus.farm_game.farm_menu._subtitle.text.begins_with("Thursday"), "Feed to next Thursday: %s" % menus.farm_game.farm_menu._subtitle.text)
	menus.farm_game.farm_menu.open(Menus._line(menus.farm_game.farm_menu, "sale"))
	menus.farm_game.farm_menu.accept()
	check(menus.farm_game.barn.visible and menus.farm_game.barn.farm == menus.farm_game.farm and not menus.farm_game.farm_menu.visible, "Go to the sale: the ring, for your farm")
	menus.farm_game.barn.close()
	check(menus.farm_game.farm_menu.visible and menus.farm_game.farm_menu.selected_id() == "week", "Esc: back to the farm")
	menus.farm_game.farm_menu.back()
	check(menus.farm_game.farm_title.visible and menus.farm_game.farm_title.selected_id() == "farm" and menus.farm_game.farm_title.items[0].text == "Continue",
		"and back to the farm's start screen: Continue")
	menus.free()
