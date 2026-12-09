class_name Regular
extends Bidder
## One of the regulars in the seats (docs/COLLECTION_PLAN.md §4.3): a made-up buyer with a
## job to do. They buy some kinds of cattle and not others, have so much to spend and so
## many head to buy today, judge each lot by eye (and not perfectly), and give themselves
## away, or don't, as the price gets close to what they'll pay.

enum Style {
	STEADY,  ## slower to answer the closer it gets to their limit, and a habit when it's close
	BLUFF,  ## quick right up to their limit, then nothing: no tell at all
	GRUDGE,  ## steady, but once you've outbid them they'll go further against you
	ONLINE,  ## on the screen by the block: slow to answer (the lag), never a tell
}

const REACH := 1.02  ## what a regular reckons a lot's worth, of the market's middle: buying's their business, so they'll go a little past it (less their margin)

var name := ""
var role := ""  ## what they're there for, as the seats show it
var pronoun := "he"
var kinds: Array = []  ## the kinds of cattle they buy (CattleMarket)
var sexes: Array = ["steer", "heifer", "bull"]  ## a feeder's
var weights := Vector2(0.0, 9999.0)  ## feeders between these weights
var most_head := 999  ## lots no bigger than this
var order := 0  ## head they've come to buy today (0: no order: they buy what suits them)
var wanted := 0  ## of the order, still to buy
var money := 0.0  ## to spend today
var eye := 0.08  ## how far off their judgment of a lot runs (a standard deviation, in quality)
var margin := 0.03  ## what they need under what they reckon it's worth
var style := Style.STEADY
var habit := ""  ## what they do near their limit ("taps his pen on the rail")
var interest := 1.0  ## the chance they're after any one lot of their kind
var packer := false  ## a packer's buyer: no fat cattle off a farm without BQA (item 24)
var grudge := 0.0  ## how much further they'll go against you, once you've outbid them
var sore := false  ## you've outbid them
var bid_on_lot := false  ## they've bid on the lot in the ring
var lots_waited := 0  ## lots of their kind gone by with their order still to fill: they get keener


## The day's regulars: made up, every one. At the Thanksgiving feeder sale (`special`), Merle's
## buying for more feedlots.
static func cast(special := "") -> Array[Regular]:
	var merle := _make("Merle", 14, "order buyer, for a feedlot out west", [CattleMarket.FEEDER], Style.STEADY)
	merle.sexes = ["steer", "heifer"]
	merle.weights = Vector2(500.0, 900.0)
	merle.order = 120
	merle.money = 450000.0
	merle.eye = 0.05
	merle.margin = 0.02
	merle.habit = "taps his pen on the rail"
	if special == SaleDay.THANKSGIVING:
		merle.order = 300
		merle.money = 1200000.0
	var doug := _make("Doug", 27, "packer buyer", [CattleMarket.FAT, CattleMarket.COW, CattleMarket.BULL], Style.BLUFF)
	doug.money = 600000.0
	doug.packer = true
	doug.eye = 0.05
	doug.margin = 0.03
	var jolene := _make("Jolene", 33, "backgrounder, buys calves to grow", [CattleMarket.FEEDER], Style.GRUDGE)
	jolene.pronoun = "she"
	jolene.weights = Vector2(300.0, 650.0)
	jolene.most_head = 20
	jolene.order = 40
	jolene.money = 70000.0
	jolene.eye = 0.12
	jolene.margin = 0.0
	jolene.grudge = 0.07
	jolene.habit = "pulls her cap down"
	var amos := _make("Amos", 41, "farms north of town", [CattleMarket.BRED, CattleMarket.FEEDER], Style.STEADY)
	amos.weights = Vector2(300.0, 550.0)
	amos.most_head = 8
	amos.money = 45000.0
	amos.eye = 0.1
	amos.margin = 0.04
	amos.habit = "rubs his chin"
	var online := _make("Online", 88, "bidding on the screen", CattleMarket.KINDS.duplicate(), Style.ONLINE)
	online.pronoun = "they"
	online.money = 250000.0
	online.eye = 0.09
	online.margin = 0.01
	online.interest = 0.3
	return [merle, doug, jolene, amos, online]


static func _make(who: String, number_: int, what: String, buys: Array, how: Style) -> Regular:
	var r := Regular.new()
	r.name = who
	r.number = number_
	r.role = what
	r.kinds = buys
	r.style = how
	return r


## Whether it's their kind of lot at all (and they've still got an order to fill, if they came with one).
func wants(lot: Lot) -> bool:
	if not lot.kind in kinds or lot.head > most_head or (order > 0 and wanted <= 0):
		return false
	if packer and lot.kind == CattleMarket.FAT and not lot.bqa:  # (item 24: Grading)
		return false
	if lot.kind == CattleMarket.FEEDER:
		return lot.sex in sexes and lot.weight >= weights.x and lot.weight <= weights.y
	return true


## A new lot's in the ring: they size it up and settle on the most they'll pay (0: they're
## not after it).
func appraise(lot: Lot, market: CattleMarket, day: float, rng: RandomNumberGenerator) -> void:
	bid_on_lot = false
	limit = 0.0
	if not wants(lot) or rng.randf() > interest:
		return
	var seen := clampf(lot.quality + rng.randfn(0.0, eye), 0.0, 1.0)
	var keen := 1.0 + minf(lots_waited * 0.004, 0.04) if wanted > 0 else 1.0
	limit = market.price(lot.kind, day, seen, lot.weight, lot.sex, lot.holstein) * lot.care_price() * REACH * (1.0 - margin) * keen
	if wanted > 0:
		lots_waited += 1


## The most they'll go on this ask (against you, further once they're sore).
func most(auction: Auction) -> float:
	var m := limit
	if sore and auction.high and auction.high.you:
		m *= 1.0 + grudge
	return m * (open_share if auction.state == Auction.State.OPENING else 1.0)


func answer(auction: Auction, rng: RandomNumberGenerator) -> float:
	if auction.high == self or limit <= 0.0:
		return INF
	var m := most(auction)
	if auction.ask > m + 0.001 or auction.lot.total(auction.ask) > money:
		return INF
	var close := clampf((auction.ask / m - 0.85) / 0.15, 0.0, 1.0)
	var share := 0.0
	match style:
		Style.BLUFF:
			share = rng.randf_range(0.1, 0.25)
		Style.ONLINE:
			share = rng.randf_range(0.45, 0.8)
		_:
			share = rng.randf_range(0.12, 0.28) + 0.55 * close * close
	return minf(share, 0.92) * auction.beat()


func took(_auction: Auction) -> void:
	bid_on_lot = true


func outbid(by: Bidder) -> void:
	if by.you and grudge > 0.0:
		sore = true


## They got the lot.
func bought(lot: Lot, price: float) -> void:
	money -= lot.total(price)
	if order > 0:
		wanted = maxi(wanted - lot.head, 0)
		lots_waited = 0


## The start of a sale day: their order's all still to buy.
func start_day() -> void:
	wanted = order
	lots_waited = 0
	sore = false


## What you can see of them when they've just taken the bid.
func tell(auction: Auction) -> String:
	if style == Style.BLUFF or style == Style.ONLINE:
		return ""
	if auction.bid >= most(auction) * 0.96 and habit != "":
		return "%s %s." % [name, habit]
	if auction.took_after > 0.5 * Auction.BEAT:
		return "%s took %s time." % [name, {"he": "his", "she": "her"}.get(pronoun, "their")]
	return ""


## Where they are on the lot in the ring, as you'd see it from the seats.
func status(auction: Auction) -> String:
	if limit <= 0.0:
		return "not buying"
	if auction.high == self:
		return "has it"
	if bid_on_lot:
		return "out" if auction.ask > most(auction) + 0.001 or auction.over() else "bidding"
	return "watching"
