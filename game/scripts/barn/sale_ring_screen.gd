class_name SaleRingScreen
extends CanvasLayer
## The sale ring, bare for now (docs/COLLECTION_PLAN.md §8, items 2–4): a lot at a time
## through the ring against the regulars (Regular) and the rest of the crowd, your notebook
## beside it (Notebook: the plan for them, your break-even and your top bid), and one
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
var plan := {}  ## your notebook's plan for the lot in the ring (Notebook.plan(), from how they look)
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
var _plan_text: Label
var _top: Label
var _over: Label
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
	var both := HBoxContainer.new()
	both.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	both.grow_horizontal = Control.GROW_DIRECTION_BOTH
	both.grow_vertical = Control.GROW_DIRECTION_BOTH
	both.add_theme_constant_override("separation", 30)
	add_child(both)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 740
	column.add_theme_constant_override("separation", 12)
	both.add_child(column)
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
	both.add_child(_notebook())
	visible = false


## The notebook, beside the ring.
func _notebook() -> Control:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.13, 0.11, 0.08)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size.x = 380
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var notes := VBoxContainer.new()
	notes.add_theme_constant_override("separation", 14)
	panel.add_child(notes)
	notes.add_child(CarSelect._label("YOUR NOTEBOOK", 20, Menu.GOLD))
	_guide = _add(notes, 17, Menu.DIM)
	_plan_text = _add(notes, 18, Color.WHITE)
	_top = _add(notes, 28, Menu.GOLD)
	_over = _add(notes, 18, Color(1.0, 0.45, 0.4))
	for label: Label in [_guide, _plan_text]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		label.custom_minimum_size.x = 340
	return panel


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
	plan = Notebook.plan(lot, market, day, lot.guess())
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
	# How it really comes out: the plan at their true quality (or, with no plan, what they're worth today).
	var truth := Notebook.plan(lot, market, day, lot.quality)
	var each := Notebook.profit(truth, auction.bid) if truth.ok else (lot.total(_worth) - lot.total(auction.bid)) / lot.head
	if auction.state == Auction.State.NO_SALE:
		pass
	elif auction.high == you:
		bought += 1
		margin += each * lot.head
		result = "Yours at %s: %s. %s %s %s a head (%s the lot)." % [_price(auction.bid), _money(lot.total(auction.bid)),
			"Fed out, they'll" if truth.ok else "They'll", "make about" if each >= 0.0 else "lose about", _money(absf(each)),
			_money(absf(each * lot.head))]
	else:
		if auction.high is Regular:
			(auction.high as Regular).bought(lot, auction.bid)
		result = "%s got them at %s. %s %s a head." % [_who_is(auction.high), _price(auction.bid),
			"On your plan they'd have made" if each >= 0.0 else "On your plan they'd have lost", _money(absf(each))]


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
	_guide.text = "This week, most cattle like these bring %s to %s." % [_price(snappedf(low, 1.0)), _price(snappedf(high, 1.0))]
	if plan.ok:
		_plan_text.text = "Feed them to %s#: %d days, back through the ring about %s.\nThey'd bring about %s then, %s a head after the feed, losses and selling.\nBreak-even today: %s" % [
			Hud._fmt(int(plan.sell_weight)), plan.days, Notebook.date(plan.sell_day), _price(plan.sell_price),
			_money(plan.net), _price(plan.break_even)]
		_top.text = "Your top:  %s" % _price(snappedf(plan.top, 0.25))
		_over.text = "He's asking over your top." if not auction.over() and auction.ask > plan.top else ""
	else:
		_plan_text.text = plan.why
		_top.text = ""
		_over.text = ""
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
