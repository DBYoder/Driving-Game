class_name Bovine
extends RefCounted
## One of your cattle (docs/COLLECTION_PLAN.md §4.4): what they are, what they weigh, what
## they cost you, and the knack for gaining you can't see till they're on feed.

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
	if a.kind == CattleMarket.FEEDER and a.sex == "bull":  # (cut on the way home: a steer, set back a while)
		a.sex = "steer"
		a.setback = Growth.CUT
	return a


## A day on `ration` (`day` of the year), getting `share` of what they'd eat, its hay worth
## `hay` to them (Hay.feed_value()) and costing `hay_cost` $ a lb, at `temp` °F (NAN: the
## usual), `dock` of its gain lost (the mud): returns [lb gained, $ it cost].
func feed(ration: String, day: float, share := 1.0, hay := 1.0, hay_cost := Growth.HAY_IN, temp := NAN, dock := 0.0,
		corn := 1.0) -> Array:
	var g := Growth.day_gain(weight, sex, ration, day, potential, kind != CattleMarket.FEEDER, share, hay, temp)
	if g > 0.0:
		g *= 1.0 - dock
	if setback > 0:
		g *= 0.5
		setback -= 1
	var cost := Growth.day_cost(weight, ration, hay_cost, corn)
	weight += g
	fed += cost
	days += 1
	if kind == CattleMarket.FEEDER:
		flesh = Growth.flesh_after(flesh, ration, 1.0)
	if kind == CattleMarket.COW:  # (what a cow puts on is flesh: she moves up the cows' range)
		quality = clampf(quality + g * Notebook.COW_FLESH / Notebook.COW_GAIN, 0.0, 1.0)
	return [g, cost]


## What one brings this week (`day` of the year), at the market's prices (a fleshy feeder,
## docked).
func worth(market: CattleMarket, day: float) -> float:
	return market.value(kind, day, looks(), weight, sex, holstein)


## Where buyers would put one in the week's range: its quality, less a fleshy feeder's dock.
func looks() -> float:
	return quality - (Growth.fleshy(flesh) if kind == CattleMarket.FEEDER else 0.0)
