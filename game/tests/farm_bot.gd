extends RefCounted
## Plays the farm game with a simple plan, week after week, through the real sale ring (its
## regulars, the crowd, the fees) and the real weekly turn: for checking the farm's pace
## (docs/BACKLOG.md A2), not part of the game. `farm_balance.gd` runs it over plans and seeds;
## `test_farm_balance.gd` pins what it finds.
##
## The plans:
## - "idle": the starting calves kept on their ration, never sold, nothing bought
## - "start": the starting calves finished and sold, nothing bought
## - "feeders": the pens kept full, buying what the notebook says pays (at no more than its top
##   bid) and selling each pen when its plan says
## - "choosy": as "feeders", but bidding only to CHOOSY a head under the notebook's top
##
## A pen's plan is the notebook's for the first lot bought into it: its ration, how long, and
## what they sell as. For its first JOIN_DAYS it takes more lots that'd go on the same ration
## and sell about when and at about the weight it does (JOIN_SLACK, JOIN_WEIGHT), of the same
## sex, to fill it as a feeder would: mixed off more farms, they sell for a little less, but
## a pen's keep doesn't care how full it is. A pen whose weights have spread is sold sorted,
## the tops apart from the bottoms. The bot cuts the hay ground too (_cut_hay()), sells a
## load of hay at the hay sale when it's got that much it won't feed (_sell_hay()), and has the
## pastures' thistles sprayed as rosettes (_spray_thistles()), and clover frost seeded in them
## every other winter (_seed_clover()).

const PLANS := ["idle", "start", "feeders", "choosy"]
const CHOOSY := 100.0  ## $ a head more than the notebook's top leaves, for "choosy"
const START := "2026-12-10"  ## the farm's first Thursday (the game's)
const FLOOR := 0.9  ## the floor on what you sell (a share of what they're worth that week)
const SELL_EARLY := 7  ## days: a plan due to sell within this goes to this Thursday's sale
const JOIN_DAYS := 14  ## a pen takes more lots for this long after it's filled...
const JOIN_SLACK := 21  ## ...if their plan's to sell within this many days of its...
const SPRAY_FROM := 0.08  ## of a pasture in thistles: the bot has it sprayed (as rosettes)
const CLOVER_FROM := 0.3  ## of a stand of clover: under it, the bot has a pasture frost seeded
const HAY_FULL := 0.75  ## of the pens' room: full enough to judge the hay they'll eat by (_sell_hay())
const JOIN_WEIGHT := 0.06  ## ...at a weight within this share of its (an uneven lot's docked)

var farm: Farm
var plan_name := "feeders"
var screen: SaleRingScreen
var plans := {}  ## Pen -> the notebook's plan for it (the start calves: none)
var on_feed := {}  ## Pen -> days fed since it was filled
var worth: Array[float] = []  ## the farm's worth after each week (and [0]: the start)
var bought := 0  ## head bought
var sold := 0  ## head sold
var hay_sold := 0  ## bales of hay sold
var hay_screen: HaySaleScreen  ## (made when it's first wanted)
var broke := -1  ## the week the bank took it all (-1: never)
var traded := Vector2.ZERO  ## what selling (x) and buying (y) did to the farm's worth, at the sale
var trace: Array[String] = []  ## what happened, lot by lot (for looking into it)
var open_books := {}  ## pen name -> {what, head, plan ($ the plan said they'd make), made ($ so far), sold (head)}
var books: Array[Dictionary] = []  ## the pens sold out: what their plan said, and what they made


## A sale ring to play the farm's sales in, under `parent` (headless: nothing's drawn).
static func ring(parent: Node) -> SaleRingScreen:
	var screen := SaleRingScreen.new()
	screen.setup(7)
	parent.add_child(screen)
	return screen


## The week the farm's first worth `goal` (-1: never).
func first_worth(goal: float) -> int:
	for w in worth.size():
		if worth[w] >= goal:
			return w
	return -1


## Plays `plans` (all: empty) for `years` on each of `seeds` and prints the farm's worth along
## the way, a line a seed and the median for each plan (farm_balance.gd).
static func report(parent: Node, years: int, seeds: Array, plans: Array) -> void:
	if plans.is_empty():
		plans = PLANS
	var weeks := years * 52
	var marks := [13, 26, 39, 52, 78, 104, 130, 156].filter(func(w): return w <= weeks)
	var screen := ring(parent)
	print("The farm's worth ($k) by week, from %s, on %d seeds:" % [START, seeds.size()])
	var head := "  %-19s" % "week"
	for w: int in marks:
		head += " %6d" % w
	print(head)
	for plan: String in plans:
		var bots := []
		var started := Time.get_ticks_msec()
		for seed_: int in seeds:
			var bot = load("res://tests/farm_bot.gd").new(START, seed_, plan, screen)
			bot.play(weeks)
			bots.append(bot)
			var line := "  %-8s seed %-5d" % [plan, seed_]
			for w: int in marks:
				line += " %6.1f" % (bot.worth[w] / 1000.0)
			var first: int = bot.first_worth(Farm.GOALS[0])
			line += "   bought %4d, sold %4d, hay %4d%s%s" % [bot.bought, bot.sold, bot.hay_sold,
				", $100k at week %d" % first if first >= 0 else "", ", BROKE at week %d" % bot.broke if bot.broke >= 0 else ""]
			print(line)
		var median := "  %-8s median     " % plan
		for w: int in marks:
			var at: Array = bots.map(func(b): return b.worth[w])
			at.sort()
			median += " %6.1f" % (at[at.size() / 2] / 1000.0)
		print(median + "   (%.0f s)" % ((Time.get_ticks_msec() - started) / 1000.0))
	screen.queue_free()


## A farm started on `when`, `seed_` (the farm's dice), to be played on `plan_`, with the sale
## ring `screen_` (set up, in the tree).
func _init(when: String, seed_: int, plan_: String, screen_: SaleRingScreen) -> void:
	plan_name = plan_
	screen = screen_
	farm = Farm.start(when, CattleMarket.new(), seed_)
	farm.bqa = when  # (certified: the quiz passed, as a player would, so the packers buy their fat cattle)
	farm.floor_share = FLOOR
	worth.append(farm.net_worth())
	if plan_name != "idle":  # (the starting calves on the notebook's plan for them, as if just bought)
		var pen: Pen = farm.pens[0]
		var lot := Lot.new()
		lot.head = pen.head()
		lot.weight = Farm.START[1]
		lot.sex = Farm.START[2]
		lot.breed = Farm.START[3]
		lot.quality = 0.55
		lot.vacc = 1
		var p := Notebook.plan(lot, farm.market, farm.day - 7, lot.quality, Growth.FEEDING)
		var paid: float = pen.cattle[0].paid / lot.weight * 100.0
		pen.ration = String(p.ration)
		plans[pen] = p
		on_feed[pen] = 7
		_open_book(pen, p, lot, paid)


## `weeks` of it: each Thursday's sale (unless the plan's idle), then the week's feeding.
func play(weeks: int) -> void:
	for w in weeks:
		if farm.lost:
			worth.append(farm.net_worth())
			continue
		if plan_name != "idle":
			_mark_for_sale()
			_sale()
		else:
			farm.sale_over()
		if plan_name != "idle":
			_sell_hay()
		farm.hay_to_sale = false
		if plan_name != "idle":
			_cut_hay()
			_spray_thistles()
			_seed_clover()
		farm.week()
		for pen: Pen in on_feed:
			on_feed[pen] += 7
		worth.append(farm.net_worth())
		if farm.lost and broke < 0:
			broke = w + 1


## Whether a pen's weights are spread too far to sell as one even lot, and there's enough of
## them to sort into two (the tops and the bottoms) that aren't too small.
func _uneven(pen: Pen) -> bool:
	if pen.head() < 2 * Lot.SMALL:
		return false
	var low := INF
	var high := 0.0
	for a: Bovine in pen.cattle:
		low = minf(low, a.weight)
		high = maxf(high, a.weight)
	return (high - low) / pen.weight() > Lot.EVEN


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and hay_screen:
		hay_screen.free()


## Takes a load of hay or more to the hay sale, if there's that much the pens won't eat by the
## hay ground's next cutting, at the same floor as the cattle. Only with the pens most of the
## way full: what they eat then is what they'll eat (with them empty, or the cattle out on
## grass, it'd sell the winter's hay in the summer and buy it back dearer). The start plan,
## which buys no more cattle, sells what its pens won't eat. Bids on none.
func _sell_hay() -> void:
	var penned := 0
	for pen: Pen in farm.drylots():
		penned += pen.head()
	farm.hay_sell = "spare"
	var judged := plan_name == "start" or penned >= HAY_FULL * Farm.PENS * Pen.ROOM
	if not farm.hay_to_sale or not judged or farm.hay_for_sale() < Farm.HAY_LOT:
		farm.hay_sell = ""
		return
	if hay_screen == null:
		hay_screen = HaySaleScreen.new()
		hay_screen.setup()
	var bales := farm.bales()
	hay_screen.open(farm)
	while not hay_screen.finished:
		hay_screen.let_go()
	hay_screen.visible = false
	hay_sold += roundi(bales - farm.bales())
	trace.append("%s HAY %s" % [farm.date, hay_screen.result])


## Hires a pasture's thistles sprayed as rosettes, once there's enough of them to be worth
## it (SPRAY_FROM of it).
## Has clover frost seeded in the pastures whose stand's thin, at frost seeding time.
func _seed_clover() -> void:
	if not Pasture.frost_seeding(farm.day):
		return
	for p: Pen in farm.pastures():
		if (p as Pasture).clover_now() < CLOVER_FROM and farm.cash > (p as Pasture).seed_cost(true):
			farm.seed_pasture(p as Pasture)


func _spray_thistles() -> void:
	if Pasture.kill(farm.day) < Pasture.KILL_ROSETTE:
		return
	for p: Pen in farm.pastures():
		if (p as Pasture).thistles >= SPRAY_FROM:
			farm.spray_pasture(p as Pasture, true)


## Cuts the hay ground at its best (early bloom), on a week rain's not likely to catch it down,
## or once it's getting past its best whatever the forecast.
func _cut_hay() -> void:
	var f := farm.hay_field
	if f.can_cut(farm.day) and ((f.standing >= HayField.PRIME - 300.0 and farm.rain_chance < 0.3)
			or f.standing >= HayField.PRIME + 700.0):
		farm.cut_hay()


## Marks the pens whose plan's up (or the start calves, once they're finished) to sell, as
## they are.
func _mark_for_sale() -> void:
	for pen: Pen in farm.pens:
		if pen.cattle.is_empty():
			continue
		var due := false
		if plans.has(pen):
			due = on_feed.get(pen, 0) + SELL_EARLY >= int(plans[pen].days)
		else:  # (the start calves, finished)
			due = pen.finished().size() * 2 >= pen.head()
		pen.sell = ("sorted" if _uneven(pen) else "one") if due else ""


## This Thursday's sale, played through: bid on what the notebook says pays, up to its top bid.
func _sale() -> void:
	screen.open("", farm)
	var guard := 0
	while not screen.finished and guard < 400000:
		guard += 1
		var a := screen.auction
		if a.over():
			var p: Dictionary = screen.plan
			var lot := a.lot
			var target: Pen = _pen_for(lot, p) if not lot.mine() and p.get("ok", false) else null
			var had := {}  # (pen -> its cattle before)
			for pen: Pen in farm.pens:
				had[pen] = pen.cattle.duplicate()
			var margin_was := screen.sold_margin
			var cash_was := farm.cash
			var worth_was := farm.net_worth()
			screen.next_lot()  # (settles this one: bought, they're in a pen now)
			if lot.mine():
				traded.x += farm.net_worth() - worth_was
			else:
				traded.y += farm.net_worth() - worth_was
			if lot.mine() and open_books.has(lot.from):
				var book: Dictionary = open_books[lot.from]
				if a.state == Auction.State.SOLD:
					book.made += screen.sold_margin - margin_was
					book.sold += lot.head
				else:
					book.made += farm.cash - cash_was  # (the no-sale fee and the trucking)
			if lot.mine():
				if a.state == Auction.State.SOLD:
					sold += lot.head
				var worth_cwt := 0.0
				for c: Bovine in lot.cattle:
					worth_cwt += c.worth(farm.market, farm.day) / (lot.weight * lot.head) * 100.0
				trace.append("%s SELL %s %d hd %s %.0f# %s at %.2f (floor %.2f, worth %.2f, ring's %.2f) into %.0f/hd" % [farm.date, lot.from, lot.head, lot.kind,
					lot.weight, "sold" if a.state == Auction.State.SOLD else "NO SALE", a.bid, lot.floor, worth_cwt,
					farm.market.price(lot.kind, farm.day, lot.quality, lot.weight, lot.sex, lot.holstein) * lot.care_price(), lot.into() / lot.head])
			elif a.state == Auction.State.SOLD and a.high == screen.you:
				bought += lot.head
				trace.append("%s BUY %d hd %s %s %.0f# q%.2f at %.2f: plan %s %dd to %.0f# at %.2f, be %.2f top %.2f net %.0f" % [farm.date, lot.head, lot.kind, lot.sex, lot.weight, lot.quality, a.bid,
					p.get("ration", "?"), int(p.days), float(p.sell_weight), float(p.sell_price), float(p.break_even), float(p.top), float(p.net)])
				var landed := farm.pens.filter(func(pen: Pen): return pen.head() > had[pen].size())
				if target and plans.has(target):  # (into a pen that's filling)
					var n := 0
					for pen: Pen in landed:
						for cow: Bovine in pen.cattle.filter(func(c: Bovine): return not c in had[pen]):
							n += 1
							if pen != target:
								pen.cattle.erase(cow)
								target.cattle.append(cow)
					var book: Dictionary = open_books[target.name]
					book.head += n
					book.plan += Notebook.profit(p, screen.prices[screen.index - 1]) * n
				elif not landed.is_empty():
					_fill(landed[0], p)
			_close_empty()
			continue
		if plan_name in ["feeders", "choosy"] and _would_bid(a):
			screen.bid()
		a.tick(0.05)
	screen.close()
	_close_empty()


## The pens sold out (empty now): their plans done, their books closed.
func _close_empty() -> void:
	for pen: Pen in farm.pens:
		if pen.cattle.is_empty():
			plans.erase(pen)
			on_feed.erase(pen)
			if open_books.has(pen.name):
				books.append(open_books[pen.name])
				open_books.erase(pen.name)


## Whether to nod at what he's asking: a lot the notebook says pays (not bred cows: no herd),
## at or under its top bid, with an empty pen for it and the money to pay.
func _would_bid(a: Auction) -> bool:
	if a.high == screen.you or not screen._wants or a.lot.kind == CattleMarket.BRED:
		return false
	if not screen.plan.get("ok", false):
		return false
	var top := float(screen.plan.top)
	if plan_name == "choosy":
		top -= CHOOSY / float(screen.plan.carry)
	if a.ask > top or _pen_for(a.lot, screen.plan) == null:
		return false
	return screen.can_afford()


## Where a lot on plan `p` would go: a pen (or on grass, a pasture) that's filling with cattle
## like them, else an empty one (on grass: a pasture, and a pen to bring them home to first).
## Null: nowhere.
func _pen_for(lot: Lot, p: Dictionary) -> Pen:
	var grass := String(p.get("ration", "")) == "grass"
	if farm.room() < lot.head:
		return null  # (they come home to the pens first)
	for pen: Pen in (farm.pastures() if grass else farm.drylots()):
		if plans.has(pen) and _joins(pen, lot, p):
			return pen
	if grass:
		return _empty_pasture(lot.head) if _empty_pen(lot.head) else null
	return _empty_pen(lot.head)


func _joins(pen: Pen, lot: Lot, p: Dictionary) -> bool:
	var q: Dictionary = plans[pen]
	var days: int = on_feed.get(pen, 0)
	return days <= JOIN_DAYS and pen.room() >= lot.head and not pen.cattle.is_empty() \
		and String(q.get("ration", "")) == String(p.get("ration", "")) \
		and (pen.cattle[0].sex == "heifer") == (lot.sex == "heifer") \
		and absf(float(q.days) - days - float(p.days)) <= JOIN_SLACK \
		and absf(float(p.sell_weight) - float(q.sell_weight)) <= JOIN_WEIGHT * float(q.sell_weight)


func _empty_pasture(head: int) -> Pen:
	for pasture: Pen in farm.pastures():
		if pasture.cattle.is_empty() and pasture.room() >= head:
			return pasture
	return null


func _empty_pen(head: int) -> Pen:
	for pen: Pen in farm.drylots():
		if pen.cattle.is_empty() and pen.room() >= head:
			return pen
	return null


## A lot just bought into the empty `pen`, on the notebook's plan `p`: its ration (on grass,
## moved out to an empty pasture if there is one, else grown in the pen on hay and corn).
func _fill(pen: Pen, p: Dictionary) -> void:
	var lot: Lot = screen.sale.lots[screen.index - 1]  # (the lot just sold: the one before the ring's)
	var paid: float = screen.prices[screen.index - 1]
	var ration := String(p.get("ration", "grower"))
	if ration == "grass":
		var pasture := _empty_pasture(pen.head())
		if pasture:
			farm.move(pen, pasture)
			pasture.ration = "grass"
			plans[pasture] = p
			on_feed[pasture] = 0
			_open_book(pasture, p, lot, paid)
			return
		ration = "grower"
	pen.ration = ration
	plans[pen] = p
	on_feed[pen] = 0
	_open_book(pen, p, lot, paid)


func _open_book(pen: Pen, p: Dictionary, lot: Lot, paid: float) -> void:
	var head := pen.head()
	open_books[pen.name] = {"what": "%s %2d %s %s %.0f# at %.2f, %s %dd" % [farm.date, head, lot.kind, lot.sex,
		lot.weight, paid, p.get("ration", "?"), int(p.days)], "head": head,
		"plan": Notebook.profit(p, paid) * head, "made": 0.0, "sold": 0}
