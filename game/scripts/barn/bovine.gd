class_name Bovine
extends RefCounted
## One of your cattle (docs/COLLECTION_PLAN.md §4.4): what they are, what they weigh, what
## they cost you, and the knack for gaining you can't see till they're on feed. A feeder fed
## heavy enough sells as fat cattle (item 24: Grading), graded on its days on corn and its
## knack for marbling.

var kind := CattleMarket.FEEDER
var breed := "Angus"
var sex := "steer"
var holstein := false
var weight := 550.0  ## lb
var quality := 0.5  ## where they'd fall in a week's range (CattleMarket): a thin cow's goes up as she's fed
var flesh := Growth.FLESH_START  ## a feeder's body condition, 1–9 (Growth.fleshy())
var potential := 1.0  ## how well they turn feed into gain, against the average (hidden)
var setback := 0  ## days left on half their gain (a bull calf, just cut)
var paid := 0.0  ## $ at the sale
var fed := 0.0  ## $ of feed and yardage since
var days := 0  ## on feed
## Their health (item 19: Health).
var vacc := 1  ## their shots: 0 none, 1 vaccinated, 2 double vacc
var weaned := true  ## weaned a while when they came
var origin := 0  ## the farm they came off (a lot put together from several: one of theirs)
var sick_risk := 0.0  ## the chance of shipping fever in their first weeks home (0: past it)
var poor := false  ## a poor doer: never got over being sick
## Fat cattle (item 24: Grading).
var marbling := 0.0  ## their knack for grading Choice, log-odds (hidden: the breed's, and their own)
var corn_days := 0.0  ## days on corn: the finisher ration (the grower's count half)
## The cow herd (item 25: Herd).
var tag := 0  ## a cow's ear tag, once she's calved (her calf's `dam`)
var age := 0.0  ## a cow's, years (0: not one of the herd's)
var due := ""  ## a bred cow's due date
var suckling := false  ## a cow with her calf at side
var exposed := false  ## the bull's been with her this summer
var nursing := false  ## a calf still on its mother
var dam := 0  ## (nursing) its mother's tag


## One of `lot`'s, bought at `price` ($/cwt, or a head): about the lot's weight, with a
## knack of its own (better-looking cattle are likelier to have it).
static func from_lot(lot: Lot, price: float, rng: RandomNumberGenerator) -> Bovine:
	var a := Bovine.new()
	a.kind = lot.kind
	a.breed = lot.breed
	a.holstein = lot.holstein
	a.sex = lot.sex
	a.weight = snappedf(lot.weight * clampf(1.0 + rng.randfn(0.0, 0.05), 0.85, 1.15), 1.0)
	a.quality = lot.quality
	a.potential = clampf(rng.randfn(0.95 + 0.1 * lot.quality, 0.08), 0.75, 1.25)
	a.paid = price if CattleMarket.per_head(lot.kind) else price * a.weight / 100.0
	a.vacc = lot.vacc
	a.weaned = lot.weaned
	a.origin = lot.get_instance_id() * 8 + rng.randi() % clampi(lot.sources, 1, 8)
	a.sick_risk = lot.sick_risk()
	var own := RandomNumberGenerator.new()  # (off what's drawn already: the lot's draws are as they were)
	own.seed = hash([a.weight, a.potential, a.origin])
	a.marbling = Grading.marbling(lot.breed) + own.randfn(0.0, Grading.KNACK)
	if a.kind == CattleMarket.FEEDER and a.sex == "bull":  # (cut on the way home: a steer, set back a while)
		a.sex = "steer"
		a.setback = Growth.CUT
	return a


## A day on `ration` (`day` of the year), getting `share` of what they'd eat, its hay worth
## `hay` to them (Hay.feed_value()) and costing `hay_cost` $ a lb, at `temp` °F (NAN: the
## usual), `dock` of its gain lost (the mud): returns [lb gained, $ it cost].
func feed(ration: String, day: float, share := 1.0, hay := 1.0, hay_cost := Growth.HAY_IN, temp := NAN, dock := 0.0,
		corn := 1.0) -> Array:
	if nursing:  # (on its mother's milk, and some grass in the spring: no bill of its own)
		var g := (Herd.NURSE_GAIN + (Herd.SPRING_GAIN if ration == "grass" and day >= 90.0 and day < 200.0 else 0.0)) * potential * (1.0 - dock)
		weight += g
		days += 1
		return [g, 0.0]
	var g := Growth.day_gain(weight, sex, ration, day, potential, kind != CattleMarket.FEEDER, share, hay, temp)
	if g > 0.0:
		g *= 1.0 - dock
	if setback > 0:
		g *= 0.5
		setback -= 1
	var cost := Growth.day_cost(weight, ration, hay_cost, corn) * (Herd.MILKING if suckling and ration != "grass" else 1.0)
	if g > 0.0 and Herd.cow(self):  # (a grown cow of the herd's puts on only so much)
		g = minf(g * Herd.COW_GAIN, Herd.COW_MOST) if weight < Herd.MATURE else 0.0
	if suckling:
		g -= Herd.MILK  # (her milk)
	weight += g
	fed += cost
	days += 1
	corn_days += 1.0 if ration == "finisher" else (Grading.GROWER if ration == "grower" else 0.0)
	if kind == CattleMarket.FEEDER:
		flesh = Growth.flesh_after(flesh, ration, 1.0)
	if kind == CattleMarket.COW:  # (what a cow puts on is flesh: she moves up the cows' range)
		quality = clampf(quality + g * Notebook.COW_FLESH / Notebook.COW_GAIN, 0.0, 1.0)
	return [g, cost]


## What one brings this week (`day` of the year), at the market's prices (a fleshy feeder,
## docked; a fed one, as fat cattle on the packers' grid).
func worth(market: CattleMarket, day: float) -> float:
	return market.value(sells_as(), day, looks(), weight, sex, holstein)


## Where buyers would put one in the week's range: its quality, less a fleshy feeder's dock; a
## feeder fed heavy enough, the packers' grid (Grading).
func looks() -> float:
	if finished():
		return Grading.grid(choice(), yield_grade(), weight)
	return quality - (Growth.fleshy(flesh) if kind == CattleMarket.FEEDER else 0.0)


## What they sell as: a feeder fed heavy enough's fat cattle.
func sells_as() -> String:
	return CattleMarket.FAT if finished() else kind


## A feeder fed heavy enough to sell as fat cattle.
func finished() -> bool:
	return kind == CattleMarket.FEEDER and Grading.fat(weight, sex)


## The chance they'd grade Choice now.
func choice() -> float:
	return Grading.choice(corn_days, marbling)


func yield_grade() -> float:
	return Grading.yield_grade(corn_days, sex)
