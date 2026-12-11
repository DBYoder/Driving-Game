extends "res://tests/test_case.gd"
## Hauling your own to the sale (docs/BACKLOG.md A8: Haul): how the drive stresses them, what
## that costs them at the ring, one load, and no trucker to pay.

const TICK := 1.0 / 60.0

var market := CattleMarket.new()


## `haul` feeling `accel` (m/s², the trailer's frame) for `seconds`.
func _drive(haul: Haul, accel: Vector3, seconds: float) -> void:
	for i in roundi(seconds / TICK):
		haul.feel(accel, TICK)


func test_driving_gently_doesnt_bother_them() -> void:
	var haul := Haul.new()
	_drive(haul, Vector3(0.0, 0.0, -2.0), 12.0)  # (pulling away)
	_drive(haul, Vector3(2.2, 0.0, 0.0), 6.0)  # (an easy corner)
	_drive(haul, Vector3(0.0, 0.0, 2.4), 10.0)  # (slowing for the stop sign)
	_drive(haul, Vector3(0.0, 2.5, 0.0), 1.0)  # (a rough crossing)
	check(haul.stress == 0.0 and haul.ride() == "gentle", "no stress at all (%.3f)" % haul.stress)
	check(haul.jostle > 0.3 and haul.jostle < 1.0, "but they feel it (%.2f)" % haul.jostle)
	check(Haul.shrink_for(haul.stress) < 0.0 and Haul.bruise_for(haul.stress) == 0.0, "they come off fresh, no bruises")


func test_a_panic_stop_and_a_fast_corner_do() -> void:
	var stop := Haul.new()
	_drive(stop, Vector3(0.0, 0.0, 7.0), 3.5)  # (55 mph to nothing)
	check(stop.stress > 0.15 and stop.stress < 0.4 and stop.ride() == "fair", "a panic stop: a fair ride still (%.3f)" % stop.stress)
	var corner := Haul.new()
	_drive(corner, Vector3(6.6, 0.0, 0.0), 2.1)  # (a town corner at 20 mph)
	check(corner.stress > 0.08 and corner.stress < 0.25, "a town corner taken fast (%.3f)" % corner.stress)
	var both := Haul.new()
	for i in 4:
		_drive(both, Vector3(0.0, 0.0, 7.0), 3.5)
		_drive(both, Vector3(6.6, 0.0, 0.0), 2.1)
	check(both.ride() == "rough" or both.ride() == "hard", "driving like that all the way: %s (%.3f)" % [both.ride(), both.stress])
	var bump := Haul.new()
	_drive(bump, Vector3(0.0, -12.0, 0.0), 0.3)  # (off a curb, hard)
	check(bump.stress > 0.0 and bump.stress < 0.1, "a curb's a jolt, not a wreck (%.3f)" % bump.stress)


func test_knocks_and_wrecks() -> void:
	var haul := Haul.new()
	haul.knock(8.0)
	check(is_equal_approx(haul.stress, 8.0 * Haul.KNOCK) and haul.knocks == 8.0 and haul.jostle == 1.0, "a hard hit (%.2f)" % haul.stress)
	haul.wreck()
	check(haul.wrecked and haul.stress == Haul.WRECK and haul.ride() == "hard", "a wreck")
	for i in 100:
		haul.knock(8.0)
	check(haul.stress == Haul.MOST, "it tops out")


func test_what_it_costs_them() -> void:
	check(Haul.shrink_for(0.0) == -Haul.FRESH, "hauled gently, fresher than the trucker's")
	check(is_equal_approx(Haul.shrink_for(1.0), Haul.SHRINK - Haul.FRESH) and is_equal_approx(Haul.bruise_for(1.0), 0.9 * Haul.BRUISE),
		"a rough haul: %.1f%% lighter and bruised" % (Haul.shrink_for(1.0) * 100.0))
	var lot := Lot.new()
	lot.weight = 800.0
	lot.quality = 0.5
	Haul.apply(lot, 1.0)
	check(is_equal_approx(lot.weight, 800.0 * (1.0 - Haul.shrink_for(1.0))) and lot.quality < 0.5 and lot.shrink > 0.0,
		"the lot's lighter and plainer (%.0f#, %.2f)" % [lot.weight, lot.quality])
	# What that's worth: a rough haul costs far more than the trucker's fee.
	var fresh := market.price(CattleMarket.FEEDER, 344, 0.5, 800.0) * 8.0
	var rough := market.price(CattleMarket.FEEDER, 344, lot.quality, lot.weight) * lot.weight / 100.0
	check(fresh - rough > 4.0 * Farm.TRUCKING, "a rough haul costs %s a head, the trucker %s" % [fresh - rough, Farm.TRUCKING])


func test_one_load() -> void:
	var lots: Array[Lot] = []
	for w: Vector2 in [Vector2(10, 600), Vector2(10, 550), Vector2(4, 1300), Vector2(3, 700)]:
		var lot := Lot.new()
		lot.head = int(w.x)
		lot.weight = w.y
		lots.append(lot)
	var load := Haul.load_of(lots)
	check(load.size() == 3 and load[0] == lots[0] and load[1] == lots[1] and load[2] == lots[3],
		"what fits, in the order of sale: the cows wait for the trucker (%d lots)" % load.size())
	var lb := 0.0
	for lot: Lot in load:
		lb += Haul.weight_of(lot)
	check(lb <= Haul.LOAD_LB, "%d lb on the trailer" % lb)


func test_hauling_your_own_to_the_sale() -> void:
	var farm := Farm.start("2026-12-10", market, 7)
	farm.pens[0].sell = "sorted"
	var before := farm.consign(market)
	var load := farm.haul_load(market)
	check(load.size() >= 1 and load.size() < before.size(), "one load: %d of the %d lots" % [load.size(), before.size()])
	var gentle := Haul.new()
	_drive(gentle, Vector3(0.0, 0.0, 2.0), 30.0)
	farm.haul_done(gentle, market)
	check(farm.notes[0].begins_with("You hauled %d head to the sale yourself, a gentle ride" % _head(load)), farm.notes[0])
	var lots := farm.consign(market)
	check(lots[0].hauled and lots[0].weight > before[0].weight and lots[0].quality == before[0].quality,
		"your trailer's lots came off fresh: %.0f# (%.0f#)" % [lots[0].weight, before[0].weight])
	check(not lots[-1].hauled and lots[-1].weight == before[-1].weight, "the rest came with the trucker")
	check(SaleRingScreen.break_even(lots[0]) < SaleRingScreen.break_even(before[0]), "they break even lower: no trucker")
	var cash := farm.cash
	var fee := farm.no_sale(lots[0])
	check(is_equal_approx(fee, Farm.NO_SALE_FEE * lots[0].head) and farm.bank.fees.trucking == Farm.TRUCKING * Farm.START[0],
		"no sale: home in your trailer, just the barn's fee")
	var net := farm.sold(lots[-1], 300.0)
	check(farm.bank.fees.trucking == Farm.TRUCKING * (Farm.START[0] + lots[-1].head), "the trucker's lots pay him")
	check(is_equal_approx(farm.cash, cash - fee + net), "the money")
	farm.sale_over()
	farm.week()
	check(farm.haul_stress == -1.0 and not farm.consign(market).any(func(l: Lot): return l.hauled), "next week: no haul yet")


func test_a_wreck_on_the_way() -> void:
	var farm := Farm.start("2026-12-10", market, 7)
	farm.pens[0].sell = "sorted"
	var before := farm.consign(market)
	var haul := Haul.new()
	haul.wreck()
	farm.haul_done(haul, market)
	var lots := farm.consign(market)
	check(not lots[0].hauled and lots[0].weight < before[0].weight and lots[0].quality < before[0].quality,
		"the trucker brought them, the worse for it")
	check(farm.notes[0].begins_with("Your haul ended in a wreck"), farm.notes[0])


func test_its_saved() -> void:
	var farm := Farm.start("2026-12-10", market, 7)
	farm.haul_own = true
	var haul := Haul.new()
	haul.add(0.6)
	farm.haul_done(haul, market)
	var back := FarmSave.unpack(FarmSave.pack(farm), CattleMarket.new())
	check(back.haul_own and is_equal_approx(back.haul_stress, 0.6) and not back.haul_trucked, "your pickup, and this Thursday's haul")


func _head(lots: Array[Lot]) -> int:
	var n := 0
	for lot: Lot in lots:
		n += lot.head
	return n
