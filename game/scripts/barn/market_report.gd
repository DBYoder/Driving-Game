class_name MarketReport
extends RefCounted
## The barn's weekly market report (docs/COLLECTION_PLAN.md §4.3, item 16), laid out like the
## real one (MarketData's): the receipts; the fat cattle, Holsteins, market cows and bulls in
## rows by price, with the head in each; the bred cows and pairs a head; the feeders by sex
## and weight; the top steers and heifers; and the next Thursday's early consignments. It's
## made from how a Thursday went, lot by lot: what each brought (sold()).

## The report's sections, in its order: [title, kinds, Holsteins?].
const SECTIONS := [["Fat cattle", CattleMarket.FAT, false], ["Holstein steers", CattleMarket.FAT, true],
	["Market cows", CattleMarket.COW, false], ["Bulls", CattleMarket.BULL, false],
	["Bred cows & pairs", CattleMarket.BRED, false]]
## Every section, in the report's order.
const ORDER := ["Fat cattle", "Holstein steers", "Market cows", "Bulls", "Bred cows & pairs", "Feeder steers & bulls", "Feeder heifers"]
const PER_ROW := 3  ## lots of the head-counted classes in a row of the report
const EARLY := 6  ## early consignments listed

var date := ""  ## the sale's ("2026-12-03")
var receipts := 0  ## head through the ring
## The rows by section: for the head-counted classes [head, low $, high $]; the bred cows
## [low, high] a head; the feeders ("Feeder steers & bulls", "Feeder heifers") [weight band's
## low end, low $, high $].
var rows := {}
var tops: Array[String] = []  ## "Top steers: 8 Angus steers, 455#, $452.00"
var next_date := ""  ## the next sale's
var title := ""  ## a special sale's name and the day it's on ("": a Thursday's)
var next_title := ""  ## the next sale's, if it's a special sale
var early: Array[String] = []  ## its biggest lots, consigned early


## The report on `sale`, each of its lots having brought `prices[i]` ($/cwt, or a head; 0: no
## sale).
static func of(sale: SaleDay, prices: Array) -> MarketReport:
	var report := MarketReport.new()
	report.date = sale.date
	report.title = _title(sale) if sale.special != "" else ""
	for i in sale.lots.size():
		report.receipts += sale.lots[i].head
	for section: Array in SECTIONS:
		var sold := []
		for i in sale.lots.size():
			var lot := sale.lots[i]
			if lot.kind == section[1] and lot.holstein == section[2] and prices[i] > 0.0:
				sold.append([lot, prices[i]])
		if sold.is_empty():
			continue
		sold.sort_custom(func(a: Array, b: Array): return a[1] > b[1])
		if section[1] == CattleMarket.BRED:
			report.rows[section[0]] = [[sold[-1][1], sold[0][1]]]
			continue
		var out := []
		for start in range(0, sold.size(), PER_ROW):
			var some := sold.slice(start, start + PER_ROW)
			var head := 0
			for s: Array in some:
				head += (s[0] as Lot).head
			out.append([head, some[-1][1], some[0][1]])
		report.rows[section[0]] = out
	for sexes: Array in [[["steer", "bull"], "Feeder steers & bulls", "steers"], [["heifer"], "Feeder heifers", "heifers"]]:
		var bands := {}
		var top := -1
		for i in sale.lots.size():
			var lot := sale.lots[i]
			if lot.kind != CattleMarket.FEEDER or not lot.sex in sexes[0] or prices[i] <= 0.0:
				continue
			var band := int(lot.weight / 100.0) * 100
			var span: Vector2 = bands.get(band, Vector2(INF, 0.0))
			bands[band] = Vector2(minf(span.x, prices[i]), maxf(span.y, prices[i]))
			if lot.sex == sexes[0][0] and (top < 0 or prices[i] > prices[top]):
				top = i
		if bands.is_empty():
			continue
		var keys := bands.keys()
		keys.sort()
		report.rows[sexes[1]] = keys.map(func(k: int): return [k, bands[k].x, bands[k].y])
		if top >= 0:
			report.tops.append("Top %s: %s, %s" % [sexes[2], sale.lots[top].describe(), _price(prices[top], CattleMarket.FEEDER)])
	return report


## "Day-After-Thanksgiving Feeder Sale, Friday, November 27"
static func _title(sale: SaleDay) -> String:
	return "%s, %s" % [sale.name(), sale.describe_date()]


## The sale the early consignments are for: "Thursday, December 10" / "the Day-After-...".
func early_title() -> String:
	return "the " + next_title if next_title != "" else Challenge.describe_date(next_date)


## The next sale's early consignments: its biggest lots.
func set_early(next_sale: SaleDay) -> void:
	next_date = next_sale.date
	next_title = _title(next_sale) if next_sale.special != "" else ""
	early = []
	var big := next_sale.lots.duplicate()
	big.sort_custom(func(a: Lot, b: Lot): return a.head > b.head)
	for lot: Lot in big.slice(0, EARLY):
		early.append(lot.describe())


## How `sale` goes with nobody but the regulars and the crowd bidding (as it would with you
## in the seats and not bidding: SaleRingScreen.size_up(), lot by lot): what each lot
## brought, or 0 for no sale.
static func sold(sale: SaleDay, market: CattleMarket, sale_seed: int) -> Array:
	var regulars := Regular.cast(sale.special)
	for r: Regular in regulars:
		r.start_day()
	var crowd := Bidder.new()
	var prices := []
	for i in sale.lots.size():
		var lot := sale.lots[i]
		var sized := SaleRingScreen.size_up(sale, i, market, sale_seed, regulars, crowd)
		var bidders: Array[Bidder] = []
		bidders.append_array(regulars)
		bidders.append(crowd)
		var auction := Auction.new(lot, bidders, sized[0], sized[1])
		auction.floor = lot.floor
		var steps := 0
		while not auction.over() and steps < 20000:
			auction.tick(0.1)
			steps += 1
		if auction.state == Auction.State.SOLD and auction.high is Regular:
			(auction.high as Regular).bought(lot, auction.bid)
		prices.append(auction.bid if auction.state == Auction.State.SOLD else 0.0)
	return prices


## The report as the barn prints it: a line each.
func lines() -> Array[String]:
	var out: Array[String] = ["KALONA SALES BARN MARKET REPORT", "%s  ·  Receipts: %s head" % [
		title if title != "" else Challenge.describe_date(date), Hud._fmt(receipts)]]
	for section: String in ORDER:
		if not rows.has(section):
			continue
		out.append("")
		out.append(section.to_upper())
		for row: Array in rows[section]:
			out.append("   ".join(row_text(section, row)))
	if not tops.is_empty():
		out.append("")
		out.append_array(tops)
	if not early.is_empty():
		out.append("")
		out.append("EARLY CONSIGNMENTS FOR %s" % early_title().to_upper())
		out.append_array(early)
	return out


## A row of `section`, as the report prints it: ["27 hd", "$219.00–220.00"], ["500–600#", ...],
## ["", "$2,050–3,100 a head"].
func row_text(section: String, row: Array) -> Array[String]:
	match section:
		"Bred cows & pairs":
			return ["", "$%s–%s a head" % [Hud._fmt(roundi(row[0])), Hud._fmt(roundi(row[1]))]]
		"Feeder steers & bulls", "Feeder heifers":
			return ["%d–%d#" % [row[0], row[0] + 100], _range(row[1], row[2])]
	return ["%d hd" % row[0], _range(row[1], row[2])]


## "$212.00–218.50" (or the one price)
static func _range(low: float, high: float) -> String:
	return _price(low, CattleMarket.FAT) if is_equal_approx(low, high) else "%s–%s" % [_price(low, CattleMarket.FAT), ("%.2f" % high)]


static func _price(p: float, kind: String) -> String:
	return SaleRingScreen.price_text(p, kind)
