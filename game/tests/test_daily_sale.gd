extends "res://tests/test_case.gd"
## The daily sale (docs/COLLECTION_PLAN.md §8, item 9): the same sale for everyone that day,
## lot by lot, its card off the farm's start screen, and its score for the shared leaderboard.

const DAY := "2026-12-04"


static func _ring(seed_value: int) -> SaleRingScreen:
	var ring := SaleRingScreen.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ring)
	ring.setup(seed_value)
	return ring


static func _lots(sale: SaleDay) -> Array:
	return sale.lots.map(func(l: Lot): return [l.kind, l.sex, l.head, l.weight, snappedf(l.quality, 0.0001)])


func test_the_same_sale_for_everyone() -> void:
	var market := CattleMarket.new()
	var a := SaleRingScreen.daily_sale(DAY, market)
	var b := SaleRingScreen.daily_sale(DAY, CattleMarket.new())
	check(_lots(a) == _lots(b) and a.order == b.order and a.date == b.date, "the same day: the same lots and the same order")
	check(a.date == "2026-12-10", "a Friday's daily sale: the coming Thursday's (%s)" % a.date)
	var next_day := SaleRingScreen.daily_sale("2026-12-05", market)
	check(_lots(next_day) != _lots(a), "the next day: another sale")
	check(SaleRingScreen.daily_seed(DAY) == SaleRingScreen.daily_seed(DAY) and SaleRingScreen.daily_seed(DAY) > 0, "its seed's the day's")


## Two people at the same daily sale, one bidding on everything, one letting it all go by:
## each lot comes in the same, with the same crowd and the same appraisal from a regular
## whose order's the same.
func test_each_lot_the_same_whatever_you_did() -> void:
	var keen := _ring(3)
	var idle := _ring(77)
	keen.open(DAY)
	idle.open(DAY)
	check(keen.daily == DAY and keen._when.text.begins_with("DAILY SALE"), "the daily sale's in the ring: %s" % keen._when.text)
	var same := true
	var bought := 0
	for i in 20:
		same = same and keen.auction.lot.describe() == idle.auction.lot.describe() and is_equal_approx(keen.crowd.limit, idle.crowd.limit) \
			and keen.crowd.number == idle.crowd.number
		keen.bid()
		var steps := 0
		while not keen.auction.over() and steps < 20000:
			keen.auction.tick(0.05)
			if keen.auction.high != keen.you and keen.can_afford():
				keen.bid()
			steps += 1
		bought += int(keen.auction.high == keen.you)
		keen.next_lot()
		idle.next_lot()
	check(bought > 0, "one of them bought (%d lots)" % bought)
	check(same, "lot by lot, the same cattle and the same crowd, whatever either did")
	# Doug's the packer buyer: no order to fill, so what he thinks of a lot is the same for both.
	var doug_keen: Regular = keen.regulars.filter(func(r: Regular): return r.name == "Doug")[0]
	var doug_idle: Regular = idle.regulars.filter(func(r: Regular): return r.name == "Doug")[0]
	keen.index = 39
	idle.index = 39
	keen.next_lot()
	idle.next_lot()
	check(keen.auction.lot.kind == CattleMarket.COW and is_equal_approx(doug_keen.limit, doug_idle.limit),
		"and the same mind on a cow lot from a buyer with no order (Doug: $%.2f, $%.2f)" % [doug_keen.limit, doug_idle.limit])
	keen.free()
	idle.free()


func test_a_sale_of_your_own_or_the_days() -> void:
	var ring := _ring(5)
	ring.open()
	var own := _lots(ring.sale)
	check(ring.daily == "" and ring._when.text.begins_with("KALONA SALES BARN"), "a sale of your own")
	ring.next_lot()
	ring.open()
	check(ring.index == 1, "it carries on, opened again")
	ring.open(DAY)
	check(ring.daily == DAY and ring.index == 0 and _lots(ring.sale) == _lots(SaleRingScreen.daily_sale(DAY, ring.market)),
		"the daily sale: from the first lot")
	ring.next_lot()
	ring.open(DAY)
	check(ring.index == 1, "it carries on too")
	ring.open()
	check(ring.daily == "" and _lots(ring.sale) != own, "a sale of your own again: a new one")
	while not ring.finished:
		ring.skip_ahead()
	check(ring._next.text == "New sale", "over: a new one")
	ring.open(DAY)
	while not ring.finished:
		ring.skip_ahead()
	check(ring._next.text == "Bid it again" and ring.leader_line == "" and not ring.asking_name,
		"the daily sale over, with no leaderboard here: nothing to post")
	var first := ring.score
	ring.new_sale()
	while not ring.finished:
		ring.skip_ahead()
	check(is_equal_approx(ring.score, first), "the same day, let go by the same way: the same score (%s, %s)" % [first, ring.score])
	ring.free()


func test_the_score_for_the_leaderboard() -> void:
	var body := Leaderboard.sale_body("  Big   Dave!", -1234.6, DAY, "v1.0")
	check(body == {"game": "barn-daily", "name": "Big Dave", "score": -1235, "challenge": DAY, "version": "v1.0"}, "what's posted: %s" % body)
	for c: Array in [[{"ok": true, "rank": 3, "ever_rank": 0}, "3rd today!"],
			[{"ok": true, "rank": 1, "ever_rank": 2}, "1st today!  And 2nd of all the days!"],
			[{"ok": true, "rank": 0, "ever_rank": 0}, "Not in today's top ten this time"],
			[{"ok": false, "reached": true, "error": "that day's sale is over"}, "Not on the leaderboard: that day's sale is over"],
			[{"ok": false, "reached": false, "error": "timed out"}, "Couldn't reach the leaderboard (timed out)"]]:
		check(Leaderboard.sale_placing(c[0]) == c[1], "\"%s\" (said \"%s\")" % [c[1], Leaderboard.sale_placing(c[0])])
	var ring := _ring(2)
	ring.open(DAY)
	ring._pending = {"name": ""}
	ring.asking_name = true
	ring.name_entered("  ")
	check(ring.leader_line == "Not posted: no name" and not ring.asking_name and ring._pending.is_empty(), "no name: not posted")
	ring.free()


func test_the_farms_start_screen_and_the_card() -> void:
	var menus := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menus)
	menus.setup("")
	menus.farm_game.sale_day = DAY
	menus.hub.open(1)
	menus.hub.accept()
	check(menus.farm_game.farm_title.visible and not menus.hub.visible, "Your farm: its start screen")
	check(menus.farm_game.farm_title.items.map(func(it): return it.id) == ["farm", "sale", "daily", "report", "records", "settings", "new", "hub"],
		"Start your farm, Sale day at the barn, Daily sale, Market report, Records, Settings, Start a new farm, Back to Kalona")
	menus.farm_game.farm_title.move(1)
	menus.farm_game.farm_title.accept()
	check(menus.farm_game.barn.visible and menus.farm_game.barn.daily == "", "Sale day: into the ring, a sale of your own")
	menus.farm_game.barn.close()
	check(menus.farm_game.farm_title.visible and menus.farm_game.farm_title.selected_id() == "sale", "back out: the start screen, on Sale day")
	menus.farm_game.farm_title.move(1)
	menus.farm_game.farm_title.accept()
	check(menus.farm_game.barn_daily.visible and menus.farm_game.barn_daily._subtitle.text.begins_with("Friday, December 4"), "Daily sale: its card, for the day")
	var order := SaleRingScreen.daily_sale(DAY, CattleMarket.new()).describe_order()
	check(QaMenus._texts(menus.farm_game.barn_daily).any(func(t: String): return t.contains(order)), "with the order: %s" % order)
	check(QaMenus._texts(menus.farm_game.barn_daily).all(func(t: String): return t != "TODAY'S TEN BEST"), "no leaderboard here: no ten best")
	menus.farm_game.barn_daily.accept()
	check(menus.farm_game.barn.visible and menus.farm_game.barn.daily == DAY and not menus.farm_game.barn_daily.visible, "Go to the sale: the daily sale")
	menus.farm_game.barn.close()
	check(menus.farm_game.farm_title.visible and menus.farm_game.farm_title.selected_id() == "daily", "back out: on Daily sale")
	menus.farm_game.farm_title.move(1)
	menus.farm_game.barn_daily.visible = false
	menus.farm_game.open_barn_daily(menus.farm_game.farm_title)
	menus.farm_game.barn_daily.back()
	check(menus.farm_game.farm_title.visible and menus.farm_game.farm_title.selected_id() == "daily", "Esc on the card: back to the start screen")
	menus.farm_game.farm_title.back()
	check(menus.hub.visible and menus.hub.selected_id() == "farm", "Esc on the start screen: the hub, on Your farm")
	var card := FarmCards.sale_card(DAY, {"ok": true, "scores": [{"name": "Good", "score": 4200}, {"name": "Bad", "score": -1800}]})
	var texts := QaMenus._texts(card)
	check(texts.has("TODAY'S TEN BEST") and texts.has("+$4,200") and texts.has("−$1,800") and texts.has("Good"), "the ten best: %s" % [texts.slice(3)])
	check(QaMenus._texts(FarmCards.sale_card(DAY, {"ok": true, "scores": []})).has("No sales yet today: be the first"), "none yet")
	check(QaMenus._texts(FarmCards.sale_card(DAY, {"ok": false, "error": "timed out"})).has("Couldn't reach the leaderboard (timed out)"), "can't reach it")
	card.free()
	menus.free()
