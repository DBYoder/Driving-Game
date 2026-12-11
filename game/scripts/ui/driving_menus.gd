class_name DrivingMenus
extends Node
## The driving game's screens: its title, the pause menu, the leaderboard and the daily
## challenge. Menus gets between the games (and has the settings and the records); main does
## what they ask, through Menus' signals.

var menus: Menus
var title: Menu
var pause: Menu
var leaderboard: Menu  ## the shared top tens (when there's a leaderboard)
var daily: Menu  ## the daily challenge: what it is today, and today's top tens
var challenge_day := ""  ## the day the daily challenge is for ("" = today, UTC; the menu QA picks one)


func setup(menus_: Menus) -> void:
	menus = menus_
	var route := Routes.info()
	var web := OS.has_feature("web")  # in a browser: no quitting (close the tab)
	var shared := Leaderboard.enabled()
	title = Menus.new_menu(self, route.title, "%s → %s" % [route.from, route.to], "left", 64, 6)
	for b: Array in [["drive", "Drive"], ["challenge", "Daily challenge"], ["practice", "Practice"],
			["records", "Records"], ["leaderboard", "Leaderboard"], ["settings", "Settings"], ["hub", "Back to Kalona"]]:
		if not (not shared and b[0] == "leaderboard"):
			title.add_button(b[0], b[1])
	title.set_footer("▲ ▼ choose     Enter / A: OK          %s" % Menus.VERSION)
	title.chosen.connect(_on_title)
	title.closed.connect(func(): title.open(title.items.size() - 1))  # Esc: over to Back to Kalona

	pause = Menus.new_menu(self, "PAUSED", "", "center", 44, 6)
	for b: Array in [["resume", "Resume"], ["restart", "Restart the run"], ["garage", "Change car"],
			["settings", "Settings"], ["title", "Quit to the title screen"], ["quit", "Quit the game"]]:
		if not (web and b[0] == "quit"):
			pause.add_button(b[0], b[1])
	pause.chosen.connect(_on_pause)
	pause.closed.connect(func(): menus.resume.emit())

	leaderboard = Menus.new_menu(self, "LEADERBOARD", "%s: the top ten, from everyone's runs" % route.title.capitalize(), "center", 40, 8)
	leaderboard.add_button("back", "Back")
	leaderboard.set_footer("Esc / B: back")
	leaderboard.chosen.connect(func(_id): menus.go_back(leaderboard, "leaderboard"))
	leaderboard.closed.connect(func(): menus.go_back(leaderboard, "leaderboard"))
	Leaderboard.fetched.connect(_on_fetched)

	daily = Menus.new_menu(self, "DAILY CHALLENGE", "", "center", 40, 8)
	daily.add_button("go", "Drive it")
	daily.add_button("back", "Back")
	daily.chosen.connect(func(id: String):
		if id == "go":
			menus.challenge.emit(daily_challenge().date)  # (main closes it, or says it's loading the route)
		else:
			menus.go_back(daily, "challenge"))
	daily.closed.connect(func(): menus.go_back(daily, "challenge"))


## The driving game's screens (Menus: is one up; close them all).
func screens() -> Array[CanvasLayer]:
	return [title, pause, leaderboard, daily]


func _on_title(id: String) -> void:
	match id:
		"drive", "practice":
			title.close()
			menus.drive.emit(id == "practice")
		"challenge":
			open_daily(title)
		"records":
			menus.open_records(title)
		"leaderboard":
			open_leaderboard(title)
		"settings":
			menus.open_settings(title)
		"hub":
			title.close()
			menus.hub.set_subtitle("Games from a small Iowa town")
			if menus.to_hub.get_connections().is_empty():
				menus.hub.open(Menus._line(menus.hub, "driving"))
			else:
				menus.to_hub.emit()


func _on_pause(id: String) -> void:
	match id:
		"resume":
			menus.resume.emit()
		"restart":
			pause.close()
			menus.restart.emit()
		"garage":
			pause.close()
			menus.garage.emit()
		"settings":
			menus.open_settings(pause)
		"title":
			pause.close()
			menus.to_title.emit()
		"quit":
			menus.quit.emit()


func open_leaderboard(from: Menu) -> void:
	menus.leave(from)
	leaderboard.set_body(CarSelect._label("Loading...", 22, Look.SOFT))
	leaderboard.open()
	Leaderboard.fetch(Routes.current)


## Today's challenge (or challenge_day's).
func daily_challenge() -> Challenge:
	return Challenge.for_date(challenge_day if challenge_day != "" else Challenge.today())


func open_daily(from: Menu) -> void:
	menus.leave(from)
	var c := daily_challenge()
	daily.set_subtitle(Challenge.describe_date(c.date) + "  ·  the same for everyone today")
	daily.set_body(challenge_card(c, {} if Leaderboard.enabled() else {"ok": false, "error": "off"}))
	daily.open()
	if Leaderboard.enabled():
		Leaderboard.fetch(c.route, c.date)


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


## Best score and time for every car in every condition.
func records_table() -> GridContainer:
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
			var best := RunTracker.saved_records(menus.records_path, Condition.preset(id).records_key(car_name))
			var text := "—"
			if best[0] > 0 or best[1] > 0.0:
				text = "%s\n%s" % [Hud._fmt(best[0]), RunTracker.format_time(best[1]) if best[1] > 0.0 else "no finish"]
			grid.add_child(CarSelect._label(text, 18, Look.INK if text != "—" else Look.SOFT))
	return grid
