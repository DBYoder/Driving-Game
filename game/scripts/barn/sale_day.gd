class_name SaleDay
extends RefCounted
## A Thursday at the Kalona Sales Barn (docs/COLLECTION_PLAN.md §4.2): the day's lots in the
## barn's real order of sale (fat cattle at 9:00, then bred cows and pairs, feeders, and
## market bulls and cows), and the order you've come to fill: so many head of feeders, of
## these weights, with this much to spend.
##
## Special sales (item 27): on Thanksgiving week, the barn's Day-After-Thanksgiving Feeder
## Sale, on the Friday: feeders only, big uniform weaned lots, and buyers from all over (the
## crowd goes further, CROWD_SPECIAL, and Merle's order's bigger: Regular.cast()). On the
## second Thursday in November, a special bred cow sale (made up: the barn holds them "as
## announced"), with the usual sale. A load of feeders (LOAD_LB) brings more anywhere
## (Lot.care_price()).

## The order of sale: [the kinds, what the sale bill calls them].
const SEGMENTS := [[[CattleMarket.FAT], "Fat cattle"], [[CattleMarket.BRED], "Bred cows & pairs"],
	[[CattleMarket.FEEDER], "Feeder cattle"], [[CattleMarket.BULL, CattleMarket.COW], "Market bulls & cows"]]
## A Thursday's lots of each kind: about the Dec 3, 2026 report's mix, a lot for every 30-odd
## head, so a sale day plays in a quarter of an hour.
const LOTS := {CattleMarket.FAT: 12, CattleMarket.BRED: 3, CattleMarket.FEEDER: 18, CattleMarket.BULL: 3, CattleMarket.COW: 8}
const FITTING := 7  ## of the feeders, at least this many lots fit your order
const START := 9 * 60  ## the sale starts at 9:00 (minutes)
const MINUTES := Vector2(1.5, 0.12)  ## a lot takes this long through the ring: so long, plus so long a head
const DRY_COWS := 4  ## in a drought (CattleMarket.drought), this many more lots of market cows: herds sold down...
const DRY_LIGHT := 0.9  ## ...and the calves come early, this much lighter
const SHORT := 50.0  ## $ a head your order's short at the end of the day: the pens sit empty
const THANKSGIVING := "thanksgiving"
const BRED_SALE := "bred"
## The special sales: {id: {name, short (the ring's heading), lots (as LOTS), day_after (on the Friday)}}.
const SPECIALS := {
	THANKSGIVING: {"name": "Day-After-Thanksgiving Feeder Sale", "short": "THANKSGIVING FEEDER SALE",
		"lots": {CattleMarket.FEEDER: 30}, "day_after": true},
	BRED_SALE: {"name": "Fall Bred Cow Sale", "short": "BRED COW SALE",
		"lots": {CattleMarket.FAT: 12, CattleMarket.BRED: 12, CattleMarket.FEEDER: 18, CattleMarket.BULL: 3, CattleMarket.COW: 8},
		"day_after": false},
}
const BIG_LOTS := Vector2i(10, 80)  ## head in a Thanksgiving lot (the ones on your order: BIG_FITTING)
const BIG_FITTING := Vector2i(10, 40)
const DOUBLE_VACC := 0.7  ## of Thanksgiving's lots, double vacc (the rest have had one round), all weaned
const CROWD := Vector2(0.92, 1.04)  ## how far the crowd goes on a lot, of what it's worth...
const CROWD_SPECIAL := Vector2(0.96, 1.08)  ## ...at a special sale, with buyers from all over
const LOAD_LB := 48000.0  ## a lot of feeders this heavy, all told, fills a truck...
const LOAD_PREMIUM := 0.04  ## ...and brings this much more: a feedlot's buyer fills a load at once

var date := ""  ## "2026-12-10"
var day := 344  ## of the year
var lots: Array[Lot] = []
## Your order: {sexes, weights (Vector2, lb), head, budget ($)}.
var order := {}
var special := ""  ## "" (a Thursday's), or one of SPECIALS


## The sale on `date` (a Thursday: the next one from today, for a sale day you play now).
static func make(when: String, market: CattleMarket, seed_value: int) -> SaleDay:
	var sale := SaleDay.new()
	sale.date = when
	sale.day = CattleMarket.day_of_year(when)
	sale.special = special_on(when)
	var counts: Dictionary = SPECIALS[sale.special].lots if sale.special != "" else LOTS
	var big := sale.special == THANKSGIVING
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var low := snappedf(rng.randf_range(400.0, 650.0), 50.0)
	sale.order = {"sexes": [["steer", "heifer"], ["steer"], ["heifer"]][rng.randi() % 3], "weights": Vector2(low, low + 150.0),
		"head": 30 + 10 * (rng.randi() % 4)}
	var middle := low + 75.0
	var price := market.price(CattleMarket.FEEDER, sale.day, 0.5, middle, sale.order.sexes[0])
	sale.order.budget = snappedf(sale.order.head * middle / 100.0 * price, 1000.0)
	for segment: Array in SEGMENTS:
		for kind: String in segment[0]:
			for i in counts.get(kind, 0):
				var lot := Lot.of_kind(kind, rng, sale.lots.size() + 1)
				if kind == CattleMarket.FEEDER and i < FITTING:  # (some that fit your order, wherever they come in the feeders)
					lot.sex = sale.order.sexes[rng.randi() % sale.order.sexes.size()]
					lot.weight = snappedf(rng.randf_range(sale.order.weights.x, sale.order.weights.y), 5.0)
					lot.head = rng.randi_range(BIG_FITTING.x, BIG_FITTING.y) if big else 4 + rng.randi() % 18
				elif big:
					lot.head = rng.randi_range(BIG_LOTS.x, BIG_LOTS.y)
				sale.lots.append(lot)
	# The feeders come through in no particular order.
	var before: int = counts.get(CattleMarket.FAT, 0) + counts.get(CattleMarket.BRED, 0)
	var feeders := range(before, before + counts.get(CattleMarket.FEEDER, 0))
	for i in range(feeders.size() - 1, 0, -1):
		var j: int = feeders[rng.randi() % (i + 1)]
		var a: int = feeders[i]
		var swap := sale.lots[a]
		sale.lots[a] = sale.lots[j]
		sale.lots[j] = swap
	if market.drought and sale.sells(CattleMarket.COW):  # (off a roll of its own: the rest of the sale's as it'd be)
		var dry := RandomNumberGenerator.new()
		dry.seed = seed_value + 23
		for lot: Lot in sale.lots:
			if lot.kind == CattleMarket.FEEDER and not sale.fits(lot):
				lot.weight = snappedf(lot.weight * DRY_LIGHT, 5.0)
		for i in DRY_COWS:
			sale.lots.append(Lot.of_kind(CattleMarket.COW, dry, sale.lots.size() + 1))
	for i in sale.lots.size():
		sale.lots[i].number = i + 1
	# How the feeders have been looked after (item 19), off a roll of its own (so the lots are
	# what they were before it came in).
	var care := RandomNumberGenerator.new()
	care.seed = seed_value + 19
	for lot: Lot in sale.lots:
		if lot.kind == CattleMarket.FEEDER:
			Lot.look_after(lot, care, sale.day)
			if big:  # (Thanksgiving's: big, uniform, weaned lots off one farm)
				lot.weaned = true
				lot.vacc = 2 if care.randf() < DOUBLE_VACC else 1
				lot.sources = 1
	return sale


## The special sale on Thursday `when` ("": a Thursday's): Thanksgiving's on the fourth
## Thursday in November (the sale's the next day), the bred cow sale on the second.
static func special_on(when: String) -> String:
	if when.substr(5, 2) != "11":
		return ""
	var d := int(when.substr(8, 2))
	return THANKSGIVING if d >= 22 and d <= 28 else (BRED_SALE if d >= 8 and d <= 14 else "")


## Whether cattle of `kind` sell at this sale (Thanksgiving's: feeders only).
func sells(kind: String) -> bool:
	return (SPECIALS[special].lots if special != "" else LOTS).has(kind)


## "Day-After-Thanksgiving Feeder Sale" ("": a Thursday's).
func name() -> String:
	return SPECIALS[special].name if special != "" else ""


## The news about the special sale this week, or next (on your farm's week to `date`).
static func announce(date_: String) -> Array[String]:
	var out: Array[String] = []
	var next := special_on(Farm.shift(date_, 7))
	if next != "":
		var sale := SaleDay.new()
		sale.date = Farm.shift(date_, 7)
		sale.special = next
		out.append("Next week: the %s, %s.%s" % [sale.name(), sale.describe_date(),
			" Big lots of weaned calves, and order buyers from all over." if next == THANKSGIVING else " Bred cows by the dozen, for herds being built."])
	if special_on(date_) == THANKSGIVING:
		out.append("This week's sale's the %s, on Friday: feeders only, and no hay sale. Cattle of yours that aren't feeders wait for next Thursday's." % SPECIALS[THANKSGIVING].name)
	return out


## Your `yours` (Farm.consign()) into the sale: each lot in with its own part of the sale,
## somewhere among the lots of it, and every lot numbered again.
func consign(yours: Array[Lot], rng: RandomNumberGenerator) -> void:
	for lot: Lot in yours:
		var part := _part(lot.kind)
		var start := 0
		var end := 0
		for other: Lot in lots:
			if _part(other.kind) < part:
				start += 1
			if _part(other.kind) <= part:
				end += 1
		lots.insert(start + rng.randi() % (end - start + 1), lot)
	for i in lots.size():
		lots[i].number = i + 1


## Which of SEGMENTS cattle of `kind` sell in.
static func _part(kind: String) -> int:
	for i in SEGMENTS.size():
		if kind in SEGMENTS[i][0]:
			return i
	return SEGMENTS.size()


## The first Thursday on or after `date`.
static func thursday_from(date_: String) -> String:
	var t := Time.get_unix_time_from_datetime_string(date_ + "T12:00:00")
	var weekday := int(Time.get_datetime_dict_from_unix_time(t).weekday)  # 0 = Sunday
	return Time.get_date_string_from_unix_time(t + posmod(4 - weekday, 7) * 86400)


## Whether a lot's what your order's after.
func fits(lot: Lot) -> bool:
	return lot.kind == CattleMarket.FEEDER and lot.sex in order.sexes and lot.weight >= order.weights.x \
		and lot.weight <= order.weights.y


## What the sale bill calls the part of the sale lot `i` is in.
func segment(i: int) -> String:
	for s: Array in SEGMENTS:
		if lots[clampi(i, 0, lots.size() - 1)].kind in s[0]:
			return s[1]
	return ""


## When lot `i` comes into the ring ("10:42 AM").
func clock(i: int) -> String:
	var minutes := float(START)
	for j in mini(i, lots.size()):
		minutes += MINUTES.x + MINUTES.y * lots[j].head
	var h := int(minutes / 60.0)
	return "%d:%02d %s" % [(h - 1) % 12 + 1, int(minutes) % 60, "AM" if h < 12 else "PM"]


## "Thursday, December 10" (Thanksgiving's: "Friday, November 27")
func describe_date() -> String:
	return Challenge.describe_date(Farm.shift(date, 1) if special != "" and SPECIALS[special].day_after else date)


## "40 head of 450–600# steers & heifers"
func describe_order() -> String:
	var sexes: Array = order.sexes
	return "%d head of %d–%d# %s" % [order.head, order.weights.x, order.weights.y,
		" & ".join(sexes.map(func(s): return Lot.SEX_WORDS[s][1]))]
