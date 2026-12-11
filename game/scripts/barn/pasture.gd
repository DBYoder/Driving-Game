class_name Pasture
extends Pen
## A pasture of your farm's (docs/COLLECTION_PLAN.md §4.4, item 17): so many acres of grass,
## and the cattle grazing it. Iowa's cool-season grass grows by the month: the spring flush in
## May, the summer slump, the fall's regrowth, nothing from November to March (what's left
## standing weathers away). Cattle eat so much of their weight a day of it, and how well they
## do on it goes with the season (Growth's "grass"). Grazed down past RESIDUAL it's
## overgrazed: next year it grows less, till it's rested back.
##
## The weather (item 20: FarmWeather) moves it: it grows with the rain that's soaked into the
## ground (a drought summer's grass burns up), and slumps in the heat.
##
## Thistles (docs/BACKLOG.md A22): musk and Canada thistle, noxious weeds under Iowa's weed
## law (Iowa Code ch. 317). They take their share of the pasture (`thistles`): the cattle
## graze round them, so it grows that much less grass. They spread through the growing season,
## faster where it's overgrazed and thin, from a few to most of it in three summers if they're
## let be. A spray of 2,4-D kills most of them as rosettes, in the spring before they bolt or
## in the fall; bolted and in flower, in the summer, it kills about half. What's left, and the
## seed in the ground, come back: it wants doing again in a year or two. Hired done, it's a
## custom ground rig by the acre and the product; flown with your own drone, just the product.
##
## Clover (A22): red clover frost seeded in February or March, broadcast on the frozen ground
## (the freezing and thawing work the seed in), comes up in the spring and is a stand by the
## summer. A legume in the grass makes it grow more (CLOVER_GAIN at a full stand). It's short
## lived: good through the next summer, thin by the one after, gone by the third, so it's
## frost seeded every other year. Red clover takes 2,4-D badly: a broadcast spray kills most of
## it, and a spot spray just where it lands (`over`).

## lb of grass (dry matter) an acre grows a day, by month: Iowa's cool-season pasture
## (about 5,500 lb an acre a year).
const GROWTH := [0.0, 0.0, 0.0, 20.0, 55.0, 40.0, 18.0, 15.0, 28.0, 12.0, 0.0, 0.0]
const MOST := 4000.0  ## lb an acre standing, at the most
const RESIDUAL := 1200.0  ## grazed below this, it's being overgrazed...
const HURT := 0.004  ## ...and next year's growth is this much less for each day it is
const MEND := 0.003  ## rested (grazed lightly) in the growing season, it mends this much a day
const BARE := 400.0  ## they can't get any below this
const WEATHER := 0.006  ## of what's standing, lost a day while it's not growing
const RENT := 45.0  ## $ an acre a year (Iowa's going rate for pasture, about)
const ACRES_A_HEAD := 1.0  ## the most it carries: a head an acre (it may run out first)
const THISTLE_START := 0.05  ## of the pasture in thistles, a new farm's
const THISTLE_SPREAD := 0.008  ## a growing day, healthy (logistic: up to twice it, overgrazed)
const THISTLE_MOST := 0.6  ## of the pasture, at the worst
const THISTLE_SEED := 0.01  ## never fewer, sprayed: the seed in the ground, and the neighbors'
const KILL_ROSETTE := 0.9  ## of them a spray kills as rosettes (the spring, the fall)...
const KILL_BOLTED := 0.5  ## ...and bolted, in flower (the summer)
const BOLT := 152  ## day of the year they bolt (June)...
const ROSETTES := 244  ## ...and from, they're rosettes again (September)
const HIRE := 10.50  ## $ an acre, a custom ground rig (Iowa State's 2026 custom rate survey: self-propelled, broadcast)
const PRODUCT := 3.85  ## $ an acre of 2,4-D amine (2 pints, at about $15 a gallon)
const FROST_FROM := 32  ## day of the year frost seeding starts (February)...
const FROST_TO := 80  ## ...and ends (about March 21: past it the ground's thawed for good)
const SEED_LB := 6.0  ## lb of red clover seed an acre (Iowa State: 4 to 10)
const SEED_PRICE := 3.55  ## $ a lb, medium red clover, inoculated
const HIRE_SEED := 13.60  ## $ an acre, flown on (Iowa State's 2025 custom rate survey: aerial seeding a cover crop)
const TAKE := 0.8  ## of what's seeded that comes up a stand (the freeze and thaw don't work it all in)
const CLOVER_GAIN := 0.35  ## more grass a full stand grows (about a ton of dry matter an acre a year)
const CLOVER_HURT := 0.8  ## of the clover 2,4-D kills where it lands
const CLOVER_UP := [60, 150]  ## days from seeding it's up (April) and a full stand (July)...
const CLOVER_THIN := [560, 800]  ## ...and it thins from (the next fall), gone by (the summer after)

var acres := 40.0
var grass := 1500.0  ## lb an acre standing
var condition := 1.0  ## how well it'll grow: 1 healthy, less overgrazed
var rented := true
var last_grazed := 0.0  ## lb an acre they ate the week just gone
var last_grown := 0.0  ## and it grew
var hurt := false  ## overgrazed, the week just gone
var thistles := THISTLE_START  ## of it, in thistles (the cattle graze round them)
var sprayed_on := ""  ## the farm's Thursday it was last sprayed ("" never)
var clover := 0.0  ## the stand of clover, at its best (0..1: all of it seeded and taken)
var clover_days := -1  ## days since it was frost seeded (-1: no clover)
var seeded_on := ""  ## the farm's Thursday it was last frost seeded ("" never)
var seeded_share := 0.0  ## of it frost seeded this winter (your drone's flights add up)
var seeded_mask := PackedByteArray()  ## which of the drone's squares it's seeded this winter (CloverJob)
var clover_base := 0.0  ## the stand there was before this winter's seeding


func _init(name_ := "Pasture", acres_ := 40.0) -> void:
	name = name_
	acres = acres_
	ration = "grass"


func room() -> int:
	return maxi(int(acres / ACRES_A_HEAD) - head(), 0)


## lb an acre it grows a day (`day` of the year): the months' rates, straight between their
## middles, as healthy as it is, less what's thistles, more with clover in it.
func growth(day: float) -> float:
	return rate(day) * growing_share()


## What it grows, of a healthy pasture's (overgrazed, the thistles, the clover).
func growing_share() -> float:
	return condition * (1.0 - thistles) * (1.0 + CLOVER_GAIN * clover_now())


## The clover there is now (0..1): coming up the spring it's seeded, a stand from the summer,
## thinning the year after.
func clover_now() -> float:
	if clover_days < 0:
		return 0.0
	var up := clampf(inverse_lerp(CLOVER_UP[0], CLOVER_UP[1], clover_days), 0.0, 1.0)
	var thin := clampf(inverse_lerp(CLOVER_THIN[1], CLOVER_THIN[0], clover_days), 0.0, 1.0)
	return clover * minf(up, thin)


## Whether it's frost seeding time (`day` of the year).
static func frost_seeding(day: float) -> bool:
	return day >= FROST_FROM and day < FROST_TO


## $ to frost seed it with clover: the seed, and hired, the plane.
func seed_cost(hired: bool) -> float:
	return acres * (SEED_LB * SEED_PRICE + (HIRE_SEED if hired else 0.0))


## Frost seeded on the Thursday `date_`, `share` more of it (1: all of it; your drone's
## flights in a winter each seed more of it, not what's seeded already): what takes joins the
## stand there was, a new one. Returns the stand it added.
func frost_seed(date_: String, share := 1.0) -> float:
	if not seeding_now():  # (this winter's first)
		clover_base = clover_now()
		seeded_share = 0.0
		seeded_mask = PackedByteArray()
		clover_days = 0
		clover = clover_base
	var before := clover
	seeded_share = minf(seeded_share + clampf(share, 0.0, 1.0), 1.0)
	clover = clover_base + TAKE * seeded_share * (1.0 - clover_base)
	seeded_on = date_
	return clover - before


## Whether it's been frost seeded this winter (and not up yet).
func seeding_now() -> bool:
	return clover_days >= 0 and clover_days < CLOVER_UP[0]


## Whether it's all frost seeded this winter: nothing more to seed.
func seeded_all() -> bool:
	return seeding_now() and seeded_share >= 0.999


## Of it that's left to frost seed this winter (1: all of it).
func seed_left() -> float:
	return 1.0 - seeded_share if seeding_now() else 1.0


## "none" / "seeded, coming up" / "a good stand" / "thinning"
static func clover_text(p: Pasture) -> String:
	var now := p.clover_now()
	if p.clover_days < 0 or (p.clover_days >= CLOVER_UP[1] and now < 0.05):
		return "none"
	if p.clover_days < CLOVER_UP[1]:
		return "seeded, coming up" if p.clover_days < CLOVER_UP[0] else "coming up"
	if p.clover_days >= CLOVER_THIN[0]:
		return "thinning, %d%%" % roundi(now * 100.0)
	return "a stand, %d%%" % roundi(now * 100.0)


## Of the thistles a spray kills on `day` of the year (0: they're not growing, nothing to spray).
static func kill(day: float) -> float:
	if not growing(day):
		return 0.0
	return KILL_BOLTED if day >= BOLT and day < ROSETTES else KILL_ROSETTE


## $ to spray it: the product, and hired, the rig.
func spray_cost(hired: bool) -> float:
	return acres * (PRODUCT + (HIRE if hired else 0.0))


## Sprayed on `day` of the year (the Thursday `date_`): the share of the thistles it kills
## gone, and of the clover where it lands (`over` of the pasture: all of it broadcast). Returns
## the share of the pasture cleared (0: nothing to spray).
func spray(day: float, date_: String, killed := -1.0, over := 1.0) -> float:
	var k := kill(day) if killed < 0.0 else killed
	if k <= 0.0:
		return 0.0
	var before := thistles
	thistles = maxf(thistles * (1.0 - k), minf(thistles, THISTLE_SEED))
	clover *= 1.0 - CLOVER_HURT * clampf(over, 0.0, 1.0)
	sprayed_on = date_
	return before - thistles


## A growing day's spread of the thistles: faster where it's overgrazed.
func _spread() -> void:
	thistles += THISTLE_SPREAD * (2.0 - condition) * thistles * (1.0 - thistles / THISTLE_MOST)


## "a few" / "spreading, about 15% of it" / "bad: about 40% of it"
static func thistles_text(share: float) -> String:
	var pct := "about %d%% of it" % maxi(roundi(share * 100.0), 1)
	if share < 0.08:
		return "a few thistles, " + pct
	if share < 0.25:
		return "thistles spreading, " + pct
	return "bad with thistles, " + pct


## lb an acre healthy grass grows a day (`day` of the year).
static func rate(day: float) -> float:
	var m := fposmod((day - 15.0) / (365.0 / 12.0), 12.0)
	var i := int(m)
	return lerpf(GROWTH[i], GROWTH[(i + 1) % 12], m - i)


## Whether it's growing (`day` of the year).
static func growing(day: float) -> bool:
	return Growth.temperature(day) > 45.0


## A week of grazing from `from_day` in weather `w` (FarmWeather.week(); {}: an average week):
## the cattle eat what there is (short of it, they eat less and gain less), it grows (or
## weathers), and the rent and their keep are paid. Returns the cost: the week's rent, and
## their keep.
func graze(from_day: int, w := {}) -> float:
	var temp: float = w.get("temp", NAN)
	var weather := FarmWeather.grass(w)
	var gained := 0.0
	var cost := RENT * acres / 52.0
	last_grazed = 0.0
	last_grown = 0.0
	hurt = false
	for d in 7:
		var day := from_day + d
		var want := 0.0
		for a: Bovine in cattle:
			want += Growth.eats(a.weight, "grass")
		var there := maxf(grass - BARE, 0.0) * acres
		var share := clampf(there / want, 0.0, 1.0) if want > 0.0 else 1.0
		for a: Bovine in cattle:
			var r := a.feed("grass", day, share, 1.0, Growth.HAY_IN, temp)
			gained += r[0]
			cost += r[1]
		var eaten := want * share / acres
		var grown := growth(day) * weather
		grass = clampf(grass - eaten + grown, 0.0, MOST)
		if growing(day):
			_spread()
		if clover_days >= 0:
			clover_days += 1
			if clover_days >= CLOVER_THIN[1]:
				clover = 0.0
				clover_days = -1
		if not growing(day):
			grass *= 1.0 - WEATHER
		if grass < RESIDUAL and eaten > 0.0:
			condition = maxf(condition - HURT, 0.4)
			hurt = true
		elif growing(day) and grass >= RESIDUAL:
			condition = minf(condition + MEND, 1.0)
		last_grazed += eaten
		last_grown += grown
	last_gain = gained / (7.0 * cattle.size()) if not cattle.is_empty() else 0.0
	last_cost = cost
	return cost


## Weeks the grass lasts these cattle (and `more`) from `day` of the year, at what they eat
## now and what it's growing (INF: it's growing faster than they eat it).
func weeks_left(day: float, more: Array[Bovine] = []) -> float:
	var want := 0.0
	for a: Bovine in cattle + more:
		want += Growth.eats(a.weight, "grass") * 7.0
	var short := want - growth(day) * 7.0 * acres
	return maxf(grass - BARE, 0.0) * acres / short if short > 0.0 else INF


## "about 9 weeks" / "less than a week" / "more than they eat"
static func weeks_text(weeks: float) -> String:
	if weeks == INF:
		return "it grows more than they eat"
	if weeks < 1.0:
		return "less than a week"
	return "about a week" if weeks < 1.5 else "about %d weeks" % roundi(weeks)


## "1,400 lb an acre, about 9 weeks for them" / "1,400 lb an acre, resting"
func describe_grass(day: float) -> String:
	var lb := "%s lb an acre" % Hud._fmt(int(snappedf(grass, 50.0)))
	if cattle.is_empty():
		return lb + ", resting"
	var left := weeks_left(day)
	return lb + (", " + weeks_text(left) + (" for them" if left != INF else ""))


## "Creek pasture, 40 acres (rented)"
func describe_land() -> String:
	return "%s, %d acres%s" % [name, roundi(acres), " (rented)" if rented else ""]
