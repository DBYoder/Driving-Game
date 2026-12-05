class_name Farm
extends RefCounted
## Your farm outside Kalona (docs/COLLECTION_PLAN.md §4.4), week by week: the pens and the
## cattle in them, each pen on its ration, and the bank. Every Thursday is sale day: what
## you buy goes in the pens, and the week between is the feeding.
##
## Just the pens for now (item 14). Selling your own, the grass, the hay, health, the
## weather, the loan and the save come item by item (§8).

const PENS := 4
const CASH := 150000.0  ## $ to start with
const START := [32, 560.0, "steer", "Angus"]  ## the calves you start with, bought the Thursday before
const ALERT_GAIN := 1.0  ## lb a day: under this, a pen's barely gaining

var date := ""  ## this Thursday ("2026-12-10")
var day := 344  ## of the year
var cash := CASH
var pens: Array[Pen] = []
var to_sale := true  ## this Thursday's sale's still to go to
var notes: Array[String] = []  ## what happened the week just fed
var seed_value := 0
var rng := RandomNumberGenerator.new()


## A farm starting on Thursday `when` (SaleDay.thursday_from()), with four pens and a pen of
## calves already on feed.
static func start(when: String, market: CattleMarket, seed_ := 1) -> Farm:
	var farm := Farm.new()
	farm.seed_value = seed_
	farm.rng.seed = seed_
	farm.set_date(when)
	for i in PENS:
		var pen := Pen.new()
		pen.name = "Pen %d" % (i + 1)
		farm.pens.append(pen)
	var lot := Lot.new()
	lot.head = START[0]
	lot.weight = START[1]
	lot.sex = START[2]
	lot.breed = START[3]
	lot.quality = 0.55
	var price := market.price(CattleMarket.FEEDER, farm.day - 7, lot.quality, lot.weight, lot.sex)
	farm.buy(lot, snappedf(price, 0.25))
	farm.cash -= farm._feed(farm.pens[0], farm.day - 7)  # (a week on feed already)
	farm.notes = ["You've %d head of %s#-ish %s calves, bought last Thursday, on %s in %s." % [lot.head,
		Hud._fmt(int(lot.weight)), lot.breed, Growth.RATIONS[farm.pens[0].ration].name, farm.pens[0].name]]
	return farm


func set_date(when: String) -> void:
	date = when
	day = CattleMarket.day_of_year(when)


func head() -> int:
	var n := 0
	for pen: Pen in pens:
		n += pen.cattle.size()
	return n


func room() -> int:
	var n := 0
	for pen: Pen in pens:
		n += pen.room()
	return n


## `lot` bought at `price` ($/cwt, or a head): paid for, and into the pens: an empty one if
## there is one (a lot's kept to itself: cattle off different farms mixed get sick), else
## the one with the most room if they all fit, else spread over the pens with room. Returns
## the head put in (none, without room for them all).
func buy(lot: Lot, price: float) -> int:
	if lot.head > room():
		return 0
	var into: Array[Pen] = []
	var best: Pen = null
	for pen: Pen in pens:
		if pen.room() >= lot.head and (best == null or pen.room() > best.room()):
			best = pen
	if best:
		into = [best]
	else:
		into = pens.filter(func(p: Pen): return p.room() > 0)
	var left := lot.head
	for pen: Pen in into:
		while left > 0 and pen.room() > 0:
			var a := Bovine.from_lot(lot, price, rng)
			pen.cattle.append(a)
			cash -= a.paid
			left -= 1
	return lot.head


## The week to next Thursday: each pen fed on its ration, day by day, the feed bill paid.
## What happened goes in `notes`.
func week() -> void:
	notes = []
	var bill := 0.0
	var cold := 0.0
	for pen: Pen in pens:
		bill += _feed(pen, day)
		if pen.cattle.is_empty():
			continue
		var line := "%s, %s on %s: %s a day" % [pen.name, pen.describe(), Growth.RATIONS[pen.ration].name, _lb(pen.last_gain)]
		if pen.last_gain <= 0.0:
			line += ", losing weight."
		elif pen.last_gain < ALERT_GAIN:
			line += ", barely gaining ($%.2f a lb)." % pen.cost_of_gain()
		else:
			line += " at $%.2f a lb." % pen.cost_of_gain()
		if pen.flesh() > Growth.FLESHY:
			line += " Getting fleshy (%.1f): feeder buyers will dock them." % pen.flesh()
		notes.append(line)
	for d in 7:
		cold += Growth.temperature(day + d) / 7.0
	cash -= bill
	set_date(Time.get_date_string_from_unix_time(Time.get_unix_time_from_datetime_string(date + "T12:00:00") + 7 * 86400))
	to_sale = true
	if bill > 0.0:
		notes.append("The feed and yardage: %s.%s" % [SaleRingScreen._money(bill),
			" A cold week (%d°F on average): upkeep's up." % roundi(cold) if cold < Growth.COLD else ""])
	if cash < 0.0:
		notes.append("You're overdrawn.")


## A week of `pen` on its ration from `from_day`: its gain and cost kept, the cost returned.
func _feed(pen: Pen, from_day: int) -> float:
	var gained := 0.0
	var cost := 0.0
	for a: Bovine in pen.cattle:
		for d in 7:
			var r := a.feed(pen.ration, from_day + d)
			gained += r[0]
			cost += r[1]
	pen.last_gain = gained / (7.0 * pen.cattle.size()) if not pen.cattle.is_empty() else 0.0
	pen.last_cost = cost
	return cost


## What all your cattle would bring this week, and what's in them.
func worth(market: CattleMarket) -> float:
	var total := 0.0
	for pen: Pen in pens:
		total += pen.worth(market, day)
	return total


func into() -> float:
	var total := 0.0
	for pen: Pen in pens:
		total += pen.into()
	return total


## "2.6 lb" / "−0.3 lb"
static func _lb(pounds: float) -> String:
	return ("%.1f lb" % pounds).replace("-", "−")
