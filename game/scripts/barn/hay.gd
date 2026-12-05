class_name Hay
extends RefCounted
## A stack of large round bales in your barn (docs/COLLECTION_PLAN.md §4.4, item 18): made off
## your hay ground (HayField) or bought at the 11 AM hay sale. The pens' rations eat it (their
## hay share, Growth.hay_share()); what it's worth to them goes with what kind of hay it is and
## how good. A bale's about 1,150 lb, 1,000 of it dry matter, and some's wasted feeding it.

const BALE := 1000.0  ## lb of dry matter a bale
const WASTE := 0.12  ## of a bale, trampled and spoiled at the bale ring
## By kind: [what it's called, its feed value from the worst to the best of it] (against the
## average grass hay at 1.0: what Growth's rations are reckoned on).
const KINDS := {
	"alfalfa": ["Alfalfa-grass", Vector2(0.92, 1.24)],
	"grass": ["Grass hay", Vector2(0.86, 1.14)],
	"stalks": ["Cornstalks", Vector2(0.62, 0.8)],
}
const CUTTINGS := ["", "1st cutting", "2nd cutting", "3rd cutting", "4th cutting"]
## How it's graded, by quality: [up to, the word] (the hay reports' words).
const GRADES := [[0.25, "utility"], [0.5, "fair"], [0.75, "good"], [1.01, "premium"]]

var kind := "grass"
var bales := 0.0  ## (fed a bit at a time, so part of one)
var quality := 0.5  ## where it falls in its kind's range, 0 to 1 (what it'd bring: CattleMarket.hay_price())
var cost := 0.0  ## $ a bale: what you paid, or what it cost to make
var cutting := 0  ## (yours) which this summer: 1st, 2nd...; 0 unknown
var rained := false  ## rained on before it was baled
var made := false  ## off your own ground


static func of(kind_: String, bales_: float, quality_: float, cost_: float) -> Hay:
	var h := Hay.new()
	h.kind = kind_
	h.bales = bales_
	h.quality = quality_
	h.cost = cost_
	return h


## What it's worth to them, against plain grass hay at 1.0.
func feed_value() -> float:
	var span: Vector2 = KINDS[kind][1]
	return lerpf(span.x, span.y, quality)


static func grade(q: float) -> String:
	for g: Array in GRADES:
		if q < g[0]:
			return g[1]
	return GRADES[-1][1]


## "Alfalfa-grass, 2nd cutting, good" / "Cornstalks, fair, rained on"
func describe_kind() -> String:
	var parts: Array[String] = [KINDS[kind][0]]
	if cutting > 0:
		parts.append(CUTTINGS[mini(cutting, CUTTINGS.size() - 1)])
	parts.append(grade(quality))
	if rained:
		parts.append("rained on")
	return ", ".join(parts)


## "24 bales of alfalfa-grass, 2nd cutting, good"
func describe() -> String:
	var n := count(bales)
	return "%d %s of %s" % [n, "bale" if n == 1 else "bales", describe_kind().to_lower()]


## Bales to the nearest (part of one: 1).
static func count(b: float) -> int:
	return maxi(roundi(b), 1 if b > 0.001 else 0)


## Bales it takes to feed `lb` of dry matter (with what's wasted).
static func bales_for(lb: float) -> float:
	return lb / (BALE * (1.0 - WASTE))
