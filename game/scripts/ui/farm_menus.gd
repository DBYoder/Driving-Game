class_name FarmMenus
extends Node
## Your farm's screens, over the farm itself (farm_view): the farm game's start screen, your
## farm's week and what's off it (the rations and the BQA quiz, moving cattle, the hay and the
## hay sale, what goes to the sale, the bank, how it works), the sale ring and the Lunchroom,
## the daily sale and the market report. Menus gets between the games; the cards are FarmCards.

const FARM_SUBTITLE := "Cattle of your own, and Thursdays at the Kalona Sales Barn"
const HELD := "kalona_bank"  ## (the records' section for _held)

var menus: Menus
var farm_title: Menu  ## the farm game's start screen (over your farm: farm_view): your farm, a sale day, the daily sale, the report
var farm_view: FarmView  ## your farm in 3D, behind the farm game's screens (_sync_yard)
var barn_daily: Menu  ## the daily sale: what it is today, and today's ten best
var farm_menu: Menu  ## your farm's week: the pens and pastures, off to the sale or on to next Thursday
var rations_menu: Menu  ## what each pen's fed
var move_menu: Menu  ## cattle from a pen out to grass, and back
var hay_menu: Menu  ## the hay in your barn, the hay ground, and off to the hay sale
var hay_sale: HaySaleScreen  ## Thursday's 11 AM hay sale
var pastures_menu: Menu  ## the pastures' thistles, and getting them sprayed (BACKLOG A22)
var by_drone := false  ## the pastures' screen: spraying them with your own drone (else hired done)
var sell_menu: Menu  ## what your pens and pastures send to the sale, and your floor
var report_menu: Menu  ## the weekly market report
var help_menu: Menu  ## how the farm works, a page a thing (FarmHelp)
var farm_note: PanelContainer  ## the neighbor's note, pinned beside the farm's week (its first weeks)
var bank_menu: Menu  ## your money, the loan and the year's fees
var bqa_menu: Menu  ## the BQA quiz (item 24: Bqa)
var _quiz: Bqa
var lunch_menu: Menu  ## the Lunchroom, stepped out to from the ring (item 26: Lunchroom)
var lunch: Lunchroom
var _preview: Farm  ## the farm you'd start with, in the yard till you have one
var farm: Farm  ## your farm (saved as the farm's screen shows: FarmSave; read back the first time it's wanted)
var market := CattleMarket.new()  ## (the farm's prices)
var barn: SaleRingScreen  ## the sale barn's ring
var sale_day := ""  ## the day the daily sale is for ("" = today, UTC)
var farm_save := ""  ## where your farm's kept (FarmSave; beside the records, "" in tests and pictures: none)
var _move := Vector2i(-1, -1)  ## the move screen's: from and to (farm.pens' indexes; -1: none)
var _new_asked := false  ## Start a new farm's been pressed once: again, and it's done
var _held := {}  ## pay from the other games with no farm to go to: Bank.EARNED → $ (with no farm_save; else in the records: HELD)


func setup(menus_: Menus) -> void:
	menus = menus_
	farm_save = FarmSave.path_for(menus.records_path)
	farm_view = FarmView.new()
	add_child(farm_view)
	farm_view.setup()

	farm_title = Menus.new_menu(self, "YOUR FARM", FARM_SUBTITLE, "left", 64, 6)
	for b: Array in [["farm", "Continue"], ["sale", "Sale day at the barn"], ["daily", "Daily sale"], ["report", "Market report"],
			["records", "Records"], ["settings", "Settings"], ["new", "Start a new farm"], ["hub", "Back to Kalona"]]:
		farm_title.add_button(b[0], b[1])
	farm_title.set_footer("▲ ▼ choose     Enter / A: OK     Esc / B: back to Kalona")
	farm_title.chosen.connect(_on_farm_title)
	farm_title.moved.connect(func(_id):
		if _new_asked:
			_new_asked = false
			_refresh_farm_title()
		_sync_yard())
	farm_title.closed.connect(func(): _on_farm_title("hub"))

	barn_daily = Menus.new_menu(self, "DAILY SALE", "", "center", 40, 8)
	barn_daily.add_button("go", "Go to the sale")
	barn_daily.add_button("back", "Back")
	barn_daily.chosen.connect(func(id: String):
		if id == "go":
			barn_daily.close()
			barn.open(daily_sale_day())
		else:
			menus.go_back(barn_daily, "daily"))
	barn_daily.closed.connect(func(): menus.go_back(barn_daily, "daily"))
	Leaderboard.sales_fetched.connect(_on_sales_fetched)

	barn = SaleRingScreen.new()
	add_child(barn)
	barn.setup()
	barn.records_path = menus.records_path
	barn.closed.connect(func():
		if barn.farm:
			open_farm(Menus._line(farm_menu, "week"))
		else:
			farm_title.open(Menus._line(farm_title, "daily" if barn.daily != "" else "sale")))
	barn.stepped_out.connect(open_lunch)

	lunch_menu = Menus.new_menu(self, "THE LUNCHROOM", "", "center", 34, 8)
	lunch_menu.set_row_size(20)
	lunch_menu.set_tight()
	lunch_menu.set_backdrop(0.94)
	for m: Array in Lunchroom.MENU:
		lunch_menu.add_button(m[0], "")
	lunch_menu.add_button("back", "Back to the ring")
	lunch_menu.set_footer("▲ ▼ choose     Enter / A: have it     Esc / B: back to the ring")
	lunch_menu.chosen.connect(_on_lunch)
	lunch_menu.closed.connect(func(): _on_lunch("back"))

	farm_menu = Menus.new_menu(self, "THIS WEEK", "", "left", 34, 6)
	farm_menu.set_row_size(20)
	farm_menu.set_tight()
	for b: Array in [["rations", "Feed and care"], ["move", "Move cattle"], ["hay", "Hay"], ["sell", "Cattle to sell"],
			["bank", "The bank"], ["sale", "Go to the sale"], ["week", "Feed to next Thursday"], ["help", "How it works"], ["back", "Back"]]:
		farm_menu.add_button(b[0], b[1])
	farm_menu.set_footer("▲ ▼ choose     Enter / A: OK     Esc / B: back")
	farm_menu.chosen.connect(_on_farm)
	farm_menu.moved.connect(func(_id): _sync_yard())
	farm_menu.closed.connect(func(): _on_farm("back"))

	rations_menu = Menus.new_menu(self, "FEED AND CARE", "", "left", 34, 6)
	rations_menu.set_row_size(22)
	rations_menu.set_tight()
	for i in Farm.PENS:
		rations_menu.add_option("pen%d" % i, "Pen %d" % (i + 1), "")
	rations_menu.add_option("care", "What you buy, as it comes home", "")
	rations_menu.add_option("bedding", "In the cold and the mud", "")
	rations_menu.add_button("bqa", "Beef Quality Assurance")
	rations_menu.add_button("done", "Done")
	rations_menu.set_footer("▲ ▼ choose     ◀ ▶ change     Enter / A: OK     Esc / B: back")
	rations_menu.adjusted.connect(func(id: String, step: int):
		if id == "care":
			farm.process = not farm.process
		elif id == "bedding":
			farm.bedding = not farm.bedding
		else:
			var pen := farm.pens[int(id.substr(3))]
			pen.ration = Growth.next(pen.ration, step)
		_refresh_rations())
	rations_menu.chosen.connect(func(id: String):
		if id == "bqa":
			_start_quiz()
		else:
			_back_to_farm(rations_menu, "rations"))
	rations_menu.closed.connect(func(): _back_to_farm(rations_menu, "rations"))

	bqa_menu = Menus.new_menu(self, "BEEF QUALITY ASSURANCE", "", "left", 34, 6)
	bqa_menu.set_row_size(22)
	for i in 3:
		bqa_menu.add_button("a%d" % i, "")
	bqa_menu.set_footer("▲ ▼ choose     Enter / A: answer     Esc / B: leave it")
	bqa_menu.chosen.connect(_on_quiz)
	bqa_menu.closed.connect(func(): _back_to_rations(""))

	move_menu = Menus.new_menu(self, "MOVE CATTLE", "", "left", 34, 6)
	move_menu.set_row_size(22)
	move_menu.add_option("from", "From", "")
	move_menu.add_option("to", "To", "")
	move_menu.add_button("go", "Move them")
	move_menu.add_button("pastures", "The pastures' thistles")
	move_menu.add_button("done", "Done")
	move_menu.set_footer("▲ ▼ choose     ◀ ▶ change     Enter / A: OK     Esc / B: back")
	move_menu.adjusted.connect(_on_move_pick)
	move_menu.chosen.connect(_on_move)
	move_menu.closed.connect(func(): _back_to_farm(move_menu, "move"))

	hay_menu = Menus.new_menu(self, "HAY", "", "left", 34, 6)
	hay_menu.set_row_size(22)
	hay_menu.set_tight()
	hay_menu.add_button("cut", "Cut the hay ground")
	hay_menu.add_option("sell", "Sell at the hay sale", "")
	hay_menu.add_option("floor", "Your floor", "")
	hay_menu.add_button("sale", "Go to the hay sale (11 AM)")
	hay_menu.add_button("done", "Done")
	hay_menu.set_footer("▲ ▼ choose     ◀ ▶ change     Enter / A: OK     Esc / B: back")
	hay_menu.chosen.connect(_on_hay)
	hay_menu.adjusted.connect(_on_hay_sell)
	hay_menu.closed.connect(func(): _back_to_farm(hay_menu, "hay"))

	pastures_menu = Menus.new_menu(self, "PASTURES", "", "left", 34, 6)
	pastures_menu.set_row_size(22)
	pastures_menu.set_tight()
	pastures_menu.add_option("how", "How", "")
	for i in Farm.PASTURES.size():
		pastures_menu.add_button("spray%d" % i, "")
	pastures_menu.add_button("done", "Done")
	pastures_menu.set_footer("▲ ▼ choose     ◀ ▶ change     Enter / A: OK     Esc / B: back")
	pastures_menu.chosen.connect(_on_pastures)
	pastures_menu.adjusted.connect(func(_id: String, _step: int):
		by_drone = not by_drone and _can_fly()
		_refresh_pastures()
		if not by_drone and not _has_drone():
			pastures_menu.set_subtitle("A drone of your own: the hangar on Crop dusting's screen sells one, once you've passed Part 107.")
		elif not by_drone and not _can_fly():
			pastures_menu.set_subtitle("Your drone's spreading system, for seed: the hangar on Crop dusting's screen sells it."))
	pastures_menu.closed.connect(func(): _on_pastures("done"))

	hay_sale = HaySaleScreen.new()
	add_child(hay_sale)
	hay_sale.setup()
	hay_sale.closed.connect(func(): open_hay(Menus._line(hay_menu, "sale")))

	report_menu = Menus.new_menu(self, "MARKET REPORT", "", "center", 30, 6)
	report_menu.set_row_size(22)
	report_menu.set_backdrop(0.94)
	report_menu.add_button("back", "Back")
	report_menu.chosen.connect(func(_id): _close_report())
	report_menu.closed.connect(_close_report)

	help_menu = Menus.new_menu(self, "HOW IT WORKS", "", "left", 34, 6)
	help_menu.set_row_size(20)
	help_menu.set_tight()
	for p: Array in FarmHelp.PAGES:
		help_menu.add_button(p[0], p[1])
	help_menu.add_button("back", "Back")
	help_menu.set_footer("▲ ▼ a page     Esc / B: back")
	help_menu.moved.connect(_show_help)
	help_menu.chosen.connect(func(id: String):
		if id == "back":
			_back_to_farm(help_menu, "help"))
	help_menu.closed.connect(func(): _back_to_farm(help_menu, "help"))

	bank_menu = Menus.new_menu(self, "THE BANK", "", "left", 34, 6)
	bank_menu.set_row_size(22)
	bank_menu.add_button("done", "Done")
	bank_menu.set_footer("Enter / A: OK     Esc / B: back")
	bank_menu.chosen.connect(func(_id): _back_to_farm(bank_menu, "bank"))
	bank_menu.closed.connect(func(): _back_to_farm(bank_menu, "bank"))

	sell_menu = Menus.new_menu(self, "TO THE SALE", "", "left", 34, 6)
	sell_menu.set_row_size(20)
	for i in Farm.PLACES:
		sell_menu.add_option("pen%d" % i, "Pen %d" % (i + 1), "")
	sell_menu.add_option("floor", "Your floor", "")
	sell_menu.add_option("haul", "How they get there", "")
	sell_menu.add_button("done", "Done")
	sell_menu.set_footer("▲ ▼ choose     ◀ ▶ change     Enter / A: OK     Esc / B: back")
	sell_menu.adjusted.connect(_on_sell)
	sell_menu.chosen.connect(func(_id): _close_sell())
	sell_menu.closed.connect(_close_sell)

	for layer: CanvasLayer in [farm_title, farm_menu, rations_menu, bqa_menu, move_menu, hay_menu, hay_sale, pastures_menu, sell_menu, bank_menu,
			help_menu, report_menu, barn_daily, lunch_menu, menus.settings, menus.records, barn]:
		layer.visibility_changed.connect(_sync_yard)


## The farm game's screens (Menus: is one up; close them all).
func screens() -> Array[CanvasLayer]:
	return [farm_title, barn_daily, barn, lunch_menu, farm_menu, rations_menu, bqa_menu, move_menu, hay_menu, hay_sale, pastures_menu, sell_menu,
		report_menu, help_menu, bank_menu]


## The farm game's start screen, over your farm (the one you have, if you've one saved).
func open_farm_title(at := 0) -> void:
	if farm == null:
		farm = FarmSave.load_farm(_farm_path(), market)
	_refresh_farm_title()
	farm_title.open(at)


func _refresh_farm_title() -> void:
	farm_title.set_text("farm", "Continue" if farm else "Start your farm")
	var waiting := held()
	if farm:
		farm_title.set_subtitle("%s  ·  %s  ·  %d head" % [Challenge.describe_date(farm.date), farm.money_text(), farm.head()])
	elif waiting > 0.0:
		farm_title.set_subtitle("%s held for your farm: it starts with it" % DusterRecords.money(waiting))
	elif waiting < 0.0:
		farm_title.set_subtitle("Your farm starts %s down: crop dusting that cost you" % DusterRecords.money(-waiting))
	else:
		farm_title.set_subtitle(FARM_SUBTITLE)


## The farm game's start screen: on to your farm's week (a new farm, the first time), into the
## ring on a sale day of its own, the daily sale's card, the market report, or back to Kalona.
func _on_farm_title(id: String) -> void:
	match id:
		"farm":
			farm_title.close()
			open_farm()
		"sale":
			farm_title.close()
			barn.open()
		"daily":
			open_barn_daily(farm_title)
		"report":
			farm_title.close()
			open_report()
		"records":
			menus.open_records(farm_title)
		"settings":
			menus.open_settings(farm_title)
		"new":
			if not _new_asked and (farm or FarmSave.exists(_farm_path())):
				_new_asked = true
				farm_title.set_subtitle("Press again to start a new farm: the one you have is gone for good.")
				return
			_new_asked = false
			FarmSave.erase(_farm_path())
			farm = null
			farm_title.close()
			open_farm()
		"hub":
			farm_title.close()
			menus.hub.open(Menus._line(menus.hub, "farm"))


## Your farm behind the farm game's screens (FarmView): up while one of them is (and not the
## sale ring, which has its own), dressed for your farm's week, turned to what the screen's
## about; the main world's not drawn while it's up.
func _sync_yard() -> void:
	var line := _yard_line()
	var up := (line != "" or ((menus.settings.visible or menus.records.visible) and menus.back_to == farm_title)) and not barn.visible
	var was := farm_view.visible
	if up:
		farm_view.yard.dress(_yard_farm())
		if line != "":
			farm_view.yard.frame(line, not was)
	farm_view.visible = up
	if is_inside_tree():
		get_viewport().disable_3d = up or barn.visible


## The farm in the yard: yours, or (before you've one) the one you'd start with.
func _yard_farm() -> Farm:
	if farm == null and _preview == null:
		_preview = Farm.start(SaleDay.thursday_from(Challenge.today()), CattleMarket.new(), 1)
	return farm if farm else _preview


## What the farm screen that's up is about (FarmYard.LINES): its line, or its own; "" with none up.
func _yard_line() -> String:
	if farm_title.visible:
		return farm_title.selected_id()
	if farm_menu.visible:
		return farm_menu.selected_id()
	for screen: Array in [[rations_menu, "rations"], [bqa_menu, "rations"], [move_menu, "move"], [hay_menu, "hay"], [hay_sale, "hay"],
			[pastures_menu, "move"], [sell_menu, "sell"], [bank_menu, "bank"], [help_menu, "help"], [report_menu, "report"], [barn_daily, "daily"], [lunch_menu, "sale"]]:
		if (screen[0] as CanvasLayer).visible:
			return screen[1]
	return ""


func _process(_delta: float) -> void:
	if not farm_view.visible:
		return
	farm_view.yard.dress(_yard_farm())  # (a week fed on, cattle moved: it's kept up)
	var share := 0.0
	for m: Menu in [farm_title, farm_menu, rations_menu, bqa_menu, move_menu, hay_menu, pastures_menu, sell_menu, bank_menu, help_menu]:
		share = maxf(share, m.panel_share())
	farm_view.yard.panel = share


## Your farm's week (a farm started the first time, on this Thursday).
func open_farm(at := 0) -> void:
	_start_farm()
	_refresh_farm()
	farm_menu.open(at)


## Your farm (_start_farm()).
func the_farm() -> Farm:
	_start_farm()
	return farm


## You're hauling this Thursday's cattle yourself (Farm.haul_own), and haven't yet.
func hauling() -> bool:
	return farm.haul_own and farm.haul_stress < 0.0 and farm.selling() > 0


## Back from the haul (main): into the ring with them, as `haul` left them (Farm.haul_done;
## null: the trucker brought them after all), the farm saved.
func hauled(farm_: Farm, haul: Haul) -> void:
	if haul:
		farm_.haul_done(haul, market)
	FarmSave.save(farm_, _farm_path())
	barn.open("", farm_)


## Your farm: the one you had (saved), or a new one starting this Thursday (with any pay
## that's been held for it: deposit()).
func _start_farm() -> void:
	if farm == null:
		farm = FarmSave.load_farm(_farm_path(), market)
	if farm == null:
		farm = Farm.start(SaleDay.thursday_from(Challenge.today()), market, randi() % 1000000 + 1)
		var held_ := _get_held()
		for what: String in held_:
			farm.paid_in(what, held_[what], "the pay held for you till you had a farm")
		if not held_.is_empty():
			_set_held({})
			FarmSave.save(farm, _farm_path())


## Pay from another game (BACKLOG A11: one bank): `dollars` for `what` (Bank.EARNED), the `job`
## it was for, into your farm's bank and saved (under zero, out of it); with no farm yet, or
## one the bank's taken, held for the next one you start. Returns where it went, for the game's
## card.
func deposit(what: String, dollars: float, job: String) -> String:
	if farm == null:
		farm = FarmSave.load_farm(_farm_path(), market)
	if farm and not farm.lost:
		farm.paid_in(what, dollars, job)
		FarmSave.save(farm, _farm_path())
		return "%s your farm's bank: %s" % ["Paid into" if dollars >= 0.0 else "Taken out of", farm.money_text()]
	var held_ := _get_held()
	held_[what] = held_.get(what, 0.0) + dollars
	_set_held(held_)
	var total := held()
	return ("Held for your farm till you start one: %s" if total >= 0.0 else "Owed by your farm when you start one: %s") \
		% DusterRecords.money(absf(total))


## $ held for a farm you haven't got (deposit()).
func held() -> float:
	var total := 0.0
	var held_ := _get_held()
	for what: String in held_:
		total += held_[what]
	return total


## The pay held (Bank.EARNED → $): the player's, in the records beside their farm; a farm of
## the game's own (no farm_save: tests, pictures, the haul demo), only while it runs.
func _get_held() -> Dictionary:
	var cfg := ConfigFile.new()
	if farm_save == "" or menus.records_path == "" or cfg.load(menus.records_path) != OK:
		return _held.duplicate() if farm_save == "" else {}
	var out := {}
	for what: String in Bank.EARNED:
		if cfg.has_section_key(HELD, what):
			out[what] = float(cfg.get_value(HELD, what))
	return out


func _set_held(held_: Dictionary) -> void:
	if farm_save == "" or menus.records_path == "":
		_held = held_
		return
	var cfg := ConfigFile.new()
	cfg.load(menus.records_path)
	if cfg.has_section(HELD):
		cfg.erase_section(HELD)
	for what: String in held_:
		cfg.set_value(HELD, what, held_[what])
	cfg.save(menus.records_path)


func _farm_path() -> String:
	return farm_save


## The latest market report, in your farm's part of the world (its sales, its weeks).
func open_report() -> void:
	_start_farm()
	var report := farm.market_report(market)
	report_menu.set_subtitle("%s  ·  Receipts: %s head  ·  Corn: %s" % [Challenge.describe_date(report.date), Hud._fmt(report.receipts),
		MarketCycle.corn_text(farm.market.corn)])
	report_menu.set_body(FarmCards.report_card(report))
	report_menu.open()


func _close_report() -> void:
	report_menu.close()
	open_farm_title(Menus._line(farm_title, "report"))


## Your farm's week: the rations, moving cattle, the hay, what goes to the sale, the bank, the
## sale (once a week), on to next Thursday, or back to the farm's start screen.
func _on_farm(id: String) -> void:
	if farm.lost and not id in ["bank", "back"]:
		farm_menu.set_subtitle("The bank's taken the farm: Back, then Start a new farm.")
		return
	match id:
		"rations":
			farm_menu.close()
			_refresh_rations()
			rations_menu.open()
		"move":
			farm_menu.close()
			_move = _first_move()
			_refresh_move()
			move_menu.open()
		"hay":
			farm_menu.close()
			open_hay()
		"sell":
			farm_menu.close()
			_refresh_sell()
			sell_menu.open()
		"help":
			farm_menu.close()
			open_help()
		"bank":
			farm_menu.close()
			open_bank()
		"sale":
			if farm.to_sale and hauling() and not menus.haul.get_connections().is_empty():
				menus.haul.emit(farm)  # (main closes this, or says it's hooking up the trailer)
			elif farm.to_sale:
				farm_menu.close()
				barn.open("", farm)
			else:
				farm_menu.set_subtitle("You've been to this week's sale. Feed them on to next Thursday's.")
		"week":
			if farm.to_sale and farm.bank.calling() and farm.selling() > 0:
				farm_menu.set_subtitle("%s's sending your cattle to this Thursday's sale: go to the sale first." % Bank.BANKER)
				return
			farm.week()
			_refresh_farm()
		"back":
			farm_menu.close()
			open_farm_title(Menus._line(farm_title, "farm"))


func _refresh_farm() -> void:
	FarmSave.save(farm, _farm_path())
	_pin_note()
	farm_menu.set_subtitle("%s  ·  %s  ·  %d head, room for %d in the pens" % [Challenge.describe_date(farm.date),
		farm.money_text(), farm.head(), farm.room()])
	var selling := farm.selling()
	farm_menu.set_text("hay", ("Hay: %d bales" % Hay.count(farm.bales()) if not farm.hay.is_empty() else "Hay: none, buying it in")
		+ (", ready to cut" if farm.hay_field.can_cut(farm.day) else ""))
	farm_menu.set_text("sell", "Cattle to sell: %d head" % selling if selling > 0 else "Cattle to sell: none")
	var special := SaleDay.special_on(farm.date)
	farm_menu.set_text("sale", ("Go to the sale" + (": the %s" % SaleDay.SPECIALS[special].name if special != "" else "")
		+ (" (hauling them yourself)" if hauling() else "")) if farm.to_sale else "Sale's over till next Thursday")
	# The week's news, as much as fits on the screen (a full farm's pens take room).
	for news in range(FarmCards.FARM_NEWS, -1, -1):
		farm_menu.set_body(FarmCards.farm_card(farm, market, news))
		if news == 0 or farm_menu.fits():
			break


## The neighbor's note this week (its first weeks, notes on): pinned top right beside the
## farm's week, over the yard's sky, off the week's panel (that's full enough on a full farm).
func _pin_note() -> void:
	if farm_note:
		farm_menu.remove_child(farm_note)
		farm_note.queue_free()
		farm_note = null
	var n := FarmHelp.note(farm.weeks) if Settings.farm_notes else []
	if n.is_empty():
		return
	farm_note = FarmCards.note_slip(n[1])
	farm_menu.add_child(farm_note)
	farm_note.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 24)
	farm_note.grow_horizontal = Control.GROW_DIRECTION_BEGIN


## How the farm works, on the page the neighbor's note this week is about (or the first).
func open_help() -> void:
	var note := FarmHelp.note(farm.weeks) if farm and Settings.farm_notes else []
	var at := Menus._line(help_menu, note[0]) if not note.is_empty() else 0
	help_menu.open(at)  # (its page: moved)


func _show_help(id: String) -> void:
	if id == "back":
		return
	help_menu.set_subtitle(FarmHelp.title(id))
	var label := CarSelect._label(FarmHelp.page(id), 17, Look.INK)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 640
	help_menu.set_body(label)


## The hay in your barn and the hay ground.
func open_hay(at := 0) -> void:
	_refresh_hay()
	hay_menu.open(at)


## Cut the hay ground, or off to the hay sale.
func _on_hay(id: String) -> void:
	match id:
		"cut":
			var cash := farm.cash
			var h := farm.cut_hay()
			_refresh_hay()
			if h:
				hay_menu.set_subtitle("Cut: %s, for %s.%s" % [h.describe(), SaleRingScreen._money(cash - farm.cash),
					" Rain caught it down." if h.rained else ""])
			else:
				hay_menu.set_subtitle(_cut_text())
		"sale":
			if farm.hay_to_sale:
				hay_menu.close()
				hay_sale.open(farm)
			else:
				hay_menu.set_subtitle(_no_hay_sale() + ".")
		"done":
			_back_to_farm(hay_menu, "hay")


## What of your hay goes to this Thursday's hay sale, and your floor (the cattle's too).
func _on_hay_sell(id: String, step: int) -> void:
	if hay_sale.sale and hay_sale.farm == farm and hay_sale.sale.date == farm.date and not hay_sale.finished:
		hay_menu.set_subtitle("The hay sale's under way: too late to change what's in it.")
		return
	if id == "floor":
		farm.floor_share = Farm.FLOORS[posmod(Farm.FLOORS.find(farm.floor_share) + step, Farm.FLOORS.size())]
	elif id == "haul":
		if farm.haul_stress >= 0.0:
			sell_menu.set_subtitle("They're at the barn already.")
			return
		farm.haul_own = not farm.haul_own
	else:
		farm.hay_sell = Farm.HAY_SELL[posmod(Farm.HAY_SELL.find(farm.hay_sell) + step, Farm.HAY_SELL.size())]
	_refresh_hay()


func _refresh_hay() -> void:
	hay_menu.set_subtitle("%s  ·  This week's forecast: %s" % [Challenge.describe_date(farm.date), HayField.describe_forecast(farm.rain_chance)])
	var selling := Hay.count(floorf(farm.hay_for_sale()))
	hay_menu.set_value("sell", Farm.HAY_SELL_NAMES[farm.hay_sell] + (" (%d bales)" % selling if farm.hay_sell != "" else ""))
	hay_menu.set_value("floor", Farm.floor_name(farm.floor_share))
	hay_menu.set_text("cut", "Cut the hay ground: about %d bales" % farm.hay_field.bales_now() if farm.hay_field.can_cut(farm.day)
		else "Nothing to cut yet")
	hay_menu.set_text("sale", "Go to the hay sale (11 AM)" if farm.hay_to_sale else _no_hay_sale())
	hay_menu.set_body(FarmCards.hay_card(farm))


## The pastures' screen: how bad the thistles are in each, and getting them sprayed.
func open_pastures(at := 0) -> void:
	_refresh_pastures()
	pastures_menu.open(at)


## Whether there's a drone of your own (bought in the hangar: Drones).
func _has_drone() -> bool:
	return not Drones.owned(menus.records_path).is_empty()


## Whether your drone can do the pastures' work this week: spray them (a drone of your own), or
## at frost seeding time seed them (a spreading system: the T25's, Drones.PARTS, or the T50's own).
func _can_fly() -> bool:
	if not Pasture.frost_seeding(farm.day):
		return _has_drone()
	return Drones.spreads(Drones.owned(menus.records_path), Drones.parts(menus.records_path))


## A pasture's thistles sprayed (hired done, or out to fly your drone over it: Menus.fly_pasture),
## or Done.
func _on_pastures(id: String) -> void:
	if id == "done":
		pastures_menu.close()
		_refresh_move()
		move_menu.open(Menus._line(move_menu, "pastures"))
		return
	var i := int(id.substr(5))
	var p := farm.pastures()[i] as Pasture
	if Pasture.frost_seeding(farm.day):
		_seed(p, i)
		return
	if by_drone and _has_drone() and p.sprayed_on != farm.date and Pasture.kill(farm.day) > 0.0:
		FarmSave.save(farm, _farm_path())
		menus.fly_pasture.emit(farm, i)
		return
	var cash := farm.cash
	var before := p.thistles
	var clover := p.clover_now()
	var cleared := farm.spray_pasture(p, true)
	_refresh_pastures()
	if cleared > 0.0:
		pastures_menu.set_subtitle("%s sprayed, for %s: about %d%% of it was thistles, about %d%% now%s." % [p.name,
			SaleRingScreen._money(cash - farm.cash), roundi(before * 100.0), maxi(roundi(p.thistles * 100.0), 1),
			" (and most of its clover)" if clover >= 0.05 else ""])
	elif p.sprayed_on == farm.date:
		pastures_menu.set_subtitle("%s's been sprayed this week." % p.name)
	else:
		pastures_menu.set_subtitle("The thistles are down for the winter: nothing to spray till the spring.")


## Pasture `i` (`p`) frost seeded with clover: out to fly your drone and its spreader over it
## (Menus.fly_pasture: as many flights as it takes), or hired flown on.
func _seed(p: Pasture, i: int) -> void:
	if p.seeded_all():
		pastures_menu.set_subtitle("%s's all frost seeded this winter." % p.name)
		return
	if by_drone and _can_fly():
		FarmSave.save(farm, _farm_path())
		menus.fly_pasture.emit(farm, i)
		return
	var cash := farm.cash
	var more := farm.seed_pasture(p)
	_refresh_pastures()
	pastures_menu.set_subtitle("%s frost seeded with red clover, for %s: %s" % [p.name, SaleRingScreen._money(cash - farm.cash),
		"it'll come up in April, and be a stand by July." if more > 0.0 else "its stand's as good as it gets already."])


func _refresh_pastures() -> void:
	var seeding := Pasture.frost_seeding(farm.day)
	var when := "The thistles are rosettes: a spray kills most of them"
	if seeding:
		when = "Frost seeding time: clover broadcast now works in with the freezing and thawing"
	elif not Pasture.growing(farm.day):
		when = "The thistles are down for the winter, nothing to spray"
	elif Pasture.kill(farm.day) < Pasture.KILL_ROSETTE:
		when = "The thistles are bolted and in flower: a spray kills about half"
	pastures_menu.set_subtitle("%s  ·  %s" % [Challenge.describe_date(farm.date), when])
	by_drone = by_drone and _can_fly()
	var how := "your drone, patch by patch: just the 2,4-D" if by_drone else "hired, a custom rig" + ("" if _has_drone() else " (or a drone of your own)")
	if seeding:
		how = "your drone and its spreader: just the seed" if by_drone else "hired, flown on" + (
			"" if _can_fly() else " (or your drone, with its spreader)" if _has_drone() else " (or a drone of your own)")
	pastures_menu.set_value("how", how)
	var pastures := farm.pastures()
	for i in pastures.size():
		var p := pastures[i] as Pasture
		var text: String
		if seeding:
			text = "Hire %s frost seeded with clover: %s" % [p.name, SaleRingScreen._money(p.seed_cost(true) * p.seed_left())]
			if by_drone:
				text = "Fly your drone over %s with clover seed: about %s of seed%s" % [p.name, SaleRingScreen._money(maxf(CloverJob.estimate(p), 1.0)),
					" (%d%% of it seeded)" % floori(p.seeded_share * 100.0) if p.seeding_now() else ""]
			if p.seeded_all():
				text = "%s: all frost seeded this winter" % p.name
		else:
			text = "Hire %s sprayed: %s" % [p.name, SaleRingScreen._money(p.spray_cost(true))]
			if by_drone:
				text = "Fly your drone over %s: about %s of 2,4-D" % [p.name, SaleRingScreen._money(maxf(ThistleJob.estimate(p), 1.0))]
			if p.sprayed_on == farm.date:
				text = "%s: sprayed this week" % p.name
			elif not Pasture.growing(farm.day):
				text = "%s: nothing to spray till the spring" % p.name
		pastures_menu.set_text("spray%d" % i, text)
	pastures_menu.set_body(FarmCards.pastures_card(farm))


## Your drone's back from pasture `i`'s thistles (main: ThistleJob's `order`, flown): what it
## sprayed kills its share of them, the farm pays for the 2,4-D (and any crash or fine), saved;
## and the Pastures screen again, saying how it went.
func pasture_sprayed(farm_: Farm, i: int, order: WorkOrder) -> void:
	farm = farm_
	var p := farm.pastures()[i] as Pasture
	var before := p.thistles
	var cost := ThistleJob.cost(order)
	var over := order.sprayed_total() * SprayDrone.HOPPER_AREA / (p.acres * WorkOrder.ACRE)  # (where the 2,4-D landed: its clover there)
	var cleared := farm.drone_spray(p, order.coverage(), cost, over)
	_back_to_pastures(i)
	var how := "%s, with your drone: %d%% of the patches, for %s" % [p.name, floori(order.coverage() * 100.0), SaleRingScreen._money(cost)]
	if order.crashes > 0:
		how += " (a crash's parts among it)" if order.crashes == 1 else " (%d crashes' parts among it)" % order.crashes
	pastures_menu.set_subtitle(how + (": about %d%% of it was thistles, about %d%% now." % [roundi(before * 100.0), maxi(roundi(p.thistles * 100.0), 1)]
		if cleared > 0.0 else ": nothing sprayed."))


## Your drone's back from frost seeding pasture `i` (main: CloverJob's `order`, flown): what it
## seeded joins what's seeded this winter, the farm pays for the seed (and any crash), saved;
## and the Pastures screen again, saying how it went.
func pasture_seeded(farm_: Farm, i: int, order: WorkOrder) -> void:
	farm = farm_
	var p := farm.pastures()[i] as Pasture
	var cost := CloverJob.cost(order)
	var more := CloverJob.seeded(order)
	farm.drone_seed(p, more, cost, CloverJob.mask(order))
	_back_to_pastures(i)
	var how := "%s, with your drone: %d%% of it seeded, for %s" % [p.name, floori(more * 100.0), SaleRingScreen._money(cost)]
	if order.crashes > 0:
		how += " (a crash's parts among it)" if order.crashes == 1 else " (%d crashes' parts among it)" % order.crashes
	if more <= 0.0:
		how += ": nothing seeded."
	elif p.seeded_all():
		how += ": all of it now. It'll come up in April, and be a stand by July."
	else:
		how += ": %d%% of it all told. Fly it again for the rest (it'll come up in April)." % floori(p.seeded_share * 100.0)
	pastures_menu.set_subtitle(how)


## Back from your drone over pasture `i`: the farm saved, its screen behind, and the Pastures
## screen on that pasture's line.
func _back_to_pastures(i: int) -> void:
	FarmSave.save(farm, _farm_path())
	_move = _first_move()
	open_farm()
	farm_menu.close()
	by_drone = true
	open_pastures(Menus._line(pastures_menu, "spray%d" % i))


## Why there's no hay sale to go to.
func _no_hay_sale() -> String:
	return "No hay sale: it's Thanksgiving week" if SaleDay.special_on(farm.date) == SaleDay.THANKSGIVING else "Hay sale's over till next Thursday"


## Why there's nothing to cut.
func _cut_text() -> String:
	if not Pasture.growing(farm.day):
		return "The hay ground's not growing: nothing to cut till the spring."
	return "Not enough to cut yet: %s lb an acre standing, and it's worth it from %s." % [
		Hud._fmt(int(snappedf(farm.hay_field.standing, 50.0))), Hud._fmt(int(HayField.READY))]


## The bank's screen: your money or the loan, your line, the year's fees.
func open_bank() -> void:
	bank_menu.set_subtitle("%s  ·  Your banker: %s  ·  The yearly review: %s" % [Challenge.describe_date(farm.date), Bank.BANKER,
		Challenge.describe_date(Bank.next_review(farm.date))])
	bank_menu.set_body(FarmCards.bank_card(farm))
	bank_menu.open()


## Your farm, read from its save the first time it's wanted (null: you've none; the_farm()
## starts one).
func farm_if_any() -> Farm:
	if farm == null:
		farm = FarmSave.load_farm(_farm_path(), market)
	return farm


## Your farm saved, as it is (what the other games have spent of its money: the hangar).
func save_farm() -> void:
	FarmSave.save(farm, _farm_path())


## From a screen of the farm's back to it, on its line.
func _back_to_farm(menu: Menu, id: String) -> void:
	menu.close()
	open_farm(Menus._line(farm_menu, id))


func _refresh_rations() -> void:
	var w := farm.weather.week(farm.date)
	rations_menu.set_subtitle("%s  ·  This week: %s (%d°F's usual)" % [Challenge.describe_date(farm.date),
		FarmWeather.describe(w), roundi(w.normal)])
	for i in Farm.PENS:
		var pen := farm.pens[i]
		rations_menu.set_text("pen%d" % i, "%s (%s)" % [pen.name, pen.describe()])
		rations_menu.set_value("pen%d" % i, Growth.RATIONS[pen.ration].name)
	rations_menu.set_value("care", "Shots and wormer, $%d a head" % roundi(Health.PROCESS) if farm.process else "Nothing")
	rations_menu.set_value("bedding", "Extra straw, $%.2f a head a day" % Farm.BEDDING if farm.bedding else "No straw")
	rations_menu.set_text("bqa", "Beef Quality Assurance:   %s" % ("certified through %s" % Bqa.until_text(farm.bqa)
		if farm.bqa_ok() else "take the quiz"))
	rations_menu.set_body(FarmCards.rations_card(farm))


## Out of the ring to the Lunchroom (item 26: Lunchroom), the rest of that part of the sale
## gone by.
func open_lunch() -> void:
	lunch = Lunchroom.visit(barn.sale, barn.index, barn.regulars, barn.farm, barn.lunch_seed())
	_show_lunch()
	lunch_menu.open(Menus._line(lunch_menu, "back"))


func _show_lunch() -> void:
	var next := "The sale's over." if barn.finished else "%s, and the %s are next in the ring." % [barn.sale.clock(barn.index),
		barn.sale.segment(barn.index).to_lower()]
	lunch_menu.set_subtitle("Pancakes, cinnamon rolls, sandwiches, the daily special and homemade pie. " + next)
	for m: Array in Lunchroom.MENU:
		lunch_menu.set_text(m[0], "%s   $%.2f" % [lunch.item_name(m[0]), m[2]])
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	for line: String in lunch.overheard():
		var label := CarSelect._label(line, 17, Look.INK)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		label.custom_minimum_size.x = 760
		box.add_child(label)
	if lunch.said != "":
		var label := CarSelect._label(lunch.said, 15, Look.SOFT)
		label.custom_minimum_size.x = 760
		box.add_child(label)
	lunch_menu.set_body(box)


## Something off the board (paid for, out of your farm's cash, and you hear a little more), or
## back to the ring.
func _on_lunch(id: String) -> void:
	if id == "back":
		lunch_menu.close()
		barn.back_in()
		return
	var paid := lunch.order(id)
	if barn.farm:
		barn.farm.cash -= paid
	_show_lunch()


## The BQA quiz (item 24: Bqa), from Feed and care.
func _start_quiz() -> void:
	_quiz = Bqa.quiz(randi())
	rations_menu.close()
	_show_quiz()
	bqa_menu.open()


func _show_quiz() -> void:
	bqa_menu.set_subtitle(_quiz.question())
	var answers := _quiz.answers()
	for i in answers.size():
		bqa_menu.set_text("a%d" % i, answers[i])
	var note := _quiz.said if _quiz.said != "" else ("The packers buy fat cattle only from BQA-certified producers. Get %d of these %d right "
		+ "and you're certified for %d years.") % [Bqa.PASS, Bqa.ASK, Bqa.YEARS]
	var label := CarSelect._label(note, 15, Look.SOFT)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 720
	bqa_menu.set_body(label)


## An answer: on to the next question, or back to Feed and care with how it went.
func _on_quiz(id: String) -> void:
	_quiz.answer(int(id.substr(1)))
	if not _quiz.done():
		_show_quiz()
		bqa_menu.open()
		return
	if _quiz.passed():
		farm.bqa = farm.date
		_back_to_rations("You passed, %d of %d: BQA certified through %s. The packers will buy your fat cattle." % [_quiz.right,
			Bqa.ASK, Bqa.until_text(farm.bqa)])
	else:
		_back_to_rations("%d of %d right, and it takes %d: take it again any time. (%s)" % [_quiz.right, Bqa.ASK, Bqa.PASS, _quiz.said])


func _back_to_rations(said: String) -> void:
	bqa_menu.close()
	_refresh_rations()
	if said != "":
		rations_menu.set_subtitle(said)
	rations_menu.open(Menus._line(rations_menu, "bqa"))
	FarmSave.save(farm, _farm_path())


## The move screen's first pick: the first pen with cattle in it (a drylot's first), out to
## the first pasture with room (else anywhere with room).
func _first_move() -> Vector2i:
	var from := -1
	for i in farm.pens.size():
		if not farm.pens[i].cattle.is_empty():
			from = i
			break
	return Vector2i(from, _next_to(from, -1, 1, true))


## The next place along from `at` (`step` ±1) that `from`'s cattle can go to: one with room,
## not `from` (`grass`: a pasture's first, if one has room).
func _next_to(from: int, at: int, step: int, grass := false) -> int:
	if from < 0:
		return -1
	var n := farm.pens.size()
	if grass:
		for i in n:
			if farm.pens[i] is Pasture and i != from and farm.pens[i].room() > 0:
				return i
	for k in range(1, n + 1):
		var i := posmod(at + step * k, n)
		if i != from and farm.pens[i].room() > 0:
			return i
	return -1


## ◀ ▶ on the move screen: from (the places with cattle) or to (the places with room).
func _on_move_pick(id: String, step: int) -> void:
	var n := farm.pens.size()
	if id == "from":
		for k in range(1, n + 1):
			var i := posmod(_move.x + step * k, n)
			if not farm.pens[i].cattle.is_empty():
				_move.x = i
				break
		if _move.y == _move.x or _move.y < 0:
			_move.y = _next_to(_move.x, _move.x, 1, true)
	else:
		_move.y = _next_to(_move.x, _move.y, step)
	_refresh_move()


func _on_move(id: String) -> void:
	match id:
		"go":
			if _move.x < 0 or _move.y < 0:
				return
			var from := farm.pens[_move.x]
			var to := farm.pens[_move.y]
			var n := farm.move(from, to)
			_move = _first_move() if from.cattle.is_empty() else Vector2i(_move.x, _next_to(_move.x, _move.y, 1))
			_refresh_move()
			move_menu.set_subtitle("%d head from %s to %s." % [n, from.name, to.name])
		"pastures":
			move_menu.close()
			open_pastures()
		"done":
			_back_to_farm(move_menu, "move")


func _refresh_move() -> void:
	move_menu.set_subtitle("Cattle you buy come home to a pen. Out on grass they eat what it grows, for the rent and their keep.")
	var from: Pen = farm.pens[_move.x] if _move.x >= 0 else null
	var to: Pen = farm.pens[_move.y] if _move.y >= 0 else null
	move_menu.set_value("from", "%s, %s" % [from.name, from.describe()] if from else "nowhere: no cattle")
	move_menu.set_value("to", "%s, room for %d" % [to.name, to.room()] if to else "nowhere with room")
	move_menu.set_body(FarmCards.move_card(farm, from, to))


## Your pens to the sale: kept home, or sold as they are, or sorted; and your floor. Not once
## the sale's under way.
func _on_sell(id: String, step: int) -> void:
	if _sale_on():
		sell_menu.set_subtitle("The sale's under way: too late to change what's in it.")
		return
	if farm.bank.calling():
		sell_menu.set_subtitle("%s's sending them all to the sale, with no floor: it's not up to you." % Bank.BANKER)
		return
	if id == "floor":
		farm.floor_share = Farm.FLOORS[posmod(Farm.FLOORS.find(farm.floor_share) + step, Farm.FLOORS.size())]
	elif id == "haul":
		if farm.haul_stress >= 0.0:
			sell_menu.set_subtitle("They're at the barn already.")
			return
		farm.haul_own = not farm.haul_own
	else:
		var pen := farm.pens[int(id.substr(3))]
		if pen.cattle.is_empty():
			return
		pen.sell = Farm.SELL[posmod(Farm.SELL.find(pen.sell) + step, Farm.SELL.size())]
	_refresh_sell()


## Your farm's sale's started, and isn't over.
func _sale_on() -> bool:
	return barn.farm == farm and barn.sale != null and not barn.finished and barn.sale.date == farm.date


func _close_sell() -> void:
	sell_menu.close()
	open_farm(Menus._line(farm_menu, "sell"))


func _refresh_sell() -> void:
	sell_menu.set_subtitle("For %s. Steers and heifers sell apart; sorted, the heavier half sells apart from the lighter." % (
		"this Thursday's sale" if farm.to_sale else "next Thursday's sale"))
	for i in farm.pens.size():
		var pen := farm.pens[i]
		var span := pen.weights()
		sell_menu.set_text("pen%d" % i, "%s (%s)" % [pen.name, pen.describe()] if pen.cattle.is_empty() else
			"%s (%s, %s–%s#)" % [pen.name, pen.describe(), Hud._fmt(int(span.x)), Hud._fmt(int(span.y))])
		sell_menu.set_value("pen%d" % i, "—" if pen.cattle.is_empty() else Farm.SELL_NAMES[pen.sell])
	sell_menu.set_value("floor", Farm.floor_name(farm.floor_share))
	sell_menu.set_value("haul", "Your pickup and trailer" if farm.haul_own else "The trucker")
	var load := farm.haul_load(market)
	var head := 0
	for lot: Lot in load:
		head += lot.head
	sell_menu.set_text("haul", "How they get there (one load: %d head)" % head if farm.haul_own and head > 0 else "How they get there")
	sell_menu.set_body(FarmCards.sell_card(farm, market))


## Today's daily sale's day (or sale_day).
func daily_sale_day() -> String:
	return sale_day if sale_day != "" else Challenge.today()


func open_barn_daily(from: Menu) -> void:
	menus.leave(from)
	var day := daily_sale_day()
	barn_daily.set_subtitle(Challenge.describe_date(day) + "  ·  the same sale for everyone today")
	barn_daily.set_body(FarmCards.sale_card(day, {} if Leaderboard.enabled() else {"ok": false, "error": "off"}))
	barn_daily.open()
	if Leaderboard.enabled():
		Leaderboard.fetch_sales(day)


func _on_sales_fetched(day: String, board: Dictionary) -> void:
	if barn_daily.visible and day == daily_sale_day() and board.get("game", Leaderboard.BARN_DAILY) == Leaderboard.BARN_DAILY:
		barn_daily.set_body(FarmCards.sale_card(day, board))


## For the records screen: "\nYour farm: 14 weeks since Thursday, December 10, worth $63,200
## (your best, $71,000)" ("" without one).
func farm_record() -> String:
	var yours := farm if farm else FarmSave.load_farm(_farm_path(), CattleMarket.new())
	if yours == null:
		return ""
	if yours.lost:
		return "\nYour farm: lost to the bank after %d %s" % [yours.weeks, "week" if yours.weeks == 1 else "weeks"]
	return "\nYour farm: %d %s since %s, worth %s (your best, %s)" % [yours.weeks, "week" if yours.weeks == 1 else "weeks",
		Challenge.describe_date(yours.started), SaleRingScreen._money(yours.net_worth()), SaleRingScreen._money(yours.best_worth)]
