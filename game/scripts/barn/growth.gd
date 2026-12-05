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
## Weights are in lb, energy in Mcal, feed in lb of dry matter. The year's weather is the
## months' averages until Weather (item 20) brings the cold snaps and the heat.

## The rations: what a lb of it is worth to them (net energy for upkeep and for gain, Mcal
## a kg of dry matter), how much of their weight they eat a day, and what a lb costs.
const RATIONS := {
	"hay": {"name": "Grass hay", "nem": 1.2, "neg": 0.62, "intake": 0.024, "cost": 0.08},
	"grower": {"name": "Hay & corn", "nem": 1.6, "neg": 1.02, "intake": 0.025, "cost": 0.095},
	"finisher": {"name": "Corn & distillers", "nem": 2.0, "neg": 1.36, "intake": 0.023, "cost": 0.11},
}
const ORDER := ["hay", "grower", "finisher"]  ## (◀ ▶ steps through them)
const FEEDING := ["grower", "finisher"]  ## the rations a plan puts weight on with (hay only holds them)
const YARDAGE := 0.45  ## $ a head a day besides the feed: bedding, the vet, labor, the pens
const KG := 0.4536  ## a lb
const SHRINK := 0.96  ## the equations take the weight off feed and water
const COLD := 32.0  ## °F: below this, upkeep goes up...
const COLD_UPKEEP := 0.012  ## ...this much a degree
const LOSS := 6.0  ## Mcal short for each kg they lose, when the ration won't hold them
const HEIFER := 0.88  ## a heifer puts on this much of what a steer would
const COW := 0.75  ## a grown cow, likewise (what she puts on is mostly flesh)
const CUT := 14  ## days a bull calf's set back after he's cut, on half his gain
## Flesh a day each ration puts on (or takes off) a feeder, between THIN and FAT.
const FLESH := {"hay": -0.01, "grower": 0.0, "finisher": 0.025}
const FLESH_START := 5.5  ## a feeder's at the sale
const THIN := 4.0
const FAT := 8.0
const FLESHY := 6.0  ## over this, feeder buyers dock them...
const DOCK := 0.11  ## ...this far down the week's range (CattleMarket's quality) a point
## Iowa's average temperature by month, °F (Cedar Rapids' normals, rounded).
const TEMPS := [20.0, 25.0, 37.0, 50.0, 61.0, 71.0, 75.0, 73.0, 65.0, 52.0, 38.0, 25.0]


## lb a day one puts on (less than 0: loses) at `weight` on `ration` on `day` of the year.
## `potential`: their own knack for it (Bovine.potential; 1 for the average); `cow`: a grown cow.
static func day_gain(weight: float, sex: String, ration: String, day: float, potential := 1.0, cow := false) -> float:
	var r: Dictionary = RATIONS[ration]
	var sbw := weight * SHRINK * KG
	var upkeep := 0.077 * pow(sbw, 0.75) * (1.0 + COLD_UPKEEP * maxf(COLD - temperature(day), 0.0))
	var eaten := weight * float(r.intake) * KG
	var for_upkeep := upkeep / float(r.nem)
	if eaten <= for_upkeep:
		return -(for_upkeep - eaten) * float(r.nem) / LOSS / KG
	var energy := (eaten - for_upkeep) * float(r.neg) * potential
	var gain := 13.91 * pow(energy, 0.9116) * pow(sbw, -0.6837) / KG
	if cow:
		return gain * COW
	return gain * (HEIFER if sex == "heifer" else 1.0)


## $ a day one costs at `weight` on `ration`: the feed and the yardage.
static func day_cost(weight: float, ration: String) -> float:
	var r: Dictionary = RATIONS[ration]
	return weight * float(r.intake) * float(r.cost) + YARDAGE


## °F on `day` of the year: the months' averages, straight between their middles.
static func temperature(day: float) -> float:
	var m := fposmod((day - 15.0) / (365.0 / 12.0), 12.0)  # 0 = mid-January
	var i := int(m)
	return lerpf(TEMPS[i], TEMPS[(i + 1) % 12], m - i)


## Feeding one from `weight` on `ration` from `day`, how long it takes and what it costs to
## put on each of `gains` (lb, rising): [[days, $], ...], one for each, as far as it gets
## in a year (a gain it never gets to is left off the end).
static func project(weight: float, sex: String, ration: String, day: float, gains: Array, potential := 1.0,
		setback := 0, cow := false) -> Array:
	var out := []
	var w := weight
	var cost := 0.0
	var days := 0
	while out.size() < gains.size() and days < 366:
		var g := day_gain(w, sex, ration, day + days, potential, cow)
		if days < setback:
			g *= 0.5
		cost += day_cost(w, ration)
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
