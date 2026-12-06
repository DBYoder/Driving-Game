class_name Pen
extends RefCounted
## A pen of your cattle on one ration (docs/COLLECTION_PLAN.md §4.4).

const ROOM := 60  ## head it holds

var name := "Pen 1"
var ration := "grower"
var cattle: Array[Bovine] = []
var last_gain := 0.0  ## lb a head a day, the week just fed
var last_cost := 0.0  ## $ the week just fed, the whole pen
var last_straw := 0.0  ## $ of it the extra straw (Farm.bedding)
var fat_said := false  ## the news has said they're finished (item 24)...
var over_said := false  ## ...and getting past it
var sell := ""  ## to the next sale (Farm.SELL): "" (kept home), "one" (as they are), "sorted"


func room() -> int:
	return ROOM - head()


## Head in it, not counting calves on their mothers (a pair's one).
func head() -> int:
	return cattle.filter(func(a: Bovine): return not a.nursing).size()


## Their lightest and heaviest, lb.
func weights() -> Vector2:
	var span := Vector2(INF, 0.0)
	for a: Bovine in cattle:
		span = Vector2(minf(span.x, a.weight), maxf(span.y, a.weight))
	return span if not cattle.is_empty() else Vector2.ZERO


func weight() -> float:
	var total := 0.0
	for a: Bovine in cattle:
		total += a.weight
	return total / cattle.size() if not cattle.is_empty() else 0.0


## Their average flesh (body condition, 1–9).
func flesh() -> float:
	var total := 0.0
	for a: Bovine in cattle:
		total += a.flesh
	return total / cattle.size() if not cattle.is_empty() else 0.0


## $ a lb they put on, the week just fed (0 if they didn't gain).
func cost_of_gain() -> float:
	return last_cost / (last_gain * 7.0 * cattle.size()) if last_gain > 0.0 and not cattle.is_empty() else 0.0


## "30 Angus steers" / "12 Angus & Hereford heifers" / "4 cows" / "empty"
func describe() -> String:
	if cattle.is_empty():
		return "empty"
	var breeds: Array[String] = []
	var sexes := {}
	var kinds := {}
	for a: Bovine in cattle:
		if not a.breed in breeds:
			breeds.append(a.breed)
		sexes[a.sex] = true
		kinds[a.kind] = true
	var what := "cattle"
	if cattle.all(func(a: Bovine): return Herd.cow(a)) and kinds.size() > 1:  # (the herd's: bred and open)
		what = "cows" if cattle.size() > 1 else "cow"
	elif kinds.size() == 1 and kinds.has(CattleMarket.FEEDER) and sexes.size() == 2 and not sexes.has("bull"):
		what = "steers & heifers"
	elif kinds.size() == 1 and kinds.has(CattleMarket.COW):
		what = "cows" if cattle.size() > 1 else "cow"
	elif kinds.size() == 1 and kinds.has(CattleMarket.BRED):
		what = "bred cows" if cattle.size() > 1 else "bred cow"
	elif kinds.size() == 1 and sexes.size() == 1:
		what = Lot.SEX_WORDS.get(sexes.keys()[0], ["", "cattle"])[int(cattle.size() > 1)]
	var fat := "fat " if kinds.size() == 1 and kinds.has(CattleMarket.FAT) else ""
	var calves := cattle.size() - head()
	if calves > 0:  # (item 25: Herd)
		return "%d %s %s, %s" % [head(), breeds[0] if breeds.size() == 1 else "mixed", "cows" if head() > 1 else "cow",
			"a calf" if calves == 1 else "%d calves" % calves]
	return "%d %s%s %s" % [cattle.size(), fat, breeds[0] if breeds.size() == 1 else "mixed", what]


## Those of them fed heavy enough to sell as fat cattle (Bovine.finished()).
func finished() -> Array[Bovine]:
	return cattle.filter(func(a: Bovine): return a.finished())


## The finished ones' average chance of Choice, yield grade and weight.
func grades() -> Vector3:
	var fat := finished()
	var out := Vector3.ZERO
	for a: Bovine in fat:
		out += Vector3(a.choice(), a.yield_grade(), a.weight) / fat.size()
	return out


## What they'd bring this week, and what's in them (paid, and fed since).
func worth(market: CattleMarket, day: float) -> float:
	var total := 0.0
	for a: Bovine in cattle:
		total += a.worth(market, day)
	return total


func into() -> float:
	var total := 0.0
	for a: Bovine in cattle:
		total += a.paid + a.fed
	return total
