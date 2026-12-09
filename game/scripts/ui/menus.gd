class_name Menus
extends Node
## The hub (in the Casey's: pick one of the Kalona games, the driving game, your farm or the
## crop duster to come), the settings and the records (kept by game), and getting between
## them. Each game has its own screens: the driving game's (`driving`: DrivingMenus) and your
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
signal fly  ## the hub's Crop dusting: main starts the crop duster's free flight (Main.start_flight)
signal quit

const VERSION := "v0.9.15"
const SETTINGS := [["preset", "Graphics"], ["render_scale", "Resolution"], ["scenery", "Scenery"],
	["shadows", "Shadows"], ["fullscreen", "Display"], ["master_volume", "Volume"], ["effects_volume", "Car and effects"],
	["radio_volume", "Radio"], ["rumble", "Controller rumble"], ["shake", "Camera shake"], ["ghost", "Ghost car"], ["touch_controls", "Touch controls"], ["farm_notes", "Notes on the farm"]]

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


## A menu of `parent`'s (a game's screens, or the hub's own).
static func new_menu(parent: Node, text: String, subtitle: String, side: String, size: int, panel_layer: int) -> Menu:
	var m := Menu.new()
	parent.add_child(m)
	m.setup(text, subtitle, side, size, panel_layer)
	return m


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
			if fly.get_connections().is_empty():  # (no main: the tests)
				hub.set_subtitle("Crop dusting from the Kalona airpark")
			else:
				fly.emit()
		"records":
			open_records(hub)
		"settings":
			open_settings(hub)
		"quit":
			quit.emit()


## A screen of any game is up.
func any_open() -> bool:
	return ([hub, settings, records] + driving.screens() + farm_game.screens()).any(func(m: CanvasLayer): return m.visible)


func close_all() -> void:
	for m: CanvasLayer in [hub, settings, records] + driving.screens() + farm_game.screens():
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
	box.add_theme_constant_override("separation", 8)
	var route := Routes.info()
	box.add_child(CarSelect._label("%s: BEST SCORE AND TIME TO %s" % [route.title.to_upper(), route.to.to_upper()], 18, Look.RED))
	box.add_child(driving.records_table())
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 10)
	box.add_child(gap)
	box.add_child(CarSelect._label("KALONA SALES BARN", 18, Look.RED))
	barn_records = CarSelect._label(BarnRecords.describe(records_path) + farm_game.farm_record(), 18, Look.INK)
	box.add_child(barn_records)
	return box
