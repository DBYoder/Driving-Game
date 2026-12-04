class_name SaleRingScreen
extends CanvasLayer
## A Thursday in the sale ring, bare for now (docs/COLLECTION_PLAN.md §8, items 2–5): the
## day's lots in the real order of sale (SaleDay), against the regulars (Regular) and the
## rest of the crowd, with your order to fill and your notebook beside the ring (Notebook:
## the plan for each lot, your break-even and your top bid).
##
## Lots your order's after come through live; the rest go by fast, unless you bid. Enter /
## Space / A (or BID) nods; → skips ahead to the next lot your order's after; Esc / B goes
## back. At the end of the day: how you did. The 3D ring and the chant come in later items.

signal closed

const YOU := 52  ## your buyer number
const GREEN := Color(0.45, 0.95, 0.5)
const FAST := 10.0  ## how much faster the lots you're not after go by
const PAUSE := 2.0  ## seconds between a lot selling and the next coming in (live; fast: a fifth of it)

var market := CattleMarket.new()
var sale: SaleDay
var day := 337  ## of the year (the sale's)
var index := -1  ## the lot in the ring, in the sale's lots
var auction: Auction
var you := Bidder.new()
var regulars: Array[Regular] = []  ## in the seats all day
var crowd := Bidder.new()  ## everybody else, as one bidder: never far over the middle of the market
var rng := RandomNumberGenerator.new()
var money := 0.0  ## of your order's budget, left
var filled := 0  ## head bought that your order's after
var head_bought := 0  ## all you've bought
var bought := 0  ## lots you've bought
var margin := 0.0  ## what what you've bought makes on your plans ($)
var score := 0.0  ## the day's: margin, less what your order's short
var finished := false  ## the sale's over
var result := ""  ## how the last lot went (or the day)
var plan := {}  ## your notebook's plan for the lot in the ring (Notebook.plan(), from how they look)
var watching := false  ## you've slowed this lot down (by bidding on it)
var _worth := 0.0  ## what the lot in the ring's really worth ($/cwt or $/head)
var _settled := true
var _wait := 0.0  ## since the lot sold
var _high: Bidder  ## who had it when the tell was last read
var _told := ""  ## the last tell
var _when: Label
var _lot: Label
var _looks: Label
var _board: Label
var _chant: Label
var _who: Label
var _tell: Label
var _seats: Label
var _order: Label
var _fit: Label
var _guide: Label
var _plan_text: Label
var _top: Label
var _over: Label
var _result: Label
var _bid: Button
var _next: Button
var _skip: Button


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
	column.add_theme_constant_override("separation", 10)
	both.add_child(column)
	_when = _add(column, 20, Menu.GOLD)
	_lot = _add(column, 30, Color.WHITE)
	_looks = _add(column, 20, Menu.DIM)
	var board := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.0, 0.0, 0.0)
	style.border_color = Color(0.35, 0.3, 0.2)
	style.set_border_width_all(3)
	style.set_content_margin_all(12)
	board.add_theme_stylebox_override("panel", style)
	column.add_child(board)
	_board = CarSelect._label("", 38, Color(1.0, 0.55, 0.2))
	board.add_child(_board)
	_chant = _add(column, 28, Color.WHITE)
	_who = _add(column, 22, Menu.DIM)
	_tell = _add(column, 19, Color(0.95, 0.8, 0.55))
	_bid = _button(column, "BID", 38)
	_bid.custom_minimum_size = Vector2(260, 76)
	_bid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_bid.pressed.connect(bid)
	_result = _add(column, 20, Color.WHITE)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 40)
	column.add_child(row)
	_next = _button(row, "Next lot", 22)
	_next.pressed.connect(func(): new_sale() if finished else next_lot())
	_skip = _button(row, "Skip to your next lot", 22)
	_skip.pressed.connect(skip_ahead)
	_button(row, "Back", 22).pressed.connect(close)
	_seats = _add(column, 16, Menu.DIM)
	column.add_child(CarSelect._label("Enter / Space / A: bid     →: skip to your next lot     Esc / B: back", 14, Color(0.7, 0.72, 0.75)))
	both.add_child(_notebook())
	visible = false


## The notebook, beside the ring: your order, and the plan for the lot in the ring.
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
	notes.add_theme_constant_override("separation", 12)
	panel.add_child(notes)
	notes.add_child(CarSelect._label("YOUR NOTEBOOK", 20, Menu.GOLD))
	_order = _add(notes, 17, Color.WHITE)
	notes.add_child(HSeparator.new())
	_fit = _add(notes, 18, GREEN)
	_guide = _add(notes, 16, Menu.DIM)
	_plan_text = _add(notes, 17, Color.WHITE)
	_top = _add(notes, 26, Menu.GOLD)
	_over = _add(notes, 17, Color(1.0, 0.45, 0.4))
	for label: Label in [_order, _guide, _plan_text]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		label.custom_minimum_size.x = 340
	return panel


func open() -> void:
	visible = true
	if sale == null or finished:
		new_sale()
	_refresh()


func close() -> void:
	visible = false
	closed.emit()


## This Thursday's sale (the next one from today), and a new order to fill.
func new_sale() -> void:
	sale = SaleDay.make(SaleDay.thursday_from(Challenge.today()), market, rng.randi())
	day = sale.day
	money = sale.order.budget
	filled = 0
	head_bought = 0
	bought = 0
	margin = 0.0
	score = 0.0
	finished = false
	for r: Regular in regulars:
		r.start_day()
	index = -1
	next_lot()


## In comes the next lot: the regulars size it up, and the crowd's there for anything.
func next_lot() -> void:
	if finished:
		return
	if auction and auction.over() and not _settled:
		_settle()
	index += 1
	if index >= sale.lots.size():
		_finish()
		return
	var lot := sale.lots[index]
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
	watching = false
	_settled = false
	_wait = 0.0
	_high = null
	_told = ""
	result = ""
	_refresh()


## Whether the lot in the ring goes at the auctioneer's pace (or fast: one you're not after).
func live() -> bool:
	return auction != null and (sale.fits(auction.lot) or watching or auction.high == you)


## Whether you could pay what he's asking for the whole lot.
func can_afford() -> bool:
	return auction != null and auction.lot.total(auction.ask) <= money + 0.01


## The nod (on a lot going by fast, it slows it down too).
func bid() -> void:
	if finished or auction == null or auction.over():
		return
	watching = true
	if can_afford():
		auction.take(you)
	_refresh()


## Let this lot go and the ones after it till one your order's after comes in (or the
## sale's over).
func skip_ahead() -> void:
	if finished:
		return
	while true:
		var steps := 0
		while not auction.over() and steps < 20000:
			auction.tick(0.05)
			steps += 1
		next_lot()
		if finished or sale.fits(auction.lot):
			break
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or event.is_echo():
		return
	if event.is_action_pressed("menu_accept"):
		if finished:
			new_sale()
		elif auction and auction.over():
			next_lot()
		else:
			bid()
	elif event.is_action_pressed("menu_right"):
		skip_ahead()
	elif event.is_action_pressed("menu_back"):
		close()
	else:
		return
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible or auction == null or finished:
		return
	if not auction.over():
		auction.tick(delta * (1.0 if live() else FAST))
		if auction.over():
			_settle()
	elif not _settled:
		_settle()
	else:
		_wait += delta
		if _wait >= (PAUSE if live() else PAUSE * 0.2):
			next_lot()
	_refresh()


func _settle() -> void:
	_settled = true
	var lot := auction.lot
	# How it really comes out: the plan at their true quality (or, with no plan, what they're worth today).
	var truth := Notebook.plan(lot, market, day, lot.quality)
	var each := Notebook.profit(truth, auction.bid) if truth.ok else (lot.total(_worth) - lot.total(auction.bid)) / lot.head
	if auction.state == Auction.State.NO_SALE:
		result = "No sale: they go home."
	elif auction.high == you:
		bought += 1
		head_bought += lot.head
		money -= lot.total(auction.bid)
		if sale.fits(lot):
			filled += lot.head
		margin += each * lot.head
		result = "Yours at %s: %s. %s %s %s a head (%s the lot)." % [_price(auction.bid), _money(lot.total(auction.bid)),
			"Fed out, they'll" if truth.ok else "They'll", "make about" if each >= 0.0 else "lose about", _money(absf(each)),
			_money(absf(each * lot.head))]
	else:
		if auction.high is Regular:
			(auction.high as Regular).bought(lot, auction.bid)
		result = "%s got them at %s. %s %s a head." % [_who_is(auction.high), _price(auction.bid),
			("Fed out, they'd have" if truth.ok else "They'd have") + (" made" if each >= 0.0 else " lost"), _money(absf(each))]


## The sale's over: how you did.
func _finish() -> void:
	finished = true
	var short := maxi(sale.order.head - filled, 0)
	score = margin - SaleDay.SHORT * short
	result = "That's the sale. You bought %d head, %d of the %d you came for, for %s. On your plans they'll make %s%s. Your day: %s." % [
		head_bought, mini(filled, sale.order.head), sale.order.head, _money(sale.order.budget - money), _signed(margin),
		", less %s for the %d head you're short" % [_money(SaleDay.SHORT * short), short] if short > 0 else "", _signed(score)]
	_refresh()


func _refresh() -> void:
	if auction == null:
		return
	var lot := auction.lot
	_when.text = "KALONA SALES BARN  ·  %s  ·  %s  ·  %s" % [sale.describe_date().to_upper(), sale.clock(index),
		"SALE'S OVER" if finished else sale.segment(index).to_upper()]
	_order.text = "Your order: %s.\n%d of %d bought  ·  %s of %s left\nOn your plans so far: %s" % [sale.describe_order(),
		mini(filled, sale.order.head), sale.order.head, _money(money), _money(sale.order.budget), _signed(margin)]
	_result.text = result
	_bid.disabled = finished or auction.over() or auction.high == you or not can_afford()
	_next.visible = finished or auction.over()
	_next.text = "New sale" if finished else "Next lot"
	_skip.visible = not finished
	if finished:
		for label: Label in [_lot, _looks, _chant, _who, _tell, _fit, _guide, _plan_text, _top, _over]:
			label.text = ""
		_board.text = "SALE'S OVER"
		_seats.text = ""
		return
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
	var fits := sale.fits(lot)
	_fit.text = "Your order's after these." if fits else ("Going by fast: not on your order." if not live() else "Not on your order.")
	_fit.add_theme_color_override("font_color", GREEN if fits else Menu.DIM)
	var low := market.price(lot.kind, day, 0.25, lot.weight, lot.sex, lot.holstein)
	var high := market.price(lot.kind, day, 0.75, lot.weight, lot.sex, lot.holstein)
	_guide.text = "This week, most cattle like these bring %s to %s." % [_price(snappedf(low, 1.0)), _price(snappedf(high, 1.0))]
	if plan.ok:
		_plan_text.text = "Feed them to %s#: %d days, back through the ring about %s.\nThey'd bring about %s then, %s a head after the feed, losses and selling.\nBreak-even today: %s" % [
			Hud._fmt(int(plan.sell_weight)), plan.days, Notebook.date(plan.sell_day), _price(plan.sell_price),
			_money(plan.net), _price(plan.break_even)]
		_top.text = "Your top:  %s" % _price(snappedf(plan.top, 0.25))
	else:
		_plan_text.text = plan.why
		_top.text = ""
	if auction.over():
		_over.text = ""
	elif not can_afford():
		_over.text = "He's asking more than you've got left."
	elif plan.ok and auction.ask > plan.top:
		_over.text = "He's asking over your top."
	else:
		_over.text = ""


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


## "+$1,234" / "−$560"
static func _signed(dollars: float) -> String:
	return ("+" if dollars >= 0.0 else "−") + _money(absf(dollars))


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
