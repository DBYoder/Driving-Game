class_name SaleDay
extends RefCounted
## A Thursday at the Kalona Sales Barn (docs/COLLECTION_PLAN.md §4.2): the day's lots in the
## barn's real order of sale (fat cattle at 9:00, then bred cows and pairs, feeders, and
## market bulls and cows), and the order you've come to fill: so many head of feeders, of
## these weights, with this much to spend.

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

var date := ""  ## "2026-12-10"
var day := 344  ## of the year
var lots: Array[Lot] = []
## Your order: {sexes, weights (Vector2, lb), head, budget ($)}.
var order := {}


## The sale on `date` (a Thursday: the next one from today, for a sale day you play now).
static func make(when: String, market: CattleMarket, seed_value: int) -> SaleDay:
	var sale := SaleDay.new()
	sale.date = when
	sale.day = CattleMarket.day_of_year(when)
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
			for i in LOTS[kind]:
				var lot := Lot.of_kind(kind, rng, sale.lots.size() + 1)
				if kind == CattleMarket.FEEDER and i < FITTING:  # (some that fit your order, wherever they come in the feeders)
					lot.sex = sale.order.sexes[rng.randi() % sale.order.sexes.size()]
					lot.weight = snappedf(rng.randf_range(sale.order.weights.x, sale.order.weights.y), 5.0)
					lot.head = 4 + rng.randi() % 18
				sale.lots.append(lot)
	# The feeders come through in no particular order.
	var feeders := range(LOTS[CattleMarket.FAT] + LOTS[CattleMarket.BRED], LOTS[CattleMarket.FAT] + LOTS[CattleMarket.BRED] + LOTS[CattleMarket.FEEDER])
	for i in range(feeders.size() - 1, 0, -1):
		var j: int = feeders[rng.randi() % (i + 1)]
		var a: int = feeders[i]
		var swap := sale.lots[a]
		sale.lots[a] = sale.lots[j]
		sale.lots[j] = swap
	if market.drought:  # (off a roll of its own: the rest of the sale's as it'd be)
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
	return sale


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


## "Thursday, December 10"
func describe_date() -> String:
	return Challenge.describe_date(date)


## "40 head of 450–600# steers & heifers"
func describe_order() -> String:
	var sexes: Array = order.sexes
	return "%d head of %d–%d# %s" % [order.head, order.weights.x, order.weights.y,
		" & ".join(sexes.map(func(s): return Lot.SEX_WORDS[s][1]))]
