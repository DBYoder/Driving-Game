class_name Farm
extends RefCounted
## Your farm outside Kalona (docs/COLLECTION_PLAN.md §4.4), week by week: the pens and the
## cattle in them, each pen on its ration, and the bank. Every Thursday is sale day: what
## you buy goes in the pens, and the week between is the feeding.
##
## The pens (item 14) and selling your own (item 15): a pen marked to sell goes through
## Thursday's ring as lots, steers and heifers apart and, sorted, the heavier half apart
## from the lighter; buyers pay more for an even lot. Your floor is a share of what they're
## worth that week: if the bidding stops under it, they come home, at the barn's fee.
##
## The grass (item 17): two rented pastures (Pasture) besides the pens, which grow by the
## season. What you buy comes home to a pen (a drylot); you move cattle out to grass and back.
## The hay, health, the weather, the loan and the save come item by item (§8).

const PENS := 4  ## drylot pens (`pens` has these first, then the pastures)
const PASTURES := [["North pasture", 40.0], ["Creek pasture", 40.0]]  ## [name, acres], rented
const START_GRASS := 1400.0  ## lb an acre standing on them in December (the fall's regrowth, weathering)
const PLACES := 6  ## pens and pastures
const CASH := 150000.0  ## $ to start with
const START := [32, 560.0, "steer", "Angus"]  ## the calves you start with, bought the Thursday before
const ALERT_GAIN := 1.0  ## lb a day: under this, a pen's barely gaining
const SELL := ["", "one", "sorted"]  ## how a pen goes to the sale: kept home, as they are, sorted by weight
const SELL_NAMES := {"": "Keep them", "one": "Sell as they are", "sorted": "Sell, sorted"}
const FLOORS := [0.0, 0.9, 0.95, 1.0]  ## your floor: a share of what they're worth that week (0: none)
const NO_SALE_FEE := 5.0  ## $ a head the barn charges on a lot that doesn't sell

var date := ""  ## this Thursday ("2026-12-10")
var day := 344  ## of the year
var cash := CASH
var pens: Array[Pen] = []  ## the drylot pens, then the pastures
var to_sale := true  ## this Thursday's sale's still to go to
var notes: Array[String] = []  ## what happened the week just fed
var floor_share := 0.0  ## your floor (FLOORS)
var report: MarketReport  ## the latest made (market_report())
var seed_value := 0
var rng := RandomNumberGenerator.new()


## A farm starting on Thursday `when` (SaleDay.thursday_from()), with four pens, two
## pastures and a pen of calves already on feed.
static func start(when: String, market: CattleMarket, seed_ := 1) -> Farm:
	var farm := Farm.new()
	farm.seed_value = seed_
	farm.rng.seed = seed_
	farm.set_date(when)
	for i in PENS:
		var pen := Pen.new()
		pen.name = "Pen %d" % (i + 1)
		farm.pens.append(pen)
	for p: Array in PASTURES:
		var pasture := Pasture.new(p[0], p[1])
		pasture.grass = START_GRASS
		farm.pens.append(pasture)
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


## Room in the pens for cattle you buy (they come home to a drylot pen, not out to grass).
func room() -> int:
	var n := 0
	for pen: Pen in drylots():
		n += pen.room()
	return n


func drylots() -> Array[Pen]:
	return pens.filter(func(p: Pen): return not p is Pasture)


func pastures() -> Array[Pen]:
	return pens.filter(func(p: Pen): return p is Pasture)


## `from`'s cattle to `to`, as many as there's room for. Returns how many went.
func move(from: Pen, to: Pen) -> int:
	var n := mini(from.cattle.size(), to.room())
	if from == to or n <= 0:
		return 0
	from.cattle.sort_custom(func(a: Bovine, b: Bovine): return a.weight > b.weight)  # (the heavier first: they'd go in the gate first)
	for i in n:
		to.cattle.append(from.cattle.pop_front())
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
	for pen: Pen in drylots():
		if pen.room() >= lot.head and (best == null or pen.room() > best.room()):
			best = pen
	if best:
		into = [best]
	else:
		into = drylots().filter(func(p: Pen): return p.room() > 0)
	var left := lot.head
	for pen: Pen in into:
		while left > 0 and pen.room() > 0:
			var a := Bovine.from_lot(lot, price, rng)
			pen.cattle.append(a)
			cash -= a.paid
			left -= 1
	return lot.head


## The Thursday sale on `when` in your farm's part of the world (its lots are the same
## whenever you look), without your own consigned.
func sale_on(when: String, market: CattleMarket) -> SaleDay:
	return SaleDay.make(when, market, sale_seed(when))


func sale_seed(when: String) -> int:
	return Challenge._fnv("farm %d %s" % [seed_value, when])


## The latest market report: this Thursday's, once its sale's over (as it went, if you were
## there: the ring keeps it in `report`), else last Thursday's; with the next sale's early
## consignments.
func market_report(market: CattleMarket) -> MarketReport:
	var last := date if not to_sale else shift(date, -7)
	if report == null or report.date != last:
		var sale := sale_on(last, market)
		report = MarketReport.of(sale, MarketReport.sold(sale, market, sale_seed(last)))
	report.set_early(sale_on(date if to_sale else shift(date, 7), market))
	return report


## The date `days` on from `when`.
static func shift(when: String, days: int) -> String:
	return Time.get_date_string_from_unix_time(Time.get_unix_time_from_datetime_string(when + "T12:00:00") + days * 86400)


## "None: they'll sell" / "95% of what they're worth"
static func floor_name(share: float) -> String:
	if share <= 0.0:
		return "None: they'll sell"
	return "What they're worth" if share >= 1.0 else "%d%% of what they're worth" % roundi(share * 100.0)


## Head marked to sell at the next sale.
func selling() -> int:
	var n := 0
	for pen: Pen in pens:
		if pen.sell != "":
			n += pen.cattle.size()
	return n


## The lots the pens marked to sell make at Thursday's sale (`market`'s prices: their floors).
func consign(market: CattleMarket) -> Array[Lot]:
	var lots: Array[Lot] = []
	for pen: Pen in pens:
		if pen.sell == "" or pen.cattle.is_empty():
			continue
		var groups := sort_out(pen.cattle, pen.sell == "sorted")
		for i in groups.size():
			var lot := Lot.of_cattle(groups[i])
			lot.from = pen.name
			if pen.sell == "sorted" and i + 1 < groups.size() and groups[i + 1][0].kind == lot.kind and groups[i + 1][0].sex == lot.sex:
				lot.cut = "bottoms"
			elif pen.sell == "sorted" and i > 0 and groups[i - 1][0].kind == lot.kind and groups[i - 1][0].sex == lot.sex:
				lot.cut = "tops"
			if floor_share > 0.0:
				var worth := market.price(lot.kind, day, lot.quality, lot.weight, lot.sex, lot.holstein)
				lot.floor = snappedf(floor_share * worth, 5.0 if CattleMarket.per_head(lot.kind) else 0.25)
			lots.append(lot)
	return lots


## `cattle` sorted into lots: each kind apart, and steers apart from heifers (in the order of
## sale, steers first); `by_weight`, each of those split again, the lighter half (the
## bottoms) from the heavier (the tops).
static func sort_out(cattle: Array, by_weight: bool) -> Array:
	var groups := {}
	for a: Bovine in cattle:
		var sexed := a.kind == CattleMarket.FEEDER or a.kind == CattleMarket.FAT
		var key := CattleMarket.KINDS.find(a.kind) * 10 + (CattleMarket.SEXES.find(a.sex) if sexed else 0)
		if not groups.has(key):
			groups[key] = []
		groups[key].append(a)
	var keys := groups.keys()
	keys.sort()
	var out := []
	for key: int in keys:
		var group: Array = groups[key]
		group.sort_custom(func(x: Bovine, y: Bovine): return x.weight < y.weight)
		if by_weight and group.size() >= 2:
			var half := floori(group.size() / 2.0)
			out.append(group.slice(0, half))
			out.append(group.slice(half))
		else:
			out.append(group)
	return out


## Your `lot` sold at `price`: out of the pens, and what it brought, less the barn's commission
## and the checkoff, in the bank. Returns that.
func sold(lot: Lot, price: float) -> float:
	var net := lot.total(price) * (1.0 - Notebook.COMMISSION) - Notebook.CHECKOFF * lot.head
	for pen: Pen in pens:
		for a: Bovine in lot.cattle:
			pen.cattle.erase(a)
	cash += net
	return net


## Your `lot` didn't sell: home again, at the barn's fee (returned).
func no_sale(lot: Lot) -> float:
	var fee := NO_SALE_FEE * lot.head
	cash -= fee
	return fee


## The sale's over: what was marked to sell has sold, or come home.
func sale_over() -> void:
	to_sale = false
	for pen: Pen in pens:
		pen.sell = ""


## The week to next Thursday: each pen fed on its ration, day by day, and the pastures
## grazed (and growing); the feed bill and the rent paid. What happened goes in `notes`.
func week() -> void:
	notes = []
	var bill := 0.0
	var cold := 0.0
	for pen: Pen in pens:
		bill += _feed(pen, day)
		if pen is Pasture:
			var p := pen as Pasture
			var left := p.weeks_left(day + 7)
			if left < 2.0:
				notes.append("%s's running short: %s of grass left for them." % [p.name,
					"less than a week" if left < 1.0 else "about a week"])
			if p.hurt:
				notes.append("%s's overgrazed: it'll grow less next year, till it's rested." % p.name)
		if pen.cattle.is_empty():
			continue
		# (Just the news: how each pen's doing is on the farm screen.)
		var on := String(Growth.RATIONS[pen.ration].name).to_lower()
		if pen.last_gain <= 0.0:
			notes.append("%s's losing weight on %s (%s a day)." % [pen.name, on, _lb(pen.last_gain)])
		elif pen.last_gain < ALERT_GAIN:
			notes.append("%s's barely gaining on %s (%s a day, at $%.2f a lb)." % [pen.name, on, _lb(pen.last_gain), pen.cost_of_gain()])
		if pen.flesh() > Growth.FLESHY:
			notes.append("%s's getting fleshy (%.1f): feeder buyers will dock them." % [pen.name, pen.flesh()])
	for d in 7:
		cold += Growth.temperature(day + d) / 7.0
	cash -= bill
	set_date(shift(date, 7))
	to_sale = true
	if bill > 0.0:
		notes.append("The feed, their keep and the rent: %s.%s" % [SaleRingScreen._money(bill),
			" A cold week (%d°F on average): upkeep's up." % roundi(cold) if cold < Growth.COLD else ""])
	if cash < 0.0:
		notes.push_front("You're overdrawn.")


## A week of `pen` on its ration from `from_day` (a pasture: grazed): its gain and cost
## kept, the cost returned.
func _feed(pen: Pen, from_day: int) -> float:
	if pen is Pasture:
		return (pen as Pasture).graze(from_day)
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
