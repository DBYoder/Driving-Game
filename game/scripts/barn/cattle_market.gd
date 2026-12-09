class_name CattleMarket
extends RefCounted
## What cattle bring at the Kalona Sales Barn on a Thursday (docs/COLLECTION_PLAN.md §4.2):
## a price for any kind of cattle, at any weight and quality, on any day of the year.
##
## The prices are the barn's own (MarketData's reports), taken back to the year's average
## by the seasons and pooled; a day's price is that times the season then. `quality` is
## where a lot falls in a week's range, 0 (the worst that sold) to 1 (the top). For the
## classes the reports count heads for (fat cattle, market cows and bulls) it's the share of
## a week's cattle that brought less, so most cattle bring about the middle and only a few
## the top or the bottom; for feeders and bred cows it's straight across the range.
##
## Dollars are per hundredweight (cwt, 100 lb), but for bred cows and pairs: per head.

const FAT := "fat"  ## fed steers and heifers, off to the packer
const BRED := "bred"  ## bred cows and cow-calf pairs
const FEEDER := "feeder"  ## calves and yearlings, off to grass or a feedlot
const BULL := "bull"  ## market bulls
const COW := "cow"  ## market (cull) cows
const KINDS := [FAT, BRED, FEEDER, BULL, COW]  ## (in the order they sell)
const HAY := "hay"  ## the 11 AM hay sale's round bales (not cattle: a lot's head is its bales), $ a bale
const HAY_REPORT_DAY := 337  ## (Dec 3: MarketData.HAY's)
const SEXES := ["steer", "heifer", "bull"]  ## (a feeder's)
const BACK_TO_FEED := 200.0  ## lb past Grading.FAT_FROM a feedlot still buys fat cattle back to feed (back_to_feed())

## The whole market against late 2026 (when the reports are from): on your farm, the cattle
## cycle's (item 23: MarketCycle, set_week()); 1 for a sale day and the daily sale.
var level := 1.0
var factors := {}  ## a class → × on it this week (the news; corn, on feeders), 1 if it's not here
var corn := 1.0  ## corn against its usual price (MarketCycle.CORN): the rations' grain goes with it (Growth.day_cost())
var hay_level := 1.0  ## hay against its usual (hay())
var drought := false  ## a drought's on: more cows at the sale, the calves lighter (SaleDay.make())

static var _quantiles := {}  ## class ("fat", "fat_holstein", "cow", "bull") -> its prices, sorted (de-seasoned)
static var _feeders := {}  ## "steer"/"heifer" -> [[weight, low, high]...] by weight (de-seasoned)
static var _bred := Vector2.ZERO  ## low, high a head (de-seasoned)


## $/cwt, or $/head for bred cows and pairs (per_head()). `day`: of the year, 1–366.
## `weight`, `sex`: a feeder's (a bull's discount is by weight); `holstein`: fat cattle's.
## A feeder heavier than the reports go, or fat cattle just past Grading.FAT_FROM, are
## bought back to feed (back_to_feed()): no cliff between the feeders and the fat cattle.
func price(kind: String, day: float, quality: float, weight := 550.0, sex := "steer", holstein := false) -> float:
	_build()
	var q := clampf(quality, 0.0, 1.0)
	var as_sex := "heifer" if sex == "heifer" else "steer"
	if kind == FEEDER and weight > _feeders[as_sex][-1][0]:
		return back_to_feed(day, q, weight, sex)
	var p := _price(kind, day, q, weight, sex, holstein)
	var fat_from: float = Grading.FAT_FROM[as_sex]
	if kind == FAT and not holstein and weight >= fat_from and weight < fat_from + BACK_TO_FEED:
		return maxf(p, back_to_feed(day, q, weight, sex))
	return p


## What a feedlot gives for one too heavy for the feeder reports, to feed it on (the reports'
## "back to feed": 935–1320#, $218–250, over the fat cattle's $200–220): from the heaviest
## feeders' price, down to the fat cattle's (the middle of them) BACK_TO_FEED past
## Grading.FAT_FROM. Lighter fat cattle bring that, if the packers give less.
func back_to_feed(day: float, quality: float, weight: float, sex := "steer") -> float:
	_build()
	var q := clampf(quality, 0.0, 1.0)
	var as_sex := "heifer" if sex == "heifer" else "steer"
	var heaviest: float = _feeders[as_sex][-1][0]
	var from := _price(FEEDER, day, q, heaviest, sex, false)
	var to := _price(FAT, day, lerpf(0.25, 0.75, q), weight, sex, false)  # (the fat cattle's ends are their worst and best finished: not these)
	var t := clampf((weight - heaviest) / (float(Grading.FAT_FROM[as_sex]) + BACK_TO_FEED - heaviest), 0.0, 1.0)
	return lerpf(from, to, t)


func _price(kind: String, day: float, q: float, weight: float, sex: String, holstein: bool) -> float:
	var base := 0.0
	match kind:
		FEEDER:
			var row := _feeder_range("heifer" if sex == "heifer" else "steer", weight)
			base = lerpf(row.x, row.y, q)
			if sex == "bull":
				base *= 1.0 - _ramp(MarketData.BULL_DISCOUNT, weight)
		BRED:
			base = lerpf(_bred.x, _bred.y, q)
		FAT, COW, BULL:
			base = _quantile("fat_holstein" if kind == FAT and holstein else kind, q)
	return base * season(kind, day, weight) * level * float(factors.get(kind, 1.0))


## The week's market (MarketCycle.week()).
func set_week(w: Dictionary) -> void:
	level = w.level
	factors = w.factors.duplicate()
	corn = w.corn / MarketCycle.CORN
	hay_level = w.hay
	drought = w.get("drought", false)


## $ a bale of hay this week (hay_price(), and how this market's moved it).
func hay(kind: String, day: float, quality: float) -> float:
	return hay_price(kind, day, quality) * hay_level


## What one animal brings, in dollars.
func value(kind: String, day: float, quality: float, weight: float, sex := "steer", holstein := false) -> float:
	var p := price(kind, day, quality, weight, sex, holstein)
	return p if per_head(kind) else p * weight / 100.0


## Sold by the head (or the bale), not by the hundredweight.
static func per_head(kind: String) -> bool:
	return kind == BRED or kind == HAY


## $ a large round bale of `kind` of hay (MarketData.HAY: "alfalfa", "grass", "stalks") at
## `quality` (0 to 1 across the week's range) on `day` of the year (the report's December
## prices, moved along the hay's season).
static func hay_price(kind: String, day: float, quality: float) -> float:
	var span: Array = MarketData.HAY[kind]
	return lerpf(span[0], span[1], clampf(quality, 0.0, 1.0)) * _season("hay", day) / _season("hay", HAY_REPORT_DAY)


## A class's price that day against its year's average (a feeder's by its weight: from a
## calf's season up to 450#, over to a yearling's from 850#).
static func season(kind: String, day: float, weight := 550.0) -> float:
	if kind == FEEDER:
		return lerpf(_season("calf", day), _season("yearling", day), clampf((weight - 450.0) / 400.0, 0.0, 1.0))
	return _season(kind, day)


## The day of the year (1–366) of a date ("2026-12-03").
static func day_of_year(date: String) -> int:
	var t := Time.get_unix_time_from_datetime_string(date + "T12:00:00")
	var jan1 := Time.get_unix_time_from_datetime_string(date.substr(0, 4) + "-01-01T12:00:00")
	return int(round((t - jan1) / 86400.0)) + 1


## The month's value at its middle, straight between the months.
static func _season(id: String, day: float) -> float:
	var months: Array = MarketData.SEASONS[id]
	var mean := 0.0
	for v: float in months:
		mean += v / months.size()
	var m := fposmod((day - 15.0) / (365.0 / 12.0), 12.0)  # 0 = mid-January
	var i := int(m)
	return lerpf(months[i], months[(i + 1) % 12], m - i) / mean


## The price `q` of the way up a class's sorted prices.
static func _quantile(id: String, q: float) -> float:
	var prices: PackedFloat32Array = _quantiles[id]
	var at := q * (prices.size() - 1)
	var i := mini(int(at), prices.size() - 2)
	return lerpf(prices[i], prices[i + 1], at - i)


## A feeder's low and high at a weight: what one brings a head straight between the weight
## bands' middles (so a heavier one always brings more), and the end bands' prices outside
## them.
static func _feeder_range(sex: String, weight: float) -> Vector2:
	var rows: Array = _feeders[sex]
	if weight <= rows[0][0]:
		return Vector2(rows[0][1], rows[0][2])
	for i in rows.size() - 1:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		if weight <= b[0]:
			var t: float = (weight - a[0]) / (b[0] - a[0])
			return Vector2(lerpf(a[1] * a[0], b[1] * b[0], t), lerpf(a[2] * a[0], b[2] * b[0], t)) / weight
	return Vector2(rows[-1][1], rows[-1][2])


## Straight between [[x, value]...] points, flat past the ends.
static func _ramp(points: Array, x: float) -> float:
	if x <= points[0][0]:
		return points[0][1]
	for i in points.size() - 1:
		if x <= points[i + 1][0]:
			return lerpf(points[i][1], points[i + 1][1], (x - points[i][0]) / (points[i + 1][0] - points[i][0]))
	return points[-1][1]


## The reports' prices, each taken back to the year's average by its day's season, pooled.
static func _build() -> void:
	if not _quantiles.is_empty():
		return
	var bred_low := 0.0
	var bred_high := 0.0
	for id: String in ["fat", "fat_holstein", "cow", "bull"]:
		var prices := PackedFloat32Array()
		for r: Dictionary in MarketData.REPORTS:
			var s := _season("fat" if id == "fat_holstein" else id, day_of_year(r.date))
			for row: Array in r[id]:
				for i in int(row[0]):  # (a row's head spread evenly over its range)
					prices.append(lerpf(row[1], row[2], (i + 0.5) / row[0]) / s)
		prices.sort()
		_quantiles[id] = prices
	for r: Dictionary in MarketData.REPORTS:
		var s := _season("bred", day_of_year(r.date))
		bred_low += r.bred[0] / s / MarketData.REPORTS.size()
		bred_high += r.bred[1] / s / MarketData.REPORTS.size()
	_bred = Vector2(bred_low, bred_high)
	for sex: String in ["steer", "heifer"]:
		_feeders[sex] = _feeder_rows(sex)


## One sex's feeder ranges by weight: the weekly reports' bands averaged, and the bands they
## don't have from the special sale, brought down to a Thursday's prices by how much more
## its bands brought than the same bands at the weekly sales; each band at least the one
## before's worth a head, plus MarketData.GAIN_FLOOR a pound.
static func _feeder_rows(sex: String) -> Array:
	var bands := {}  # band -> [low, high, reports]
	for r: Dictionary in MarketData.REPORTS:
		var day := day_of_year(r.date)
		for row: Array in r.feeders[sex]:
			var s := season(FEEDER, day, row[0] + 50.0)
			var b: Array = bands.get(row[0], [0.0, 0.0, 0])
			bands[row[0]] = [b[0] + row[1] / s, b[1] + row[2] / s, b[2] + 1]
	var special := {}
	var day := day_of_year(MarketData.SPECIAL.date)
	for row: Array in MarketData.SPECIAL.feeders[sex]:
		var s := season(FEEDER, day, row[0] + 50.0)
		special[row[0]] = [row[1] / s, row[2] / s]
	var ratio := 0.0
	var shared := 0
	for band: int in bands:
		if special.has(band):
			ratio += (bands[band][0] + bands[band][1]) / bands[band][2] / (special[band][0] + special[band][1])
			shared += 1
	ratio /= shared
	var rows := []
	for band: int in special.keys() + bands.keys():
		if rows.any(func(r): return r[0] == band + 50.0):
			continue
		if bands.has(band):
			rows.append([band + 50.0, bands[band][0] / bands[band][2], bands[band][1] / bands[band][2]])
		else:
			rows.append([band + 50.0, special[band][0] * ratio, special[band][1] * ratio])
	rows.sort_custom(func(a, b): return a[0] < b[0])
	for i in range(1, rows.size()):  # (heavier always brings more a head: MarketData.GAIN_FLOOR)
		for j in [1, 2]:
			var least: float = (rows[i - 1][j] * rows[i - 1][0] + 100.0 * MarketData.GAIN_FLOOR * (rows[i][0] - rows[i - 1][0])) / rows[i][0]
			rows[i][j] = maxf(rows[i][j], least)
	return rows
