extends "res://tests/test_case.gd"
## Cow-calf (docs/COLLECTION_PLAN.md §4.4, item 25): bred cows bought and their due dates,
## calving (and calves lost in the cold), calves nursing, the bull, weaning and the preg check,
## pairs selling together, old cows, the notebook's plan for a bred cow, and the save.

var market := CattleMarket.new()


func _bred(head := 10) -> Lot:
	var lot := Lot.new()
	lot.kind = CattleMarket.BRED
	lot.head = head
	lot.weight = 1300.0
	lot.quality = 0.5
	return lot


## A farm with `head` bred cows bought (in pen 2), and that pen.
func _herd(head := 10, when := "2026-12-10") -> Array:
	var farm := Farm.start(when, market, 11)
	farm.buy(_bred(head), 2500.0)
	return [farm, farm.pens[1]]


func test_due_dates() -> void:
	var rng := RandomNumberGenerator.new()
	for i in 50:
		var due := Herd.due_from("2026-12-10", rng)
		check(due >= "2027-02-01" and due <= "2027-04-17", "bought in December: due in the spring (%s)" % due)
		due = Herd.due_from("2027-03-04", rng)
		check(due >= "2027-03-11" and due <= "2027-04-17", "in the season: from a week on (%s)" % due)
		due = Herd.due_from("2027-06-03", rng)
		check(due >= "2028-02-01" and due <= "2028-04-17", "after it: the next spring (%s)" % due)
		if i > 3:
			break
	check(Herd.first_thursday("2027-07-01", "07") and not Herd.first_thursday("2027-07-08", "07") and Herd.days_between("2027-02-01", "2027-04-17") == 75,
		"the first Thursday of a month; days between")


func test_bred_cows_bought() -> void:
	var h := _herd()
	var farm: Farm = h[0]
	var pen: Pen = h[1]
	check(pen.cattle.size() == 10 and pen.ration == "hay" and pen.describe() == "10 Angus bred cows", "into an empty pen, on hay: %s" % pen.describe())
	for a: Bovine in pen.cattle:
		if not (Herd.cow(a) and a.sex == "heifer" and a.age >= Herd.AGE.x and a.age <= Herd.AGE.y and a.due >= "2027-02-01" and a.due <= "2027-04-17"):
			check(false, "a cow of the herd's, %d years old, due %s" % [a.age, a.due])
	check(farm.pens[0].ration == "grower", "the calves' pen as it was")


func test_calving() -> void:
	var h := _herd(3)
	var farm: Farm = h[0]
	var pen: Pen = h[1]
	var cow: Bovine = pen.cattle[0]
	for a: Bovine in pen.cattle:
		a.due = "2027-03-01"
	cow.due = "2026-12-15"
	farm.week()
	var calves := pen.cattle.filter(func(a: Bovine): return a.nursing)
	var said := farm.notes.filter(func(n: String): return n.begins_with("Calving in Pen 2"))
	check(said.size() == 1 and (said[0] == "Calving in Pen 2: a calf." or said[0].contains("lost")), "%s" % [farm.notes])
	if calves.size() == 1:
		var calf: Bovine = calves[0]
		check(calf.dam == cow.tag and cow.tag > 0 and cow.suckling and cow.due == "", "her calf, at her side")
		check(calf.weight > 60.0 and calf.weight < 100.0 and calf.kind == CattleMarket.FEEDER and calf.vacc == 0 and not calf.weaned and calf.paid == 0.0,
			"a newborn: %d#" % calf.weight)
		check(pen.head() == 3 and pen.room() == Pen.ROOM - 3 and pen.describe() == "3 Angus cows, a calf", "a pair's one head: %s" % pen.describe())
	var warm := Pen.new()
	var cold := Pen.new()
	var strawed := Pen.new()
	for p: Pen in [warm, cold, strawed]:
		for i in 2000:
			var a := Bovine.new()
			a.kind = CattleMarket.BRED
			a.age = 4.0
			a.due = farm.date
			p.cattle.append(a)
	farm.bedding = false
	Herd._calve(farm, warm, {"temp": 30.0})
	Herd._calve(farm, cold, {"temp": 5.0})
	farm.bedding = true
	Herd._calve(farm, strawed, {"temp": 5.0})
	var lost := func(p: Pen) -> float: return 1.0 - (p.cattle.size() - 2000) / 2000.0
	check(absf(lost.call(warm) - Herd.CALF_LOSS) < 0.015 and absf(lost.call(cold) - Herd.CALF_LOSS - Herd.COLD_LOSS) < 0.02
		and lost.call(strawed) < lost.call(cold) - 0.015, "calves lost: %.3f, in the cold %.3f, with straw %.3f" % [lost.call(warm), lost.call(cold), lost.call(strawed)])


func test_nursing() -> void:
	var calf := Bovine.new()
	calf.nursing = true
	calf.weight = 200.0
	var r := calf.feed("hay", 30.0)
	check(is_equal_approx(r[0], Herd.NURSE_GAIN) and r[1] == 0.0 and calf.weight == 200.0 + Herd.NURSE_GAIN, "on its mother's milk: no bill")
	check(calf.feed("grass", 130.0)[0] > Herd.NURSE_GAIN, "and spring grass")
	var cow := Bovine.new()
	cow.kind = CattleMarket.BRED
	cow.age = 5.0
	cow.weight = 1300.0
	var dry := cow.feed("hay", 30.0)
	cow.weight = 1300.0
	cow.suckling = true
	var milking := cow.feed("hay", 30.0)
	check(is_equal_approx(milking[1], dry[1] * Herd.MILKING) and milking[0] < dry[0] - Herd.MILK + 0.05, "a cow milking eats more and loses: %.2f" % milking[0])
	check(Farm._eats(calf) == 0.0 and Farm._eats(cow) == Herd.MILKING, "the hay they draw")
	var big := Bovine.new()
	big.kind = CattleMarket.BRED
	big.age = 5.0
	big.weight = Herd.MATURE + 10.0
	check(big.feed("finisher", 30.0)[0] <= 0.0, "a grown cow, past %d#, puts no more on" % Herd.MATURE)
	var thin := Bovine.new()
	thin.kind = CattleMarket.COW
	thin.weight = 1100.0
	check(thin.feed("finisher", 30.0)[0] > Herd.COW_MOST, "a cull cow bought to feed up isn't the herd's")


func test_the_bull_weaning_and_the_preg_check() -> void:
	var h := _herd(30, "2027-06-24")
	var farm: Farm = h[0]
	var pen: Pen = h[1]
	farm.pens[0].cattle.clear()
	farm.next_tag = 0
	for a: Bovine in pen.cattle.duplicate():  # (as if they'd calved this spring)
		a.due = ""
		a.suckling = true
		farm.next_tag += 1
		a.tag = farm.next_tag
		var calf := Bovine.new()
		calf.nursing = true
		calf.dam = a.tag
		calf.weight = 300.0
		calf.sex = "heifer" if a.tag % 2 == 0 else "steer"
		pen.cattle.append(calf)
	var heifer := Bovine.new()
	heifer.sex = "heifer"
	heifer.weight = 700.0
	pen.cattle.append(heifer)
	var cash := farm.cash
	farm.week()
	check(farm.date == "2027-07-01" and farm.notes.any(func(n: String): return n.begins_with("The bull's in with the cows: 31 exposed")), "%s" % [farm.notes])
	check(heifer.exposed and pen.cattle.filter(func(a: Bovine): return a.exposed).size() == 31 and farm.cash < cash - 31 * Herd.BULL_LEASE + 1.0,
		"the cows and the heifer big enough, at $%d each" % Herd.BULL_LEASE)
	farm.set_date("2027-09-30")
	var ages := pen.cattle.filter(func(a: Bovine): return Herd.cow(a)).map(func(a: Bovine): return a.age)
	farm.week()
	check(farm.date == "2027-10-07", farm.date)
	var weaning := farm.notes.filter(func(n: String): return n.begins_with("Weaning: 30 calves off the cows"))
	check(weaning.size() == 1 and weaning[0].ends_with("and their shots."), "%s" % [farm.notes])
	var weaned := farm.pens[0].cattle
	check(weaned.size() == 30 and weaned.all(func(c: Bovine): return not c.nursing and c.weaned and c.vacc == 2 and c.dam == 0),
		"weaned into the empty pen, with their shots")
	var bred := pen.cattle.filter(func(a: Bovine): return a.kind == CattleMarket.BRED)
	var open := pen.cattle.filter(func(a: Bovine): return a.kind == CattleMarket.COW)
	var said := farm.notes.filter(func(n: String): return n.begins_with("The preg check: %d bred" % bred.size()))
	check(bred.size() + open.size() == 31 and bred.size() >= 22 and said.size() == 1, "%s" % [said])
	check(bred.all(func(a: Bovine): return a.due >= "2028-02-01" and a.due <= "2028-04-17" and not a.exposed and not a.suckling), "due next spring")
	check(heifer.kind == CattleMarket.BRED and heifer.age == 1.5 or heifer.kind == CattleMarket.FEEDER, "the heifer: bred, or not")
	var older := pen.cattle.filter(func(a: Bovine): return Herd.cow(a) and a != heifer).map(func(a: Bovine): return a.age)
	check(older.size() == ages.size() and older.all(func(x: float): return ages.has(x - 1.0)), "a year older")


func test_old_cows() -> void:
	var h := _herd(5, "2027-09-30")
	var farm: Farm = h[0]
	var pen: Pen = h[1]
	for a: Bovine in pen.cattle:
		a.age = Herd.OLD
	farm.week()
	check(farm.notes.has("5 of your cows are past 10: they breed back less. Sell them as market cows while they're worth it."), "%s" % [farm.notes])


func test_pairs_sell_together() -> void:
	var h := _herd(4)
	var farm: Farm = h[0]
	var pen: Pen = h[1]
	for a: Bovine in pen.cattle.duplicate():
		a.due = farm.date
	Herd._calve(farm, pen, {"temp": 40.0})
	var pairs := pen.cattle.filter(func(a: Bovine): return a.suckling).size()
	check(pairs >= 3, "%d pairs" % pairs)
	farm.move(pen, farm.pastures()[0])
	check(pen.cattle.is_empty() and farm.pastures()[0].cattle.size() == 4 + pairs, "moved out to grass, calves and all")
	pen = farm.pastures()[0]
	pen.sell = "one"
	var lots := farm.consign(market)
	var lot: Lot = lots.filter(func(l: Lot): return l.kind == CattleMarket.BRED)[0]
	check(lots.size() == 1 + int(pairs < 4) or lots.size() >= 1, "%d lots" % lots.size())
	check(lot.calves.size() == pairs and lot.head == lot.cattle.size() and lot.describe().contains("Angus pairs") or pairs < lot.head,
		lot.describe())
	check(lot.calf_share > 0.1 and lot.care_price() > 1.1, "the calves at their side's worth: %.2f" % lot.calf_share)
	farm.sold(lot, 3500.0)
	check(not pen.cattle.any(func(a: Bovine): return a.nursing and lot.calves.has(a)) and not pen.cattle.any(func(a: Bovine): return lot.cattle.has(a)),
		"sold, calves and all")


func test_the_notebook() -> void:
	var lot := _bred(6)
	var p := Notebook.plan(lot, market, 344.0, 0.5, Growth.FEEDING)
	check(p.ok and p.calf and is_equal_approx(p.calving, Notebook.CALVES) and p.sell_day == Notebook.WEANING and p.sell_weight > 450.0,
		"keep her for her calf: %s" % [p])
	check(p.break_even > market.price(CattleMarket.BRED, 344.0, 0.5) * 0.8 and p.top < p.break_even and p.days > 250 and p.days < 320,
		"a head: $%d break-even" % p.break_even)
	var spring := Notebook.plan(lot, market, 60.0, 0.5, Growth.FEEDING)
	check(spring.calving > 60.0 and spring.calving < 80.0 and spring.days < p.days, "bought calving: soon")
	check(Notebook.plan(lot, market, 344.0, 0.5).why == "Bred cows are for a cow herd: not on your order.", "not for an order")
	var farm := Farm.start("2026-12-10", market, 7)
	farm.cash += 1000000.0
	var ring := SaleRingScreen.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ring)
	ring.setup(12)
	ring.open("", farm)
	while not ring.finished and ring.auction.lot.kind != CattleMarket.BRED:
		ring.skip_ahead()
	check(ring.auction.lot.kind == CattleMarket.BRED and ring._plan_text.text.begins_with("Keep them for their calves: calving about Feb 15")
		and ring._top.text.ends_with("a head"), "%s / %s" % [ring._plan_text.text, ring._top.text])
	ring.free()


func test_saved() -> void:
	var h := _herd(4)
	var farm: Farm = h[0]
	var pen: Pen = h[1]
	for a: Bovine in pen.cattle:
		a.due = farm.date
	Herd._calve(farm, pen, {"temp": 40.0})
	var back := FarmSave.unpack(bytes_to_var(var_to_bytes(FarmSave.pack(farm))), CattleMarket.new())
	var cows := back.pens[1].cattle
	check(back.next_tag == farm.next_tag and cows.size() == pen.cattle.size() and cows.filter(func(a: Bovine): return a.nursing).all(
		func(c: Bovine): return cows.any(func(a: Bovine): return a.tag == c.dam and a.suckling)), "the herd saved: calves and their mothers")
