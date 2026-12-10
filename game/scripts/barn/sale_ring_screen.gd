class_name SaleRingScreen
extends CanvasLayer
## A Thursday in the sale ring (docs/COLLECTION_PLAN.md §8, items 2–6): the day's lots in
## the real order of sale (SaleDay), walking into the ring (SaleRing, in 3D behind the
## panels), against the regulars (Regular) and the rest of the crowd, with your order to
## fill and your notebook beside the ring (Notebook: the plan for each lot, your break-even
## and your top bid).
##
## Lots your order's after come through live; the rest go by fast, unless you bid. Enter /
## Space / A (or BID) nods; → skips ahead to the next lot your order's after; Esc / B goes
## back. At the end of the day: how you did.
##
## Buying for your farm (item 14), the lots you could feed come through live, and so do your
## own (item 15: Farm.consign()), against the regulars and the crowd, with your floor.
##
## The daily sale (item 9) is the same for everyone that day: its order, its lots, and each
## lot's buyers' minds (seeded lot by lot, so what you did on the lots before doesn't change
## them). Played to the end, its score goes on the shared leaderboard.

signal closed
signal stepped_out  ## to the Lunchroom (item 26)

const YOU := 52  ## your buyer number
const FAST := 10.0  ## how much faster the lots you're not after go by
const PAUSE := 2.0  ## seconds between a lot selling and the next coming in (live; fast: a fifth of it)

var market := CattleMarket.new()  ## the sale's: your farm's, or a plain one (_plain)
var _plain := market
var daily := ""  ## the day of the daily sale in the ring ("": a sale of your own)
var farm: Farm  ## buying for your farm, this Thursday (null: buying for an order)
var leader_line := ""  ## where the daily sale placed on the leaderboard (or that it's on its way)
var asking_name := false  ## for the leaderboard, after a daily sale
var records_path := ""  ## where the records are kept (BarnRecords; "": none, in tests)
var best_day := false  ## the sale just over was your best yet
var sale: SaleDay
var day := 337  ## of the year (the sale's)
var index := -1  ## the lot in the ring, in the sale's lots
var auction: Auction
var you := Bidder.new()
var regulars: Array[Regular] = []  ## in the seats all day
var crowd := Bidder.new()  ## everybody else, as one bidder: never far over the middle of the market
var rng := RandomNumberGenerator.new()  ## (the auctioneer's)
var _picker := RandomNumberGenerator.new()  ## picks your own sales
var _seed := 0  ## the sale's
var _pending := {}  ## the daily sale on its way to the leaderboard
var _name_callback: JavaScriptObject  ## (the page's name box, in a browser on a phone)
var money := 0.0  ## of your order's budget, left (or your farm's: its cash and what's left on its line)
var spent := 0.0  ## on what you've bought
var _wants := false  ## the lot in the ring's one you're after: your order's, or one your farm could feed
var filled := 0  ## head bought that your order's after
var head_bought := 0  ## all you've bought
var bought := 0  ## lots you've bought
var margin := 0.0  ## what what you've bought makes on your plans ($)
var head_sold := 0  ## of your own (your farm's)
var sold_net := 0.0  ## what they brought you, after the commission and the checkoff
var sold_margin := 0.0  ## and that over what was in them
var passed := 0  ## lots of yours that didn't sell
var prices := []  ## what each lot brought (0: not through yet, or no sale): the market report's
var score := 0.0  ## the day's: margin, less what your order's short
var finished := false  ## the sale's over
var result := ""  ## how the last lot went (or the day)
var plan := {}  ## your notebook's plan for the lot in the ring (Notebook.plan(), from how they look)
var watching := false  ## you've slowed this lot down (by bidding on it)
var ring: SaleRing  ## the ring in 3D, behind the panels
var auctioneer: Chant  ## what he's saying
var voice: BarnVoice  ## his voice
var yeller: BarnVoice  ## the ringmen's
var _took: Bidder  ## who'd taken the bid when the ringmen last saw
var _worth := 0.0  ## what the lot in the ring's really worth ($/cwt or $/head)
var _settled := true
var _wait := 0.0  ## since the lot sold
var _high: Bidder  ## who had it when the tell was last read
var _told := ""  ## the last tell
var _when: Label
var _lot: Label
var _looks: Label
var _board: Label3D  ## the ring's board
var _chant: Label
var _ticker: Label  ## the chant's words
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
var _leader: Label
var _name_edit: LineEdit
var _bid: Button
var _next: Button
var _skip: Button
var _lunch: Button
var _viewport: SubViewport


## `seed_value` 0: a new sale every time.
func setup(seed_value := 0) -> void:
	layer = 7  # over the menus
	process_mode = Node.PROCESS_MODE_ALWAYS
	you.you = true
	you.number = YOU
	if seed_value:
		rng.seed = seed_value
		_picker.seed = seed_value
	else:
		rng.randomize()
		_picker.randomize()
	regulars = Regular.cast()
	auctioneer = Chant.new(rng.randi())
	voice = BarnVoice.new()
	add_child(voice)
	yeller = BarnVoice.new()
	yeller.pitch = 170.0
	add_child(yeller)
	# The ring, behind it all.
	var view := SubViewportContainer.new()
	view.stretch = true
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(view)
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.add_child(_viewport)
	ring = SaleRing.new()
	_viewport.add_child(ring)
	_board = ring.board
	# Over it: the lot at the top, the chant and the bidding at the bottom, the notebook on the right.
	var top := _panel()
	top.position = Vector2(20, 16)
	add_child(top)
	var heading := VBoxContainer.new()
	heading.custom_minimum_size.x = 780
	heading.add_theme_constant_override("separation", 4)
	top.add_child(heading)
	_when = _add(heading, 18, Look.RED)
	_lot = _add(heading, 28, Look.INK)
	_looks = _add(heading, 18, Look.SOFT)
	var bottom := _panel()
	bottom.anchor_top = 1.0
	bottom.anchor_bottom = 1.0
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.offset_left = 20
	bottom.offset_top = -16
	bottom.offset_bottom = -16
	add_child(bottom)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 780
	column.add_theme_constant_override("separation", 6)
	bottom.add_child(column)
	_ticker = _add(column, 24, Look.INK)
	_chant = _add(column, 19, Look.SOFT)
	_who = _add(column, 20, Look.SOFT)
	_tell = _add(column, 18, Look.BROWN)
	_result = _add(column, 18, Look.INK)
	_leader = _add(column, 20, Look.RED)
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Your name for the leaderboard, then Enter"
	_name_edit.max_length = Leaderboard.NAME_LENGTH
	_name_edit.add_theme_font_size_override("font_size", 20)
	_name_edit.visible = false
	# (Deferred: Enter in the box mustn't fall through to the ring and start the sale again.)
	_name_edit.text_submitted.connect(name_entered, CONNECT_DEFERRED)
	column.add_child(_name_edit)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22)
	column.add_child(row)
	_bid = _button(row, "BID", 32)
	_bid.custom_minimum_size = Vector2(200, 58)
	_bid.pressed.connect(bid)
	_next = _button(row, "Next lot", 20)
	_next.pressed.connect(func(): _again() if finished else next_lot())
	_skip = _button(row, "Skip to your next lot", 20)
	_skip.pressed.connect(skip_ahead)
	_lunch = _button(row, "Lunchroom", 20)
	_lunch.pressed.connect(step_out)
	_button(row, "Back", 20).pressed.connect(close)
	_seats = _add(column, 15, Look.SOFT)
	add_child(_notebook())
	visible = false
	visibility_changed.connect(_shown)
	Leaderboard.sale_posted.connect(_on_sale_posted)


## Shown, the ring's drawn instead of the world behind it (which can't be seen anyway);
## hidden (however it's hidden: Menus.close_all() too), the other way round.
func _shown() -> void:
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if visible else SubViewport.UPDATE_DISABLED
	if is_inside_tree():
		_viewport.msaa_3d = get_viewport().msaa_3d
		get_viewport().disable_3d = visible


## A panel over the ring, on paper (Look).
static func _panel() -> PanelContainer:
	var panel := PanelContainer.new()
	Look.on_paper(panel, 14)
	return panel


## The notebook, beside the ring: your order, and the plan for the lot in the ring.
func _notebook() -> Control:
	var panel := PanelContainer.new()
	Look.on_paper(panel, 18, true)
	panel.custom_minimum_size.x = 380
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.offset_left = -20
	panel.offset_right = -20
	panel.offset_top = 16
	var notes := VBoxContainer.new()
	notes.add_theme_constant_override("separation", 10)
	panel.add_child(notes)
	notes.add_child(Look.heading(CarSelect._label("YOUR NOTEBOOK", 20)))
	_order = _add(notes, 16, Look.INK)
	notes.add_child(HSeparator.new())
	_fit = _add(notes, 17, Look.GOOD)
	_guide = _add(notes, 15, Look.SOFT)
	_plan_text = _add(notes, 16, Look.INK)
	_top = _add(notes, 24, Look.RED)
	_over = _add(notes, 16, Look.BAD)
	notes.add_child(HSeparator.new())
	var keys := CarSelect._label("Enter / Space / A: bid\n→: skip to your next lot\n←: step out to the Lunchroom\nEsc / B: back", 13, Look.KEYS)
	notes.add_child(keys)
	for label: Label in [_order, _guide, _plan_text]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		label.custom_minimum_size.x = 340
	return panel


## Into the ring: a sale of your own (`day` ""), or that day's daily sale, or with `farm_`,
## this Thursday's sale buying for your farm. The sale that's on carries on, if it's the one
## (for your farm, if it's still that Thursday).
func open(day := "", farm_: Farm = null) -> void:
	var fresh := sale == null or finished or day != daily or farm_ != farm or (farm_ != null and sale.date != farm_.date)
	daily = day
	farm = farm_
	visible = true
	if fresh:
		new_sale()
	_refresh()


func close() -> void:
	visible = false
	voice.hush()
	yeller.hush()
	_name_edit.visible = false
	closed.emit()


## This Thursday's sale (the next one from today), and a new order to fill; or the daily
## sale again.
func new_sale() -> void:
	market = farm.market if farm and farm.market else _plain  # (your farm's: the cattle cycle's, item 23)
	if farm:
		_seed = farm.sale_seed(farm.date)
		sale = farm.sale_on(farm.date, market)
		var mix := RandomNumberGenerator.new()
		mix.seed = _seed + 1
		sale.consign(farm.consign(market).filter(func(l: Lot): return sale.sells(l.kind)), mix)  # (Thanksgiving's: feeders only)
	else:
		_seed = daily_seed(daily) if daily != "" else int(_picker.randi())
		sale = daily_sale(daily, market) if daily != "" else SaleDay.make(SaleDay.thursday_from(Challenge.today()), market, _seed)
	day = sale.day
	prices.resize(sale.lots.size())
	prices.fill(0.0)
	money = farm.spendable() if farm else sale.order.budget
	spent = 0.0
	filled = 0
	head_bought = 0
	bought = 0
	margin = 0.0
	head_sold = 0
	sold_net = 0.0
	sold_margin = 0.0
	passed = 0
	score = 0.0
	finished = false
	regulars = Regular.cast(sale.special)  # (fresh, with all their money, and their orders to fill)
	for r: Regular in regulars:
		r.start_day()
	leader_line = ""
	asking_name = false
	_pending = {}
	_name_edit.visible = false
	index = -1
	next_lot()


## In comes the next lot: the regulars size it up, and the crowd's there for anything.
func next_lot() -> void:
	if finished:
		return
	if auction and auction.over() and not _settled:
		_settle()
	index += 1
	if farm:
		farm.sale_lot = index + 1  # (the save: a sale left midway, read back, is over)
	if index >= sale.lots.size():
		_finish()
		return
	var lot := sale.lots[index]
	var sized := size_up(sale, index, market, _seed, regulars, crowd)
	_worth = sized[0]
	var bidders: Array[Bidder] = [you]
	bidders.append_array(regulars)
	bidders.append(crowd)
	auction = Auction.new(lot, bidders, _worth, sized[1])
	auction.floor = lot.floor
	ring.bring_in(lot)
	plan = {"ok": false, "why": ""} if lot.mine() else Notebook.plan(lot, market, day, lot.guess(), _rations())
	_wants = not lot.mine() and (plan.ok if farm else sale.fits(lot))
	auctioneer.reset()
	voice.hush()
	_took = null
	watching = false
	_settled = false
	_wait = 0.0
	_high = null
	_told = ""
	result = ""
	_refresh()


## Lot `i` of `sale` (seeded `sale_seed`) comes in: what it's worth, the crowd's there for it
## (a number and a limit), and each of the `regulars` sizes it up. Returns [what it's worth,
## the auction's seed]. (Seeded lot by lot, and regular by regular: how far each will go on a
## lot doesn't hang on what happened to the lots before, only on what they've still to buy.)
static func size_up(sale_: SaleDay, i: int, market_: CattleMarket, sale_seed: int, regulars_: Array[Regular],
		crowd_: Bidder) -> Array:
	var lot := sale_.lots[i]
	var dice := RandomNumberGenerator.new()
	dice.seed = lot_seed(sale_seed, i)
	var worth := market_.price(lot.kind, sale_.day, lot.quality, lot.weight, lot.sex, lot.holstein) * lot.care_price()
	crowd_.number = 100 + dice.randi() % 300
	crowd_.many = true
	var crowd_goes := SaleDay.CROWD_SPECIAL if sale_.special != "" else SaleDay.CROWD
	crowd_.limit = worth * dice.randf_range(crowd_goes.x, crowd_goes.y)
	var auction_seed := dice.randi()
	var mind := RandomNumberGenerator.new()
	for r: Regular in regulars_:
		mind.seed = lot_seed(sale_seed + r.number, i)
		r.appraise(lot, market_, sale_.day, mind)
	return [worth, auction_seed]


## The rations your plans are on: your farm's (grass too while it's growing, if a pasture has
## room), or (buying for an order) none: a feedlot's.
func _rations() -> Array:
	if farm == null:
		return []
	var grass := Pasture.growing(day) and farm.pastures().any(func(p: Pen): return p.room() > 0)
	return Growth.FEEDING + (["grass"] if grass else [])


## The daily sale's seed, for `day`: the same for everyone.
static func daily_seed(day_: String) -> int:
	return Challenge._next(Challenge._fnv("Kalona Sales Barn " + day_)) + 1


## That day's daily sale: the Thursday's (the next one from it), its order and its lots.
static func daily_sale(day_: String, market_: CattleMarket) -> SaleDay:
	return SaleDay.make(SaleDay.thursday_from(day_), market_, daily_seed(day_))


## Lot `i`'s seed in the sale seeded `sale_seed`: who's after it and how far they'll go.
static func lot_seed(sale_seed: int, i: int) -> int:
	return Challenge._fnv("%d lot %d" % [sale_seed, i])


## Whether the lot in the ring goes at the auctioneer's pace (or fast: one you're not after,
## and not your own).
func live() -> bool:
	return auction != null and (_wants or watching or auction.high == you or auction.lot.mine())


## Whether you could pay what he's asking for the whole lot (and, for your farm, get them home,
## there's room in your pens for them, and they're not your own).
func can_afford() -> bool:
	if auction == null or auction.lot.mine():
		return false
	var cost := farm.cost_home(auction.lot, auction.ask) if farm else auction.lot.total(auction.ask)
	return cost <= money + 0.01 and has_room()


func has_room() -> bool:
	return farm == null or auction == null or farm.room() >= auction.lot.head


## The nod (on a lot going by fast, it slows it down too).
func bid() -> void:
	if finished or auction == null or auction.over():
		return
	watching = true
	if can_afford():
		auction.take(you)
	_refresh()


## Let this lot go and the ones after it till one your order's after comes in (or one of
## your own, or the sale's over).
func skip_ahead() -> void:
	if finished:
		return
	while true:
		var steps := 0
		while not auction.over() and steps < 20000:
			auction.tick(0.05)
			steps += 1
		next_lot()
		if finished or _wants or auction.lot.mine():
			break
	_refresh()


## Whether you can step out to the Lunchroom: not with the bid on the lot in the ring.
func can_step_out() -> bool:
	return not finished and auction != null and (auction.over() or auction.high != you)


## Out to the Lunchroom (item 26: Lunchroom): the rest of this part of the sale sells without
## you, and the next part's first lot is in when you're back (back_in()).
func step_out() -> void:
	if not can_step_out():
		return
	var part := sale.segment(index)
	while true:
		var steps := 0
		while not auction.over() and steps < 20000:
			auction.tick(0.05)
			steps += 1
		if index + 1 >= sale.lots.size() or sale.segment(index + 1) != part:
			break
		next_lot()
	next_lot()
	visible = false
	voice.hush()
	yeller.hush()
	stepped_out.emit()


## Back in from the Lunchroom.
func back_in() -> void:
	visible = true
	_refresh()


## What's said in the Lunchroom, on a visit now.
func lunch_seed() -> int:
	return _seed + 1000 * (index + 1)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or event.is_echo():
		return
	if event.is_action_pressed("menu_accept"):
		if asking_name:
			return  # (it's the name box's)
		if finished:
			_again()
		elif auction and auction.over():
			next_lot()
		else:
			bid()
	elif event.is_action_pressed("menu_right"):
		skip_ahead()
	elif event.is_action_pressed("menu_left"):
		step_out()
	elif event.is_action_pressed("menu_back"):
		close()
	else:
		return
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible or auction == null:
		return
	ring.step(delta * (1.0 if finished or live() else 3.0))  # (the cattle hurry too, on lots going by fast)
	if finished:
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
	_call(delta)
	_refresh()


## The auctioneer chants on, and a ringman yells when somebody takes the bid (on the lots
## that come through at his pace: the ones going by fast go by in a blur).
func _call(delta: float) -> void:
	if not live():
		return
	var word := auctioneer.step(delta, auction, you)
	if word != "":
		voice.say(word, Chant.word_time(word), 1.15 if word.begins_with("SOLD") else (1.04 if auctioneer.said.size() % 2 else 0.97))
	if auction.high != _took:
		_took = auction.high
		if _took != null and not auction.over():
			var online := _took is Regular and (_took as Regular).style == Regular.Style.ONLINE
			ring.yep(ring.seat(_took), "ONLINE!" if online else "YEP!")
			yeller.say("online" if online else "yep", 0.34 if online else 0.22)


func _settle() -> void:
	_settled = true
	ring.send_out()
	var lot := auction.lot
	if auction.state == Auction.State.SOLD:
		prices[index] = auction.bid
	if lot.mine():
		_settle_yours(lot)
		return
	# How it really comes out: the plan at their true quality (or, with no plan, what they're worth today).
	var truth := Notebook.plan(lot, market, day, lot.quality, _rations())
	var each := Notebook.profit(truth, auction.bid) if truth.ok else (lot.total(_worth) - lot.total(auction.bid)) / lot.head
	if auction.state == Auction.State.NO_SALE:
		result = "No sale: they go home."
	elif auction.high == you:
		bought += 1
		head_bought += lot.head
		spent += lot.total(auction.bid)
		if farm:
			farm.buy(lot, auction.bid)
			money = farm.spendable()
		else:
			money -= lot.total(auction.bid)
		if farm == null and sale.fits(lot):
			filled += lot.head
		margin += each * lot.head
		result = "Yours at %s: %s. %s %s %s a head (%s the lot).%s" % [_price(auction.bid), _money(lot.total(auction.bid)),
			"Fed out, they'll" if truth.ok else "They'll", "make about" if each >= 0.0 else "lose about", _money(absf(each)),
			_money(absf(each * lot.head)), " They're in your pens." if farm else ""]
	else:
		if auction.high is Regular:
			(auction.high as Regular).bought(lot, auction.bid)
		result = "%s got them at %s. %s %s a head." % [_who_is(auction.high), _price(auction.bid),
			("Fed out, they'd have" if truth.ok else "They'd have") + (" made" if each >= 0.0 else " lost"), _money(absf(each))]


## One of your own's been through: sold (out of your pens, the money in the bank), or not
## (home again, at the barn's fee).
func _settle_yours(lot: Lot) -> void:
	if auction.state == Auction.State.NO_SALE:
		var fee := farm.no_sale(lot)
		money = farm.spendable()
		passed += 1
		result = "%s They go home with you: the barn's no-sale fee%s, %s." % [
			"No sale at %s: under your floor of %s." % [_price(auction.bid), _price(lot.floor)] if auction.high else "No sale: nobody'd start them.",
			" (in your own trailer)" if lot.hauled else " and the trucking there and back", _money(fee)]
		return
	var into := lot.into()
	var net := farm.sold(lot, auction.bid)
	money = farm.spendable()
	head_sold += lot.head
	sold_net += net
	sold_margin += net - into
	if auction.high is Regular:
		(auction.high as Regular).bought(lot, auction.bid)
	result = "Sold to %s at %s: %s after the barn's fees%s, %s on what was in them (%s a head)." % [
		_who_is(auction.high), _price(auction.bid), _money(net), "" if lot.hauled else " and the trucking", _signed(net - into),
		_signed((net - into) / lot.head)]


## The sale's over: how you did.
func _finish() -> void:
	finished = true
	if farm:  # (your farm's: no score, just what's in the pens now, and the week's report)
		farm.sale_over(sale)
		farm.report = MarketReport.of(sale, prices)
		var said: Array[String] = ["That's the sale."]
		if head_bought > 0:
			said.append("You bought %d head for %s. On your plans they'll make %s." % [head_bought, _money(spent), _signed(margin)])
		if head_sold > 0:
			said.append("You sold %d head for %s, %s on what was in them." % [head_sold, _money(sold_net), _signed(sold_margin)])
		if passed > 0:
			said.append("%d of your lots didn't sell and came home." % passed if passed > 1 else "One of your lots didn't sell and came home.")
		if head_bought == 0 and head_sold == 0:
			said.append("You didn't buy any.")
		said.append("Back at the farm: %d head, room for %d more." % [farm.head(), farm.room()])
		result = " ".join(said)
		_refresh()
		return
	var short := maxi(sale.order.head - filled, 0)
	score = margin - SaleDay.SHORT * short
	best_day = BarnRecords.add_sale(records_path, sale.date, score, head_bought)
	result = "That's the sale. You bought %d head, %d of the %d you came for, for %s. On your plans they'll make %s%s. Your day: %s.%s" % [
		head_bought, mini(filled, sale.order.head), sale.order.head, _money(sale.order.budget - money), _signed(margin),
		", less %s for the %d head you're short" % [_money(SaleDay.SHORT * short), short] if short > 0 else "", _signed(score),
		" Your best day yet!" if best_day else ""]
	_post_daily()
	_refresh()


## After the sale: another sale (or the daily sale again); for your farm, back to it.
func _again() -> void:
	if farm:
		close()
	else:
		new_sale()


## A daily sale played to the end: onto the shared leaderboard, if there is one, under your
## name (asked for the first time).
func _post_daily() -> void:
	if daily == "" or not Leaderboard.enabled():
		return
	_pending = Leaderboard.sale_body(Settings.player_name, score, daily, Menus.VERSION)
	if Settings.player_name.is_empty():
		_ask_name()
	else:
		_send_daily()


func _ask_name() -> void:
	asking_name = true
	leader_line = "Your name for the leaderboard"
	if OS.has_feature("web") and Touch.active:  # (the page's own box, so the phone's keyboard comes up)
		_name_callback = JavaScriptBridge.create_callback(func(args: Array):
			name_entered.call_deferred(str(args[0]) if args.size() > 0 else ""))
		JavaScriptBridge.get_interface("window").highwayAskName(Settings.player_name, _name_callback)
		return
	_name_edit.text = ""
	_name_edit.visible = true
	_name_edit.grab_focus.call_deferred()


## The name's typed (or skipped: "").
func name_entered(text: String) -> void:
	if _pending.is_empty():
		return
	var player := Leaderboard.tidy_name(text)
	_name_edit.visible = false
	asking_name = false
	if player.is_empty():
		_pending = {}
		leader_line = "Not posted: no name"
		_refresh()
		return
	Settings.player_name = player
	Settings.save()
	_pending.name = player
	_send_daily()


func _send_daily() -> void:
	leader_line = "Sending to the leaderboard..."
	Leaderboard.post_sale(_pending)
	_refresh()


func _on_sale_posted(result: Dictionary) -> void:
	if not _pending.is_empty() and result.get("game", Leaderboard.BARN_DAILY) == Leaderboard.BARN_DAILY:
		_pending = {}
		leader_line = Leaderboard.sale_placing(result)
		_refresh()


func _refresh() -> void:
	if auction == null:
		return
	var lot := auction.lot
	var heading: String = "DAILY SALE" if daily != "" else (SaleDay.SPECIALS[sale.special].short if sale.special != "" else "KALONA SALES BARN")
	_when.text = "%s  ·  %s  ·  %s  ·  %s" % [heading, sale.describe_date().to_upper(), sale.clock(index),
		"SALE'S OVER" if finished else sale.segment(index).to_upper()]
	if farm:
		_order.text = "Buying for your farm: room for %d more head.\n%s to spend, with your line\nBought today: %d head  ·  on your plans: %s" % [
			farm.room(), _money(money), head_bought, _signed(margin)]
		if head_sold > 0 or passed > 0:
			_order.text += "\nSold today: %d head  ·  on what was in them: %s" % [head_sold, _signed(sold_margin)]
	else:
		_order.text = "Your order: %s.\n%d of %d bought  ·  %s of %s left\nOn your plans so far: %s" % [sale.describe_order(),
			mini(filled, sale.order.head), sale.order.head, _money(money), _money(sale.order.budget), _signed(margin)]
	_result.text = result
	_result.visible = result != ""
	_leader.text = leader_line
	_leader.visible = leader_line != ""
	_bid.disabled = finished or auction.over() or auction.high == you or not can_afford()
	_bid.text = "YOURS" if auction.lot.mine() and not finished else "BID"
	_next.visible = finished or auction.over()
	_next.text = ("Back to the farm" if farm else ("New sale" if daily == "" else "Bid it again")) if finished else "Next lot"
	_skip.visible = not finished
	_lunch.visible = not finished
	_lunch.disabled = not can_step_out()
	if finished:
		for label: Label in [_lot, _looks, _chant, _who, _tell, _fit, _guide, _plan_text, _top, _over]:
			label.text = ""
		_tell.visible = false
		_board.text = "SALE'S OVER"
		_seats.text = ""
		return
	_lot.text = "Lot %d:  %s" % [lot.number, lot.describe()]
	_looks.text = "They look %s.%s" % [lot.looks(), "  " + lot.care().substr(0, 1).to_upper() + lot.care().substr(1) + "." if lot.care() != "" else ""]
	_board.text = "HEAD %d     AVG %s#\n%s" % [lot.head, Hud._fmt(int(lot.weight)),
		_price(auction.bid) if auction.high else "—"]
	_chant.text = chant(auction)
	_ticker.text = auctioneer.ticker() if live() else ""
	_ticker.visible = _ticker.text != ""
	var yours := auction.high == you
	_who.text = "" if auction.high == null else ("You have it" if yours else "%s has it" % _who_is(auction.high))
	_who.add_theme_color_override("font_color", Look.GOOD if yours else Look.SOFT)
	if auction.high != _high:
		_high = auction.high
		_told = (_high as Regular).tell(auction) if _high is Regular else ""
	_tell.text = _told
	_tell.visible = _told != ""
	_seats.text = "  ·  ".join(regulars.map(func(r: Regular): return "%s: %s" % [r.name, r.status(auction)]))
	if lot.mine():
		_fit.text = "Your own: the %s of %s." % [lot.cut, lot.from] if lot.cut != "" else "Your own, out of %s." % lot.from
	elif farm:
		_fit.text = ("You could keep these for their calves." if plan.get("calf", false) else "You could feed these.") if _wants \
			else ("Going by fast: nothing for you to feed onto these." if not live()
			else "Nothing for you to feed onto these.")
	else:
		_fit.text = "Your order's after these." if _wants else ("Going by fast: not on your order." if not live() else "Not on your order.")
	_fit.add_theme_color_override("font_color", Look.GOOD if _wants or lot.mine() else Look.SOFT)
	var low := market.price(lot.kind, day, 0.25, lot.weight, lot.sex, lot.holstein)
	var high := market.price(lot.kind, day, 0.75, lot.weight, lot.sex, lot.holstein)
	_guide.text = "This week, most cattle like these bring %s to %s." % [_price(snappedf(low, 1.0)), _price(snappedf(high, 1.0))]
	if lot.mine():
		var each := lot.into() / lot.head
		_plan_text.text = "In them: %s a head, what you paid and the feed since. They break even at %s, after the commission (%s), and the yardage, the checkoff%s ($%d a head).%s%s%s" % [
			_money(each), _price(snappedf(break_even(lot), 0.25)), Notebook.commission(), " (you hauled them)" if lot.hauled else " and the trucking",
			roundi(Farm.selling_fees(lot.hauled)), _haul_text(lot), "\nBuyers see an uneven lot." if lot.uneven() else "", _grid_text(lot)]
		_top.text = "Your floor:  %s" % _price(lot.floor) if lot.floor > 0.0 else "No floor: they'll sell"
	elif plan.ok and plan.has("calf"):
		_plan_text.text = "Keep them for their calves: calving about %s, weaned about %s at %s# (%s then). Bred back, she'd bring about %s.\n%s a head after her keep, the bull and selling.\nBreak-even today: %s" % [
			Notebook.date(plan.calving), Notebook.date(plan.sell_day), Hud._fmt(int(plan.sell_weight)), price_text(plan.sell_price, CattleMarket.FEEDER),
			_money(plan.cow), _money(plan.net), SaleRingScreen.price_text(plan.break_even, lot.kind)]
		_top.text = "Your top:  %s" % SaleRingScreen.price_text(snappedf(plan.top, 25.0), lot.kind)
	elif plan.ok:
		var on := " on %s" % String(Growth.RATIONS[plan.ration].name).to_lower() if plan.has("ration") else ""
		var fleshy := " (fleshy: docked)" if plan.get("flesh", 0.0) > Growth.FLESHY else ""
		if plan.has("choice"):
			fleshy = " as fat cattle, about %d%% Choice" % roundi(plan.choice * 100.0)
		_plan_text.text = "Feed them%s to %s#: %d days, back through the ring about %s.\nThey'd bring about %s then%s, %s a head after the feed, losses and selling.\nBreak-even today: %s" % [
			on, Hud._fmt(int(plan.sell_weight)), plan.days, Notebook.date(plan.sell_day), _price(plan.sell_price), fleshy,
			_money(plan.net), _price(plan.break_even)]
		_top.text = "Your top:  %s" % _price(snappedf(plan.top, 0.25))
	else:
		_plan_text.text = plan.why
		_top.text = ""
	if auction.over():
		_over.text = ""
	elif lot.mine():
		_over.text = "Under your floor, so far." if auction.high and auction.bid < lot.floor else ""
	elif not has_room():
		_over.text = "No room in your pens for these."
	elif farm and money < 0.0:
		_over.text = "You're over your line: the bank won't let you buy."
	elif not can_afford():
		_over.text = "He's asking more than you've got left."
	elif plan.ok and auction.ask > plan.top:
		_over.text = "He's asking over your top."
	else:
		_over.text = ""


## What the auctioneer's saying, in plain words (under the chant itself: Chant).
func chant(a: Auction) -> String:
	match a.state:
		Auction.State.OPENING:
			return "Who'll start 'em at %s?" % _price(a.ask)
		Auction.State.SOLD:
			return "SOLD!  %s, %s" % [_price(a.bid), "to you, buyer %d" % YOU if a.high == you else "buyer %d" % a.high.number]
		Auction.State.NO_SALE:
			return "%s, no sale. Pass 'em out." % _price(a.bid) if a.high else "No sale. Pass 'em out."
	match a.going:
		1:
			return "%s... going once..." % _price(a.bid)
		2:
			return "%s... going twice..." % _price(a.bid)
	return "%s bid, now %s, will ya give %s?" % [_price(a.bid), _price(a.ask), _price(a.ask)]


## "Merle (14)", "Buyer 233"
func _who_is(b: Bidder) -> String:
	return "%s (%d)" % [(b as Regular).name, b.number] if b is Regular else "Buyer %d" % b.number


## What your own `lot` has to bring to pay what's in them, $/cwt (or a head), before the barn's
## commission, its yardage, the checkoff and the trucking there come out.
static func break_even(lot: Lot) -> float:
	var each := (lot.into() / lot.head + Farm.selling_fees(lot.hauled)) / (1.0 - Notebook.COMMISSION)
	return each if CattleMarket.per_head(lot.kind) else each / lot.weight * 100.0


## What your haul did to `lot` (Haul), if it came in your trailer: "" if not.
static func _haul_text(lot: Lot) -> String:
	if lot.shrink < 0.0:
		return "\nThey came off your trailer fresh."
	return "\nThey shrank %.1f%% on the way in." % (lot.shrink * 100.0) if lot.shrink > 0.0 else ""


## "$312.25" a hundredweight, "$2,650 a head".
func _price(p: float) -> String:
	return price_text(p, auction.lot.kind if auction else CattleMarket.FEEDER)


static func price_text(p: float, kind: String) -> String:
	if kind == CattleMarket.HAY:
		return "$%d a bale" % roundi(p)
	if CattleMarket.per_head(kind):
		return "$%s a head" % Hud._fmt(int(round(p)))
	return "$%.2f" % p


## Your fat cattle on the packers' grid (item 24: Grading), and whether the packers will bid.
static func _grid_text(lot: Lot) -> String:
	if lot.kind != CattleMarket.FAT or not lot.mine():
		return ""
	return "\nOn the packers' grid: %s.%s" % [Grading.describe(lot.choice, lot.yield_grade),
		"" if lot.bqa else " You're not BQA certified: the packers won't bid, and the rest give less."]


## "$1,234" / "−$560"
static func _money(dollars: float) -> String:
	return ("−$" if dollars <= -0.5 else "$") + Hud._fmt(absi(int(round(dollars))))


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
