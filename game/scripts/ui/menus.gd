class_name Menus
extends Node
## The hub (in the Casey's: pick one of the Kalona games, the driving game, your farm or the
## crop duster to come), each game's own start screen and its screens (the driving game's
## title, the pause menu, the leaderboard and the daily challenge; your farm's, over the farm
## itself: farm_view, its week, the sale ring, the daily sale, the market report), the
## settings and the records (kept by game), and getting between them. Main does what they
## ask (see the signals).

signal drive(practice: bool)  ## off to the garage
signal challenge(day: String)  ## drive the daily challenge
signal resume
signal restart
signal garage
signal to_title
signal to_driving  ## the hub's Highways 1 & 22: main opens the driving title (on the garage's route)
signal to_hub  ## the driving title's Back to Kalona: main opens the hub (in the Casey's)
signal quit

const VERSION := "v0.9.15"
const SELL_ROWS := 5  ## lots the sell screen lists (the most that fit)
const HAY_ROWS := 5  ## stacks the hay screen lists
const FARM_NEWS := 4  ## lines of the week's news on the farm's screen, at the most
const NOTE_WIDTH := 380  ## the neighbor's note, pinned beside the farm's week (its text)
const FARM_SUBTITLE := "Cattle of your own, and Thursdays at the Kalona Sales Barn"
const SETTINGS := [["preset", "Graphics"], ["render_scale", "Resolution"], ["scenery", "Scenery"],
	["shadows", "Shadows"], ["fullscreen", "Display"], ["master_volume", "Volume"], ["effects_volume", "Car and effects"],
	["radio_volume", "Radio"], ["rumble", "Controller rumble"], ["shake", "Camera shake"], ["ghost", "Ghost car"], ["touch_controls", "Touch controls"], ["farm_notes", "Notes on the farm"]]

var hub: Menu  ## where the game starts: pick a game (in the Casey's: main's CaseysInside); each has its own start screen
var title: Menu  ## the driving game's
var pause: Menu
var settings: Menu
var records: Menu
var leaderboard: Menu  ## the shared top tens (when there's a leaderboard)
var daily: Menu  ## the daily challenge: what it is today, and today's top tens
var farm_title: Menu  ## the farm game's start screen (over your farm: farm_view): your farm, a sale day, the daily sale, the report
var farm_view: FarmView  ## your farm in 3D, behind the farm game's screens (_sync_yard)
var barn_daily: Menu  ## the daily sale: what it is today, and today's ten best
var farm_menu: Menu  ## your farm's week: the pens and pastures, off to the sale or on to next Thursday
var rations_menu: Menu  ## what each pen's fed
var move_menu: Menu  ## cattle from a pen out to grass, and back
var hay_menu: Menu  ## the hay in your barn, the hay ground, and off to the hay sale
var hay_sale: HaySaleScreen  ## Thursday's 11 AM hay sale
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
var barn_records: Label  ## the sale barn's, on the records screen
var challenge_day := ""  ## the day the daily challenge is for ("" = today, UTC; the menu QA picks one)
var sale_day := ""  ## the day the daily sale is for ("" = today, UTC)
var records_path := ""  ## where the records are kept ("" in tests: none)
var farm_save := ""  ## where your farm's kept (FarmSave; beside the records, "" in tests and pictures: none)
var _back_to: Menu  ## where the settings and records go back to
var _move := Vector2i(-1, -1)  ## the move screen's: from and to (farm.pens' indexes; -1: none)
var _new_asked := false  ## Start a new farm's been pressed once: again, and it's done


func setup(path: String) -> void:
	records_path = path
	farm_save = FarmSave.path_for(path)
	process_mode = Node.PROCESS_MODE_ALWAYS

	farm_view = FarmView.new()
	add_child(farm_view)
	farm_view.setup()

	var route := Routes.info()
	var web := OS.has_feature("web")  # in a browser: no quitting (close the tab), no radio
	var shared := Leaderboard.enabled()
	hub = _menu("KALONA", "Games from a small Iowa town", "left", 64, 6)
	for b: Array in [["driving", "Highways 1 & 22"], ["farm", "Your farm"], ["duster", "Crop dusting"],
			["records", "Records"], ["settings", "Settings"], ["quit", "Quit"]]:
		if not (web and b[0] == "quit"):
			hub.add_button(b[0], b[1])
	hub.set_footer("▲ ▼ choose     Enter / A: OK          %s" % VERSION)
	hub.set_backdrop(0.94)  # the board's papers stay behind it in the Casey's
	hub.chosen.connect(_on_hub)
	hub.closed.connect(func(): hub.open(hub.items.size() - 1))  # Esc: over to Quit (or Settings, on the web)

	title = _menu(route.title, "%s → %s" % [route.from, route.to], "left", 64, 6)
	for b: Array in [["drive", "Drive"], ["challenge", "Daily challenge"], ["practice", "Practice"],
			["records", "Records"], ["leaderboard", "Leaderboard"], ["settings", "Settings"], ["hub", "Back to Kalona"]]:
		if not (not shared and b[0] == "leaderboard"):
			title.add_button(b[0], b[1])
	title.set_footer("▲ ▼ choose     Enter / A: OK          %s" % VERSION)
	title.chosen.connect(_on_title)
	title.closed.connect(func(): title.open(title.items.size() - 1))  # Esc: over to Back to Kalona

	pause = _menu("PAUSED", "", "center", 44, 6)
	for b: Array in [["resume", "Resume"], ["restart", "Restart the run"], ["garage", "Change car"],
			["settings", "Settings"], ["title", "Quit to the title screen"], ["quit", "Quit the game"]]:
		if not (web and b[0] == "quit"):
			pause.add_button(b[0], b[1])
	pause.chosen.connect(_on_pause)
	pause.closed.connect(func(): resume.emit())

	settings = _menu("SETTINGS", "Saved as you change them", "center", 40, 8)
	for s: Array in SETTINGS:
		if not (web and s[0] == "radio_volume"):
			settings.add_option(s[0], s[1], Settings.describe(s[0]))
	if shared:
		settings.add_option("player_name", "Leaderboard name", Settings.describe("player_name"))
	settings.add_button("back", "Back")
	settings.set_row_size(22)
	settings.set_tight()
	settings.set_footer("▲ ▼ choose     ◀ ▶ change     Esc / B: back")
	settings.adjusted.connect(func(id: String, direction: int):
		Settings.step(id, direction)
		_refresh_settings())
	settings.chosen.connect(func(_id): _close(settings))
	settings.closed.connect(func(): _close(settings))

	records = _menu("RECORDS", "Kept by game", "center", 40, 8)
	records.add_button("back", "Back")
	records.set_footer("Esc / B: back")
	records.chosen.connect(func(_id): _close(records))
	records.closed.connect(func(): _close(records))

	leaderboard = _menu("LEADERBOARD", "%s: the top ten, from everyone's runs" % route.title.capitalize(), "center", 40, 8)
	leaderboard.add_button("back", "Back")
	leaderboard.set_footer("Esc / B: back")
	leaderboard.chosen.connect(func(_id): _close(leaderboard))
	leaderboard.closed.connect(func(): _close(leaderboard))
	Leaderboard.fetched.connect(_on_fetched)

	daily = _menu("DAILY CHALLENGE", "", "center", 40, 8)
	daily.add_button("go", "Drive it")
	daily.add_button("back", "Back")
	daily.chosen.connect(func(id: String):
		if id == "go":
			challenge.emit(daily_challenge().date)  # (main closes it, or says it's loading the route)
		else:
			_close(daily))
	daily.closed.connect(func(): _close(daily))

	farm_title = _menu("YOUR FARM", FARM_SUBTITLE, "left", 64, 6)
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

	barn_daily = _menu("DAILY SALE", "", "center", 40, 8)
	barn_daily.add_button("go", "Go to the sale")
	barn_daily.add_button("back", "Back")
	barn_daily.chosen.connect(func(id: String):
		if id == "go":
			barn_daily.close()
			barn.open(daily_sale_day())
		else:
			_close(barn_daily))
	barn_daily.closed.connect(func(): _close(barn_daily))
	Leaderboard.sales_fetched.connect(_on_sales_fetched)

	barn = SaleRingScreen.new()
	add_child(barn)
	barn.setup()
	barn.records_path = records_path
	barn.closed.connect(func():
		if barn.farm:
			open_farm(_line(farm_menu, "week"))
		else:
			farm_title.open(_line(farm_title, "daily" if barn.daily != "" else "sale")))
	barn.stepped_out.connect(open_lunch)

	lunch_menu = _menu("THE LUNCHROOM", "", "center", 34, 8)
	lunch_menu.set_row_size(20)
	lunch_menu.set_tight()
	lunch_menu.set_backdrop(0.94)
	for m: Array in Lunchroom.MENU:
		lunch_menu.add_button(m[0], "")
	lunch_menu.add_button("back", "Back to the ring")
	lunch_menu.set_footer("▲ ▼ choose     Enter / A: have it     Esc / B: back to the ring")
	lunch_menu.chosen.connect(_on_lunch)
	lunch_menu.closed.connect(func(): _on_lunch("back"))

	farm_menu = _menu("THIS WEEK", "", "left", 34, 6)
	farm_menu.set_row_size(20)
	farm_menu.set_tight()
	for b: Array in [["rations", "Feed and care"], ["move", "Move cattle"], ["hay", "Hay"], ["sell", "Cattle to sell"],
			["bank", "The bank"], ["sale", "Go to the sale"], ["week", "Feed to next Thursday"], ["help", "How it works"], ["back", "Back"]]:
		farm_menu.add_button(b[0], b[1])
	farm_menu.set_footer("▲ ▼ choose     Enter / A: OK     Esc / B: back")
	farm_menu.chosen.connect(_on_farm)
	farm_menu.moved.connect(func(_id): _sync_yard())
	farm_menu.closed.connect(func(): _on_farm("back"))

	rations_menu = _menu("FEED AND CARE", "", "left", 34, 6)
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

	bqa_menu = _menu("BEEF QUALITY ASSURANCE", "", "left", 34, 6)
	bqa_menu.set_row_size(22)
	for i in 3:
		bqa_menu.add_button("a%d" % i, "")
	bqa_menu.set_footer("▲ ▼ choose     Enter / A: answer     Esc / B: leave it")
	bqa_menu.chosen.connect(_on_quiz)
	bqa_menu.closed.connect(func(): _back_to_rations(""))

	move_menu = _menu("MOVE CATTLE", "", "left", 34, 6)
	move_menu.set_row_size(22)
	move_menu.add_option("from", "From", "")
	move_menu.add_option("to", "To", "")
	move_menu.add_button("go", "Move them")
	move_menu.add_button("done", "Done")
	move_menu.set_footer("▲ ▼ choose     ◀ ▶ change     Enter / A: OK     Esc / B: back")
	move_menu.adjusted.connect(_on_move_pick)
	move_menu.chosen.connect(_on_move)
	move_menu.closed.connect(func(): _back_to_farm(move_menu, "move"))

	hay_menu = _menu("HAY", "", "left", 34, 6)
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

	hay_sale = HaySaleScreen.new()
	add_child(hay_sale)
	hay_sale.setup()
	hay_sale.closed.connect(func(): open_hay(_line(hay_menu, "sale")))

	report_menu = _menu("MARKET REPORT", "", "center", 30, 6)
	report_menu.set_row_size(22)
	report_menu.set_backdrop(0.94)
	report_menu.add_button("back", "Back")
	report_menu.chosen.connect(func(_id): _close_report())
	report_menu.closed.connect(_close_report)

	help_menu = _menu("HOW IT WORKS", "", "left", 34, 6)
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

	bank_menu = _menu("THE BANK", "", "left", 34, 6)
	bank_menu.set_row_size(22)
	bank_menu.add_button("done", "Done")
	bank_menu.set_footer("Enter / A: OK     Esc / B: back")
	bank_menu.chosen.connect(func(_id): _back_to_farm(bank_menu, "bank"))
	bank_menu.closed.connect(func(): _back_to_farm(bank_menu, "bank"))

	sell_menu = _menu("TO THE SALE", "", "left", 34, 6)
	sell_menu.set_row_size(20)
	for i in Farm.PLACES:
		sell_menu.add_option("pen%d" % i, "Pen %d" % (i + 1), "")
	sell_menu.add_option("floor", "Your floor", "")
	sell_menu.add_button("done", "Done")
	sell_menu.set_footer("▲ ▼ choose     ◀ ▶ change     Enter / A: OK     Esc / B: back")
	sell_menu.adjusted.connect(_on_sell)
	sell_menu.chosen.connect(func(_id): _close_sell())
	sell_menu.closed.connect(_close_sell)

	for layer: CanvasLayer in [farm_title, farm_menu, rations_menu, bqa_menu, move_menu, hay_menu, hay_sale, sell_menu, bank_menu,
			help_menu, report_menu, barn_daily, lunch_menu, settings, records, barn]:
		layer.visibility_changed.connect(_sync_yard)


## Where a menu's line is (its first, if it hasn't one).
static func _line(menu: Menu, id: String) -> int:
	return maxi(menu.items.find_custom(func(it): return it.id == id), 0)


## The hub: off to a game.
func _on_hub(id: String) -> void:
	match id:
		"driving":
			hub.close()
			if to_driving.get_connections().is_empty():  # (no main: the tests)
				title.open()
			else:
				to_driving.emit()
		"farm":
			hub.close()
			open_farm_title()
		"duster":
			hub.set_subtitle("Crop dusting from the Kalona airpark: coming, not built yet")
		"records":
			open_records(hub)
		"settings":
			open_settings(hub)
		"quit":
			quit.emit()


## The farm game's start screen, over your farm (the one you have, if you've one saved).
func open_farm_title(at := 0) -> void:
	if farm == null:
		farm = FarmSave.load_farm(_farm_path(), market)
	_refresh_farm_title()
	farm_title.open(at)


func _refresh_farm_title() -> void:
	farm_title.set_text("farm", "Continue" if farm else "Start your farm")
	farm_title.set_subtitle(("%s  ·  %s  ·  %d head" % [Challenge.describe_date(farm.date), farm.money_text(), farm.head()]) if farm
		else FARM_SUBTITLE)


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
			open_records(farm_title)
		"settings":
			open_settings(farm_title)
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
			hub.open(_line(hub, "farm"))


## Your farm behind the farm game's screens (FarmView): up while one of them is (and not the
## sale ring, which has its own), dressed for your farm's week, turned to what the screen's
## about; the main world's not drawn while it's up.
func _sync_yard() -> void:
	var line := _yard_line()
	var up := (line != "" or ((settings.visible or records.visible) and _back_to == farm_title)) and not barn.visible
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
			[sell_menu, "sell"], [bank_menu, "bank"], [help_menu, "help"], [report_menu, "report"], [barn_daily, "daily"], [lunch_menu, "sale"]]:
		if (screen[0] as CanvasLayer).visible:
			return screen[1]
	return ""


func _process(_delta: float) -> void:
	if not farm_view.visible:
		return
	farm_view.yard.dress(_yard_farm())  # (a week fed on, cattle moved: it's kept up)
	var share := 0.0
	for m: Menu in [farm_title, farm_menu, rations_menu, bqa_menu, move_menu, hay_menu, sell_menu, bank_menu, help_menu]:
		share = maxf(share, m.panel_share())
	farm_view.yard.panel = share


## Your farm's week (a farm started the first time, on this Thursday).
func open_farm(at := 0) -> void:
	_start_farm()
	_refresh_farm()
	farm_menu.open(at)


## Your farm: the one you had (saved), or a new one starting this Thursday.
func _start_farm() -> void:
	if farm == null:
		farm = FarmSave.load_farm(_farm_path(), market)
	if farm == null:
		farm = Farm.start(SaleDay.thursday_from(Challenge.today()), market, randi() % 1000000 + 1)


func _farm_path() -> String:
	return farm_save


## The latest market report, in your farm's part of the world (its sales, its weeks).
func open_report() -> void:
	_start_farm()
	var report := farm.market_report(market)
	report_menu.set_subtitle("%s  ·  Receipts: %s head  ·  Corn: %s" % [Challenge.describe_date(report.date), Hud._fmt(report.receipts),
		MarketCycle.corn_text(farm.market.corn)])
	report_menu.set_body(report_card(report))
	report_menu.open()


func _close_report() -> void:
	report_menu.close()
	open_farm_title(_line(farm_title, "report"))


## The report as the barn lays it out: the fat cattle, cows, bulls and bred cows down the left,
## the feeders down the right, and the early consignments under them.
static func report_card(report: MarketReport) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 48)
	columns.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(columns)
	for sections: Array in [["Fat cattle", "Holstein steers", "Market cows", "Bulls", "Bred cows & pairs"],
			["Feeder steers & bulls", "Feeder heifers"]]:
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 1)
		columns.add_child(column)
		for section: String in sections:
			if not report.rows.has(section):
				continue
			column.add_child(CarSelect._label(section.to_upper(), 14, Look.RED))
			var grid := GridContainer.new()
			grid.columns = 2
			grid.add_theme_constant_override("h_separation", 18)
			grid.add_theme_constant_override("v_separation", 0)
			for row: Array in report.rows[section]:
				for text: String in report.row_text(section, row):
					var label := CarSelect._label(text, 15, Look.INK)
					label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
					grid.add_child(label)
			var center := CenterContainer.new()
			center.add_child(grid)
			column.add_child(center)
		if sections[0] == "Feeder steers & bulls":
			for top: String in report.tops:
				var label := CarSelect._label(top, 14, Look.SOFT)
				label.custom_minimum_size.y = 0
				column.add_child(label)
	if not report.early.is_empty():
		box.add_child(CarSelect._label("EARLY CONSIGNMENTS FOR %s" % report.early_title().to_upper(), 14, Look.RED))
		var early := CarSelect._label("  ·  ".join(report.early), 14, Look.INK)
		early.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		early.custom_minimum_size.x = 760
		box.add_child(early)
	return box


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
			bank_menu.set_subtitle("%s  ·  Your banker: %s  ·  The yearly review: %s" % [Challenge.describe_date(farm.date), Bank.BANKER,
				Challenge.describe_date(Bank.next_review(farm.date))])
			bank_menu.set_body(bank_card(farm))
			bank_menu.open()
		"sale":
			if farm.to_sale:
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
			open_farm_title(_line(farm_title, "farm"))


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
	farm_menu.set_text("sale", ("Go to the sale" + (": the %s" % SaleDay.SPECIALS[special].name if special != "" else "")) if farm.to_sale
		else "Sale's over till next Thursday")
	# The week's news, as much as fits on the screen (a full farm's pens take room).
	for news in range(FARM_NEWS, -1, -1):
		farm_menu.set_body(farm_card(farm, market, news))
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
	farm_note = note_slip(n[1])
	farm_menu.add_child(farm_note)
	farm_note.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 24)
	farm_note.grow_horizontal = Control.GROW_DIRECTION_BEGIN


## How the farm works, on the page the neighbor's note this week is about (or the first).
func open_help() -> void:
	var note := FarmHelp.note(farm.weeks) if farm and Settings.farm_notes else []
	var at := _line(help_menu, note[0]) if not note.is_empty() else 0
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
	hay_menu.set_body(hay_card(farm))


## Why there's no hay sale to go to.
func _no_hay_sale() -> String:
	return "No hay sale: it's Thanksgiving week" if SaleDay.special_on(farm.date) == SaleDay.THANKSGIVING else "Hay sale's over till next Thursday"


## Why there's nothing to cut.
func _cut_text() -> String:
	if not Pasture.growing(farm.day):
		return "The hay ground's not growing: nothing to cut till the spring."
	return "Not enough to cut yet: %s lb an acre standing, and it's worth it from %s." % [
		Hud._fmt(int(snappedf(farm.hay_field.standing, 50.0))), Hud._fmt(int(HayField.READY))]


## From a screen of the farm's back to it, on its line.
func _back_to_farm(menu: Menu, id: String) -> void:
	menu.close()
	open_farm(_line(farm_menu, id))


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
	rations_menu.set_body(rations_card(farm))


## Out of the ring to the Lunchroom (item 26: Lunchroom), the rest of that part of the sale
## gone by.
func open_lunch() -> void:
	lunch = Lunchroom.visit(barn.sale, barn.index, barn.regulars, barn.farm, barn.lunch_seed())
	_show_lunch()
	lunch_menu.open(_line(lunch_menu, "back"))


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
	rations_menu.open(_line(rations_menu, "bqa"))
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
		"done":
			_back_to_farm(move_menu, "move")


func _refresh_move() -> void:
	move_menu.set_subtitle("Cattle you buy come home to a pen. Out on grass they eat what it grows, for the rent and their keep.")
	var from: Pen = farm.pens[_move.x] if _move.x >= 0 else null
	var to: Pen = farm.pens[_move.y] if _move.y >= 0 else null
	move_menu.set_value("from", "%s, %s" % [from.name, from.describe()] if from else "nowhere: no cattle")
	move_menu.set_value("to", "%s, room for %d" % [to.name, to.room()] if to else "nowhere with room")
	move_menu.set_body(move_card(farm, from, to))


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
	open_farm(_line(farm_menu, "sell"))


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
	sell_menu.set_body(sell_card(farm, market))


## The lots your pens would make at the sale, what they'd bring and your floor on them, and
## what the barn takes.
static func sell_card(farm_: Farm, market_: CattleMarket) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var lots := farm_.consign(market_)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 2)
	var rows: Array = [["Lot", "Head", "Weights", "Looks", "Worth about", "Your floor"]]
	for lot: Lot in lots.slice(0, SELL_ROWS):
		var span := Vector2(INF, 0.0)
		for a: Bovine in lot.cattle:
			span = Vector2(minf(span.x, a.weight), maxf(span.y, a.weight))
		var kind: String = {CattleMarket.COW: "cows", CattleMarket.BRED: "bred cows", CattleMarket.BULL: "bulls"}.get(lot.kind,
			Lot.SEX_WORDS.get(lot.sex, ["", "cattle"])[1])
		var worth := market_.price(lot.kind, farm_.day, lot.quality, lot.weight, lot.sex, lot.holstein)
		rows.append(["%s %s%s" % [lot.from, kind, ", " + lot.cut if lot.cut != "" else ""], str(lot.head),
			"%s–%s#" % [Hud._fmt(int(span.x)), Hud._fmt(int(span.y))], "uneven" if lot.uneven() else "even",
			SaleRingScreen.price_text(snappedf(worth, 0.25), lot.kind), SaleRingScreen.price_text(lot.floor, lot.kind) if lot.floor > 0.0 else "—"])
	for r in rows.size():
		for text: String in rows[r]:
			var label := CarSelect._label(text, 15 if r == 0 else 17, Look.RED if r == 0 else Look.INK)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			grid.add_child(label)
	var center := CenterContainer.new()
	center.add_child(grid)
	if rows.size() > 1:
		box.add_child(center)
	if lots.size() > SELL_ROWS:
		var more := lots.slice(SELL_ROWS)
		var label := CarSelect._label("and %d more lots, %d head" % [more.size(), more.reduce(func(n: int, l: Lot): return n + l.head, 0)], 15, Look.INK)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(label)
	var notes := "Buyers pay more for an even lot, and for numbers: fewer than %d feeders in a lot bring less. " % Lot.SMALL \
		+ ("The barn takes %s of what they bring, $%d a head yardage and the $%d checkoff; the trucking there's $%d a head. " \
		+ "Under your floor they come home, at $%d a head and the trucking back.") % [Notebook.commission(), roundi(Farm.YARDAGE),
		roundi(Notebook.CHECKOFF), roundi(Farm.TRUCKING), roundi(Farm.NO_SALE_FEE)]
	if lots.is_empty():
		notes = "Nothing to sell yet: ◀ ▶ on a pen to send it to the sale. " + notes
	var label := CarSelect._label(notes, 15, Look.SOFT)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 720
	box.add_child(label)
	return box


## The pens and pastures (what's in them, how they're doing, what they're worth), the grass,
## and the week's news.
static func farm_card(farm_: Farm, market_: CattleMarket, news := FARM_NEWS) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	var grid := GridContainer.new()
	grid.columns = 7
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 0)
	var rows: Array = [["", "Avg", "Gain a day", "Cost a lb", "Flesh", "Worth today", "Into them"]]
	for pen: Pen in farm_.pens:
		if pen.cattle.is_empty():
			continue
		var fat := pen.finished().size()
		rows.append([pen.name, "%s#" % Hud._fmt(int(pen.weight())), Farm._lb(pen.last_gain) if pen.last_gain != 0.0 else "—",
			"$%.2f" % pen.cost_of_gain() if pen.cost_of_gain() > 0.0 else "—",
			"%.1f" % pen.flesh() if fat == 0 else "Fat: %d%% Choice" % roundi(pen.grades().x * 100.0),
			SaleRingScreen._money(pen.worth(market_, farm_.day)), SaleRingScreen._money(pen.into())])
	for r in rows.size():
		for text: String in rows[r]:
			var label := CarSelect._label(text, 14 if r == 0 else 16, Look.RED if r == 0 else Look.INK)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			grid.add_child(label)
	var center := CenterContainer.new()
	center.add_child(grid)
	if rows.size() > 1:
		box.add_child(center)
	var grass: Array[String] = []
	for p: Pen in farm_.pastures():
		grass.append("%s: %s" % [p.name, (p as Pasture).describe_grass(farm_.day)])
	var line := CarSelect._label("Grass:  " + "     ".join(grass), 15, Look.INK)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(line)
	var w := farm_.weather.week(farm_.date)
	var sky := CarSelect._label(("This week:  %s.  %s" % [FarmWeather.describe(w),
		FarmWeather.describe_ground(w) if Pasture.growing(farm_.day) else ""]).strip_edges(), 15, Look.INK)
	sky.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sky)
	for note: String in farm_.notes.slice(0, news):  # (the overdraft, then the pens' news, first)
		var label := CarSelect._label(note, 14, Look.SOFT)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = 720
		box.add_child(label)
	return box


## The neighbor's note, on a slip of its own: "A note from Arlen, down the road", then what he says.
static func note_slip(text: String) -> PanelContainer:
	var slip := PanelContainer.new()
	Look.on_paper(slip, 12.0, true)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.add_child(CarSelect._label("A note from %s, down the road:" % FarmHelp.NEIGHBOR, 14, Look.RED))
	var label := CarSelect._label(text, 15, Look.INK)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = NOTE_WIDTH
	box.add_child(label)
	slip.add_child(box)
	slip.name = "Note"
	return slip


## Your money and the loan, what you're worth (and were at the last review), and what the
## interest, the barn and the trucking have taken since.
static func bank_card(farm_: Farm) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	var bank := farm_.bank
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 0)
	var loan := Bank.loan(farm_.cash)
	var rows: Array = [
		["On the operating loan" if loan > 0.0 else "In the bank", SaleRingScreen._money(absf(farm_.cash))],
		["Your line", "%s at %s%% a year: %s" % [SaleRingScreen._money(bank.line), ("%.1f" % (Bank.RATE * 100.0)).trim_suffix(".0"),
			"%s over it" % SaleRingScreen._money(bank.over(farm_.cash)) if bank.over(farm_.cash) > 0.0
			else "%s left on it" % SaleRingScreen._money(bank.line - loan)]],
		["Your cattle, at this week's prices", SaleRingScreen._money(farm_.worth(farm_.market))],
		["Your hay, at this week's prices", SaleRingScreen._money(farm_.hay_worth())],
		["What you're worth", "%s (%s %s)" % [SaleRingScreen._money(farm_.net_worth()),
			"at the review, " + Challenge.describe_date(bank.reviewed) if bank.reviewed != "" else "to start with",
			SaleRingScreen._money(bank.worth_then)]],
		["", ""],
		["SINCE %s" % ("THE REVIEW" if bank.reviewed != "" else "YOU STARTED"), ""],
		["Interest", SaleRingScreen._money(bank.interest)]]
	for fee: String in Bank.FEES:
		if bank.fees.get(fee, 0.0) > 0.0:
			rows.append([Bank.FEE_NAMES[fee], SaleRingScreen._money(bank.fees[fee])])
	for row: Array in rows:
		for i in 2:
			var label := CarSelect._label(row[i], 16, Look.RED if row[0].begins_with("SINCE") or i == 0 else Look.INK)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if i == 0 else HORIZONTAL_ALIGNMENT_LEFT
			grid.add_child(label)
	var center := CenterContainer.new()
	center.add_child(grid)
	box.add_child(center)
	var notes := CarSelect._label(("What you spend comes out of your own money first, then off the line; what comes in pays the loan " \
		+ "down first. It's %s%% a year on the loan, and %d%% more on anything over the line. Over it, %s calls: nothing more bought " \
		+ "till you're back under, and %d weeks over, he sends your cattle to the sale. Each February he goes over your year and sets " \
		+ "the line for the next: %d times what you're worth, up to %s.") % [("%.1f" % (Bank.RATE * 100.0)).trim_suffix(".0"),
		roundi(Bank.PENALTY * 100.0), Bank.BANKER, Bank.CALL_WEEKS, roundi(Bank.LEVERAGE), SaleRingScreen._money(Bank.MOST)], 15, Look.SOFT)
	notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notes.custom_minimum_size.x = 720
	box.add_child(notes)
	return box


## What each ration'd do for each pen this time of year: lb a day a head, and what a lb on
## costs.
static func rations_card(farm_: Farm) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var grid := GridContainer.new()
	grid.columns = 2 + Growth.ORDER.size()
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 0)
	var rows: Array = [["", "Avg"] + Growth.ORDER.map(func(r: String): return Growth.RATIONS[r].name)]
	for pen: Pen in farm_.drylots():
		if pen.cattle.is_empty():
			continue
		var row: Array = [pen.name, "%s#" % Hud._fmt(int(pen.weight()))]
		var a: Bovine = pen.cattle[0]
		for r: String in Growth.ORDER:
			var gain := Growth.day_gain(pen.weight(), a.sex, r, farm_.day, 1.0, a.kind != CattleMarket.FEEDER)
			row.append("%s, $%.2f a lb" % [Farm._lb(gain), Growth.day_cost(pen.weight(), r, Growth.HAY_IN, farm_.market.corn) / gain] if gain > 0.05 else Farm._lb(gain))
		rows.append(row)
	for r in rows.size():
		for text: String in rows[r]:
			var label := CarSelect._label(text, 14 if r == 0 else 16, Look.RED if r == 0 else Look.INK)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			grid.add_child(label)
	var center := CenterContainer.new()
	center.add_child(grid)
	if rows.size() > 1:
		box.add_child(center)
	var notes := "Grass hay holds them, and takes flesh off. Hay & corn grows a calf without fleshing it: for feeders going " \
		+ "back through the ring. Corn & distillers puts on the most, and flesh with it: for finishing (feeder buyers dock a " \
		+ "fleshy calf). A lb a day a head as they are now, on average hay bought in and corn at %s; on grass, the move screen.\n" \
			% MarketCycle.corn_text(farm_.market.corn) \
		+ "Shots as they come home take some of the shipping fever off, and buyers pay more for \"double vacc, weaned\". " \
		+ "Straw, in a week under %d°F or in the mud, keeps off some of the cold and half of what the mud costs." % roundi(Farm.BED_COLD) \
		+ (" You've lost %d head." % farm_.died if farm_.died > 0 else "")
	var label := CarSelect._label(notes, 15, Look.SOFT)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 720
	box.add_child(label)
	return box


## The hay in your barn (each stack: what it is, how many bales, what it feeds like, what it
## cost and what it'd bring), how long it lasts, and the hay ground.
static func hay_card(farm_: Farm) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 0)
	var rows: Array = [["In your barn", "Bales", "Feeds like", "Cost a bale", "Worth today"]]
	for h: Hay in farm_.hay.slice(0, HAY_ROWS):
		rows.append([h.describe_kind(), str(Hay.count(h.bales)), "%d%%" % roundi(h.feed_value() * 100.0),
			"$%d" % roundi(h.cost), "$%d" % roundi(farm_.market.hay(h.kind, farm_.day, h.quality))])
	for r in rows.size():
		for text: String in rows[r]:
			var label := CarSelect._label(text, 14 if r == 0 else 16, Look.RED if r == 0 else Look.INK)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			grid.add_child(label)
	var center := CenterContainer.new()
	center.add_child(grid)
	if rows.size() > 1:
		box.add_child(center)
	var lines: Array[String] = []
	if farm_.hay.size() > HAY_ROWS:
		lines.append("and %d more stacks" % (farm_.hay.size() - HAY_ROWS))
	var week := farm_.hay_a_week()
	if farm_.hay.is_empty():
		lines.append("No hay in the barn: it's bought in for the pens at %s delivered." % SaleRingScreen.price_text(farm_.hay_in_price(), CattleMarket.HAY))
	elif week > 0.0:
		lines.append("The pens go through about %s bales a week: %s." % ["%.1f" % week if week < 10.0 else str(roundi(week)),
			"it lasts " + Pasture.weeks_text(farm_.hay_weeks()).trim_prefix("about ")])
	var field := farm_.hay_field
	var ground := "%s, %d acres (rented): %s lb an acre standing" % [field.name, roundi(field.acres), Hud._fmt(int(snappedf(field.standing, 50.0)))]
	if field.can_cut(farm_.day):
		ground += "; cut now, about %d bales, %s" % [field.bales_now(), Hay.grade(field.quality_now())]
	elif Pasture.growing(farm_.day):
		ground += ", growing %d lb a day" % roundi(Pasture.rate(farm_.day) * HayField.YIELD)
	else:
		ground += ", not growing"
	lines.append(ground + (" (%d cut this year)." % field.cuttings if field.cuttings > 0 else "."))
	for text: String in lines:
		var label := CarSelect._label(text, 16, Look.INK)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = 760
		box.add_child(label)
	var notes := CarSelect._label(("Cut it young and it's good hay, but less of it; past its bloom (%s lb an acre) it's coarser. Rain on " \
		+ "hay that's down takes the best of it. Mowing and raking's $%d an acre, baling $%d a bale. Out of hay, the pens get it bought in, " \
		+ "delivered. What you sell goes through the hay sale on the end, at your floor: the barn takes %d%%, the hauling's $%d a bale.") % [
		Hud._fmt(int(HayField.PRIME)), roundi(HayField.MOW), roundi(HayField.BALING), roundi(HaySale.COMMISSION * 100.0), roundi(Farm.HAY_HAUL)],
		15, Look.SOFT)
	notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notes.custom_minimum_size.x = 760
	box.add_child(notes)
	return box


## The pastures (their grass, how it's growing, what's on it, how long it lasts them) and what
## moving `from`'s cattle `to` would do.
static func move_card(farm_: Farm, from: Pen, to: Pen) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 0)
	var rows: Array = [["", "Grass an acre", "Growing a day", "On it", "It lasts them"]]
	for pen: Pen in farm_.pastures():
		var p := pen as Pasture
		var left := p.weeks_left(farm_.day)
		rows.append([p.describe_land(), "%s lb" % Hud._fmt(int(snappedf(p.grass, 50.0))),
			"%d lb" % roundi(p.growth(farm_.day)) if Pasture.growing(farm_.day) else "not growing",
			p.describe() if not p.cattle.is_empty() else "resting",
			Pasture.weeks_text(left) if not p.cattle.is_empty() else "—"])
	for r in rows.size():
		for text: String in rows[r]:
			var label := CarSelect._label(text, 14 if r == 0 else 16, Look.RED if r == 0 else Look.INK)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			grid.add_child(label)
	var center := CenterContainer.new()
	center.add_child(grid)
	box.add_child(center)
	var lines: Array[String] = []
	if from and to:
		var n := mini(from.cattle.size(), to.room())
		var going: Array[Bovine] = []
		going.assign(from.cattle.slice(0, n))
		var a: Bovine = from.cattle[0]
		var now := Growth.day_gain(from.weight(), a.sex, from.ration, farm_.day, 1.0, a.kind != CattleMarket.FEEDER)
		var then := Growth.day_gain(from.weight(), a.sex, to.ration, farm_.day, 1.0, a.kind != CattleMarket.FEEDER)
		var move := "Moving %s: %d head to %s, %s a day a head on %s (%s on %s now)" % [from.name, n, to.name, Farm._lb(then),
			String(Growth.RATIONS[to.ration].name).to_lower(), Farm._lb(now), String(Growth.RATIONS[from.ration].name).to_lower()]
		if to is Pasture:
			move += "; the grass'd last them %s." % Pasture.weeks_text((to as Pasture).weeks_left(farm_.day, going)).trim_prefix("it ")
		else:
			move += "."
		lines.append(move)
	lines.append("A head an acre at the most. The grass grows from April, most in May, slows in the summer and comes again in " \
		+ "the fall; from November what's standing weathers and isn't much feed. Grazed under %s lb an acre, it's overgrazed, " % \
		Hud._fmt(int(Pasture.RESIDUAL)) + "and grows less next year till it's rested.")
	for text: String in lines:
		var label := CarSelect._label(text, 15, Look.SOFT if text != lines[0] or not (from and to) else Look.INK)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = 720
		box.add_child(label)
	return box


func any_open() -> bool:
	return hub.visible or title.visible or pause.visible or settings.visible or records.visible or leaderboard.visible \
		or daily.visible or farm_title.visible or barn_daily.visible or barn.visible or farm_menu.visible or sell_menu.visible \
		or report_menu.visible or rations_menu.visible or move_menu.visible or hay_menu.visible or hay_sale.visible or bqa_menu.visible \
		or lunch_menu.visible


func close_all() -> void:
	for m: Menu in [hub, title, pause, settings, records, leaderboard, daily, farm_title, barn_daily, farm_menu, sell_menu, report_menu, rations_menu, move_menu,
			hay_menu, bank_menu, bqa_menu, lunch_menu]:
		m.close()
	barn.visible = false
	hay_sale.visible = false


func open_settings(from: Menu) -> void:
	_back_to = from
	from.close()
	_refresh_settings()
	settings.open()


func open_records(from: Menu) -> void:
	_back_to = from
	from.close()
	records.set_body(_records_body())
	records.open()


func open_leaderboard(from: Menu) -> void:
	_back_to = from
	from.close()
	leaderboard.set_body(CarSelect._label("Loading...", 22, Look.SOFT))
	leaderboard.open()
	Leaderboard.fetch(Routes.current)


## Today's challenge (or challenge_day's).
func daily_challenge() -> Challenge:
	return Challenge.for_date(challenge_day if challenge_day != "" else Challenge.today())


func open_daily(from: Menu) -> void:
	_back_to = from
	from.close()
	var c := daily_challenge()
	daily.set_subtitle(Challenge.describe_date(c.date) + "  ·  the same for everyone today")
	daily.set_body(challenge_card(c, {} if Leaderboard.enabled() else {"ok": false, "error": "off"}))
	daily.open()
	if Leaderboard.enabled():
		Leaderboard.fetch(c.route, c.date)


## Today's daily sale's day (or sale_day).
func daily_sale_day() -> String:
	return sale_day if sale_day != "" else Challenge.today()


func open_barn_daily(from: Menu) -> void:
	_back_to = from
	from.close()
	var day := daily_sale_day()
	barn_daily.set_subtitle(Challenge.describe_date(day) + "  ·  the same sale for everyone today")
	barn_daily.set_body(sale_card(day, {} if Leaderboard.enabled() else {"ok": false, "error": "off"}))
	barn_daily.open()
	if Leaderboard.enabled():
		Leaderboard.fetch_sales(day)


func _on_sales_fetched(day: String, board: Dictionary) -> void:
	if barn_daily.visible and day == daily_sale_day():
		barn_daily.set_body(sale_card(day, board))


## What the day's daily sale is (the order you've come to fill), and its ten best days so
## far (`board`: {} while they're on their way; not ok with error "off": no leaderboard
## here, so none).
static func sale_card(day: String, board: Dictionary) -> Control:
	var sale := SaleRingScreen.daily_sale(day, CattleMarket.new())
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	for line: Array in [["%s at the Kalona Sales Barn" % sale.describe_date(), 24, Look.INK],
			["Your order: %s, %s to spend" % [sale.describe_order(), SaleRingScreen._money(sale.order.budget)], 20, Look.INK],
			["The lots and the buyers' minds are the same for everyone today. Your score: what you buy makes, less $%d a head you're short." % int(SaleDay.SHORT), 16, Look.SOFT]]:
		var label := CarSelect._label(line[0], line[1], line[2])
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = 640
		box.add_child(label)
	if board.get("error", "") == "off":
		return box
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	box.add_child(gap)
	box.add_child(CarSelect._label("TODAY'S TEN BEST", 18, Look.RED))
	box.add_child(CarSelect._label("Loading...", 16, Look.SOFT) if board.is_empty() else sales_table(board))
	return box


## A day's ten best daily sales: name and score.
static func sales_table(board: Dictionary) -> Control:
	if not board.get("ok", false):
		return CarSelect._label("Couldn't reach the leaderboard (%s)" % board.get("error", "?"), 18, Look.SOFT)
	var entries: Array = board.get("scores", [])
	if entries.is_empty():
		return CarSelect._label("No sales yet today: be the first", 16, Look.SOFT)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 1)
	for i in entries.size():
		var e: Dictionary = entries[i]
		for text: String in ["%d." % (i + 1), String(e.get("name", "")), SaleRingScreen._signed(float(e.get("score", 0)))]:
			var label := CarSelect._label(text, 16, Look.INK)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			grid.add_child(label)
	var center := CenterContainer.new()
	center.add_child(grid)
	return center


func _on_fetched(route_id: String, board: Dictionary) -> void:
	var day := String(board.get("challenge", ""))
	if leaderboard.visible and route_id == Routes.current and day == "":
		leaderboard.set_body(leaderboard_table(board))
	elif daily.visible and day != "" and day == daily_challenge().date:
		daily.set_body(challenge_card(daily_challenge(), board))


## What the day's challenge is, and its top tens so far (`board`: {} while they're on
## their way; not ok with error "off": no leaderboard here, so none).
static func challenge_card(c: Challenge, board: Dictionary) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	var cond := Condition.preset(c.condition)
	for line: Array in [[Routes.headline(c.route), 24, Look.INK],
			["%s  ·  %s  ·  %s" % [CarStats.preset(c.car).display_name, c.paint_name(), cond.display_name], 20, Look.INK],
			["%s  The speed traps, deer and traffic are the same every try." % cond.tagline, 16, Look.SOFT]]:
		box.add_child(CarSelect._label(line[0], line[1], line[2]))
	if board.get("error", "") == "off":
		return box
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	box.add_child(gap)
	box.add_child(CarSelect._label("TODAY'S TOP TEN", 18, Look.RED))
	box.add_child(CarSelect._label("Loading...", 16, Look.SOFT) if board.is_empty() else leaderboard_table(board, 16, false))
	return box


## The top ten times and the top ten scores, side by side (`size`: the rows' text; with
## `cars`, which car each run was in).
static func leaderboard_table(board: Dictionary, size := 18, cars := true) -> Control:
	if not board.get("ok", false):
		return CarSelect._label("Couldn't reach the leaderboard (%s)" % board.get("error", "?"), 22, Look.SOFT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 70)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for side: Array in [["FASTEST", "times"], ["BEST SCORES", "points"]]:
		var column := VBoxContainer.new()
		column.add_child(CarSelect._label(side[0], 20, Look.RED))
		var grid := GridContainer.new()
		grid.columns = 4 if cars else 3
		grid.add_theme_constant_override("h_separation", 22)
		grid.add_theme_constant_override("v_separation", 6 if size >= 18 else 1)
		var entries: Array = board.get(side[1], [])
		for i in entries.size():
			var e: Dictionary = entries[i]
			var car_id := String(e.get("car", ""))
			var car_name := CarStats.preset(car_id).display_name.substr(5) if car_id in CarStats.CARS else car_id
			var value := RunTracker.format_time(float(e.seconds)) if side[1] == "times" else Hud._fmt(int(e.points))
			for text: String in ["%d." % (i + 1), String(e.get("name", "")), value, car_name].slice(0, grid.columns):
				var label := CarSelect._label(text, size, Look.INK if text != car_name else Look.SOFT)
				label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
				grid.add_child(label)
		if entries.is_empty():
			column.add_child(CarSelect._label("No runs yet: be the first", 18, Look.SOFT))
		column.add_child(grid)
		row.add_child(column)
	return row


func _on_title(id: String) -> void:
	match id:
		"drive", "practice":
			title.close()
			drive.emit(id == "practice")
		"challenge":
			open_daily(title)
		"records":
			open_records(title)
		"leaderboard":
			open_leaderboard(title)
		"settings":
			open_settings(title)
		"hub":
			title.close()
			hub.set_subtitle("Games from a small Iowa town")
			if to_hub.get_connections().is_empty():
				hub.open(_line(hub, "driving"))
			else:
				to_hub.emit()


func _on_pause(id: String) -> void:
	match id:
		"resume":
			resume.emit()
		"restart":
			pause.close()
			restart.emit()
		"garage":
			pause.close()
			garage.emit()
		"settings":
			open_settings(pause)
		"title":
			pause.close()
			to_title.emit()
		"quit":
			quit.emit()


func _close(menu: Menu) -> void:
	menu.close()
	if _back_to:
		var id := {settings: "settings", records: "records", leaderboard: "leaderboard", daily: "challenge",
			barn_daily: "daily"}.get(menu, "records") as String
		_back_to.open(maxi(_back_to.items.find_custom(func(it): return it.id == id), 0))


func _refresh_settings() -> void:
	for s: Array in SETTINGS + [["player_name", ""]]:
		settings.set_value(s[0], Settings.describe(s[0]))


## For the records screen: "\nYour farm: 14 weeks since Thursday, December 10, worth $63,200
## (your best, $71,000)" ("" without one).
func _farm_record() -> String:
	var yours := farm if farm else FarmSave.load_farm(_farm_path(), CattleMarket.new())
	if yours == null:
		return ""
	if yours.lost:
		return "\nYour farm: lost to the bank after %d %s" % [yours.weeks, "week" if yours.weeks == 1 else "weeks"]
	return "\nYour farm: %d %s since %s, worth %s (your best, %s)" % [yours.weeks, "week" if yours.weeks == 1 else "weeks",
		Challenge.describe_date(yours.started), SaleRingScreen._money(yours.net_worth()), SaleRingScreen._money(yours.best_worth)]


## The records, game by game: the driving game's best score and time for every car in
## every condition, and the sale barn's best day and your farm.
func _records_body() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	var route := Routes.info()
	box.add_child(CarSelect._label("%s: BEST SCORE AND TIME TO %s" % [route.title.to_upper(), route.to.to_upper()], 18, Look.RED))
	box.add_child(_records_table())
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 10)
	box.add_child(gap)
	box.add_child(CarSelect._label("KALONA SALES BARN", 18, Look.RED))
	barn_records = CarSelect._label(BarnRecords.describe(records_path) + _farm_record(), 18, Look.INK)
	box.add_child(barn_records)
	return box


## Best score and time for every car in every condition.
func _records_table() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = Condition.IDS.size() + 1
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 10)
	grid.add_child(CarSelect._label("", 16))
	for id: String in Condition.IDS:
		# The conditions over the columns, one line or two ("Summer\nafternoon"), all on the
		# same bottom line, over the records.
		var header := CarSelect._label(Condition.preset(id).display_name.replace(" ", "\n"), 16, Look.RED)
		header.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		header.size_flags_vertical = Control.SIZE_FILL
		grid.add_child(header)
	for car_id: String in CarStats.CARS:
		var car_name := CarStats.preset(car_id).display_name
		var name_label := CarSelect._label(car_name.substr(5), 16)  # "1998 Ford Windstar" -> "Ford Windstar"
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(name_label)
		for id: String in Condition.IDS:
			var best := RunTracker.saved_records(records_path, Condition.preset(id).records_key(car_name))
			var text := "—"
			if best[0] > 0 or best[1] > 0.0:
				text = "%s\n%s" % [Hud._fmt(best[0]), RunTracker.format_time(best[1]) if best[1] > 0.0 else "no finish"]
			grid.add_child(CarSelect._label(text, 18, Look.INK if text != "—" else Look.SOFT))
	return grid


func _menu(text: String, subtitle: String, side: String, size: int, panel_layer: int) -> Menu:
	var m := Menu.new()
	add_child(m)
	m.setup(text, subtitle, side, size, panel_layer)
	return m
