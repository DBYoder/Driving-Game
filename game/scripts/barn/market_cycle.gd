class_name MarketCycle
extends RefCounted
## The cattle market over the years on your farm (docs/COLLECTION_PLAN.md §4.4, item 23): the
## cattle cycle, corn and the year's news. Each week's comes off the farm's seed (and its
## weather: FarmWeather), so it's the same whenever you look, and the save needs no more.
##
## The cattle cycle: when calves are dear, herds are built up; a few years on there are too
## many cattle and prices fall till herds are sold down again, about ten years round. Late
## 2026 (the reports', the market's 1) is still on its way up: the herd's the smallest in
## decades, and heifers kept back to build it take years to make calves, so prices climb a
## while yet (a new farm's first years can be learned on), then fall. Prices wander week to
## week around it, and each week carries on from the last.
##
## Corn wanders round its usual price too. Dear corn costs your rations more (Growth) and puts
## feeder prices down: the feedlots pay less for calves they'll feed dear corn. Cheap corn,
## the other way.
##
## The news: a drought year on your farm (FarmWeather's) sells cows off from July, puts hay
## and corn up and brings calves early and light, into the next spring. Now and then the
## border's closed to Mexican feeders, a packing plant burns, or a trade deal opens exports
## (EVENTS). The farm passes the week's on to its market (CattleMarket.set_week()) and its
## news to the week's notes.

const START := "2026-12-10"  ## the weeks count from here (the reports' prices)
const YEARS := 10.0  ## the cycle's length, give or take a year
const SWING := 0.15  ## up and down this much of its middle...
const TOP := 2.0  ## ...at its top this many years after START, give or take most of a year
const KEEP := 0.97  ## of a week's wander from the cycle that carries into the next...
const WANDER := 0.008  ## ...and the week's own (a standard deviation, of the price)
const CORN := 4.3  ## $ a bushel, usually (late 2026)
const CORN_KEEP := 0.97
const CORN_WANDER := 0.03
const CORN_MOST := 2.0  ## (corn stays within this many times, or this many times under, its usual)
const CORN_FEEDERS := 0.04  ## feeder prices down this much for each $1 a bushel corn's over its usual
## A drought year, from July through the next March: × on these.
const DROUGHT := {CattleMarket.COW: 0.85, CattleMarket.BULL: 0.9, CattleMarket.BRED: 0.88, CattleMarket.FEEDER: 0.95,
	"hay": 1.35, "corn": 1.25}
const DROUGHT_NEWS := "Drought: herds are being sold down. Market cows are off, hay and corn are up, and calves are coming early and light."
## The news: [its id, the chance of it in a year, weeks it lasts, × on these, what's said].
const EVENTS := [
	["border", 0.1, 16, {CattleMarket.FEEDER: 1.08}, "The border's closed to Mexican feeder cattle: fewer calves to go round, and dearer."],
	["fire", 0.08, 8, {CattleMarket.FAT: 0.9, CattleMarket.COW: 0.95}, "A packing plant's burned: the packers are short of hooks, and fat cattle are down."],
	["trade", 0.1, 20, {CattleMarket.FAT: 1.06, CattleMarket.COW: 1.03}, "A trade deal's opened beef exports up: the packers want more cattle."],
]

var seed_value := 0
var weather: FarmWeather  ## the farm's (its drought years)
var _weeks := []  ## each week from START, as made (week())
var _wander := Vector2.ZERO  ## where the last made left the price's wander (x) and corn's (y)
var _rng := RandomNumberGenerator.new()
var _events := {}  ## year → its news: [[first week, weeks, ×, said]...]
var _cycle := Vector2.ZERO  ## this farm's cycle: its length and when it tops (years)


## The week from `date`: {"level": the whole market, × its reports'; "factors": a class → ×
## on that (the news, corn on feeders); "corn": $ a bushel; "hay": × on hay; "news": what's
## new this week; "drought": whether one's on}. Before START, START's.
func week(date: String) -> Dictionary:
	var i := maxi(index(date), 0)
	if _weeks.is_empty():
		_rng.seed = hash("market %d" % seed_value)
		_cycle = Vector2(YEARS + _rng.randf_range(-1.0, 1.0), TOP + _rng.randf_range(-0.75, 0.75))
	while _weeks.size() <= i:
		_weeks.append(_make(_weeks.size()))
	return _weeks[i]


## "$4.30 a bushel": corn at `corn` × its usual (CattleMarket.corn).
static func corn_text(corn: float) -> String:
	return "$%.2f a bushel" % (corn * CORN)


## Weeks from START to `date`.
static func index(date: String) -> int:
	var days := (Time.get_unix_time_from_datetime_string(date + "T12:00:00") - Time.get_unix_time_from_datetime_string(START + "T12:00:00")) / 86400
	return floori(days / 7.0)


## The cycle's level `years` after START, against START's.
static func cycle(years: float, length := YEARS, top := TOP) -> float:
	return 1.0 + SWING * (cos(TAU * (years - top) / length) - cos(TAU * -top / length))


func _make(i: int) -> Dictionary:
	if i > 0:
		_wander.x = KEEP * _wander.x + _rng.randfn(0.0, WANDER)
		_wander.y = clampf(CORN_KEEP * _wander.y + _rng.randfn(0.0, CORN_WANDER), -log(CORN_MOST), log(CORN_MOST))
	var date := Farm.shift(START, 7 * i)
	var level := cycle(i * 7.0 / 365.25, _cycle.x, _cycle.y) * exp(_wander.x)
	var corn := CORN * exp(_wander.y)
	var factors := {}
	var hay := 1.0
	var news: Array[String] = []
	var dry := drought_on(date)
	if dry != "":
		corn *= DROUGHT.corn
		hay = DROUGHT.hay
		for kind: String in [CattleMarket.COW, CattleMarket.BULL, CattleMarket.BRED, CattleMarket.FEEDER]:
			factors[kind] = DROUGHT[kind]
		if i == 0 or drought_on(Farm.shift(date, -7)) != dry:
			news.append(DROUGHT_NEWS)
	var year := int(date.substr(0, 4))
	for y in [year - 1, year]:
		for e: Array in events(y):
			if i >= e[0] and i < e[0] + e[1]:
				for kind: String in e[2]:
					factors[kind] = factors.get(kind, 1.0) * e[2][kind]
				if i == e[0]:
					news.append(e[3])
	factors[CattleMarket.FEEDER] = factors.get(CattleMarket.FEEDER, 1.0) * (1.0 - CORN_FEEDERS * (corn - CORN))
	return {"level": level, "factors": factors, "corn": corn, "hay": hay, "news": news, "drought": dry != ""}


## The drought year `date`'s in the grip of ("2027"; "": none): from July of a drought year
## (FarmWeather's) through the next March, if that July's after START.
func drought_on(date: String) -> String:
	if weather == null:
		return ""
	var year := int(date.substr(0, 4))
	var month := int(date.substr(5, 2))
	var y := year if month >= 7 else year - 1
	if month > 3 and month < 7:
		return ""
	var july := "%d-07-01" % y
	if july < START or weather.week(july).year != "drought":
		return ""
	return str(y)


## `year`'s news (EVENTS) as weeks from START: [[first week, weeks, ×, said]...]. None before
## START's year is out.
func events(year: int) -> Array:
	if year <= int(START.substr(0, 4)):
		return []
	if not _events.has(year):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("market news %d %d" % [seed_value, year])
		var first := index("%d-01-01" % year) + 1
		var out := []
		for e: Array in EVENTS:
			if rng.randf() < e[1]:
				out.append([first + rng.randi_range(0, 51 - int(e[2])), e[2], e[3], e[4]])
		_events[year] = out
	return _events[year]
