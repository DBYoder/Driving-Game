class_name Lot
extends RefCounted
## A lot through the sale ring: so many head of one kind, about one weight.

const BREEDS := ["Angus", "Simm-Angus", "black white-face", "Hereford", "Charolais-cross", "red Angus"]
const SEX_WORDS := {"steer": ["steer", "steers"], "heifer": ["heifer", "heifers"], "bull": ["bull", "bulls"]}
## How they look from the seats, by quality: [up to, the words].
const LOOKS := [[0.15, "plain: thin, a few rough ones"], [0.4, "fair"], [0.65, "good"], [0.88, "thick and even"], [1.0, "fancy"]]
## What buyers make of a lot of yours (of_cattle()): an even lot brings more...
const EVEN := 0.12  ## (weights spanning no more than this share of their average look even;)
const UNEVEN := 1.0  ## ...past that, they put it this far down the week's range for each share more.
const SMALL := 5  ## Fewer feeders than this in a lot brings less (the order buyers want numbers)...
const SMALL_DOCK := 0.03  ## ...this far down the range for each head short...
const BIG := 40  ## ...and a lot of more than 10 brings more, up to this many head...
const BIG_BONUS := 0.04  ## ...this far up the range.

var number := 1  ## the lot number
var kind := CattleMarket.FEEDER
var sex := "steer"  ## a feeder's
var breed := "Angus"
var holstein := false
var head := 1
var weight := 550.0  ## the average, lb
var quality := 0.5  ## where they fall in the week's range (CattleMarket), which the buyers can only judge by eye
var cattle: Array = []  ## yours (Bovine), if you're selling them
var from := ""  ## (yours) the pen they're out of: "Pen 1"...
var cut := ""  ## ...and, sorted, which half: "tops" (the heavier), "bottoms"
var floor := 0.0  ## (yours) no sale under this, $/cwt (or a head); 0: none
var spread := 0.0  ## (yours) their weights' span, as a share of the average
var hay: Hay  ## a hay lot's (kind CattleMarket.HAY, `head` its bales): what hay it is
var stack: Hay  ## (your hay) the stack in your barn it's out of
var bqa := true  ## fat cattle off a BQA-certified farm (yours: Farm.bqa_ok()); the packers buy no others
var choice := 0.0  ## (your fat cattle) the share that'd grade Choice...
var yield_grade := 0.0  ## ...and their yield grade (Grading)
var calves: Array = []  ## (your pairs) the cows' calves at side, sold with them (item 25: Herd)...
var calf_share := 0.0  ## ...and what they're worth, a head, as a share of what the cows would bring bred
var hauled := false  ## (yours) in your own trailer, not the trucker's (Haul): no trucking to pay...
var shrink := 0.0  ## ...and the share of their weight they lost on the way (under zero: came off fresh)
## How they've been looked after (item 19: a feeder lot's; Health): what the sale bill says.
var vacc := 1  ## their shots: 0 none, 1 vaccinated, 2 double vacc (boostered)
var weaned := true  ## weaned a while (45 days or more), not fresh off the cow
var sources := 1  ## farms they were put together from
const FALL_RUN := Vector2i(274, 334)  ## October and November: the calves come off the cows


## A lot like the ones that come through on a Thursday.
static func random(rng: RandomNumberGenerator, number := 1) -> Lot:
	var roll := rng.randf()
	return of_kind(CattleMarket.FEEDER if roll < 0.55 else (CattleMarket.FAT if roll < 0.7 else (
		CattleMarket.COW if roll < 0.85 else (CattleMarket.BULL if roll < 0.92 else CattleMarket.BRED))), rng, number)


## A lot of one kind (CattleMarket.KINDS), like the ones that come through on a Thursday.
static func of_kind(kind_: String, rng: RandomNumberGenerator, number := 1) -> Lot:
	var lot := Lot.new()
	lot.number = number
	lot.kind = kind_
	lot.breed = BREEDS[rng.randi() % BREEDS.size()]
	# Most lots are about the middle: the average of two rolls.
	lot.quality = clampf((rng.randf() + rng.randf()) * 0.5 + rng.randfn(0.0, 0.05), 0.0, 1.0)
	match lot.kind:
		CattleMarket.FEEDER:
			lot.sex = ["steer", "steer", "heifer", "heifer", "bull"][rng.randi() % 5]
			lot.weight = snappedf(rng.randf_range(300.0, 950.0), 5.0)
			lot.head = 1 + int(rng.randf() ** 2 * 40.0)
		CattleMarket.FAT:
			lot.sex = "steer" if rng.randf() < 0.6 else "heifer"
			lot.holstein = rng.randf() < 0.1
			if lot.holstein:
				lot.breed = "Holstein"
			lot.weight = snappedf(rng.randf_range(1250.0, 1750.0), 5.0)
			lot.head = 1 + int(rng.randf() ** 2 * 20.0)
		CattleMarket.COW:
			lot.weight = snappedf(rng.randf_range(950.0, 1700.0), 5.0)
			lot.head = 1 + int(rng.randf() ** 3 * 6.0)
		CattleMarket.BULL:
			lot.weight = snappedf(rng.randf_range(1300.0, 2200.0), 5.0)
			lot.head = 1
		CattleMarket.BRED:
			lot.weight = snappedf(rng.randf_range(1100.0, 1500.0), 5.0)
			lot.head = 1 + int(rng.randf() ** 2 * 8.0)
	return lot


## A lot of your own `cattle_` (all of one kind, and steers or heifers: Farm.sort_out()),
## as buyers will see it: their average weight, and their looks (Bovine.looks()) up or down
## for how even a lot it is and how many there are.
static func of_cattle(cattle_: Array, number_ := 1) -> Lot:
	var lot := Lot.new()
	var first: Bovine = cattle_[0]
	lot.number = number_
	lot.cattle = cattle_
	lot.kind = first.sells_as()
	lot.sex = first.sex
	lot.holstein = first.holstein
	lot.head = cattle_.size()
	var breeds := {}
	var total := 0.0
	var looks_ := 0.0
	var low := INF
	var high := 0.0
	for a: Bovine in cattle_:
		breeds[a.breed] = true
		total += a.weight
		looks_ += a.looks()
		low = minf(low, a.weight)
		high = maxf(high, a.weight)
	lot.breed = first.breed if breeds.size() == 1 else "mixed"
	lot.weight = total / lot.head
	lot.spread = (high - low) / lot.weight
	var q := looks_ / lot.head - UNEVEN * maxf(lot.spread - EVEN, 0.0)
	if lot.kind == CattleMarket.FEEDER:
		q += BIG_BONUS * clampf((lot.head - 10.0) / (BIG - 10.0), 0.0, 1.0) - SMALL_DOCK * maxi(SMALL - lot.head, 0)
	lot.quality = clampf(q, 0.0, 1.0)
	if lot.kind == CattleMarket.FAT:
		for a: Bovine in cattle_:
			lot.choice += a.choice() / lot.head
			lot.yield_grade += a.yield_grade() / lot.head
	var origins := {}
	lot.vacc = 2
	for a: Bovine in cattle_:
		lot.vacc = mini(lot.vacc, a.vacc)
		lot.weaned = lot.weaned and (a.weaned or a.days >= Health.WEANED_HOME)
		origins[a.origin] = true
	lot.sources = origins.size()
	return lot


## How a feeder lot that's come to the sale on `day` (of the year) has been looked after:
## about half vaccinated, a third double vacc; most weaned (a few fresh off the cow, more of
## them in the fall run: FALL_RUN); most off one farm.
static func look_after(lot: Lot, rng: RandomNumberGenerator, day := 0) -> void:
	var roll := rng.randf()
	lot.vacc = 0 if roll < 0.2 else (1 if roll < 0.65 else 2)
	lot.weaned = rng.randf() > (0.4 if day >= FALL_RUN.x and day <= FALL_RUN.y else 0.2)
	lot.sources = 1 if rng.randf() < 0.7 else 2 + rng.randi() % 3


## "double vacc, weaned, one farm" / "no shots, fresh weaned, put together from 3 farms" (a
## feeder lot's; others: "").
func care() -> String:
	if kind != CattleMarket.FEEDER:
		return ""
	return "%s, %s, %s" % [Health.SHOTS[vacc], "weaned" if weaned else "fresh weaned",
		"one farm" if sources <= 1 else "put together from %d farms" % sources]


## The chance one of them comes down with shipping fever in their first weeks on your farm
## (Health.risk()).
func sick_risk() -> float:
	return Health.risk(kind, weight, vacc, weaned, sources)


## What how they've been looked after's worth to buyers: a share of the week's price (fat
## cattle off a farm without BQA: what the buyers who aren't packers give, Grading.NO_BQA; a
## load of feeders, more: SaleDay.LOAD_PREMIUM).
func care_price() -> float:
	return Health.price(kind, vacc, weaned, sources, weight) * (Grading.NO_BQA if kind == CattleMarket.FAT and not bqa else 1.0) \
		* (1.0 + calf_share) * (1.0 + SaleDay.LOAD_PREMIUM if truckload() else 1.0)


## A load of feeders: enough, all told, to fill a truck (SaleDay.LOAD_LB).
func truckload() -> bool:
	return kind == CattleMarket.FEEDER and head * weight >= SaleDay.LOAD_LB


## Yours: you're selling them.
func mine() -> bool:
	return not cattle.is_empty()


## Whether buyers see an uneven lot (one of yours: the weights all over).
func uneven() -> bool:
	return spread > EVEN


## What they're into you for, the lot (yours: paid, and fed since).
func into() -> float:
	var total := 0.0
	for a: Bovine in cattle:
		total += a.paid + a.fed
	return total


## "12 Angus steers, 560#" / "1 Hereford cow, 1,340#" / "3 bred cows, 1,210#"
func describe() -> String:
	if kind == CattleMarket.HAY:
		var text := hay.describe()
		return text.substr(0, 1).to_upper() + text.substr(1)
	var what := ""
	match kind:
		CattleMarket.FEEDER:
			what = "%s %s" % [breed, SEX_WORDS[sex][int(head > 1)]]
		CattleMarket.FAT:
			what = "fat %s %s" % [breed, SEX_WORDS[sex][int(head > 1)]]
		CattleMarket.COW:
			what = "%s %s" % [breed, "cows" if head > 1 else "cow"]
		CattleMarket.BULL:
			what = "%s %s" % [breed, "bulls" if head > 1 else "bull"]
		CattleMarket.BRED:
			what = "bred %s %s" % [breed, "cows" if head > 1 else "cow"]
			if not calves.is_empty():
				what = "%s %s" % [breed, "pairs" if head > 1 else "pair"]
	return "%d %s, %s#" % [head, what, Hud._fmt(int(weight))]


## How they look from the seats: what you've got to judge them by.
func looks() -> String:
	var words: String = LOOKS[-1][1]
	for band: Array in LOOKS:
		if quality < band[0]:
			words = band[1]
			break
	return words.replace(" and even", "") + ", but uneven in weight" if uneven() else words


## What you'd guess their quality is from how they look: the middle of what looks like that.
func guess() -> float:
	var low := 0.0
	for band: Array in LOOKS:
		if quality < band[0] or band == LOOKS[-1]:
			return (low + band[0]) * 0.5
		low = band[0]
	return 0.5


## The whole lot's weight in hundredweight (what a $/cwt price is times).
func cwt() -> float:
	return head * weight / 100.0


## What a price comes to for the whole lot.
func total(price: float) -> float:
	return price * head if CattleMarket.per_head(kind) else price * cwt()
