class_name FarmWeather
extends RefCounted
## The weather on your farm (docs/COLLECTION_PLAN.md §4.4, item 20), week by week: a seasonal
## Iowa year with its cold snaps and hot spells, the rain (or the snow), and every so often a
## drought year or a wet one. Each week's comes off the farm's seed and the year, so it's the
## same whenever you look (and a save needs only the seed).
##
## What it does: the cold puts their upkeep up and the heat puts them off their feed
## (Growth); rain on the pens when it isn't frozen makes mud, which costs gain and brings
## foot rot, and a cold snap's hard on calves just home (Health). The grass and the hay ground
## grow with the rain that's soaked into the ground, and slump in the heat. The hay forecast
## is the coming week's rain. Extra straw in the pens (Farm.bedding) keeps off some of the
## cold and the mud.

## Kalona's rain (and melted snow) by month, inches: Iowa City's normals, rounded (about 36
## inches a year).
const RAIN := [1.0, 1.1, 2.2, 3.6, 4.6, 5.0, 4.2, 4.2, 3.3, 2.6, 2.1, 1.4]
## How far a week's average temperature strays from the usual, by month (°F, a standard
## deviation): further in the winter.
const SPREAD := [9.0, 9.0, 7.5, 6.0, 5.0, 4.0, 3.5, 3.5, 4.5, 5.5, 7.0, 9.0]
const KEEP := 0.5  ## of last week's difference from the usual that carries into this one (spells)
const DRY_WEEK := 0.2  ## the chance a week's next to dry
const DROUGHT := 0.125  ## the chance a year's a drought: from May through September...
const DROUGHT_RAIN := 0.45  ## ...this much of the usual rain...
const DROUGHT_HEAT := 3.0  ## ...and the summer this many °F hotter
const WET := 0.125  ## the chance a year's a wet one: from April through July...
const WET_RAIN := 1.45  ## ...this much of the usual rain
const SNAP := 12.0  ## °F under the usual: a cold snap
const HOT := 80.0  ## a week's average over this: hot
const FREEZE := 32.0  ## colder, it snows (and the pens are frozen, not mud)
const MUD := 0.8  ## inches of rain in a week, not freezing: the pens are muddy
const SOIL := 0.75  ## of the ground's moisture (1: the usual) that's still there a week on
const SNOW := 10.0  ## inches of snow an inch of rain makes
const SCORCH := 85.0  ## a week's average over this, the cool-season grass stops growing much...
const SCORCHED := 0.6  ## ...this much of what it would
const DRY := 0.7  ## the ground's moisture under this: dry
const SOAKED := 1.3  ## over this: wet

var seed_value := 0
var _years := {}  ## year → its weeks (make_year())


## The week from `date` ("2026-12-10"): {"temp": its average, °F; "normal": the usual for it,
## °F; "rain": inches (snow melted); "snow": inches; "soil": the ground's moisture, 1 the
## usual; "year": "drought", "wet" or ""}.
func week(date: String) -> Dictionary:
	var year := int(date.substr(0, 4))
	if not _years.has(year):
		_years[year] = make_year(year)
	return _years[year][index(date)]


## Sets the week from `date` to `values` (whatever's given: the rest stays): for the tests,
## and the dev screenshots.
func set_week(date: String, values: Dictionary) -> void:
	var w := week(date)
	w.merge(values, true)


## A year of weeks (53, from January 1): each week's temperature strays from the usual,
## carrying on from the last (so cold and hot spells last); the rain's the month's usual,
## more or less, with dry weeks and soakers; a drought year's summer gets half of it and is
## hotter, a wet year's spring more.
func make_year(year: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("weather %d %d" % [seed_value, year])
	var roll := rng.randf()
	var kind := "drought" if roll < DROUGHT else ("wet" if roll < DROUGHT + WET else "")
	var weeks := []
	var off := rng.randfn(0.0, SPREAD[0])
	var soil := 1.0
	for w in 53:
		var day := w * 7 + 4
		var m := month(day)
		off = KEEP * off + rng.randfn(0.0, SPREAD[m] * sqrt(1.0 - KEEP * KEEP))
		var normal := Growth.temperature(day)
		var temp := normal + off + (DROUGHT_HEAT if kind == "drought" and m >= 5 and m <= 7 else 0.0)
		var usual := usual_rain(day)
		var share := 1.0
		if kind == "drought" and m >= 4 and m <= 8:
			share = DROUGHT_RAIN
		elif kind == "wet" and m >= 3 and m <= 6:
			share = WET_RAIN
		var rain := usual * share * _shower(rng)
		soil = clampf(SOIL * soil + (1.0 - SOIL) * rain / usual, 0.0, 2.5)
		weeks.append({"temp": temp, "normal": normal, "rain": rain, "snow": rain * SNOW if temp < FREEZE else 0.0,
			"soil": soil, "year": kind})
	return weeks


## A week's rain as a share of the usual: now and then next to none, mostly about the usual,
## once in a while a soaker (it comes to the usual on average).
static func _shower(rng: RandomNumberGenerator) -> float:
	if rng.randf() < DRY_WEEK:
		return rng.randf() * 0.15
	return minf(-log(1.0 - rng.randf()) * (1.0 - DRY_WEEK * 0.075) / (1.0 - DRY_WEEK), 6.0)


## The week of the year `date` is in (0–52).
static func index(date: String) -> int:
	return clampi((CattleMarket.day_of_year(date) - 1) / 7, 0, 52)


## The month (0–11) `day` of the year is in.
static func month(day: float) -> int:
	return clampi(int(fposmod(day - 1.0, 365.0) / (365.0 / 12.0)), 0, 11)


## Inches of rain a week, usually, around `day` of the year.
static func usual_rain(day: float) -> float:
	return RAIN[month(day)] * 7.0 / (365.0 / 12.0)


## How well grass grows in week `w`, against an average week: with the moisture in the
## ground, and slumping in the heat.
static func grass(w: Dictionary) -> float:
	if w.is_empty():
		return 1.0
	return clampf(0.2 + 0.8 * float(w.soil), 0.2, 1.2) * (SCORCHED if w.temp > SCORCH else 1.0)


static func muddy(w: Dictionary) -> bool:
	return not w.is_empty() and w.rain >= MUD and w.temp > FREEZE


static func snap(w: Dictionary) -> bool:
	return not w.is_empty() and w.temp < w.normal - SNAP


static func hot(w: Dictionary) -> bool:
	return not w.is_empty() and w.temp > HOT


## The week's rain against the usual for `day` of the year.
static func wetness(w: Dictionary, day: float) -> float:
	return float(w.rain) / usual_rain(day) if not w.is_empty() else 1.0


## "18°F, a cold snap, 4 in of snow" / "72°F, 1.4 in of rain" / "86°F, hot, dry"
static func describe(w: Dictionary) -> String:
	var parts: Array[String] = ["%d°F" % roundi(w.temp)]
	if snap(w):
		parts.append("a cold snap")
	elif hot(w):
		parts.append("hot")
	if w.snow >= 0.5:
		parts.append("%d in of snow" % roundi(w.snow))
	elif w.rain >= 0.1 and w.temp >= FREEZE:
		parts.append("%.1f in of rain" % w.rain)
	else:
		parts.append("dry")
	return ", ".join(parts)


## "The ground's dry: 55% of its usual moisture" / "" (about usual)
static func describe_ground(w: Dictionary) -> String:
	if w.is_empty():
		return ""
	if w.soil < DRY:
		return "The ground's dry: %d%% of its usual moisture." % roundi(w.soil * 100.0)
	if w.soil > SOAKED:
		return "The ground's wet: %d%% of its usual moisture." % roundi(w.soil * 100.0)
	return ""
