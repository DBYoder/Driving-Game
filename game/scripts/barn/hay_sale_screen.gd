class_name HaySaleScreen
extends CanvasLayer
## The 11 AM hay sale (docs/COLLECTION_PLAN.md §4.3, item 18), for your farm: the lots come
## through one by one, the auctioneer sells each by the bale (Auction, the same as the cattle),
## and you bid on what your barn needs. What you buy goes in it (Farm.buy_hay()). The hay
## you've marked to sell comes through on the end (Farm.consign_hay()), at your floor. It's a
## smaller ring than the cattle's: just the panel, over the barn.

signal closed

const PAUSE := 1.6  ## seconds between a lot selling and the next coming in
const NUMBER := 52  ## your buyer number (the same as in the cattle ring)

var farm: Farm
var sale: HaySale
var index := -1  ## the lot in the ring
var auction: Auction
var you := Bidder.new()
var finished := false
var result := ""  ## how the last lot went (or the day)
var bales_bought := 0
var spent := 0.0
var bales_sold := 0
var took := 0.0  ## $ your hay brought, after the barn's commission and the hauling
var _settled := true
var _wait := 0.0
var _when: Label
var _lot: Label
var _worth: Label
var _chant: Label
var _who: Label
var _result: Label
var _yours: Label
var _bid: Button


func setup() -> void:
	layer = 7  # over the menus
	process_mode = Node.PROCESS_MODE_ALWAYS
	you.you = true
	you.number = NUMBER
	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.0, 0.0, 0.55)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := SaleRingScreen._panel()
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 860
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	var title := Look.heading(CarSelect._label("HAY SALE  ·  11 AM", 30))
	column.add_child(title)
	_when = SaleRingScreen._add(column, 17, Look.SOFT)
	_lot = SaleRingScreen._add(column, 26, Look.INK)
	_worth = SaleRingScreen._add(column, 17, Look.SOFT)
	_chant = SaleRingScreen._add(column, 24, Look.INK)
	_who = SaleRingScreen._add(column, 20, Look.SOFT)
	_result = SaleRingScreen._add(column, 18, Look.INK)
	_yours = SaleRingScreen._add(column, 16, Look.SOFT)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22)
	column.add_child(row)
	_bid = SaleRingScreen._button(row, "BID", 30)
	_bid.custom_minimum_size = Vector2(180, 54)
	_bid.pressed.connect(bid)
	SaleRingScreen._button(row, "Let it go", 20).pressed.connect(let_go)
	SaleRingScreen._button(row, "Back", 20).pressed.connect(close)
	column.add_child(CarSelect._label("Enter / Space / A: bid     →: let this lot go     Esc / B: back", 13, Look.KEYS))
	for label: Label in [_when, _lot, _worth, _chant, _who, _result, _yours]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.custom_minimum_size.x = 820
	visible = false


## This Thursday's hay sale, for `farm_`: the one that's on carries on (if it's still that
## Thursday).
func open(farm_: Farm) -> void:
	if sale == null or farm_ != farm or sale.date != farm_.date:
		farm = farm_
		sale = farm.hay_sale_on(farm.date, true)
		index = -1
		finished = false
		result = ""
		bales_bought = 0
		spent = 0.0
		bales_sold = 0
		took = 0.0
		next_lot()
	visible = true
	_refresh()


func close() -> void:
	visible = false
	closed.emit()


func next_lot() -> void:
	if finished:
		return
	index += 1
	farm.hay_lot = index + 1  # (the save: a hay sale left midway, read back, is over)
	if index >= sale.lots.size():
		_finish()
		return
	var bidders := sale.bidders(index)
	if not yours():
		bidders.append(you)
	auction = Auction.new(sale.lots[index], bidders, sale.worth(index), sale.auction_seed(index))
	auction.floor = sale.lots[index].floor
	_settled = false
	_wait = 0.0


## Whether you can pay for the lot at what he's asking.
func can_afford() -> bool:
	return farm.spendable() >= auction.ask * auction.lot.head


## The lot in the ring's your own hay.
func yours() -> bool:
	return index >= 0 and index < sale.lots.size() and sale.lots[index].from == Farm.BARN


func bid() -> void:
	if finished or auction == null or auction.over() or yours():
		return
	if can_afford():
		auction.take(you)
	_refresh()


## Let this lot go: it sells (or doesn't) without you, and the next comes in.
func let_go() -> void:
	if finished:
		return
	var steps := 0
	while not auction.over() and steps < 20000:
		auction.tick(0.05)
		steps += 1
	_settle()
	next_lot()
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or event.is_echo():
		return
	if event.is_action_pressed("menu_accept"):
		if finished:
			close()
		elif auction.over():
			next_lot()
		else:
			bid()
	elif event.is_action_pressed("menu_right"):
		let_go()
	elif event.is_action_pressed("menu_back"):
		close()
	else:
		return
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible or finished or auction == null:
		return
	if not auction.over():
		auction.tick(delta)
	elif not _settled:
		_settle()
	else:
		_wait += delta
		if _wait >= PAUSE:
			next_lot()
	_refresh()


func _settle() -> void:
	if _settled:
		return
	_settled = true
	var lot := auction.lot
	if yours():
		if auction.state == Auction.State.SOLD:
			var net := farm.sold_hay(lot, auction.bid)
			bales_sold += lot.head
			took += net
			result = "Your %d bales sold to buyer %d at %s: %s after the commission and the hauling." % [lot.head, auction.high.number,
				_price(auction.bid), SaleRingScreen._money(net)]
		else:
			var fee := farm.no_sale_hay(lot)
			result = ("No sale at %s: under your floor of %s. Hauled home again, %s." % [_price(auction.bid), _price(lot.floor),
				SaleRingScreen._money(fee)]) if auction.bid > 0.0 else "No sale: nobody'd start them. Hauled home again, %s." % SaleRingScreen._money(fee)
		return
	if auction.state == Auction.State.SOLD and auction.high == you:
		farm.buy_hay(lot, auction.bid)
		bales_bought += lot.head
		spent += auction.bid * lot.head
		result = "Yours: %d bales at %s (%s)." % [lot.head, _price(auction.bid), SaleRingScreen._money(auction.bid * lot.head)]
	elif auction.state == Auction.State.SOLD:
		result = "Sold to buyer %d at %s." % [auction.high.number, _price(auction.bid)]
	else:
		result = "No sale on lot %d." % lot.number


func _finish() -> void:
	finished = true
	farm.hay_to_sale = false
	farm.hay_sell = ""  # (marked for this Thursday's: what didn't sell's home again)
	var parts: Array[String] = []
	if bales_bought > 0:
		parts.append("you bought %d bales for %s" % [bales_bought, SaleRingScreen._money(spent)])
	if bales_sold > 0:
		parts.append("sold %d of yours for %s" % [bales_sold, SaleRingScreen._money(took)])
	result = ("That's the hay sale: %s." % " and ".join(parts)) if not parts.is_empty() else "That's the hay sale. You didn't buy any."


func _refresh() -> void:
	if sale == null:
		return
	_when.text = "%s  ·  %s" % [Challenge.describe_date(sale.date), "%d lots" % sale.lots.size() if finished
		else "Lot %d of %d" % [index + 1, sale.lots.size()]]
	_result.text = result
	_yours.text = "In your barn: %d bales, %s at what you're feeding.  %s to spend, with your line." % [Hay.count(farm.bales()),
		Pasture.weeks_text(farm.hay_weeks()).replace("it grows more than they eat", "none being fed"), SaleRingScreen._money(farm.spendable())]
	_bid.disabled = finished or auction.over() or auction.high == you or not can_afford() or yours()
	if finished:
		_lot.text = "The hay's all sold."
		_worth.text = ""
		_chant.text = ""
		_who.text = "Enter: back to your hay"
		return
	var lot := auction.lot
	_lot.text = "%d. %s%s" % [lot.number, lot.describe(), "  (yours)" if yours() else ""]
	_worth.text = "Worth about %s this week. It feeds %d%% as well as average grass hay, which is %s bought in and delivered." % [
		_price(sale.worth(index)), roundi(lot.hay.feed_value() * 100.0), _price(farm.hay_in_price())]
	_chant.text = call_text(auction)
	if yours() and not auction.over():
		_who.text = "Yours, out of your barn%s.%s" % [": your floor's %s" % _price(lot.floor) if lot.floor > 0.0 else "",
			("  Buyer %d has it." % auction.high.number) if auction.high else ""]
	elif auction.high == you and not auction.over():
		_who.text = "You've got it at %s: %s for the %d bales." % [_price(auction.bid), SaleRingScreen._money(auction.bid * lot.head), lot.head]
	elif auction.high and not auction.over():
		_who.text = "Buyer %d has it." % auction.high.number
	elif not auction.over() and not can_afford():
		_who.text = "More than you've got in the bank."
	else:
		_who.text = ""


## What the auctioneer's saying, in short.
func call_text(a: Auction) -> String:
	match a.state:
		Auction.State.OPENING:
			return "Who'll start 'em at %s?" % _price(a.ask)
		Auction.State.SOLD:
			return "SOLD!  %s, %s" % [_price(a.bid), "to you, buyer %d" % NUMBER if a.high == you else "buyer %d" % a.high.number]
		Auction.State.NO_SALE:
			return "No sale. Pull 'em out."
	match a.going:
		1:
			return "%s... going once..." % _price(a.bid)
		2:
			return "%s... going twice..." % _price(a.bid)
	return "%s bid, now %s, will ya give %s?" % [_price(a.bid), _price(a.ask), _price(a.ask)]


func _price(p: float) -> String:
	return SaleRingScreen.price_text(p, CattleMarket.HAY)
