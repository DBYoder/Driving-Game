class_name Growth
extends RefCounted
## How cattle grow on a ration (docs/COLLECTION_PLAN.md §4.4): a simplified energy model.
## What they eat is so much of their weight a day; upkeep comes off the top (more in the
## cold), and what's left goes to gain, by the NRC's growing-cattle equations. A feeder
## puts on 2–4 lb a day on a good ration, and next to nothing on grass hay in January.
##
## The richer the ration, the cheaper the gain, but the fleshier they get: flesh is body
## condition, 1 (bone thin) to 9 (fat), and feeder buyers dock a calf carrying too much
## (fleshy()), so a grower ration's for cattle going back through the ring as feeders.
##
## On grass (item 17: Pasture), what they eat is worth what the grass is that month: lush in
## May, stemmy in the summer slump, better again in the fall's regrowth, poor dead stuff in
## the winter. It costs no feed bill, just their keep (the pasture's rent is the farm's).
##
## Weights are in lb, energy in Mcal, feed in lb of dry matter. The weather (item 20:
## FarmWeather) is the week's on the farm: the cold puts their upkeep up, and in the heat they
## eat less. The plans (project(): the notebook's) go on the months' averages.
##
## Corn (item 23: MarketCycle) moves the rations' grain: the part of what a ration costs that
## isn't hay is mostly corn (GRAIN_CORN), and costs that much more when corn's dear.

## The rations: what a lb of it is worth to them (net energy for upkeep and for gain, Mcal
## a kg of dry matter), how much of their weight they eat a day, what a lb costs (buying the
## hay in, at HAY_IN), and how much of it's hay (item 18: the farm feeds its own, Hay).
const RATIONS := {
	"hay": {"name": "Grass hay", "nem": 1.2, "neg": 0.62, "intake": 0.024, "cost": 0.08, "hay": 1.0},
	"grower": {"name": "Hay & corn", "nem": 1.6, "neg": 1.02, "intake": 0.025, "cost": 0.095, "hay": 0.55},
	"finisher": {"name": "Corn & distillers", "nem": 2.0, "neg": 1.36, "intake": 0.023, "cost": 0.11, "hay": 0.12},
	"grass": {"name": "Grass", "nem": 1.4, "neg": 0.8, "intake": 0.025, "cost": 0.0, "hay": 0.0},  # (nem, neg: the month's, GRASS)
}
const HAY_IN := 0.08  ## $ a lb of hay (dry matter) in the rations' costs: average grass hay, bought in
const GRAIN_CORN := 0.8  ## of the rations' grain (what isn't hay), what moves with corn's price
## Grass's net energy for upkeep and gain, by month (Mcal a kg of dry matter): cool-season
## pasture through the year.
const GRASS := [[1.05, 0.5], [1.05, 0.5], [1.1, 0.55], [1.5, 0.92], [1.55, 0.96], [1.45, 0.86], [1.3, 0.72], [1.28, 0.7],
	[1.4, 0.8], [1.35, 0.76], [1.15, 0.58], [1.05, 0.5]]
const GRASS_KEEP := 0.2  ## $ a head a day on grass: mineral, salt, the fence, checking them
const ORDER := ["hay", "grower", "finisher"]  ## (◀ ▶ steps through them)
const FEEDING := ["grower", "finisher"]  ## the rations a plan puts weight on with (hay only holds them)
const YARDAGE := 0.45  ## $ a head a day besides the feed: bedding, the vet, labor, the pens
const KG := 0.4536  ## a lb
const SHRINK := 0.96  ## the equations take the weight off feed and water
const COLD := 32.0  ## °F: below this, upkeep goes up...
const COLD_UPKEEP := 0.012  ## ...this much a degree
const HEAT := 75.0  ## °F (a day's average): over this, they eat less...
const HEAT_INTAKE := 0.02  ## ...this much less a degree...
const HEAT_MOST := 0.3  ## ...down to this much less
const LOSS := 6.0  ## Mcal short for each kg they lose, when the ration won't hold them
const HEIFER := 0.88  ## a heifer puts on this much of what a steer would
const COW := 0.75  ## a grown cow, likewise (what she puts on is mostly flesh)
const CUT := 14  ## days a bull calf's set back after he's cut, on half his gain
## Flesh a day each ration puts on (or takes off) a feeder, between THIN and FAT.
const FLESH := {"hay": -0.01, "grower": 0.0, "finisher": 0.025, "grass": 0.0}
const FLESH_START := 5.5  ## a feeder's at the sale
const THIN := 4.0
const FAT := 8.0
const FLESHY := 6.0  ## over this, feeder buyers dock them...
const DOCK := 0.11  ## ...this far down the week's range (CattleMarket's quality) a point
## Iowa's average temperature by month, °F (Cedar Rapids' normals, rounded).
const TEMPS := [20.0, 25.0, 37.0, 50.0, 61.0, 71.0, 75.0, 73.0, 65.0, 52.0, 38.0, 25.0]


## lb a day one puts on (less than 0: loses) at `weight` on `ration` on `day` of the year.
## `potential`: their own knack for it (Bovine.potential; 1 for the average); `cow`: a grown
## cow; `share`: of what they'd eat, what they get (short grass); `hay`: the feed value of the
## hay in it (Hay.feed_value(); 1, average grass hay); `temp`: the day's average, °F (NAN: the
## usual for the day).
static func day_gain(weight: float, sex: String, ration: String, day: float, potential := 1.0, cow := false, share := 1.0,
		hay := 1.0, temp := NAN) -> float:
	var t := temperature(day) if is_nan(temp) else temp
	var e := energy(ration, day, hay)
	var sbw := weight * SHRINK * KG
	var upkeep := 0.077 * pow(sbw, 0.75) * (1.0 + COLD_UPKEEP * maxf(COLD - t, 0.0))
	var eaten := eats(weight, ration) * share * KG * appetite(t)
	var for_upkeep := upkeep / e.x
	if eaten <= for_upkeep:
		return -(for_upkeep - eaten) * e.x / LOSS / KG
	var energy_ := (eaten - for_upkeep) * e.y * potential
	var gain := 13.91 * pow(energy_, 0.9116) * pow(sbw, -0.6837) / KG
	if cow:
		return gain * COW
	return gain * (HEIFER if sex == "heifer" else 1.0)


## Of what they'd eat, what they do at `temp` °F (a day's average): all of it, less in the heat.
static func appetite(temp: float) -> float:
	return 1.0 - clampf(HEAT_INTAKE * (temp - HEAT), 0.0, HEAT_MOST)


## lb of `ration` (dry matter) one eats a day at `weight`.
static func eats(weight: float, ration: String) -> float:
	return weight * float(RATIONS[ration].intake)


## `ration`'s net energy for upkeep (x) and for gain (y) on `day` of the year, Mcal a kg, with
## hay of feed value `hay` in it.
static func energy(ration: String, day: float, hay := 1.0) -> Vector2:
	if ration == "grass":
		var month: Array = GRASS[clampi(int(fposmod(day - 1.0, 365.0) / (365.0 / 12.0)), 0, 11)]
		return Vector2(month[0], month[1])
	var base := Vector2(RATIONS[ration].nem, RATIONS[ration].neg)
	return base + hay_share(ration) * (hay - 1.0) * Vector2(RATIONS.hay.nem, RATIONS.hay.neg)


## Of what they eat on `ration`, the share that's hay.
static func hay_share(ration: String) -> float:
	return float(RATIONS[ration].hay)


## $ a day one costs at `weight` on `ration`: the feed and the yardage (on grass, their keep),
## its hay at `hay_cost` $ a lb (dry matter, eaten), corn at `corn` × its usual.
static func day_cost(weight: float, ration: String, hay_cost := HAY_IN, corn := 1.0) -> float:
	if ration == "grass":
		return GRASS_KEEP
	var cost := float(RATIONS[ration].cost)
	var grain := cost - hay_share(ration) * HAY_IN
	return eats(weight, ration) * (cost + hay_share(ration) * (hay_cost - HAY_IN) + grain * GRAIN_CORN * (corn - 1.0)) + YARDAGE


## °F on `day` of the year: the months' averages, straight between their middles.
static func temperature(day: float) -> float:
	var m := fposmod((day - 15.0) / (365.0 / 12.0), 12.0)  # 0 = mid-January
	var i := int(m)
	return lerpf(TEMPS[i], TEMPS[(i + 1) % 12], m - i)


## Feeding one from `weight` on `ration` from `day`, how long it takes and what it costs to
## put on each of `gains` (lb, rising): [[days, $], ...], one for each, as far as it gets
## in a year (a gain it never gets to is left off the end). On grass, only as far as it gets
## while the grass is growing: past that, the pasture's what's left standing, and it won't
## carry them through the winter.
static func project(weight: float, sex: String, ration: String, day: float, gains: Array, potential := 1.0,
		setback := 0, cow := false, corn := 1.0) -> Array:
	var out := []
	var w := weight
	var cost := 0.0
	var days := 0
	while out.size() < gains.size() and days < 366:
		if ration == "grass" and not Pasture.growing(day + days):
			break
		var g := day_gain(w, sex, ration, day + days, potential, cow)
		if days < setback:
			g *= 0.5
		cost += day_cost(w, ration, HAY_IN, corn)
		w += g
		days += 1
		while out.size() < gains.size() and w - weight >= float(gains[out.size()]) - 0.001:
			out.append([days, cost])
	return out


## A feeder's flesh after `days` on `ration` from `flesh`.
static func flesh_after(flesh: float, ration: String, days: float) -> float:
	var rate: float = FLESH[ration]
	return clampf(flesh + rate * days, minf(THIN, flesh), maxf(FAT, flesh))


## How far down the week's range feeder buyers put one carrying `flesh`.
static func fleshy(flesh: float) -> float:
	return DOCK * maxf(flesh - FLESHY, 0.0)


## The ration after `id`, `step` along ORDER.
static func next(id: String, step: int) -> String:
	return ORDER[posmod(ORDER.find(id) + step, ORDER.size())]
