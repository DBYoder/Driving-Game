class_name Notebook
extends RefCounted
## Your notebook in the seats (docs/COLLECTION_PLAN.md §4.3): for the lot in the ring, what
## you'd do with them, what they'd bring when you're done, and so the most you can pay.
##
## Feeders grow on a ration and go back through the ring heavier (bull calves are cut and
## go back as steers); thin cows are fed up and go back fleshier. Fat cattle and market
## bulls are the packers', and bred cows wait for a cow herd. Buying for an order (a sale
## day, the daily sale), the plans are a feedlot's, at set costs; buying for your farm,
## they're your rations' (Growth): how long they take and what they cost in this season, and
## the trucking home and back to the barn, and its yardage (Farm), count too; and on the
## finisher, a plan can take them on to fat cattle (item 24: Grading), graded on how long
## they'd be on corn and their breed.

const ADG := {"steer": 2.5, "heifer": 2.3, "bull": 2.3}  ## lb a day on the ration (a cut bull's set back a while)
const GROW := 300.0  ## the most to put on a feeder...
const HEAVIEST := {"steer": 900.0, "heifer": 850.0, "bull": 900.0}  ## ...selling no heavier than this...
const LEAST := 100.0  ## ...and putting on at least this; in between, whatever pays best (the price slide
## makes the last pounds on a heavy feeder worth less than they cost)
const GAIN_STEP := 50.0
const COST_OF_GAIN := 0.95  ## $ a lb gained: feed, yardage, the vet
const COW_GAIN := 150.0  ## lb to put on a thin cow...
const COW_ADG := 2.2
const COW_COST_OF_GAIN := 1.0  ## (a cow turns feed into weight worse than a calf)
const COW_FLESH := 0.15  ## ...which moves her this far up the cows' range
const COW_THIN := 0.5  ## any better than this and there's nothing to put on her
const INTEREST := 0.08  ## a year, on what you paid
const DEATH_LOSS := {CattleMarket.FEEDER: 0.015, CattleMarket.COW: 0.01}  ## of them, on average
const COMMISSION := 0.025  ## of what they sell for (the barn doesn't publish its rates: a typical one)
const CHECKOFF := 1.0  ## $ a head when they sell (the federal beef checkoff)
const PROFIT := 40.0  ## $ a head you want out of it: your top bid leaves this
const FINISH_DAYS := 300.0  ## finishing (your farm's), no calves that'd take longer than this


## "2.5%"
static func commission() -> String:
	return ("%.1f" % (COMMISSION * 100.0)).trim_suffix(".0") + "%"


## The plan for a lot, judged at `quality` (Lot.guess(): what you can see). A Dictionary:
## ok (false: no plan, and why), days, sell_day (of the year), sell_weight, sell_price
## ($/cwt then), net (what one brings back, after the feed, losses and selling), break_even
## and top ($/cwt today); and with `rations` (your farm's: Growth.FEEDING), the ration.
static func plan(lot: Lot, market: CattleMarket, day: float, quality: float, rations: Array = []) -> Dictionary:
	match lot.kind:
		CattleMarket.FEEDER:
			var best := {}
			var most := clampf(HEAVIEST[lot.sex] - lot.weight, LEAST, GROW)
			var sell_sex := "steer" if lot.sex == "bull" else lot.sex  # (a bull calf's cut, and goes back a steer)
			var gains := []
			var gain := LEAST
			while gain <= most + 0.1:
				gains.append(gain)
				gain += GAIN_STEP
			for ration: String in rations if not rations.is_empty() else [""]:
				var fed := _fed(lot, ration, day, gains, false, market.corn) if ration != "" else []
				for i in gains.size():
					var p := {}
					if ration == "":
						p = _plan(lot, market, day, gains[i], ADG[lot.sex], COST_OF_GAIN, quality, sell_sex)
					elif i < fed.size():  # (on a rich ration they come back fleshy, and are docked for it)
						var flesh := Growth.flesh_after(Growth.FLESH_START, ration, fed[i][0])
						p = _priced(lot, market, day, gains[i], fed[i][0], fed[i][1], quality - Growth.fleshy(flesh), sell_sex, true)
						p.ration = ration
						p.flesh = flesh
					if not p.is_empty() and (best.is_empty() or p.break_even > best.break_even):
						best = p
			if "finisher" in rations:
				var p := _finish(lot, market, day, sell_sex)
				if not p.is_empty() and (best.is_empty() or p.break_even > best.break_even):
					best = p
			return best if not best.is_empty() else {"ok": false, "why": "Nothing on your rations puts weight on these."}
		CattleMarket.COW:
			if quality > COW_THIN:
				return {"ok": false, "why": "Already carrying flesh: nothing to feed onto her."}
			var sell_quality := minf(quality + COW_FLESH, 1.0)
			if rations.is_empty():
				return _plan(lot, market, day, COW_GAIN, COW_ADG, COW_COST_OF_GAIN, sell_quality, lot.sex)
			var best := {}
			for ration: String in rations:
				var fed := _fed(lot, ration, day, [COW_GAIN], true, market.corn)
				if not fed.is_empty():
					var p := _priced(lot, market, day, COW_GAIN, fed[0][0], fed[0][1], sell_quality, lot.sex, true)
					p.ration = ration
					if best.is_empty() or p.break_even > best.break_even:
						best = p
			return best if not best.is_empty() else {"ok": false, "why": "Nothing on your rations puts flesh on her."}
		CattleMarket.FAT:
			return {"ok": false, "why": "Fat cattle are the packers': nothing left to grow."}
		CattleMarket.BULL:
			return {"ok": false, "why": "Market bulls go to the packers."}
	return {"ok": false, "why": "For a cow herd: that comes later."}


## Finishing them on your farm: on the finisher to Grading.FINISH past fat, sold as fat cattle
## on the packers' grid ({} for those that'd take longer than FINISH_DAYS).
static func _finish(lot: Lot, market: CattleMarket, day: float, sell_sex: String) -> Dictionary:
	var target: float = Grading.FAT_FROM["heifer" if sell_sex == "heifer" else "steer"] + Grading.FINISH
	var gain := target - lot.weight
	if gain < LEAST:
		return {}
	var fed := _fed(lot, "finisher", day, [gain], false, market.corn)
	if fed.is_empty() or fed[0][0] > FINISH_DAYS:
		return {}
	var days: float = fed[0][0]
	var choice := Grading.choice(days, Grading.marbling(lot.breed))
	var p := _priced(lot, market, day, gain, days, fed[0][1], Grading.grid(choice, Grading.yield_grade(days, sell_sex), target),
		sell_sex, true, CattleMarket.FAT)
	p.ration = "finisher"
	p.choice = choice
	return p


## Putting `gain` lb on them at `adg` a day and `cost` a lb, and selling them at
## `sell_quality` as `sell_sex`.
static func _plan(lot: Lot, market: CattleMarket, day: float, gain: float, adg: float, cost: float,
		sell_quality: float, sell_sex: String) -> Dictionary:
	return _priced(lot, market, day, gain, gain / adg, cost * gain, sell_quality, sell_sex)


## How long (`days`) and what it costs a head (`feed`, $) to put each of `gains` on one of
## `lot`'s on `ration` from `day`: Growth.project()'s, for an average one (corn at `corn` × its
## usual, as it is now).
static func _fed(lot: Lot, ration: String, day: float, gains: Array, cow: bool, corn := 1.0) -> Array:
	return Growth.project(lot.weight, "steer" if lot.sex == "bull" else lot.sex, ration, day, gains, 1.0,
		Growth.CUT if lot.sex == "bull" and not cow else 0, cow, corn)


## Putting `gain` lb on them in `days`, `feed` $ a head, and selling them at `sell_quality`
## as `sell_sex`. A feeder's death loss and vet bill go with how risky they are (Health:
## their shots, weaning, weight and how many farms they're off), less for the shots you give
## them as they come home (and what that costs); sold again, they've been weaned and had
## their shots, and bring more for it. For your `farm`, the trucking there and back and the
## barn's yardage come off too. `sell_kind`: what they sell as ("": what they are).
static func _priced(lot: Lot, market: CattleMarket, day: float, gain: float, days: float, feed: float,
		sell_quality: float, sell_sex: String, farm := false, sell_kind := "") -> Dictionary:
	var sell_day := fposmod(day + days - 1.0, 365.0) + 1.0
	var sell_weight := lot.weight + gain
	var kind := sell_kind if sell_kind != "" else lot.kind
	var sell_price := market.price(kind, sell_day, sell_quality, sell_weight, sell_sex, lot.holstein)
	var death: float = DEATH_LOSS[lot.kind]
	if lot.kind == CattleMarket.FEEDER:
		var health := Health.expected(lot.sick_risk() * Health.PROCESSED[clampi(lot.vacc, 0, 2)])
		death = health.x
		feed += health.y + Health.PROCESS
		sell_price *= Health.price(kind, mini(lot.vacc + 1, 2), true, lot.sources, sell_weight)
	var gross := sell_price * sell_weight / 100.0
	var net: float = gross * (1.0 - death) * (1.0 - COMMISSION) - CHECKOFF - feed
	if farm:
		net -= 2.0 * Farm.TRUCKING + Farm.YARDAGE  # (trucked home, and back to the barn to sell)
	var carry := lot.weight / 100.0 * (1.0 + INTEREST * days / 365.0)  # what each $/cwt you pay costs by then
	return {"ok": true, "days": int(round(days)), "sell_day": sell_day, "sell_weight": sell_weight, "sell_price": sell_price,
		"net": net, "carry": carry, "break_even": net / carry, "top": (net - PROFIT) / carry}


## What one of them makes you, bought at `price` ($/cwt), on the plan (0 without one).
static func profit(p: Dictionary, price: float) -> float:
	return p.net - price * p.carry if p.ok else 0.0


## "Dec 3"
static func date(day_of_year: float) -> String:
	var t := Time.get_unix_time_from_datetime_string("2027-01-01T12:00:00") + (int(day_of_year) - 1) * 86400
	var d := Time.get_datetime_dict_from_unix_time(t)
	return "%s %d" % [Challenge.MONTHS[int(d.month) - 1].substr(0, 3), int(d.day)]
