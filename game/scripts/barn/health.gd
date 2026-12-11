class_name Health
extends RefCounted
## Your cattle's health (docs/COLLECTION_PLAN.md §4.4, item 19). Calves just through a sale
## get shipping fever (BRD) in their first weeks home: most of them if they're fresh weaned,
## never had their shots, light, or put together from farms all over; few if they're "double
## vacc, weaned, one farm". So the sale bill's a trade-off: buyers pay more for calves
## that've been looked after (price()), and a cheap, risky lot can cost you more in the end
## in the vet, the gain they lose, and the ones that die (the notebook reckons it in).
##
## A sick one's pulled and treated (the vet), and off its gain a while; a few die anyway, and
## a few never get over it: poor doers, that gain less from then on. Processing what you buy
## when it comes home (vaccinating and deworming) takes some of the risk off. And the seasons
## bring their own: pinkeye on summer grass, foot rot in the spring mud of the pens.
##
## The weather (item 20: FarmWeather) makes it worse: a cold snap on calves just home brings
## on more shipping fever, mud in the pens more foot rot (in any month it isn't frozen), and
## the heat more pinkeye.

const SHOTS := ["no shots", "vaccinated", "double vacc"]
const WEANED_HOME := 30  ## days on your farm: off the cow long enough to count as weaned
## The chance of shipping fever (a head, over their first WEEKS weeks home): the base, and
## more for each thing against them.
const BASE := 0.05
const FRESH := 0.15  ## fresh weaned
const NO_SHOTS := [0.12, 0.05, 0.0]  ## by their shots
const LIGHT := [[450.0, 0.08], [550.0, 0.04]]  ## lighter than this: this much more
const MIXED := 0.05  ## for each farm more they were put together from (up to MIXED_MOST)
const MIXED_MOST := 3
const OTHER := 0.03  ## cows and bulls just through a sale
const WEEKS := 4
const VET := 40.0  ## $ to pull and treat a sick one
const MORTALITY := 0.07  ## of the sick, treated, that die anyway
const CHRONIC := 0.12  ## of the sick that never get over it (poor doers)...
const POOR := 0.75  ## ...and gain this much of what they would...
const POOR_LOOKS := 0.25  ## ...and look it: this far down the week's range (CattleMarket's quality)
const SICK_DAYS := 10  ## a sick one's on half its gain this long
const BACKGROUND := 0.0003  ## a week: the odd one that dies of something else
const PROCESS := 12.0  ## $ a head: vaccinating and deworming what comes home
const PROCESSED := [0.7, 0.85, 0.95]  ## what it leaves of their risk, by the shots they had
## What buyers pay for how they've been looked after, as a share of the week's price (against
## the average lot: AVERAGE), for calves; it fades out by yearling weights (CARE_FADE), where
## they've all been weaned and had their shots.
const PREMIUM_SHOTS := 0.01  ## for each round of shots
const PREMIUM_WEANED := 0.01
const DISCOUNT_FRESH := 0.015
const DISCOUNT_MIXED := 0.005  ## for each farm more (up to MIXED_MOST)
const AVERAGE := 0.0125  ## what the average lot at the sale comes to (Lot.look_after())
const CARE_FADE := Vector2(550.0, 800.0)  ## lb: the full premium up to the first, none from the second
## The seasons' own: [name, months (1–12), on grass (true) or in the pens (false), chance a
## week, $ to treat, days off their gain].
const AILMENTS := [["pinkeye", [6, 7, 8], true, 0.03, 15.0, 5], ["foot rot", [3, 4, 5], false, 0.015, 20.0, 7]]
const SNAPPED := 1.5  ## a cold snap: this much more shipping fever
const MUD_ROT := 2.5  ## mud in the pens: this much more foot rot (and in any month)
const HEAT_EYE := 1.5  ## hot: this much more pinkeye


## The chance one of a `kind` lot at `weight` and looked after so comes down with shipping
## fever in its first weeks home.
static func risk(kind: String, weight: float, vacc: int, weaned: bool, sources: int) -> float:
	if kind != CattleMarket.FEEDER:
		return OTHER
	var r: float = BASE + NO_SHOTS[clampi(vacc, 0, 2)] + (0.0 if weaned else FRESH) + MIXED * mini(maxi(sources - 1, 0), MIXED_MOST)
	for band: Array in LIGHT:
		if weight < band[0]:
			r += band[1]
			break
	return r


## What buyers make of how a `kind` lot at `weight` has been looked after: a share of the
## week's price.
static func price(kind: String, vacc: int, weaned: bool, sources: int, weight := 500.0) -> float:
	if kind != CattleMarket.FEEDER:
		return 1.0
	var care := PREMIUM_SHOTS * clampi(vacc, 0, 2) + (PREMIUM_WEANED if weaned else -DISCOUNT_FRESH) \
		- DISCOUNT_MIXED * mini(maxi(sources - 1, 0), MIXED_MOST) - AVERAGE
	return 1.0 + care * clampf((CARE_FADE.y - weight) / (CARE_FADE.y - CARE_FADE.x), 0.0, 1.0)


## What a lot at `risk` loses on average: [the share of them that die, $ a head for the vet].
static func expected(risk_: float) -> Vector2:
	return Vector2(BACKGROUND * 26.0 + risk_ * MORTALITY, risk_ * VET)


## A week of `pen`'s health from `from_day` in weather `w` (FarmWeather.week(); {}: an
## average week; `rng`: the farm's): who comes down with what, is treated, dies or turns a
## poor doer. The dead are out of the pen. Returns {"sick": n, "died": n, "poor": n, "vet": $,
## "ailments": {name: n}}.
static func week(pen: Pen, from_day: int, rng: RandomNumberGenerator, w := {}) -> Dictionary:
	var stress := SNAPPED if FarmWeather.snap(w) else 1.0
	var mud := FarmWeather.muddy(w) and not pen is Pasture
	var out := {"sick": 0, "died": 0, "poor": 0, "vet": 0.0, "ailments": {}}
	var month := clampi(int(fposmod(from_day - 1.0, 365.0) / (365.0 / 12.0)), 0, 11) + 1
	var dead: Array[Bovine] = []
	for a: Bovine in pen.cattle:
		if a.sick_risk > 0.0 and a.days < WEEKS * 7:
			if rng.randf() < (1.0 - pow(1.0 - a.sick_risk, 1.0 / WEEKS)) * stress:
				a.sick_risk = 0.0  # (they don't get it twice)
				out.sick += 1
				out.vet += VET
				a.fed += VET
				a.setback = maxi(a.setback, SICK_DAYS)
				if rng.randf() < MORTALITY:
					dead.append(a)
					continue
				if rng.randf() < CHRONIC:
					a.poor = true
					a.potential *= POOR
					a.quality = maxf(a.quality - POOR_LOOKS, 0.0)
					out.poor += 1
		elif a.sick_risk > 0.0:
			a.sick_risk = 0.0  # (past the danger)
		for ail: Array in AILMENTS:
			var chance: float = ail[3]
			if ail[0] == "foot rot" and mud:
				chance *= MUD_ROT
			elif ail[0] == "pinkeye" and FarmWeather.hot(w):
				chance *= HEAT_EYE
			if (month in ail[1] or ail[0] == "foot rot" and mud) and (pen is Pasture) == ail[2] and rng.randf() < chance:
				out.ailments[ail[0]] = out.ailments.get(ail[0], 0) + 1
				out.vet += ail[4]
				a.fed += ail[4]
				a.setback = maxi(a.setback, ail[5])
		if rng.randf() < BACKGROUND:
			dead.append(a)
	for a: Bovine in dead:
		pen.cattle.erase(a)
	out.died = dead.size()
	return out
