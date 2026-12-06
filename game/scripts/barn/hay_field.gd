class_name HayField
extends RefCounted
## Your hay ground (docs/COLLECTION_PLAN.md §4.4, item 18): so many rented acres of
## alfalfa-grass that grows like the pastures (Pasture.rate()), only more, and that you cut
## for hay, three or four times a summer. When's your call. Cut it young and it's good hay, but
## not much of it; let it grow and there's more, but it's coarser past its bloom. And rain on
## hay that's down, before it's baled, takes the best of it: the week's forecast says how
## likely that is: it's the coming week's rain (item 20: FarmWeather). It grows with the
## rain in the ground, like the pastures.
##
## The mowing and raking are by the acre and the baling by the bale (custom rates, hired);
## the bales come home to your barn (Hay) at what they cost to make.

const YIELD := 1.5  ## it grows this much more than a pasture (about 8,000 lb an acre a year)
const STUBBLE := 400.0  ## lb an acre left when it's cut
const READY := 1500.0  ## lb an acre standing: enough to be worth cutting
const PRIME := 2800.0  ## at its best (early bloom)...
const BEST := 0.75  ## ...this good (its quality: Hay)...
const PAST := 0.2  ## ...and this much less for each 1,000 lb an acre past PRIME
const LOSS := 0.15  ## of what's cut, lost raking and baling...
const RAIN_LOSS := 0.12  ## ...and this much more, rained on...
const RAINED := 0.3  ## ...which takes this off its quality
const MOW := 28.0  ## $ an acre: mowing and raking, hired
const BALING := 14.0  ## $ a bale: baling and hauling it home, hired
const RENT := 180.0  ## $ an acre a year (Iowa hay ground, about)
const WEATHER := 0.006  ## of what's standing, lost a day while it's not growing
## The chance rain catches hay that's down in a week with the usual rain, by month.
const RAIN := [0.2, 0.2, 0.25, 0.3, 0.35, 0.3, 0.2, 0.2, 0.25, 0.25, 0.2, 0.2]

var name := "Hay ground"
var acres := 30.0
var standing := STUBBLE  ## lb an acre, dry matter
var cuttings := 0  ## this year's
var year_day := 0  ## (the day of the year it was last grown to: a new year starts the cuttings over)


## A week of growing from `from_day` (or weathering, out of season), `weather` as well as in an
## average week (FarmWeather.grass()). Returns the week's rent.
func grow(from_day: int, weather := 1.0) -> float:
	for d in 7:
		var day := posmod(from_day + d - 1, 365) + 1
		if day < year_day:
			cuttings = 0
		year_day = day
		standing += Pasture.rate(day) * YIELD * weather
		if not Pasture.growing(day):
			standing = maxf(standing * (1.0 - WEATHER), STUBBLE)
	return RENT * acres / 52.0


## Whether it's worth cutting on `day` of the year: growing, and enough standing.
func can_cut(day: float) -> bool:
	return Pasture.growing(day) and standing >= READY


## How good its hay'd be, cut now (and not rained on).
func quality_now() -> float:
	return clampf(BEST - PAST * maxf(standing - PRIME, 0.0) / 1000.0, 0.0, 1.0)


## Bales it'd make, cut now (and not rained on).
func bales_now() -> int:
	return floori(maxf(standing - STUBBLE, 0.0) * acres * (1.0 - LOSS) / Hay.BALE)


## What cutting it'd cost: the mowing and raking, and baling `bales`.
func cost(bales: int) -> float:
	return MOW * acres + BALING * bales


## Cut it (`rained`: the rain caught it down): the hay it makes (or null if there's nothing
## to cut), at what it cost to make a bale.
func cut(rained := false) -> Hay:
	var bales := bales_now()
	if bales <= 0:
		return null
	var quality := quality_now()
	if rained:
		bales = floori(bales * (1.0 - RAIN_LOSS))
		quality = maxf(quality - RAINED, 0.0)
	cuttings += 1
	standing = STUBBLE
	var hay := Hay.of("alfalfa", bales, quality, cost(bales) / maxf(bales, 1.0))
	hay.cutting = cuttings
	hay.rained = rained
	hay.made = true
	return hay


## The week's chance of rain on hay that's down, `day` of the year, as forecast: the month's
## (RAIN), more in a week that's going to be wetter than usual (`wet`: its rain against the
## usual, FarmWeather.wetness()), give or take what a forecast can't know (`rng`: its own).
static func forecast(day: float, rng: RandomNumberGenerator, wet := 1.0) -> float:
	var month := clampi(int(fposmod(day - 1.0, 365.0) / (365.0 / 12.0)), 0, 11)
	return clampf(RAIN[month] * pow(maxf(wet, 0.0), 0.7) + rng.randfn(0.0, 0.08), 0.05, 0.8)


## "dry (10% chance of rain on hay that's down)" / "showers likely (55%...)"
static func describe_forecast(chance: float) -> String:
	var words := "dry" if chance < 0.2 else ("a chance of showers" if chance < 0.4 else "showers likely")
	return "%s (%d%% chance of rain on hay that's down)" % [words, roundi(chance * 100.0)]
