class_name Farm
extends RefCounted
## Your farm outside Kalona (docs/COLLECTION_PLAN.md §4.4), week by week: the pens and the
## cattle in them, each pen on its ration, and the bank. Every Thursday is sale day: what
## you buy goes in the pens, and the week between is the feeding.
##
## The pens (item 14) and selling your own (item 15): a pen marked to sell goes through
## Thursday's ring as lots, steers and heifers apart and, sorted, the heavier half apart
## from the lighter; buyers pay more for an even lot. Your floor is a share of what they're
## worth that week: if the bidding stops under it, they come home, at the barn's fee.
##
## The grass (item 17): two rented pastures (Pasture) besides the pens, which grow by the
## season. What you buy comes home to a pen (a drylot); you move cattle out to grass and back.
##
## The hay (item 18): the pens' rations eat hay from your barn (Hay: the first stack first),
## and what it's worth to them goes with what hay it is; out of it, it's bought in at the
## week's price, delivered. You make it off your hay ground (HayField), cutting when you
## choose, against the week's forecast; or buy it at Thursday's 11 AM hay sale (HaySale).
##
## Health (item 19): what you buy can come down with shipping fever in its first weeks home,
## the more so for the cheap, risky calves (Health); you can process them (vaccinate and
## deworm) as they come home. The sick are treated, some die and some turn poor doers; the
## seasons bring pinkeye and foot rot.
##
## The weather (item 20): each week's own (FarmWeather), off the farm's seed. The cold puts
## their upkeep up and the heat puts them off their feed; rain on the pens when it isn't frozen
## makes mud, and mud costs gain. The grass and the hay ground grow with the rain in the
## ground, and a cold snap's hard on calves just home. Extra straw in the pens (`bedding`) when
## it's cold or muddy keeps off some of it.
##
## Money (item 21): your own money and an operating loan from the bank (Bank), all in `cash`:
## under zero, you're on the loan, and paying interest on it. The sale's budget is what's left
## on the line; over it, the banker calls. The barn takes its commission, yardage and the
## checkoff on what it sells for you, and the cattle are trucked there and home, hired.
##
## The career (item 22): the farm's saved (FarmSave) and goes on as long as you like. What
## you're worth passes milestones (GOALS), as news; if the bank's sold you out and you still owe
## more than your line, the farm's over (`lost`).

const PENS := 4  ## drylot pens (`pens` has these first, then the pastures)
const PASTURES := [["North pasture", 40.0], ["Creek pasture", 40.0]]  ## [name, acres], rented
const THISTLES_SHOWN := 0.1  ## of a pasture in thistles: the farm's screen says so, on its grass line
const THISTLE_NOTICE := 0.3  ## of a pasture in thistles: the county weed commissioner sends a notice
const CLOVER_THIN := 0.3  ## of a stand of clover: under it, frost seeding time says so
const START_GRASS := 1400.0  ## lb an acre standing on them in December (the fall's regrowth, weathering)
const PLACES := 6  ## pens and pastures
const BARN := "Your barn"  ## where your hay's from, at the hay sale (Lot.from)
const CASH := 50000.0  ## $ of your own to start with (the bank lends on it: Bank)
const START := [32, 560.0, "steer", "Angus"]  ## the calves you start with, bought the Thursday before
const ALERT_GAIN := 1.0  ## lb a day: under this, a pen's barely gaining
const SELL := ["", "one", "sorted"]  ## how a pen goes to the sale: kept home, as they are, sorted by weight
const SELL_NAMES := {"": "Keep them", "one": "Sell as they are", "sorted": "Sell, sorted"}
const FLOORS := [0.0, 0.9, 0.95, 1.0]  ## your floor: a share of what they're worth that week (0: none)
const NO_SALE_FEE := 5.0  ## $ a head the barn charges on a lot that doesn't sell
const YARDAGE := 2.0  ## $ a head the barn charges on what it sells for you (pens, feed and water on sale day)
const TRUCKING := 5.0  ## $ a head each way, hired: the few miles between your farm and the barn
const START_HAY := [30, "grass", 0.55, 60.0]  ## the hay in the barn to start: [bales, kind, quality, $ a bale]
const DELIVERY := 15.0  ## $ a bale over the week's price, hay bought in and delivered
const HAY_LOW := 3.0  ## weeks of hay left: under this, it's news
const HAY_SELL := ["", "spare", "all"]  ## what of your hay goes to Thursday's hay sale: none, what's spare, all of it
const HAY_SELL_NAMES := {"": "None", "spare": "What they won't eat by the next cutting", "all": "All of it"}
const HAY_LOT := 36  ## bales: your hay goes to the sale in lots of up to this (a semi-load)...
const HAY_LOT_MIN := 4  ## ...and no fewer (what's left under it stays home)
const HAY_HAUL := 4.0  ## $ a bale, your hay hauled to town (and home again, if it doesn't sell)
const FIRST_CUTTING := 150  ## (day of the year) about when the hay ground's first cutting's ready, late May
const CUTTINGS_APART := 42  ## days: about how long the hay ground takes to come back for another cutting
const BEDDING := 0.2  ## $ a head a day: extra straw in the pens, in a cold or muddy week...
const BED_COLD := 20.0  ## ...colder than this (°F, the week's average)...
const BED_WARMTH := 10.0  ## ...where it's as good as this many °F warmer to them...
const MUD_DOCK := 0.15  ## ...and mud, which takes this much off their gain (half, bedded)
const GOALS := [100000.0, 250000.0, 500000.0, 1000000.0, 2000000.0]  ## what you're worth: milestones

var date := ""  ## this Thursday ("2026-12-10")
var day := 344  ## of the year
var cash := CASH  ## (under zero: on the loan)
var bank := Bank.opened(CASH)
var market: CattleMarket  ## (the prices the farm's worth at)
var pens: Array[Pen] = []  ## the drylot pens, then the pastures
var to_sale := true  ## this Thursday's sale's still to go to
var notes: Array[String] = []  ## what happened the week just fed
var floor_share := 0.0  ## your floor (FLOORS)
var report: MarketReport  ## the latest made (market_report())
var hay: Array[Hay] = []  ## the stacks in your barn, fed in order
var hay_field := HayField.new()
var rain_chance := 0.2  ## this week's forecast: the chance rain catches hay that's down
var hay_to_sale := true  ## this Thursday's hay sale's still to go to
var hay_sell := ""  ## (HAY_SELL) what of your hay goes to this Thursday's hay sale
var last_bought_in := 0.0  ## bales of hay bought in, the week just fed
var process := true  ## vaccinate and deworm what you buy, as it comes home (Health.PROCESS a head)
var died := 0  ## head you've lost
var bedding := true  ## extra straw in the pens when it's cold or muddy (BEDDING)
var weather := FarmWeather.new()
var cycle := MarketCycle.new()  ## the market over the years (item 23): the week's goes to `market`
var started := ""  ## the Thursday the farm started
var weeks := 0  ## fed since
var best_worth := CASH  ## the most you've been worth
var goal := 0  ## the next of GOALS
var lost := false  ## the bank's taken it all: the farm's over
var bqa := ""  ## the Thursday you were BQA certified ("": never): the packers buy your fat cattle (item 24: Bqa)
var sale_lot := 0  ## how far this Thursday's sale's got (the ring's next lot, plus one; 0: not started)
var hay_lot := 0  ## and the hay sale
var next_tag := 0  ## the last ear tag put in (item 25: Herd)
var haul_own := false  ## you haul what you sell yourself, a load of it, in your pickup and trailer (BACKLOG A8: Haul)...
var haul_stress := -1.0  ## ...this Thursday's haul: how hard it was on them (-1: no haul yet)...
var haul_trucked := false  ## ...and it ended in a wreck, so the trucker brought them after all
var seed_value := 0
var rng := RandomNumberGenerator.new()


## A farm starting on Thursday `when` (SaleDay.thursday_from()), with four pens, two
## pastures and a pen of calves already on feed.
static func start(when: String, market: CattleMarket, seed_ := 1) -> Farm:
	var farm := Farm.new()
	farm.market = market
	farm.seed_value = seed_
	farm.rng.seed = seed_
	farm.weather.seed_value = seed_
	farm.cycle.seed_value = seed_
	farm.cycle.weather = farm.weather
	farm.set_date(when)
	farm.started = when
	farm.hay_to_sale = SaleDay.special_on(when) != SaleDay.THANKSGIVING
	market.set_week(farm.cycle.week(when))
	for i in PENS:
		var pen := Pen.new()
		pen.name = "Pen %d" % (i + 1)
		farm.pens.append(pen)
	for p: Array in PASTURES:
		var pasture := Pasture.new(p[0], p[1])
		pasture.grass = START_GRASS
		farm.pens.append(pasture)
	var lot := Lot.new()
	lot.head = START[0]
	lot.weight = START[1]
	lot.sex = START[2]
	lot.breed = START[3]
	lot.quality = 0.55
	lot.vacc = 1
	var price := market.price(CattleMarket.FEEDER, farm.day - 7, lot.quality, lot.weight, lot.sex) * lot.care_price()
	farm.buy(lot, snappedf(price, 0.25))
	farm.hay.append(Hay.of(START_HAY[1], START_HAY[0], START_HAY[2], START_HAY[3]))
	farm.hay[0].made = true
	farm.cash -= farm._feed(farm.pens[0], farm.day - 7, farm.weather.week(shift(when, -7)))  # (a week on feed already)
	farm.rain_chance = farm.forecast()
	farm.notes = ["You've %d head of %s#-ish %s calves, bought last Thursday, on %s in %s." % [lot.head,
		Hud._fmt(int(lot.weight)), lot.breed, Growth.RATIONS[farm.pens[0].ration].name, farm.pens[0].name],
		"You started with %s of your own, and %s at the bank lent you a line of %s on it." % [SaleRingScreen._money(CASH),
		Bank.BANKER, SaleRingScreen._money(farm.bank.line)]]
	return farm


func set_date(when: String) -> void:
	date = when
	day = CattleMarket.day_of_year(when)


func head() -> int:
	var n := 0
	for pen: Pen in pens:
		n += pen.cattle.size()
	return n


## Room in the pens for cattle you buy (they come home to a drylot pen, not out to grass).
func room() -> int:
	var n := 0
	for pen: Pen in drylots():
		n += pen.room()
	return n


func drylots() -> Array[Pen]:
	return pens.filter(func(p: Pen): return not p is Pasture)


func pastures() -> Array[Pen]:
	return pens.filter(func(p: Pen): return p is Pasture)


## `from`'s cattle to `to`, as many as there's room for (a cow's calf goes with her). Returns
## how many went.
func move(from: Pen, to: Pen) -> int:
	var n := mini(from.head(), to.room())
	if from == to or n <= 0:
		return 0
	var going := from.cattle.filter(func(a: Bovine): return not a.nursing)
	going.sort_custom(func(a: Bovine, b: Bovine): return a.weight > b.weight)  # (the heavier first: they'd go in the gate first)
	for a: Bovine in going.slice(0, n):
		from.cattle.erase(a)
		to.cattle.append(a)
		if a.suckling:
			for c: Bovine in from.cattle.filter(func(c: Bovine): return c.nursing and c.dam == a.tag):
				from.cattle.erase(c)
				to.cattle.append(c)
	return n


## `lot` bought at `price` ($/cwt, or a head): paid for, trucked home, and into the pens: an empty one if
## there is one (a lot's kept to itself: cattle off different farms mixed get sick), else
## the one with the most room if they all fit, else spread over the pens with room. Returns
## the head put in (none, without room for them all).
func buy(lot: Lot, price: float) -> int:
	if lot.head > room():
		return 0
	var into: Array[Pen] = []
	var best: Pen = null
	for pen: Pen in drylots():
		if pen.room() >= lot.head and (best == null or pen.room() > best.room()):
			best = pen
	if best:
		into = [best]
	else:
		into = drylots().filter(func(p: Pen): return p.room() > 0)
	var left := lot.head
	for pen: Pen in into:
		while left > 0 and pen.room() > 0:
			var a := Bovine.from_lot(lot, price, rng)
			if a.kind == CattleMarket.BRED:  # (item 25: Herd)
				a.sex = "heifer"
				a.age = Herd.AGE.x + rng.randi() % (Herd.AGE.y - Herd.AGE.x + 1)
				a.due = Herd.due_from(date, rng)
				if pen.cattle.is_empty():  # (an empty pen: cows are wintered on hay)
					pen.ration = "hay"
			pen.cattle.append(a)
			cash -= a.paid + TRUCKING
			a.fed += TRUCKING
			bank.pay("trucking", TRUCKING)
			if process:
				a.fed += Health.PROCESS
				cash -= Health.PROCESS
				a.sick_risk *= Health.PROCESSED[clampi(a.vacc, 0, 2)]
				a.vacc = mini(a.vacc + 1, 2)
			left -= 1
	return lot.head


## The Thursday sale on `when` in your farm's part of the world (its lots are the same
## whenever you look), without your own consigned.
func sale_on(when: String, market: CattleMarket) -> SaleDay:
	return SaleDay.make(when, market, sale_seed(when))


func sale_seed(when: String) -> int:
	return Challenge._fnv("farm %d %s" % [seed_value, when])


## The latest market report: this Thursday's, once its sale's over (as it went, if you were
## there: the ring keeps it in `report`), else last Thursday's; with the next sale's early
## consignments.
func market_report(market: CattleMarket) -> MarketReport:
	var last := date if not to_sale else shift(date, -7)
	if report == null or report.date != last:
		var sale := sale_on(last, market)
		report = MarketReport.of(sale, MarketReport.sold(sale, market, sale_seed(last)))
	report.set_early(sale_on(date if to_sale else shift(date, 7), market))
	return report


## Bales of hay in the barn.
func bales() -> float:
	var n := 0.0
	for h: Hay in hay:
		n += h.bales
	return n


## Bales of hay the pens go through in a week, on their rations as they are now.
func hay_a_week() -> float:
	var lb := 0.0
	for pen: Pen in drylots():
		for a: Bovine in pen.cattle:
			lb += Growth.eats(a.weight, pen.ration) * Growth.hay_share(pen.ration) * 7.0
	return Hay.bales_for(lb)


## Weeks the hay in the barn lasts at that (INF: none's being fed).
func hay_weeks() -> float:
	var rate := hay_a_week()
	return bales() / rate if rate > 0.0 else INF


## $ a bale hay costs bought in this week: average grass hay at the week's price, delivered.
func hay_in_price() -> float:
	return market.hay("grass", day, 0.5) + DELIVERY


## Bales of hay out of the barn for `lb` of it (dry matter, eaten), the first stack first:
## [lb of it that was yours, the feed value of it all (what's short is bought in: average
## grass hay), $ a lb of it all (yours at what it cost you, what's bought in at this week's
## price, delivered)]. What's short is counted in `last_bought_in`.
func draw_hay(lb: float) -> Array:
	var want := Hay.bales_for(lb)
	var got := 0.0
	var value := 0.0
	var dollars := 0.0
	while want - got > 0.0001 and not hay.is_empty():
		var h := hay[0]
		var take := minf(h.bales, want - got)
		h.bales -= take
		got += take
		value += take * h.feed_value()
		dollars += take * h.cost
		if h.bales <= 0.0001:
			hay.pop_front()
	var short := want - got
	last_bought_in += short
	value += short * 1.0
	dollars += short * hay_in_price()
	if want <= 0.0:
		return [0.0, 1.0, Growth.HAY_IN]
	return [lb * got / want, value / want, dollars / want / (Hay.BALE * (1.0 - Hay.WASTE))]


## Cut the hay ground (if it's ready): the rain catches it at the week's forecast. The hay's
## into the barn and the custom work's paid for. Returns it (null: nothing to cut).
func cut_hay() -> Hay:
	if not hay_field.can_cut(day):
		return null
	var h := hay_field.cut(rng.randf() < rain_chance)
	if h == null:
		return null
	cash -= h.cost * h.bales
	hay.append(h)
	return h


## The thistles in `pasture` sprayed this week (Pasture.spray): `hired`, a custom rig and the
## product paid for; else flown with your own drone, the product. Returns the share of the
## pasture cleared (0: nothing to spray, in the winter, or it's been sprayed this week).
func spray_pasture(pasture: Pasture, hired := true) -> float:
	if pasture.sprayed_on == date or Pasture.kill(day) <= 0.0:
		return 0.0
	cash -= pasture.spray_cost(hired)
	return pasture.spray(day, date)


## `pasture`'s thistles spot-sprayed with your own drone (ThistleJob): `covered` of its patches
## wet, the 2,4-D landing on `over` of the pasture (its clover there hurt too), for `cost` (the
## 2,4-D, a crash's parts, any fine: paid whatever it got). Returns the share of the pasture
## cleared.
func drone_spray(pasture: Pasture, covered: float, cost: float, over := 0.0) -> float:
	cash -= cost
	if covered <= 0.0:
		return 0.0
	return pasture.spray(day, date, Pasture.kill(day) * covered, over)


## `pasture` frost seeded with clover (Pasture.frost_seed), hired done: the seed and the plane
## paid for, for all of it your drone hasn't seeded this winter. Returns the stand it added (0: it's not frost seeding time, or it's all
## been seeded this winter).
func seed_pasture(pasture: Pasture) -> float:
	if pasture.seeded_all() or not Pasture.frost_seeding(day):
		return 0.0
	var left := pasture.seed_left()  # (the rest of it, past what your drone's seeded)
	cash -= pasture.seed_cost(true) * left
	return pasture.frost_seed(date, left)


## `pasture` frost seeded with your own drone and its spreader (CloverJob): `share` more of it
## seeded (the squares in `mask`, all it's seeded this winter), for `cost` (the seed, a crash's
## parts: paid whatever it got). Returns the stand it added.
func drone_seed(pasture: Pasture, share: float, cost: float, mask: PackedByteArray) -> float:
	cash -= cost
	if share <= 0.0:
		return 0.0
	var more := pasture.frost_seed(date, share)
	pasture.seeded_mask = mask
	return more


## Hay you bought at the hay sale: `lot` (its `hay`) at `price` a bale, paid for and into the
## barn.
func buy_hay(lot: Lot, price: float) -> void:
	cash -= price * lot.head
	var h := Hay.of(lot.hay.kind, lot.head, lot.hay.quality, price)
	h.cutting = lot.hay.cutting
	h.rained = lot.hay.rained
	hay.append(h)


## The 11 AM hay sale on `when`, in your farm's part of the world; `yours`: with the hay you're
## selling on the end of it (consign_hay()).
func hay_sale_on(when: String, yours := false) -> HaySale:
	var sale := HaySale.make(when, Challenge._fnv("farm hay %d %s" % [seed_value, when]))
	sale.level = market.hay_level
	if yours:
		for lot: Lot in consign_hay():
			lot.number = sale.lots.size() + 1
			sale.lots.append(lot)
	return sale


## Bales the pens go through, on their rations as they are now, till the hay ground's cut
## again: its next cutting in the summer, next spring's first the rest of the year.
func hay_till_cutting() -> float:
	var days := CUTTINGS_APART if Pasture.growing(day) and day >= FIRST_CUTTING else posmod(FIRST_CUTTING - int(day), 365)
	return hay_a_week() * days / 7.0


## Bales of your hay marked for this Thursday's hay sale (hay_sell).
func hay_for_sale() -> float:
	match hay_sell:
		"all":
			return bales()
		"spare":
			return maxf(bales() - hay_till_cutting(), 0.0)
	return 0.0


## The lots your hay marked to sell makes (hay_for_sale()): the newest stacks first (the
## oldest are fed first), in lots of up to HAY_LOT bales, each at your floor if you've set one.
func consign_hay() -> Array[Lot]:
	var left := floorf(hay_for_sale())
	var lots: Array[Lot] = []
	for i in range(hay.size() - 1, -1, -1):
		var h := hay[i]
		var n := minf(floorf(h.bales), left)
		while n >= HAY_LOT_MIN:
			var lot := Lot.new()
			lot.kind = CattleMarket.HAY
			lot.head = int(minf(n, HAY_LOT))
			lot.weight = 1150.0
			lot.quality = h.quality
			lot.hay = Hay.of(h.kind, lot.head, h.quality, h.cost)
			lot.hay.cutting = h.cutting
			lot.hay.rained = h.rained
			lot.hay.made = h.made
			lot.stack = h
			lot.from = BARN
			if floor_share > 0.0:
				lot.floor = snappedf(floor_share * market.hay(h.kind, day, h.quality), 1.0)
			lots.append(lot)
			n -= lot.head
			left -= lot.head
		if left < HAY_LOT_MIN:
			break
	return lots


## Your hay `lot` sold at `price` a bale: out of the barn, and what it brought, less the barn's
## commission and the hauling to town, in the bank. Returns that.
func sold_hay(lot: Lot, price: float) -> float:
	var gross := price * lot.head
	var net := gross * (1.0 - HaySale.COMMISSION) - HAY_HAUL * lot.head
	bank.pay("commission", gross * HaySale.COMMISSION)
	bank.pay("trucking", HAY_HAUL * lot.head)
	if lot.stack:
		lot.stack.bales -= lot.head
		if lot.stack.bales < 0.001:
			hay.erase(lot.stack)
	cash += net
	return net


## Your hay `lot` didn't sell: home again, at the barn's fee and the hauling there and back
## (returned).
func no_sale_hay(lot: Lot) -> float:
	var fee := (HaySale.NO_SALE_FEE + 2.0 * HAY_HAUL) * lot.head
	bank.pay("no-sale", HaySale.NO_SALE_FEE * lot.head)
	bank.pay("trucking", 2.0 * HAY_HAUL * lot.head)
	cash -= fee
	return fee


## The date `days` on from `when`.
static func shift(when: String, days: int) -> String:
	return Time.get_date_string_from_unix_time(Time.get_unix_time_from_datetime_string(when + "T12:00:00") + days * 86400)


## "None: they'll sell" / "95% of what they're worth"
static func floor_name(share: float) -> String:
	if share <= 0.0:
		return "None: they'll sell"
	return "What they're worth" if share >= 1.0 else "%d%% of what they're worth" % roundi(share * 100.0)


## Head marked to sell at the next sale.
func selling() -> int:
	var n := 0
	for pen: Pen in pens:
		if pen.sell != "":
			n += pen.cattle.size()
	return n


## The lots the pens marked to sell make at Thursday's sale (`market`'s prices: their floors).
func consign(market: CattleMarket) -> Array[Lot]:
	var lots: Array[Lot] = []
	for pen: Pen in pens:
		if pen.sell == "" or pen.cattle.is_empty():
			continue
		var groups := sort_out(pen.cattle.filter(func(a: Bovine): return not a.nursing), pen.sell == "sorted")
		for i in groups.size():
			var lot := Lot.of_cattle(groups[i])
			lot.from = pen.name
			for a: Bovine in groups[i]:  # (a cow's calf goes with her: a pair)
				if a.suckling:
					lot.calves.append_array(pen.cattle.filter(func(c: Bovine): return c.nursing and c.dam == a.tag))
			if not lot.calves.is_empty():
				var calves := 0.0
				for c: Bovine in lot.calves:
					calves += c.worth(market, day)
				lot.calf_share = calves / lot.head / market.price(lot.kind, day, lot.quality, lot.weight)
			if pen.sell == "sorted" and i + 1 < groups.size() and groups[i + 1][0].sells_as() == lot.kind and groups[i + 1][0].sex == lot.sex:
				lot.cut = "bottoms"
			elif pen.sell == "sorted" and i > 0 and groups[i - 1][0].sells_as() == lot.kind and groups[i - 1][0].sex == lot.sex:
				lot.cut = "tops"
			if lot.kind == CattleMarket.FAT:
				lot.bqa = bqa_ok()
			if floor_share > 0.0:
				var worth := market.price(lot.kind, day, lot.quality, lot.weight, lot.sex, lot.holstein)
				lot.floor = snappedf(floor_share * worth, 5.0 if CattleMarket.per_head(lot.kind) else 0.25)
			lots.append(lot)
	if haul_stress >= 0.0:  # (the floors are on what they'd have been worth: the haul's yours to answer for)
		for lot: Lot in Haul.load_of(lots):
			lot.hauled = not haul_trucked
			Haul.apply(lot, haul_stress)
	return lots


## The lots the pens marked to sell that'd go in your trailer, one load (Haul.load_of()).
func haul_load(market_: CattleMarket) -> Array[Lot]:
	var keep := haul_stress
	haul_stress = -1.0
	var lots := Haul.load_of(consign(market_))
	haul_stress = keep
	return lots


## You've hauled this Thursday's load to the barn (`haul`): its lots go through the ring as the
## haul left them (consign()), and it's news.
func haul_done(haul: Haul, market_: CattleMarket) -> void:
	var load := haul_load(market_)
	var head := 0
	for lot: Lot in load:
		head += lot.head
	haul_stress = haul.stress
	haul_trucked = haul.wrecked
	notes.insert(0, haul_news(head, haul))


## What's said of a haul of `head` head: how the ride was, and what it cost them.
static func haul_news(head: int, haul: Haul) -> String:
	if haul.wrecked:
		return "Your haul ended in a wreck: the trucker brought your %d head in, shook up (%s of their weight off them)." % [head,
			_share(Haul.shrink_for(haul.stress))]
	var shrink := Haul.shrink_for(haul.stress)
	var said := "You hauled %d head to the sale yourself, a %s ride: " % [head, haul.ride()]
	if shrink <= 0.0:
		return said + "they came off fresh, and you saved the trucker's %s." % SaleRingScreen._money(TRUCKING * head)
	return said + "they shrank %s on the way in%s." % [_share(shrink), ", and bruised" if Haul.bruise_for(haul.stress) > 0.0 else ""]


static func _share(x: float) -> String:
	return "%.1f%%" % (x * 100.0)


## `cattle` sorted into lots: each kind apart (a feeder fed heavy enough's fat cattle), and
## steers apart from heifers (in the order of sale, steers first); `by_weight`, each of those
## split again, the lighter half (the bottoms) from the heavier (the tops).
static func sort_out(cattle: Array, by_weight: bool) -> Array:
	var groups := {}
	for a: Bovine in cattle:
		var kind := a.sells_as()
		var sexed := kind == CattleMarket.FEEDER or kind == CattleMarket.FAT
		var key := CattleMarket.KINDS.find(kind) * 10 + (CattleMarket.SEXES.find(a.sex) if sexed else 0)
		if not groups.has(key):
			groups[key] = []
		groups[key].append(a)
	var keys := groups.keys()
	keys.sort()
	var out := []
	for key: int in keys:
		var group: Array = groups[key]
		group.sort_custom(func(x: Bovine, y: Bovine): return x.weight < y.weight)
		if by_weight and group.size() >= 2:
			var half := floori(group.size() / 2.0)
			out.append(group.slice(0, half))
			out.append(group.slice(half))
		else:
			out.append(group)
	return out


## Your `lot` sold at `price`: out of the pens, and what it brought, less the barn's commission,
## its yardage and the checkoff, and the trucking there (unless you hauled them), in the bank.
## Returns that.
func sold(lot: Lot, price: float) -> float:
	var gross := lot.total(price)
	var net := gross * (1.0 - Notebook.COMMISSION) - selling_fees(lot.hauled) * lot.head
	bank.pay("commission", gross * Notebook.COMMISSION)
	bank.pay("yardage", YARDAGE * lot.head)
	bank.pay("checkoff", Notebook.CHECKOFF * lot.head)
	if not lot.hauled:
		bank.pay("trucking", TRUCKING * lot.head)
	for pen: Pen in pens:
		for a: Bovine in lot.cattle + lot.calves:
			pen.cattle.erase(a)
	cash += net
	return net


## Your `lot` didn't sell: home again, at the barn's fee and the trucking there and back
## (in your own trailer: just the fee). Returns what it cost.
func no_sale(lot: Lot) -> float:
	var trucking := 0.0 if lot.hauled else 2.0 * TRUCKING * lot.head
	var fee := NO_SALE_FEE * lot.head + trucking
	bank.pay("no-sale", NO_SALE_FEE * lot.head)
	if trucking > 0.0:
		bank.pay("trucking", trucking)
	cash -= fee
	return fee


## $ a head that comes off what one of yours brings besides the commission: the yardage, the
## checkoff and the trucking to the barn (none, `hauled` in your own trailer).
static func selling_fees(hauled := false) -> float:
	return YARDAGE + Notebook.CHECKOFF + (0.0 if hauled else TRUCKING)


## What `lot` at `price` costs you to get home: what you pay, the trucking, and the shots if
## you give them.
func cost_home(lot: Lot, price: float) -> float:
	return lot.total(price) + lot.head * (TRUCKING + (Health.PROCESS if process else 0.0))


## $ you can spend: your own money and what's left on the line (under zero: over it).
func spendable() -> float:
	return cash + bank.line


## What you're worth: your money (less the loan), the cattle at what they'd bring this week
## and the hay at this week's prices.
func net_worth() -> float:
	return cash + worth(market) + hay_worth()


func hay_worth() -> float:
	var total := 0.0
	for h: Hay in hay:
		total += h.bales * market.hay(h.kind, day, h.quality)
	return total


## `dollars` from off the farm (BACKLOG A11: one bank): `what` (Bank.EARNED), the `job` it was
## for, into the bank (under zero, out of it: it pays the loan down first, or goes on it), with
## a note.
func paid_in(what: String, dollars: float, job: String) -> void:
	cash += dollars
	bank.earn(what, dollars)
	var money := SaleRingScreen._money(absf(dollars))
	notes.insert(0, "%s, %s: %s" % [Bank.EARNED_NAMES.get(what, what), job,
		"%s into the bank." % money if dollars >= 0.0 else "it cost you %s." % money])


## "$12,000 in the bank" / "$8,500 on the loan"
func money_text() -> String:
	return "%s %s" % [SaleRingScreen._money(absf(cash)), "in the bank" if cash >= 0.0 else "on the loan"]


## The banker's had enough: everything with cattle in it goes to the sale, as it is, with no
## floor.
func sell_out() -> void:
	for pen: Pen in pens:
		if not pen.cattle.is_empty():
			pen.sell = "one"
	floor_share = 0.0


## The sale's over: what was marked to sell has sold, or come home. (Cattle `sale` didn't take,
## at Thanksgiving's feeder sale, stay marked for next Thursday's.)
func sale_over(sale: SaleDay = null) -> void:
	to_sale = false
	for pen: Pen in pens:
		if sale == null or not pen.cattle.any(func(a: Bovine): return not a.nursing and not sale.sells(a.sells_as())):
			pen.sell = ""


## The week to next Thursday: each pen fed on its ration, day by day, and the pastures
## grazed (and growing); the feed bill and the rent paid. What happened goes in `notes`.
func week() -> void:
	notes = []
	var bill := 0.0
	last_bought_in = 0.0
	var had := bales()
	var w := weather.week(date)
	var straw := 0.0
	var was := {}  # (each pasture's thistles, before the week)
	for p: Pen in pastures():
		was[p] = (p as Pasture).thistles
	for pen: Pen in pens:
		var health := Health.week(pen, day, rng, w)
		bill += health.vet
		died += health.died
		notes.append_array(health_news(pen, health))
		bill += _feed(pen, day, w)
		straw += pen.last_straw
		if pen is Pasture:
			var p := pen as Pasture
			var left := p.weeks_left(day + 7)
			if left < 2.0:
				notes.append("%s's running short: %s of grass left for them." % [p.name,
					"less than a week" if left < 1.0 else "about a week"])
			if p.hurt:
				notes.append("%s's overgrazed: it'll grow less next year, till it's rested." % p.name)
			notes.append_array(thistle_news(p, was[p]))
		if pen.cattle.is_empty():
			fat_news(pen)  # (none: it starts over)
			continue
		# (Just the news: how each pen's doing is on the farm screen.)
		var on := String(Growth.RATIONS[pen.ration].name).to_lower()
		if pen.last_gain <= 0.0:
			notes.append("%s's losing weight on %s (%s a day)." % [pen.name, on, _lb(pen.last_gain)])
		elif pen.last_gain < ALERT_GAIN:
			notes.append("%s's barely gaining on %s (%s a day, at $%.2f a lb)." % [pen.name, on, _lb(pen.last_gain), pen.cost_of_gain()])
		if pen.flesh() > Growth.FLESHY and pen.finished().size() < pen.cattle.size():
			notes.append("%s's getting fleshy (%.1f): feeder buyers will dock them." % [pen.name, pen.flesh()])
		notes.append_array(fat_news(pen))
	var ready := hay_field.can_cut(day)
	bill += hay_field.grow(day, FarmWeather.grass(w))
	var weather_news := weather_news(w, day)
	var interest := bank.charge(cash)
	cash -= bill + interest
	set_date(shift(date, 7))
	var market_week := cycle.week(date)
	market.set_week(market_week)
	weeks += 1
	to_sale = true
	hay_to_sale = SaleDay.special_on(date) != SaleDay.THANKSGIVING  # (no hay sale on Thanksgiving)
	sale_lot = 0
	hay_lot = 0
	haul_stress = -1.0
	haul_trucked = false
	rain_chance = forecast()
	var hay_news: Array[String] = []  # (first: the pens' news can wait)
	if last_bought_in > 0.01:
		hay_news.append("Out of hay: %d bales bought in, at %s delivered." % [Hay.count(last_bought_in),
			SaleRingScreen.price_text(hay_in_price(), CattleMarket.HAY)])
	elif had > 0.0 and hay_weeks() < HAY_LOW:
		hay_news.append("Hay's getting low: %d bales, %s at what you're feeding." % [Hay.count(bales()),
			Pasture.weeks_text(hay_weeks())])
	if hay_field.can_cut(day) and not ready:
		hay_news.append("The hay ground's ready to cut: about %d bales standing." % hay_field.bales_now())
	elif hay_field.can_cut(day) and hay_field.standing > HayField.PRIME + 1000.0:
		hay_news.append("The hay ground's getting past its best: cut it soon.")
	hay_news.append_array(Herd.week(self, w))
	hay_news.append_array(weather_news)
	hay_news.append_array(market_week.news)
	hay_news.append_array(SaleDay.announce(date))  # (item 27: the special sales)
	for i in hay_news.size():
		notes.insert(i, hay_news[i])
	notes.append_array(clover_news())
	if bill > 0.0:
		notes.append("The feed, their keep and the rent: %s%s%s." % [SaleRingScreen._money(bill),
			" (the straw, %s)" % SaleRingScreen._money(straw) if straw > 0.0 else "",
			"; interest on the loan, %s" % SaleRingScreen._money(interest) if interest >= 0.5 else ""])
	var bank_notes := bank_news()
	var worth := net_worth()
	best_worth = maxf(best_worth, worth)
	while goal < GOALS.size() and worth >= GOALS[goal]:
		goal += 1
		bank_notes.append("You're worth %s now: past %s.%s" % [SaleRingScreen._money(worth), SaleRingScreen._money(GOALS[goal - 1]),
			" Next, %s." % SaleRingScreen._money(GOALS[goal]) if goal < GOALS.size() else ""])
	for i in bank_notes.size():
		notes.insert(i, bank_notes[i])


## The thistles' news from `pasture`'s week (from `was` of it in them): past each tenth of it,
## how bad they are; and the first week they're rosettes again in the fall, if there's
## enough to spray.
func thistle_news(pasture: Pasture, was: float) -> Array[String]:
	var out: Array[String] = []
	if floori(pasture.thistles * 10.0) > floori(was * 10.0):
		out.append("The thistles are spreading in %s: about %d%% of it now. Spray them as rosettes, in the spring or the fall (Move cattle: the pastures' thistles)."
			% [pasture.name, roundi(pasture.thistles * 100.0)])
		if was < THISTLE_NOTICE and pasture.thistles >= THISTLE_NOTICE:
			out.append("The county weed commissioner's sent a notice: the thistles in %s are noxious weeds, to be sprayed or cut before they go to seed." % pasture.name)
	var d := posmod(day - Pasture.ROSETTES, 365)
	if d < 7 and pasture.thistles >= 0.08:
		out.append("The thistles in %s are rosettes again: the fall's a good time to spray them." % pasture.name)
	return out


## Frost seeding's news, the week it starts: the pastures with little clover in them could be
## frost seeded with it.
func clover_news() -> Array[String]:
	if posmod(day - Pasture.FROST_FROM, 365) >= 7:
		return []
	var thin: Array[String] = []
	for pen: Pen in pastures():
		if (pen as Pasture).clover_now() < CLOVER_THIN:
			thin.append(pen.name)
	if thin.is_empty():
		return []
	return ["It's frost seeding time: red clover broadcast on %s now, on the frozen ground, works in with the freezing and thawing and makes more grass this summer (Move cattle: the pastures)." % " and ".join(thin)]


## The bank's week: the yearly review if it's this Thursday, and whether you're over the line
## (and if you've been over it too long, the banker sends your cattle to the sale). As news, to
## come first.
func bank_news() -> Array[String]:
	var out: Array[String] = []
	if Bank.review_on(date):
		out.append(bank.review(net_worth(), date))
	var over := bank.over(cash)
	if over < 0.5:
		bank.over_weeks = 0
		return out
	bank.over_weeks = Bank.CALL_WEEKS if bank.line <= 0.0 else bank.over_weeks + 1
	if bank.calling() and head() == 0:
		lost = true
		out.append("The bank's taken it all: nothing's left to sell, and you're still %s over your line. The farm's over: start a new one off its start screen." % SaleRingScreen._money(over))
	elif bank.calling():
		sell_out()
		out.append("%s's sending everything you've got to Thursday's sale, no floor, to pay down the loan: you're %s over your line." % [
			Bank.BANKER, SaleRingScreen._money(over)])
	else:
		out.append("%s at the bank called: you're %s over your line. Nothing more bought till you're back under it: sell some cattle. %s" % [
			Bank.BANKER, SaleRingScreen._money(over), "Next week he'll send them all to the sale." if bank.over_weeks == Bank.CALL_WEEKS - 1
			else "In %d weeks he'll send them all to the sale." % (Bank.CALL_WEEKS - bank.over_weeks)])
	return out


## Fat cattle (item 24): `pen`'s first finished (sold as fat cattle, to the packers), and
## getting past it (the packers docking them), once each.
func fat_news(pen: Pen) -> Array[String]:
	var out: Array[String] = []
	var fat := pen.finished()
	if fat.is_empty():
		pen.fat_said = false
		pen.over_said = false
		return out
	var g := pen.grades()
	if not pen.fat_said:
		pen.fat_said = true
		out.append("%s's finished: %s over %s#, about %s. They sell with the fat cattle at 9, to the packers%s." % [pen.name,
			"all of them" if fat.size() == pen.cattle.size() else "%d head" % fat.size(),
			Hud._fmt(int(Grading.FAT_FROM["heifer" if fat[0].sex == "heifer" else "steer"])), Grading.describe(g.x, g.y),
			"" if bqa_ok() else ", who want you BQA certified (Feed and care)"])
	elif not pen.over_said and (g.y >= 4.0 or g.z > Grading.HEAVY):
		pen.over_said = true
		out.append("%s's past finished (%s, %s#): the packers dock them over yield grade 3 and %s#." % [pen.name,
			Grading.describe(g.x, g.y), Hud._fmt(int(g.z)), Hud._fmt(int(Grading.HEAVY))])
	return out


## Whether you're BQA certified this week (Bqa: the packers buy your fat cattle).
func bqa_ok() -> bool:
	return Bqa.current(bqa, date)


## What the week's weather `w` (from `from_day`) did, as news: a cold snap or a cold week, the
## heat, mud in the pens, and the ground drying out in the growing season.
func weather_news(w: Dictionary, from_day: int) -> Array[String]:
	var out: Array[String] = []
	var penned := drylots().filter(func(p: Pen): return not p.cattle.is_empty())
	var home := pens.any(func(p: Pen): return p.cattle.any(func(a: Bovine): return a.days <= Health.WEEKS * 7 + 7 and a.sick_risk > 0.0))
	if FarmWeather.snap(w):
		out.append("A cold snap: %d°F on average, %d° under the usual. Upkeep's up%s." % [roundi(w.temp), roundi(w.normal - w.temp),
			", and it's hard on calves just home" if home else ""])
	elif w.temp < Growth.COLD:
		out.append("A cold week (%d°F on average): upkeep's up." % roundi(w.temp))
	elif FarmWeather.hot(w):
		out.append("Hot: %d°F on average. They're off their feed." % roundi(w.temp))
	if FarmWeather.muddy(w) and not penned.is_empty():
		out.append("Mud in the pens (%.1f in of rain): they gained less%s." % [w.rain, ", even bedded" if bedding else ""])
	if Pasture.growing(from_day) and w.soil < FarmWeather.DRY:
		out.append("Dry: the grass and the hay are slowing (the ground's at %d%% of its usual moisture)." % roundi(w.soil * 100.0))
	return out


## This week's forecast: the chance rain catches hay that's down (the week's rain, as a
## forecast sees it).
func forecast() -> float:
	return HayField.forecast(day, rng, FarmWeather.wetness(weather.week(date), day))


## What the week's `health` (Health.week()) in `pen` comes to, as news.
static func health_news(pen: Pen, health: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if health.sick > 0:
		var line := "Shipping fever in %s: %d pulled and treated (%s)." % [pen.name, health.sick, SaleRingScreen._money(health.sick * Health.VET)]
		if health.died > 0:
			line += " %s died." % ("One" if health.died == 1 else str(health.died))
		if health.poor > 0:
			line += " %s never got over it: %s." % ["One" if health.poor == 1 else str(health.poor), "a poor doer" if health.poor == 1 else "poor doers"]
		out.append(line)
	elif health.died > 0:
		out.append("%s died in %s." % ["One" if health.died == 1 else "%d head" % health.died, pen.name])
	for ail: String in health.ailments:
		out.append("%s in %s: %d treated." % [ail.substr(0, 1).to_upper() + ail.substr(1), pen.name, health.ailments[ail]])
	return out


## A week of `pen` on its ration from `from_day` in weather `w` (FarmWeather.week()), a pasture
## grazed: its gain and cost kept, the cost returned. In a cold or muddy week the pens get
## extra straw (if you're bedding them).
func _feed(pen: Pen, from_day: int, w := {}) -> float:
	pen.last_straw = 0.0
	if pen is Pasture:
		return (pen as Pasture).graze(from_day, w)
	var temp: float = w.get("temp", NAN)
	var cold := temp < BED_COLD
	var mud := FarmWeather.muddy(w)
	if bedding and (cold or mud) and not pen.cattle.is_empty():
		pen.last_straw = BEDDING * 7.0 * pen.cattle.size()
		for a: Bovine in pen.cattle:
			a.fed += BEDDING * 7.0
		if cold:
			temp += BED_WARMTH
	var dock := MUD_DOCK * (0.5 if pen.last_straw > 0.0 else 1.0) if mud else 0.0
	var gained := 0.0
	var cost := 0.0
	var lb := 0.0
	for a: Bovine in pen.cattle:
		lb += Growth.eats(a.weight, pen.ration) * Growth.hay_share(pen.ration) * 7.0 * _eats(a)
	var drawn := draw_hay(lb) if lb > 0.0 else [0.0, 1.0, Growth.HAY_IN]
	var eaten := 0.0  # (lb of hay, as they ate it)
	for a: Bovine in pen.cattle:
		for d in 7:
			eaten += Growth.eats(a.weight, pen.ration) * Growth.hay_share(pen.ration) * _eats(a)
			var r := a.feed(pen.ration, from_day + d, 1.0, drawn[1], drawn[2], temp, dock, market.corn)
			gained += r[0]
			cost += r[1]
	pen.last_gain = gained / (7.0 * pen.cattle.size()) if not pen.cattle.is_empty() else 0.0
	pen.last_cost = cost + pen.last_straw
	# (The hay of your own was paid for when it was bought or made: what's in them, not the bill.)
	return cost + pen.last_straw - (eaten * drawn[2] * drawn[0] / lb if lb > 0.0 else 0.0)


## How much of the usual one eats of what's fed (item 25: a calf on its mother's milk none, a
## cow milking more).
static func _eats(a: Bovine) -> float:
	return 0.0 if a.nursing else (Herd.MILKING if a.suckling else 1.0)


## What all your cattle would bring this week, and what's in them.
func worth(market: CattleMarket) -> float:
	var total := 0.0
	for pen: Pen in pens:
		total += pen.worth(market, day)
	return total


func into() -> float:
	var total := 0.0
	for pen: Pen in pens:
		total += pen.into()
	return total


## "2.6 lb" / "−0.3 lb"
static func _lb(pounds: float) -> String:
	return ("%.1f lb" % pounds).replace("-", "−")
