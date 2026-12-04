class_name SaleRingScreen
extends CanvasLayer
## The sale ring, bare for now (docs/COLLECTION_PLAN.md §8, items 2–3): a lot at a time
## through the ring against the regulars (Regular) and the rest of the crowd, and one
## button to bid. Enter / Space / A (or the BID button) nods; once they're sold it brings in
## the next lot. Esc / B goes back. The 3D ring and the chant come in later items.

signal closed

const YOU := 52  ## your buyer number
const GREEN := Color(0.45, 0.95, 0.5)

var market := CattleMarket.new()
var day := 337  ## of the year: the reports' week, for now
var auction: Auction
var you := Bidder.new()
var regulars: Array[Regular] = []  ## in the seats all day
var crowd := Bidder.new()  ## everybody else, as one bidder: never far over the middle of the market
var rng := RandomNumberGenerator.new()
var bought := 0  ## lots you've bought
var margin := 0.0  ## what they're worth, less what you paid ($)
var result := ""  ## how the last lot went
var _lot_no := 0
var _worth := 0.0  ## what the lot in the ring's really worth ($/cwt or $/head)
var _settled := true
var _high: Bidder  ## who had it when the tell was last read
var _told := ""  ## the last tell
var _lot: Label
var _looks: Label
var _board: Label
var _chant: Label
var _who: Label
var _tell: Label
var _seats: Label
var _guide: Label
var _result: Label
var _tally: Label
var _bid: Button
var _next: Button


## `seed_value` 0: a new sale every time.
func setup(seed_value := 0) -> void:
	layer = 7  # over the menus
	process_mode = Node.PROCESS_MODE_ALWAYS
	you.you = true
	you.number = YOU
	if seed_value:
		rng.seed = seed_value
	else:
		rng.randomize()
	regulars = Regular.cast()
	for r: Regular in regulars:
		r.start_day()
	var back := ColorRect.new()
	back.color = Color(0.07, 0.06, 0.05)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	column.grow_horizontal = Control.GROW_DIRECTION_BOTH
	column.grow_vertical = Control.GROW_DIRECTION_BOTH
	column.custom_minimum_size.x = 900
	column.add_theme_constant_override("separation", 12)
	add_child(column)
	column.add_child(CarSelect._label("KALONA SALES BARN  ·  THE RING", 22, Menu.GOLD))
	_lot = _add(column, 32, Color.WHITE)
	_looks = _add(column, 20, Menu.DIM)
	var board := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.0, 0.0, 0.0)
	style.border_color = Color(0.35, 0.3, 0.2)
	style.set_border_width_all(3)
	style.set_content_margin_all(14)
	board.add_theme_stylebox_override("panel", style)
	column.add_child(board)
	_board = CarSelect._label("", 40, Color(1.0, 0.55, 0.2))
	board.add_child(_board)
	_chant = _add(column, 30, Color.WHITE)
	_who = _add(column, 24, Menu.DIM)
	_tell = _add(column, 20, Color(0.95, 0.8, 0.55))
	_guide = _add(column, 18, Menu.DIM)
	_bid = _button(column, "BID", 40)
	_bid.custom_minimum_size = Vector2(280, 84)
	_bid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_bid.pressed.connect(bid)
	_result = _add(column, 22, Color.WHITE)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 40)
	column.add_child(row)
	_next = _button(row, "Next lot", 24)
	_next.pressed.connect(next_lot)
	_button(row, "Back", 24).pressed.connect(close)
	_seats = _add(column, 16, Menu.DIM)
	_tally = _add(column, 20, Menu.GOLD)
	column.add_child(CarSelect._label("Enter / Space / A: bid, then the next lot     Esc / B: back", 14, Color(0.7, 0.72, 0.75)))
	visible = false


func open() -> void:
	visible = true
	if auction == null or auction.over():
		next_lot()
	_refresh()


func close() -> void:
	visible = false
	closed.emit()


## In comes the next lot: the regulars size it up, and the crowd's there for anything.
func next_lot() -> void:
	_lot_no += 1
	var lot := Lot.random(rng, _lot_no)
	_worth = market.price(lot.kind, day, lot.quality, lot.weight, lot.sex, lot.holstein)
	var bidders: Array[Bidder] = [you]
	for r: Regular in regulars:
		r.appraise(lot, market, day, rng)
		bidders.append(r)
	crowd.number = 100 + rng.randi() % 300
	crowd.limit = _worth * rng.randf_range(0.85, 0.97)
	bidders.append(crowd)
	auction = Auction.new(lot, bidders, _worth, rng.randi())
	_settled = false
	_high = null
	_told = ""
	result = ""
	_refresh()


## The nod.
func bid() -> void:
	if auction and auction.take(you):
		_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or event.is_echo():
		return
	if event.is_action_pressed("menu_accept"):
		if auction and auction.over():
			next_lot()
		else:
			bid()
	elif event.is_action_pressed("menu_back"):
		close()
	else:
		return
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible or auction == null:
		return
	auction.tick(delta)
	if auction.over() and not _settled:
		_settle()
	_refresh()


func _settle() -> void:
	_settled = true
	var lot := auction.lot
	if auction.state == Auction.State.NO_SALE:
		result = "No sale: they go home."
	elif auction.high == you:
		bought += 1
		var gain := lot.total(_worth) - lot.total(auction.bid)
		margin += gain
		result = "Yours at %s: %s. They're worth about %s, so %s." % [_price(auction.bid), _money(lot.total(auction.bid)),
			_price(_worth), ("you made " if gain >= 0.0 else "you gave ") + _money(absf(gain))]
	else:
		if auction.high is Regular:
			(auction.high as Regular).bought(lot, auction.bid)
		result = "%s got them at %s. They were worth about %s." % [_who_is(auction.high), _price(auction.bid), _price(_worth)]


func _refresh() -> void:
	if auction == null:
		return
	var lot := auction.lot
	_lot.text = "Lot %d:  %s" % [lot.number, lot.describe()]
	_looks.text = "They look %s." % lot.looks()
	_board.text = "HEAD %d      AVG %s#      %s" % [lot.head, Hud._fmt(int(lot.weight)),
		_price(auction.bid) if auction.high else "—"]
	_chant.text = chant(auction)
	var yours := auction.high == you
	_who.text = "" if auction.high == null else ("You have it" if yours else "%s has it" % _who_is(auction.high))
	_who.add_theme_color_override("font_color", GREEN if yours else Menu.DIM)
	if auction.high != _high:
		_high = auction.high
		_told = (_high as Regular).tell(auction) if _high is Regular else ""
	_tell.text = _told
	_seats.text = "  ·  ".join(regulars.map(func(r: Regular): return "%s: %s" % [r.name, r.status(auction)]))
	var low := market.price(lot.kind, day, 0.25, lot.weight, lot.sex, lot.holstein)
	var high := market.price(lot.kind, day, 0.75, lot.weight, lot.sex, lot.holstein)
	_guide.text = "This week, most cattle like these bring %s to %s" % [_price(snappedf(low, 1.0)), _price(snappedf(high, 1.0))]
	_bid.disabled = auction.over() or yours
	_next.visible = auction.over()
	_result.text = result
	_tally.text = "Bought %d lot%s  ·  %s %s" % [bought, "" if bought == 1 else "s", "ahead" if margin >= 0.0 else "behind",
		_money(absf(margin))]


## What the auctioneer's saying (a caption, for now).
func chant(a: Auction) -> String:
	match a.state:
		Auction.State.OPENING:
			return "Who'll start 'em at %s?" % _price(a.ask)
		Auction.State.SOLD:
			return "SOLD!  %s, %s" % [_price(a.bid), "to you, buyer %d" % YOU if a.high == you else "buyer %d" % a.high.number]
		Auction.State.NO_SALE:
			return "No sale. Pass 'em out."
	match a.going:
		1:
			return "%s... going once..." % _price(a.bid)
		2:
			return "%s... going twice..." % _price(a.bid)
	return "%s bid, now %s, will ya give %s?" % [_price(a.bid), _price(a.ask), _price(a.ask)]


## "Merle (14)", "Buyer 233"
func _who_is(b: Bidder) -> String:
	return "%s (%d)" % [(b as Regular).name, b.number] if b is Regular else "Buyer %d" % b.number


## "$312.25" a hundredweight, "$2,650 a head".
func _price(p: float) -> String:
	if auction and CattleMarket.per_head(auction.lot.kind):
		return "$%s a head" % Hud._fmt(int(round(p)))
	return "$%.2f" % p


static func _money(dollars: float) -> String:
	return "$" + Hud._fmt(int(round(dollars)))


static func _add(parent: Control, size: int, color: Color) -> Label:
	var label := CarSelect._label("", size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


static func _button(parent: Control, text: String, size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	parent.add_child(b)
	return b
