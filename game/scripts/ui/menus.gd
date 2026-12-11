class_name Menus
extends Node
## The hub (in the Casey's: pick one of the Kalona games, the driving game, your farm or the
## crop duster), the settings and the records (kept by game), and getting between them. The
## crop duster's screens are here: its start screen (today's job or free jobs) and the job
## card. Each game has its own screens: the driving game's (`driving`: DrivingMenus) and your
## farm's (`farm_game`: FarmMenus). Main does what they ask (see the signals).

signal drive(practice: bool)  ## off to the garage
signal challenge(day: String)  ## drive the daily challenge
signal resume
signal restart
signal garage
signal to_title
signal to_driving  ## the hub's Highways 1 & 22: main opens the driving title (on the garage's route)
signal to_hub  ## the driving title's Back to Kalona: main opens the hub (in the Casey's)
signal haul(farm: Farm)  ## your farm's Go to the sale, hauling your own: main drives the haul (then FarmMenus.hauled)
signal fly(day: String)  ## Crop dusting's Today's job (`day`) or Free jobs (""): main starts the flight (Main.start_flight)
signal fly_drone(kind: String)  ## Crop dusting's Drone jobs ("strip") or Whole fields ("field"): main starts one (Main.start_drone)
signal fly_pasture(farm: Farm, pasture: int)  ## the farm's Pastures, with your drone: main flies it (Main.start_pasture_drone)
signal quit

const VERSION := "v0.9.15"
const SETTINGS := [["preset", "Graphics"], ["render_scale", "Resolution"], ["scenery", "Scenery"],
	["shadows", "Shadows"], ["fullscreen", "Display"], ["master_volume", "Volume"], ["effects_volume", "Car and effects"],
	["radio_volume", "Radio"], ["rumble", "Controller rumble"], ["shake", "Camera shake"], ["ghost", "Ghost car"], ["touch_controls", "Touch controls"], ["farm_notes", "Notes on the farm"]]

var job_card: Menu  ## the crop duster's job done: the pay (main opens it: open_job_card)
var duster_title: Menu  ## Crop dusting's start screen: today's job (and its board), free jobs, drone jobs, the hangar
var hangar_game: HangarMenus  ## the hangar: the crop duster's store (BACKLOG A19)
var job_leader := ""  ## on the job card, after a daily job: where it placed on the leaderboard (or that it's on its way)
var _job_pending := {}  ## the daily job on its way to the leaderboard (Leaderboard.sale_body)
var _job_name: LineEdit  ## the job card's box for your leaderboard name (asked the first time)
var _job_box: VBoxContainer  ## the job card's body (job_leader's line goes on its end)
var _job_line: Label
var _name_callback: JavaScriptObject
var hub: Menu  ## where the game starts: pick a game (in the Casey's: main's CaseysInside); each has its own start screen
var settings: Menu
var records: Menu
var driving: DrivingMenus  ## the driving game's title, pause menu, leaderboard and daily challenge
var farm_game: FarmMenus  ## your farm's screens, over the farm
var barn_records: Label  ## the sale barn's, on the records screen
var records_path := ""  ## where the records are kept ("" in tests: none)
var back_to: Menu  ## where the settings and records (and the screens off a game's start screen) go back to


func setup(path: String) -> void:
	records_path = path
	process_mode = Node.PROCESS_MODE_ALWAYS

	var web := OS.has_feature("web")  # in a browser: no quitting (close the tab), no radio
	var shared := Leaderboard.enabled()
	hub = new_menu(self, "KALONA", "Games from a small Iowa town", "left", 64, 6)
	for b: Array in [["driving", "Highways 1 & 22"], ["farm", "Your farm"], ["duster", "Crop dusting"],
			["records", "Records"], ["settings", "Settings"], ["quit", "Quit"]]:
		if not (web and b[0] == "quit"):
			hub.add_button(b[0], b[1])
	hub.set_footer("▲ ▼ choose     Enter / A: OK          %s" % VERSION)
	hub.set_backdrop(0.94)  # the board's papers stay behind it in the Casey's
	hub.chosen.connect(_on_hub)
	hub.closed.connect(func(): hub.open(hub.items.size() - 1))  # Esc: over to Quit (or Settings, on the web)

	settings = new_menu(self, "SETTINGS", "Saved as you change them", "center", 40, 8)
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
	settings.chosen.connect(func(_id): go_back(settings, "settings"))
	settings.closed.connect(func(): go_back(settings, "settings"))

	job_card = new_menu(self, "JOB DONE", "", "center", 40, 7)
	job_card.add_button("next", "Take the next job")
	job_card.add_button("home", "Back to Kalona")
	duster_title = new_menu(self, "CROP DUSTING", "Out of the Kalona airpark", "center", 40, 8)
	duster_title.set_row_size(22)  # (six lines and a full board: it fits 720 high, test_daily_job)
	duster_title.set_tight()  # (six lines, with the day's ten best over them)
	duster_title.add_button("today", "Today's job")
	duster_title.add_button("free", "Free jobs")
	duster_title.add_button("drone", "Drone jobs")
	duster_title.add_button("fields", "Whole fields by drone")
	duster_title.add_button("hangar", "The hangar")
	duster_title.add_button("back", "Back to Kalona")
	duster_title.chosen.connect(_on_duster_title)
	duster_title.closed.connect(func(): go_back(duster_title, "duster"))
	Leaderboard.sale_posted.connect(_on_job_posted)
	Leaderboard.sales_fetched.connect(_on_jobs_fetched)

	records = new_menu(self, "RECORDS", "Kept by game", "center", 40, 8)
	records.add_button("back", "Back")
	records.set_footer("Esc / B: back")
	records.chosen.connect(func(_id): go_back(records, "records"))
	records.closed.connect(func(): go_back(records, "records"))

	driving = DrivingMenus.new()
	add_child(driving)
	driving.setup(self)
	farm_game = FarmMenus.new()
	add_child(farm_game)
	farm_game.setup(self)
	hangar_game = HangarMenus.new()
	add_child(hangar_game)
	hangar_game.setup(self)


## A menu of `parent`'s (a game's screens, or the hub's own).
static func new_menu(parent: Node, text: String, subtitle: String, side: String, size: int, panel_layer: int) -> Menu:
	var m := Menu.new()
	parent.add_child(m)
	m.setup(text, subtitle, side, size, panel_layer)
	return m


## The crop duster's job done (WorkOrder): the field, how it went (the day's wind), and the pay,
## the neighbors' complaints off it (`best`: the best job yet; `where`: where the pay went,
## FarmMenus.deposit()). `daily`: the day of the daily job it was: its pay goes on that day's
## leaderboard, under your name (asked the first time), and Take the next job's free jobs.
func open_job_card(order: WorkOrder, best: bool, where := "", daily := "") -> void:
	var pay := order.pay()
	job_card.set_title("TODAY'S JOB DONE" if daily != "" else "JOB DONE")
	job_card.set_text("next", "Free jobs" if daily != "" else "Take the next job")
	job_card.set_subtitle("%s: %d acres of %s, %s" % [order.title, roundi(order.acres()), order.crop, order.product])
	var box := VBoxContainer.new()
	_job_box = box
	_job_line = null
	_job_name = null
	_job_pending = {}
	job_leader = ""
	box.add_theme_constant_override("separation", 2)
	var how := CarSelect._label("%d%% of it wet in %d:%02d, wind %s    %d%% drifted off it, %d%% sprayed twice" % [floori(order.coverage() * 100.0),
		int(order.elapsed) / 60, int(order.elapsed) % 60, Wind.describe(order.wind), roundi(order.drift_share() * 100.0),
		roundi(order.twice_share() * 100.0)], 18, Look.SOFT)
	box.add_child(how)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 40)
	grid.add_theme_constant_override("v_separation", 1)  # (every line it can have fits 720 high)
	var rows := [["Flying it: %d acres at $%d" % [roundi(order.acres()), roundi(WorkOrder.RATE)], pay.fee],
		["The product wasted", -pay.wasted]]
	for c: Array in order.complaints():
		rows.append([c[1], -c[2]])
	if order.crashes > 0:
		rows.append(["%d %s" % [order.crashes, "crash" if order.crashes == 1 else "crashes"], -pay.crashes])
	if not order.under.is_empty():
		rows.append(["Under the wires: %d at $%d" % [order.under.size(), roundi(WorkOrder.UNDER_BONUS)], pay.bonus])
	if order.done():
		rows.append(["Done in %s, par %s" % [WorkOrder.clock(order.elapsed), WorkOrder.clock(order.par())], pay.time])
	rows.append(["The pay", pay.total])
	for r: Array in rows:
		var size := 20 if r[0] == "The pay" else 18
		var name := CarSelect._label(r[0], size, Look.INK)
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var amount := CarSelect._label(DusterRecords.money(r[1]), size, Look.RED if r[0] == "The pay" else Look.INK)
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(name)
		grid.add_child(amount)
	box.add_child(grid)
	var under := HBoxContainer.new()  # (where the pay went, and your best: one line)
	under.alignment = BoxContainer.ALIGNMENT_CENTER
	under.add_theme_constant_override("separation", 28)
	if where != "":
		under.add_child(CarSelect._label(where, 18, Look.SOFT))
	if best:
		under.add_child(CarSelect._label("Your best job yet", 18, Look.RED))
	if under.get_child_count() > 0:
		box.add_child(under)
	else:
		under.free()
	job_card.set_body(box)
	job_card.open()
	if daily != "" and Leaderboard.enabled():
		_job_pending = Leaderboard.sale_body(Settings.player_name, pay.total, daily, VERSION, Leaderboard.DUSTER_DAILY)
		if Settings.player_name.is_empty():
			_ask_job_name()
		else:
			_send_job()


## The job card's leaderboard line: where today's job placed, or that it's on its way.
func _set_job_leader(text: String) -> void:
	job_leader = text
	if _job_box == null or not is_instance_valid(_job_box):
		return
	if _job_line == null or not is_instance_valid(_job_line):
		_job_line = CarSelect._label("", 20, Look.RED)
		_job_box.add_child(_job_line)
	_job_line.text = text


## Your name for the leaderboard, the first time: a box on the job card (in a browser on a
## phone, the page's own, so its keyboard comes up).
func _ask_job_name() -> void:
	_set_job_leader("Your name for today's board, then Enter:")
	if OS.has_feature("web") and Touch.active:
		_name_callback = JavaScriptBridge.create_callback(func(args: Array):
			job_name_entered.call_deferred(str(args[0]) if args.size() > 0 else ""))
		JavaScriptBridge.get_interface("window").highwayAskName(Settings.player_name, _name_callback)
		return
	_job_name = LineEdit.new()
	_job_name.max_length = Leaderboard.NAME_LENGTH
	_job_name.custom_minimum_size.x = 320
	_job_name.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_job_name.add_theme_font_size_override("font_size", 20)
	_job_name.text_submitted.connect(job_name_entered)
	var center := CenterContainer.new()
	center.add_child(_job_name)
	_job_box.add_child(center)
	_job_name.grab_focus.call_deferred()


## The name's typed (or skipped: ""): saved, and today's job posted under it.
func job_name_entered(text: String) -> void:
	if _job_pending.is_empty():
		return
	var player := Leaderboard.tidy_name(text)
	if _job_name != null and is_instance_valid(_job_name):
		_job_name.get_parent().visible = false
		_job_name.release_focus()
	if player.is_empty():
		_job_pending = {}
		_set_job_leader("Not posted: no name")
		return
	Settings.player_name = player
	Settings.save()
	_job_pending.name = player
	_send_job()


func _send_job() -> void:
	_set_job_leader("Sending to the leaderboard...")
	Leaderboard.post_sale(_job_pending)


func _on_job_posted(result: Dictionary) -> void:
	if result.get("game", "") == Leaderboard.DUSTER_DAILY and not _job_pending.is_empty():
		_job_pending = {}
		_set_job_leader(Leaderboard.sale_placing(result))


## Crop dusting's start screen, off `from` (the hub): today's job (its day, its wind, your best
## of it today and the day's ten best) or free jobs.
func open_duster(from: Menu) -> void:
	leave(from)
	show_duster()


## Crop dusting's start screen, up to date, on `line` (its first, by default).
func show_duster(line := "") -> void:
	var day := Challenge.today()
	duster_title.set_subtitle("Out of the Kalona airpark")
	duster_title.set_body(duster_card(day, {} if Leaderboard.enabled() else {"ok": false, "error": "off"},
		DusterRecords.best_on(records_path, day), DusterKit.owned(records_path)))
	duster_title.open(_line(duster_title, line))
	if Leaderboard.enabled():
		Leaderboard.fetch_sales(day, Leaderboard.DUSTER_DAILY)


func _on_jobs_fetched(day: String, board: Dictionary) -> void:
	if duster_title.visible and day == Challenge.today() and board.get("game", "") == Leaderboard.DUSTER_DAILY:
		duster_title.set_body(duster_card(day, board, DusterRecords.best_on(records_path, day), DusterKit.owned(records_path)))


func _on_duster_title(id: String) -> void:
	match id:
		"today", "free":
			var day := Challenge.today() if id == "today" else ""
			if fly.get_connections().is_empty():  # (no main: the tests)
				duster_title.set_subtitle("Crop dusting from the Kalona airpark")
			else:
				fly.emit(day)
		"drone":
			if records_path != "" and Drones.owned(records_path).is_empty():
				duster_title.set_subtitle("Drone jobs need a drone: the hangar sells one, once you've passed Part 107")
			elif fly_drone.get_connections().is_empty():  # (no main: the tests)
				duster_title.set_subtitle("Drone jobs round the Kalona airpark")
			else:
				fly_drone.emit("strip")
		"fields":
			var have := Drones.owned(records_path)
			if records_path != "" and not (have.has("t50") or have.has("ag272")):
				duster_title.set_subtitle("Whole fields need a bigger drone: the hangar sells the T50 and the AG-272")
			elif fly_drone.get_connections().is_empty():  # (no main: the tests)
				duster_title.set_subtitle("Whole fields by drone round the Kalona airpark")
			else:
				fly_drone.emit("field")
		"hangar":
			hangar_game.open()
		"back":
			go_back(duster_title, "duster")


## Today's job, on Crop dusting's start screen: `day`, its wind, what scores, your best of it
## (`best`: NAN, not flown yet) and the day's ten best (`board`: {} on its way; error "off": no
## leaderboard here); and what the farm's bought the plane (`kit`, DusterKit), for free jobs.
static func duster_card(day: String, board: Dictionary, best: float, kit := {}) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)  # (with six lines under it, a full board still fits 720 high: test_daily_job)
	var lines := [["Today's job, %s: wind %s" % [Challenge.describe_date(day), Wind.describe(Wind.for_day(day))], 22, Look.INK],
		["The same field and wind for everyone today. Your score is the job's pay: spray it even, keep it on the field, don't crash; up to $%d more for beating the par time, and under the wires pays $%d a span." % [roundi(WorkOrder.TIME_BONUS), roundi(WorkOrder.UNDER_BONUS)], 16, Look.SOFT]]
	if not kit.is_empty():
		lines.append(["Free jobs fly with %s from your farm (today's job, the plane as it came)." % DusterKit.describe(kit), 16, Look.SOFT])
	if not is_nan(best):
		lines.append(["Your best today: %s" % DusterRecords.money(best), 20, Look.RED])
	for line: Array in lines:
		var label := CarSelect._label(line[0], line[1], line[2])
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = 780
		box.add_child(label)
	if board.get("error", "") == "off":
		return box
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	box.add_child(gap)
	box.add_child(CarSelect._label("TODAY'S TEN BEST", 18, Look.RED))
	box.add_child(CarSelect._label("Loading...", 16, Look.SOFT) if board.is_empty()
		else FarmCards.sales_table(board, "No jobs flown yet today: be the first", 2))
	return box


## Where a menu's line is (its first, if it hasn't one).
static func _line(menu: Menu, id: String) -> int:
	return maxi(menu.items.find_custom(func(it): return it.id == id), 0)


## The hub: off to a game.
func _on_hub(id: String) -> void:
	match id:
		"driving":
			hub.close()
			if to_driving.get_connections().is_empty():  # (no main: the tests)
				driving.title.open()
			else:
				to_driving.emit()
		"farm":
			hub.close()
			farm_game.open_farm_title()
		"duster":
			open_duster(hub)
		"records":
			open_records(hub)
		"settings":
			open_settings(hub)
		"quit":
			quit.emit()


## A screen of any game is up.
func any_open() -> bool:
	return ([hub, settings, records, job_card, duster_title] + driving.screens() + farm_game.screens() + hangar_game.screens()).any(func(m: CanvasLayer): return m.visible)


func close_all() -> void:
	for m: CanvasLayer in [hub, settings, records, job_card, duster_title] + driving.screens() + farm_game.screens() + hangar_game.screens():
		m.visible = false


## Off `from` (closed) to a screen that goes back to it: the settings, the records, or one off
## a game's start screen (go_back).
func leave(from: Menu) -> void:
	back_to = from
	from.close()


## Back from `menu` (closed) to where it was opened from, on `line` (the line that opened it).
func go_back(menu: Menu, line: String) -> void:
	menu.close()
	if back_to:
		back_to.open(_line(back_to, line))


func open_settings(from: Menu) -> void:
	leave(from)
	_refresh_settings()
	settings.open()


func open_records(from: Menu) -> void:
	leave(from)
	records.set_body(_records_body())
	records.open()


func _refresh_settings() -> void:
	for s: Array in SETTINGS + [["player_name", ""]]:
		settings.set_value(s[0], Settings.describe(s[0]))


## The records, game by game: the driving game's best score and time for every car in
## every condition, and the sale barn's best day and your farm.
func _records_body() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)  # (with every game's records, it still fits 720 high: test_daily_job)
	var route := Routes.info()
	box.add_child(CarSelect._label("%s: BEST SCORE AND TIME TO %s" % [route.title.to_upper(), route.to.to_upper()], 18, Look.RED))
	box.add_child(driving.records_table())
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	box.add_child(gap)
	box.add_child(CarSelect._label("KALONA SALES BARN", 18, Look.RED))
	barn_records = CarSelect._label(BarnRecords.describe(records_path) + farm_game.farm_record(), 18, Look.INK)
	box.add_child(barn_records)
	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(0, 8)
	box.add_child(gap2)
	box.add_child(CarSelect._label("CROP DUSTING", 18, Look.RED))
	box.add_child(CarSelect._label(DusterRecords.describe(records_path), 18, Look.INK))
	return box
