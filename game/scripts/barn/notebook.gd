class_name Notebook
extends RefCounted
## Your notebook in the seats (docs/COLLECTION_PLAN.md §4.3): for the lot in the ring, what
## you'd do with them, what they'd bring when you're done, and so the most you can pay.
##
## Until there's a farm (item 14) the plans are simple ones at set costs: feeders grow on a
## backgrounding ration and go back through the ring heavier (bull calves are cut and go
## back as steers); thin cows are fed up and go back fleshier. Fat cattle and market bulls
## are the packers', and bred cows wait for a cow herd.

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


## The plan for a lot, judged at `quality` (Lot.guess(): what you can see). A Dictionary:
## ok (false: no plan, and why), days, sell_day (of the year), sell_weight, sell_price
## ($/cwt then), net (what one brings back, after the feed, losses and selling), break_even
## and top ($/cwt today).
static func plan(lot: Lot, market: CattleMarket, day: float, quality: float) -> Dictionary:
	match lot.kind:
		CattleMarket.FEEDER:
			var best := {}
			var most := clampf(HEAVIEST[lot.sex] - lot.weight, LEAST, GROW)
			var gain := LEAST
			while gain <= most + 0.1:
				var p := _plan(lot, market, day, gain, ADG[lot.sex], COST_OF_GAIN, quality,
					"steer" if lot.sex == "bull" else lot.sex)  # (a bull calf's cut, and goes back a steer)
				if best.is_empty() or p.break_even > best.break_even:
					best = p
				gain += GAIN_STEP
			return best
		CattleMarket.COW:
			if quality > COW_THIN:
				return {"ok": false, "why": "Already carrying flesh: nothing to feed onto her."}
			return _plan(lot, market, day, COW_GAIN, COW_ADG, COW_COST_OF_GAIN, minf(quality + COW_FLESH, 1.0), lot.sex)
		CattleMarket.FAT:
			return {"ok": false, "why": "Fat cattle are the packers': nothing left to grow."}
		CattleMarket.BULL:
			return {"ok": false, "why": "Market bulls go to the packers."}
	return {"ok": false, "why": "For a cow herd: that comes later."}


## Putting `gain` lb on them at `adg` a day and `cost` a lb, and selling them at
## `sell_quality` as `sell_sex`.
static func _plan(lot: Lot, market: CattleMarket, day: float, gain: float, adg: float, cost: float,
		sell_quality: float, sell_sex: String) -> Dictionary:
	var days := gain / adg
	var sell_day := fposmod(day + days - 1.0, 365.0) + 1.0
	var sell_weight := lot.weight + gain
	var sell_price := market.price(lot.kind, sell_day, sell_quality, sell_weight, sell_sex, lot.holstein)
	var gross := sell_price * sell_weight / 100.0
	var net: float = gross * (1.0 - DEATH_LOSS[lot.kind]) * (1.0 - COMMISSION) - CHECKOFF - cost * gain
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
