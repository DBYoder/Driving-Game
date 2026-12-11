class_name Lunchroom
extends RefCounted
## The Lunchroom, just outside the ring (docs/COLLECTION_PLAN.md §4.3, item 26). You step out
## to it from the ring: the rest of the part of the sale that's on sells without you, and you
## overhear what's being said over the pie.
##
## - **Ahead of the news:** on your farm's sale, a rumor of what's coming in the market
##   (MarketCycle's): the border closing, a packing plant in trouble, a trade deal (up to AHEAD
##   weeks before the news), a dry spring before a drought sells cows off in July, where corn's
##   going, and where the cattle cycle's headed over the next half year.
## - **Today's sale:** which of the regulars has filled an order (and won't bid on any more)
##   and who's still got a lot to buy, or is about spent out.
## - **The seasons:** when calves, cows and hay are cheap and dear.
## - **Small talk.**
## You hear FIRST lines sitting down, and one more for each thing you buy (sitting longer).

const FIRST := 2
const AHEAD := 3  ## weeks before the news its rumor's heard
const DRY_AHEAD := 8  ## weeks before July a drought's talked of
const CORN_AHEAD := 4  ## weeks on, corn's this much higher or lower...
const CORN_MOVE := 0.06  ## ...for talk of it
const CYCLE_AHEAD := 26  ## weeks on, the cattle cycle's this much higher or lower...
const CYCLE_MOVE := 0.04  ## ...for talk of it
const SPENT := 0.15  ## a regular with less than this of their day's money left is about spent out
const NOTHING := "Nobody's saying anything you haven't heard."
## The rumors, by MarketCycle.EVENTS' id.
const RUMORS := {
	"border": ["A trucker who hauls out of Texas", "They're talking about closing the border to Mexican feeders again. If they do, calves'll be dear."],
	"fire": ["A fella whose cousin works at a packing plant", "Says they've had a couple of fire scares there this month. If it goes, fat cattle'll take a beating."],
	"trade": ["Two feeders by the window", "Washington's close to a trade deal, they say: beef going overseas. Fat cattle'd like that."],
}
const DRY := ["Two old-timers by the window", "It's dry out west, and getting dry here. If it doesn't rain by July, there'll be cows coming to town, and hay'll be dear."]
const CORN_UP := "Corn's %s and going up, the elevator says. Feed'll cost more, and the feedlots'll pay less for calves."
const CORN_DOWN := "Corn's %s and slipping: a big crop coming, they say. Cheaper feed."
const CYCLE_UP := "Everybody's keeping heifers back to build their herds. Fewer calves to go round: they'll be dearer by summer."
const CYCLE_DOWN := "Too many cattle about, and folks are selling down. Prices'll ease off over the next half year."
## [the months it's said in, who says it, what's said].
const SEASONS := [
	[[8, 9], "At the next table", "The fall run's coming: calves'll be cheapest in October and November."],
	[[9, 10], "A fella in a seed cap", "Sell your old cows before everybody's weaned: market cows'll be cheap by November."],
	[[12, 1], "Somebody behind you in line", "Come spring, everybody'll want calves for grass. They'll be dearer by March."],
	[[2, 3, 4], "Two old-timers by the window", "Hold your old cows till May: market cows are dearest then."],
	[[6, 7], "The woman pouring coffee", "Buy your hay now, at haying. It'll be dear by March."],
]
## [the months it's said in (none: any), what's said]. "%s": the day's pie.
const SMALL_TALK := [
	[[], "They've got %s pie today. That's the only reason I came."],
	[[], "Every year I say I'll sell the cows and retire. Every year, here I am."],
	[[], "My grandson wants to show steers at the county fair. I told him he can start by cleaning the barn."],
	[[], "Pickup's got 300,000 miles on it. Same as me."],
	[[], "The dog rode along again. She likes the sale better than I do."],
	[[], "Fixed fence all weekend. The cows had it figured out by Monday."],
	[[], "Ring's busy today. Haven't seen it this full since last fall."],
	[[12, 1, 2], "Chopped ice off the waterers twice this morning. Coffee's the first warm thing I've had."],
	[[2, 3, 4], "Calving: I've seen more sunrises this month than all last year."],
	[[10, 11], "Got the last of the beans in Tuesday. Never been so glad to see a combine shut off."],
	[[6, 7, 8], "Hot enough the cattle won't leave the shade. Neither will I."],
	[[4, 5], "Mud's up to the axles out by the bunks. You'd think I'd have poured concrete by now."],
]
const WHO := ["At the next table", "Two old-timers by the window", "A trucker, over coffee", "A fella in a seed cap",
	"Somebody behind you in line"]
## [id, what it is, $]: each one bought, you sit longer and hear one more.
const MENU := [["coffee", "A cup of coffee", 1.5], ["roll", "A cinnamon roll", 3.5], ["pancakes", "Pancakes", 6.0],
	["special", "The special", 9.5], ["pie", "Pie with ice cream", 5.0]]
const SPECIALS := ["hot beef sandwich", "chicken and noodles", "meatloaf and mashed potatoes", "breaded pork tenderloin",
	"ham balls", "beef and noodles over mashed potatoes", "sloppy joes and potato salad"]
## [the months it's made in (none: any), the pie].
const PIES := [[[], "apple"], [[], "cherry"], [[], "coconut cream"], [[], "sour cream raisin"], [[5, 6], "rhubarb"],
	[[6, 7], "strawberry rhubarb"], [[10, 11, 12], "pumpkin"], [[11, 12], "pecan"]]

var lines: Array[String] = []  ## all there is to hear, in the order you'd hear it
var heard := FIRST  ## of `lines`, heard so far
var spent := 0.0  ## on what you've had
var said := ""  ## what you had last
var date := ""


## A visit on `sale`'s day, lot `index` next into the ring, with `regulars` as they are now
## (and, on your farm's sale, its market to come). `seed_`: the lines' order.
static func visit(sale: SaleDay, index: int, regulars: Array[Regular], farm: Farm, seed_: int) -> Lunchroom:
	var room := Lunchroom.new()
	room.date = sale.date
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var news: Array[String] = []
	if farm:
		news.append_array(market_talk(farm))
	news.append_array(sale_talk(sale, index, regulars))
	news.append_array(season_talk(sale.date))
	_shuffle(news, rng)
	var small := small_talk(sale.date)
	_shuffle(small, rng)
	# What matters first, then small talk, then the rest: the pie's worth having. (Small talk's
	# from whoever didn't say the last thing.)
	if not news.is_empty():
		room.lines.append(news.pop_front())
	if not small.is_empty():
		room.lines.append(room._from_someone(small.pop_front(), rng))
	room.lines.append_array(news)
	for what: String in small:
		room.lines.append(room._from_someone(what, rng))
	return room


func _from_someone(what: String, rng: RandomNumberGenerator) -> String:
	var who: String = WHO[rng.randi() % WHO.size()]
	if not lines.is_empty() and lines[-1].begins_with(who + ":"):
		who = WHO[(WHO.find(who) + 1) % WHO.size()]
	return _say(who, what)


## What you've heard so far.
func overheard() -> Array[String]:
	return lines.slice(0, mini(heard, lines.size()))


## Whether there's more to hear.
func more() -> bool:
	return heard < lines.size()


## You have `id` (of MENU): paid for, and one more line heard. Returns its price.
func order(id: String) -> float:
	for m: Array in MENU:
		if m[0] == id:
			spent += m[2]
			heard += 1
			said = "You have %s ($%.2f)." % [item_name(id).to_lower(), m[2]]
			if heard > lines.size():
				said += " " + NOTHING
			return m[2]
	return 0.0


## "Pie with ice cream: cherry", "The special: ham balls": what's on the board for `id` today.
func item_name(id: String) -> String:
	for m: Array in MENU:
		if m[0] == id:
			if id == "special":
				return "%s: %s" % [m[1], special(date)]
			if id == "pie":
				var p := pie(date)
				return "%s%s pie with ice cream" % [p.substr(0, 1).to_upper(), p.substr(1)]
			return m[1]
	return ""


## The rumors (ahead of the news), the dry spring before a drought, corn and the cattle cycle,
## on `farm`'s market.
static func market_talk(farm: Farm) -> Array[String]:
	var out: Array[String] = []
	var cycle := farm.cycle
	var i := MarketCycle.index(farm.date)
	var year := int(farm.date.substr(0, 4))
	for y in [year, year + 1]:
		for e: Array in cycle.events(y):
			var ahead: int = e[0] - i
			if ahead >= 1 and ahead <= AHEAD:
				for kind: Array in MarketCycle.EVENTS:
					if kind[4] == e[3] and RUMORS.has(kind[0]):
						out.append(_say(RUMORS[kind[0]][0], RUMORS[kind[0]][1]))
	var july := "%d-07-01" % year
	if farm.date < july and Farm.shift(farm.date, 7 * DRY_AHEAD) >= july and cycle.drought_on(Farm.shift(july, 7)) != "":
		out.append(_say(DRY[0], DRY[1]))
	var now := cycle.week(farm.date)
	var later := cycle.week(Farm.shift(farm.date, 7 * CORN_AHEAD))
	if later.corn > now.corn * (1.0 + CORN_MOVE):
		out.append(_say("A fella in a seed cap", CORN_UP % MarketCycle.corn_text(now.corn / MarketCycle.CORN)))
	elif later.corn < now.corn * (1.0 - CORN_MOVE):
		out.append(_say("A fella in a seed cap", CORN_DOWN % MarketCycle.corn_text(now.corn / MarketCycle.CORN)))
	var on := cycle.week(Farm.shift(farm.date, 7 * CYCLE_AHEAD))
	if on.level > now.level * (1.0 + CYCLE_MOVE):
		out.append(_say("At the next table", CYCLE_UP))
	elif on.level < now.level * (1.0 - CYCLE_MOVE):
		out.append(_say("At the next table", CYCLE_DOWN))
	return out


## Today's sale: the regulars' orders and money, for what's still to sell from lot `index`.
static func sale_talk(sale: SaleDay, index: int, regulars: Array[Regular]) -> Array[String]:
	var out: Array[String] = []
	var left := sale.lots.slice(index)
	var start := {}
	for r: Regular in Regular.cast(sale.special):
		start[r.name] = r.money
	for r: Regular in regulars:
		if r.style == Regular.Style.ONLINE or not left.any(func(l: Lot): return l.kind in r.kinds):
			continue
		var whose: String = {"he": "his", "she": "her"}.get(r.pronoun, "their")
		var friend := "%s's neighbor" % r.name
		if r.order > 0 and r.wanted <= 0:
			out.append(_say(friend, "%s's filled %s order: %s's done buying for the day." % [r.name, whose, r.pronoun]))
		elif r.order > 0 and r.wanted * 2 >= r.order:
			out.append(_say(friend, "%s's still got %d head to buy. %s'll go hard on what's left." % [r.name, r.wanted, r.pronoun.capitalize()]))
		elif r.money < start.get(r.name, r.money) * SPENT:
			out.append(_say(friend, "%s's about spent out for the day." % r.name))
	return out


static func season_talk(date_: String) -> Array[String]:
	var month := int(date_.substr(5, 2))
	var out: Array[String] = []
	for s: Array in SEASONS:
		if month in s[0]:
			out.append(_say(s[1], s[2]))
	return out


## What's said that isn't news (who says it: visit()).
static func small_talk(date_: String) -> Array[String]:
	var month := int(date_.substr(5, 2))
	var out: Array[String] = []
	for s: Array in SMALL_TALK:
		var months: Array = s[0]
		if months.is_empty() or month in months:
			out.append(s[1] % pie(date_) if s[1].contains("%s") else s[1])
	return out


## The day's special (Thanksgiving's: what's left of the turkey).
static func special(date_: String) -> String:
	if SaleDay.special_on(date_) == SaleDay.THANKSGIVING:
		return "turkey sandwiches"
	return SPECIALS[posmod(hash("special " + date_), SPECIALS.size())]


## The day's pie (one that's in season; Thanksgiving's, pumpkin).
static func pie(date_: String) -> String:
	if SaleDay.special_on(date_) == SaleDay.THANKSGIVING:
		return "pumpkin"
	var month := int(date_.substr(5, 2))
	var pies := PIES.filter(func(p: Array): return p[0].is_empty() or month in p[0])
	return pies[posmod(hash("pie " + date_), pies.size())][1]


static func _say(who: String, what: String) -> String:
	return "%s: \"%s\"" % [who, what]


static func _shuffle(a: Array[String], rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var swap := a[i]
		a[i] = a[j]
		a[j] = swap
