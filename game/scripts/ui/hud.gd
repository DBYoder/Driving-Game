class_name Hud
extends CanvasLayer
## Trip readout (top left: the route and the car at the start, then just the mile and
## what's next), clock (top right), score and combo (top center), who's
## chasing you (under the combo), speed, the boost meter and car health (bottom right), scoring popups,
## big messages, the results screen, and control hints (bottom left: up before the start,
## for the first stretch and in the pause menu).

const MPH := 2.23694
const RESULTS_DELAY := 2.5  ## seconds of crash cam before the results after a wreck
const RESULTS_HOLD := 3.0  ## after a finish the results stay up this long, gas or not...
const GAS_TO_TUCK := 0.6  ## ...then this long on the gas tucks them away (driving on into town)...
const OFF_GAS_TO_SHOW := 1.5  ## ...and this long off it brings them back
const FEET := 3.28084
const DRAFT_SHOWN := 0.25  ## in this much of a truck's draft, the boost meter says so
const INTRO_SHOWN := 12.0  ## the key hints, the route and the car stay up this many seconds into a run...
const INTRO_FADE := 1.5  ## ...then fade away over this long (the pause menu brings them back)
const VIEW_SHOWN := 2.5  ## a new camera view's name shows this long

var route: RouteData
var car: Car
var run: Run
var tracker: RunTracker
var camera: ChaseCamera
var cops: Cops
var condition_name := ""
var practice := false  ## a practice run: nothing's saved
var challenge := false  ## the daily challenge
## The shared leaderboard on the results: where the run placed ("" = nothing to say), or a
## box asking for the player's name the first time.
signal name_entered(text: String)
var leaderboard_line := ""
var asking_name := false
var asking_in_page := false  ## the name's being typed in the web page's own box (a phone's keyboard)
var _name_edit: LineEdit
var _name_callback: JavaScriptObject  ## (kept, or the browser's call back finds it gone)
## Touch controls are up (Touch): no key hints, the speed and meters out of the pedals' way
## at the bottom middle, and buttons on the results.
var touch := false
var _results_buttons: HBoxContainer
var deer: Deer  ## for the run's title (deer honked off the road)
var ghost: Ghost  ## how far ahead or behind your best run you are
var haul: HaulRun  ## your farm's haul to the sale: while it's on, its own readout (_show_haul)
var _cattle: Label  ## (hauling) how the cattle are riding, top right
var _trip_head: Label  ## the route, the car and the condition (at the start)
var _trip: Label  ## the mile and the next crossroad (under the head, or up top once it's gone)
var _view_name := ""
var _view_time := 0.0
var _clock: Label
var _score: Label
var _combo: Label
var _chase: Label
var _banner := ""
var _banner_time := 0.0
var _speed: Label
var _health: ProgressBar
var _boost: ProgressBar
var _boost_fill: StyleBoxFlat
var _boost_label: Label
var _boost_flash := 0.0
var _message: Label
var _hint: Label
var _note: Label  ## a small line over the hints (the radio's song)
var _note_time := 0.0
var _results: PanelContainer
var _results_grid: GridContainer
var _popups: VBoxContainer
var _go_flash := 0.0
var _over_time := 0.0
var results_tucked := false  ## driving on after the finish: the results are a line at the top
var _gas_time := 0.0  ## how long the gas has been held (or, negative, let off)


func setup(r: RouteData, c: Car, game_run: Run, cam: ChaseCamera) -> void:
	route = r
	car = c
	run = game_run
	tracker = game_run.tracker
	camera = cam
	process_mode = Node.PROCESS_MODE_ALWAYS

	_trip_head = _label(20, Control.PRESET_TOP_LEFT, Vector2(24, 18))
	_trip = _label(20, Control.PRESET_TOP_LEFT, Vector2(24, 18))
	_clock = _label(34, Control.PRESET_TOP_RIGHT, Vector2(-24, 14))
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_cattle = _label(30, Control.PRESET_TOP_RIGHT, Vector2(-24, 14))
	_cattle.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_cattle.visible = false
	_score = _label(40, Control.PRESET_CENTER_TOP, Vector2(0, 10))
	_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combo = _label(26, Control.PRESET_CENTER_TOP, Vector2(0, 62))
	_combo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combo.add_theme_color_override("font_color", Look.GOLD)
	_chase = _label(24, Control.PRESET_CENTER_TOP, Vector2(0, 98))
	_chase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speed = _label(52, Control.PRESET_BOTTOM_RIGHT, Vector2(-28, -20))
	_speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_health = _health_bar()
	_boost = _boost_bar()
	car.boost.filled.connect(func(_amount): _boost_flash = 0.6)
	_message = _label(40, Control.PRESET_CENTER, Vector2(0, -235))  # above the start banner
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint = _label(15, Control.PRESET_BOTTOM_LEFT, Vector2(24, -16))
	_hint.text = "W/S or triggers: gas/brake (hold S to reverse)    A/D or stick: steer    Space or A: handbrake    Shift or B: boost\n" \
		+ "H or RB: horn    C or Y: camera    T or X: tow truck (-500)    R or Back: restart    %sEsc or Start: menu" \
		% ("" if OS.has_feature("web") else "N / B: radio    ")
	_note = _label(20, Control.PRESET_BOTTOM_LEFT, Vector2(24, -66))
	_popups = VBoxContainer.new()
	_popups.add_theme_constant_override("separation", 8)
	add_child(_popups)
	_popups.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_popups.position += Vector2(-320, -120)
	_popups.custom_minimum_size = Vector2(300, 0)
	_results = _results_panel()

	run.score.scored.connect(_on_scored)
	run.score.combo_lost.connect(func(points): if points > 0: _popup("Combo lost  -%s" % _fmt(points), Look.BAD))
	car.hit.connect(func(damage, _smash): if damage >= Run.HARD_HIT_DAMAGE: _popup("Ouch  -%d%%" % roundi(damage / car.stats.durability * 100.0), Look.BAD))


func _process(delta: float) -> void:
	if car == null:
		return
	var hauling := haul != null and haul.active
	for c: Control in [_clock, _score, _combo, _chase, _boost, _boost_label]:
		c.visible = not hauling
	_cattle.visible = hauling
	if hauling:
		_show_haul(delta)
		return
	var s := car.station
	var finish_mile := route.mile_at(route.finish_station)
	_trip_head.text = "\n".join(["PRACTICE  ·  nothing's saved" if practice else ("DAILY CHALLENGE  ·  " if challenge else "") + Routes.headline(route.id),
		"%s  ·  points ×%s%s" % [car.stats.display_name, str(car.stats.score_multiplier),
			"  ·  " + condition_name if condition_name != "" else ""]])
	var intro := intro_alpha()
	_trip_head.modulate.a = intro
	_trip_head.visible = intro > 0.0
	if camera.mode_name() != _view_name:
		_view_time = VIEW_SHOWN if _view_name != "" else 0.0  # (switched: say so a moment)
		_view_name = camera.mode_name()
	_view_time = maxf(_view_time - delta, 0.0)
	var mile := "Mile %.1f of %.1f" % [clampf(route.mile_at(s), 0.0, finish_mile), finish_mile]
	var lines := [mile + ("    %s view" % _view_name if intro > 0.0 or _view_time > 0.0 else "")]
	var next := route.next_crossroad(s + 15.0)  # (once you're at one, the one after it)
	if not next.is_empty() and s < route.finish_station:
		var label: String = next.name if next.route == "" else "%s (%s)" % [next.name, next.route]
		lines.append("Next: %s in %s" % [label, distance_text(next.station - s)])
	_trip.text = "\n".join(lines)
	# Under the head while it's up, sliding up into its place as it fades.
	_trip.position.y = _trip_head.position.y + _trip_head.get_combined_minimum_size().y * smoothstep(0.0, 1.0, intro)

	var best := "Best  %s" % RunTracker.format_time(tracker.best_time) if tracker.best_time > 0.0 else "No best time yet"
	_clock.text = "%s\n%s%s" % [RunTracker.format_time(tracker.elapsed), best, ghost_text()]
	_score.text = _fmt(run.score.banked)
	var score_keeper := run.score
	_combo.text = "+%s  x%d" % [_fmt(score_keeper.pot), score_keeper.multiplier] if score_keeper.multiplier > 0 else ""
	_speed.text = "%d mph" % roundi(absf(car.forward_speed()) * MPH)
	_speed.visible = camera.mode_name() != "In car"  # the speedometer's right there
	_health.value = car.health / car.stats.durability * 100.0
	_boost.value = car.boost.meter * 100.0
	_boost_flash = maxf(_boost_flash - delta, 0.0)
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * TAU * 4.0)
	if car.boost.active:
		_boost_fill.bg_color = Color(0.45, 0.85, 1.0).lerp(Color(1, 1, 1), pulse * 0.5)
	elif _boost_flash > 0.0 or car.boost.full():
		_boost_fill.bg_color = Color(1.0, 0.62, 0.15).lerp(Color(1.0, 0.95, 0.6), pulse if _boost_flash > 0.0 else pulse * 0.4)
	elif car.draft > DRAFT_SHOWN:  # filling in a truck's draft: a slow shimmer
		_boost_fill.bg_color = Color(1.0, 0.62, 0.15).lerp(Color(1.0, 0.85, 0.45), (0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * TAU * 1.5)) * car.draft)
	else:
		_boost_fill.bg_color = Color(1.0, 0.62, 0.15)
	_boost_label.text = "DRAFTING" if car.draft > DRAFT_SHOWN and not car.boost.full() else "BOOST"
	_boost_label.modulate.a = 1.0 if car.boost.meter > 0.0 or car.draft > DRAFT_SHOWN else 0.55

	var chase := cops.status() if cops else ""
	_chase.text = chase
	if chase != "":
		var flash := fmod(Time.get_ticks_msec() / 1000.0, 0.5) < 0.25
		_chase.add_theme_color_override("font_color", Color(1.0, 0.3, 0.3) if flash else Color(0.45, 0.6, 1.0))

	_banner_time = maxf(_banner_time - delta, 0.0)
	_note_time = maxf(_note_time - delta, 0.0)
	_note.modulate.a = clampf(_note_time, 0.0, 1.0)
	_hint.modulate.a = 0.0 if touch else intro_alpha()
	_hint.visible = _hint.modulate.a > 0.0
	_go_flash = maxf(_go_flash - delta, 0.0)
	_over_time = _over_time + delta if tracker.over() else 0.0
	var show_results := tracker.state == RunTracker.State.FINISHED \
		or (tracker.state == RunTracker.State.WRECKED and _over_time > RESULTS_DELAY)
	_tuck_results(delta)
	if show_results and not results_tucked and not _results.visible:
		_fill_results()
	_results.visible = show_results and not results_tucked

	if get_tree().paused:
		_show("", 40)  # the pause menu says so
	elif tracker.state == RunTracker.State.READY:
		_show("Gas it: the clock starts at the line", 26)
		_go_flash = 1.2
	elif tracker.state == RunTracker.State.WRECKED and not show_results:
		_show(tracker.wreck_reason.to_upper(), 52)
	elif results_tucked:
		_show("%s!  %s  ·  %s" % [String(route.info.to).to_upper(), RunTracker.format_time(tracker.elapsed), _fmt(run.score.banked)], 30)
	elif tracker.over():
		_show("", 40)
	elif _go_flash > 0.0:
		_show("GO!", 56)
	elif _banner_time > 0.0:
		_show(_banner, 48)
	else:
		_show("", 40)


## The haul's readout (HaulRun.status()): where it's going and how far, the ride so far, how
## the cattle are riding, and what to do at the chutes; the speed and the pickup's health.
func _show_haul(delta: float) -> void:
	var status := haul.status()
	_trip_head.visible = false
	_trip.text = "%s\n%s" % [status[0], status[1]]
	_trip.position.y = _trip_head.position.y
	_cattle.text = status[3]
	_cattle.add_theme_color_override("font_color", status[4])
	_speed.text = "%d mph" % roundi(absf(car.forward_speed()) * MPH)
	_speed.visible = camera.mode_name() != "In car"
	_health.value = car.health / car.stats.durability * 100.0
	_results.visible = false
	_note_time = maxf(_note_time - delta, 0.0)
	_note.modulate.a = clampf(_note_time, 0.0, 1.0)
	_hint.modulate.a = 0.0 if touch else intro_alpha()
	_hint.visible = _hint.modulate.a > 0.0
	_show("" if get_tree().paused else String(status[2]), 26)


## How much of what's only wanted at the start shows (the key hints, the route and the
## car up top left): all of it at the line
## and in the pause menu, fading out a few seconds into the run, none once it's over.
func intro_alpha() -> float:
	if get_tree().paused or tracker.state == RunTracker.State.READY:
		return 1.0
	if tracker.state != RunTracker.State.RUNNING:
		return 0.0
	return clampf((INTRO_SHOWN + INTRO_FADE - tracker.elapsed) / INTRO_FADE, 0.0, 1.0)


## Made it, and driving on (into town): once the results have been up a few seconds, the
## gas tucks them away to a line at the top, and letting off brings them back.
func _tuck_results(delta: float) -> void:
	if tracker.state != RunTracker.State.FINISHED:
		results_tucked = false
		_gas_time = 0.0
		return
	if car.throttle > 0.3:
		_gas_time = maxf(_gas_time, 0.0) + delta
	else:
		_gas_time = minf(_gas_time, 0.0) - delta
	if not results_tucked and _over_time > RESULTS_HOLD and _gas_time > GAS_TO_TUCK:
		results_tucked = true
	elif results_tucked and -_gas_time > OFF_GAS_TO_SHOW:
		results_tucked = false


## "  ·  ghost −1.3" while the ghost's running: seconds behind it (+) or ahead (−).
func ghost_text() -> String:
	if ghost == null or not ghost.visible or not tracker.running():
		return ""
	var gap := ghost.gap_at(car.station, tracker.elapsed)
	if is_nan(gap):
		return ""
	return "  ·  ghost %s%.1f" % ["+" if gap >= 0.0 else "−", absf(gap)]


## How far, the way a road sign says it: "1.4 mi", or in feet when it's close ("300 ft").
static func distance_text(meters: float) -> String:
	if meters >= 0.1 * RouteData.MILE_M:
		return "%.1f mi" % (meters / RouteData.MILE_M)
	return "%d ft" % maxi(50, roundi(meters * FEET / 50.0) * 50)


## A small line at the bottom left for a few seconds (the radio's song).
func note(text: String, seconds := 4.0) -> void:
	_note.text = text
	_note_time = seconds


## A big message for a couple of seconds ("SPEED TRAP!").
func banner(text: String, seconds := 2.0) -> void:
	_banner = text
	_banner_time = seconds


func _on_scored(label: String, points: int) -> void:
	if haul != null and haul.active:
		return  # (nothing's scored on a haul)
	_popup("+%s  %s" % [_fmt(points), label], Look.INK)


## A pop-up on the right: a slip of paper with the points on it, gone in two seconds.
func _popup(text: String, color: Color) -> void:
	var tag := PanelContainer.new()
	var paper := Look.on_paper(tag, 0, true)
	paper.content_margin_left = 14
	paper.content_margin_right = 16
	paper.content_margin_top = 3
	paper.content_margin_bottom = 4
	paper.shadow_size = 5
	tag.size_flags_horizontal = Control.SIZE_SHRINK_END
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 21)
	label.add_theme_color_override("font_color", color)
	tag.add_child(label)
	_popups.add_child(tag)
	while _popups.get_child_count() > 5:
		_popups.get_child(0).free()
	var tween := tag.create_tween()
	tween.tween_interval(1.4)
	tween.tween_property(tag, "modulate:a", 0.0, 0.6)
	tween.tween_callback(tag.queue_free)


func _fill_results() -> void:
	for child in _results_grid.get_children():
		child.free()
	var score := run.score
	var finished := tracker.state == RunTracker.State.FINISHED
	_row(("PRACTICE: " if practice else "DAILY CHALLENGE: " if challenge else "")
		+ (String(route.info.to).to_upper() + "!" if finished else "WRECKED: %s" % tracker.wreck_reason), "", 34)
	_row(Awards.title_for({"finished": finished, "wreck": "" if finished else tracker.wreck_reason,
		"car": car.stats.id, "seconds": tracker.elapsed, "score": score.banked, "counts": score.counts,
		"raw": score.raw, "honked": deer.honked_off if deer else 0}), "", 24, Look.RED)
	var time_note := "  NEW BEST" if tracker.new_best else ""
	_row("Time", RunTracker.format_time(tracker.elapsed) + time_note)
	var labels := score.totals.keys()
	labels.sort()
	for label in labels:
		_row(label, _fmt(score.totals[label]))
	if finished:
		_row("Made it  x%.1f" % ScoreKeeper.FINISH_MULTIPLIER, "+" + _fmt(score.finish_bonus))
		_row("Under %s" % RunTracker.format_time(score.par_seconds).get_slice(".", 0), "+" + _fmt(score.time_bonus))
	else:
		_row("Made it to %s" % route.info.to, "no")
	_row("SCORE", _fmt(score.banked) + ("  NEW BEST" if tracker.new_best_score else ""), 30)
	if practice:
		_row("Practice runs aren't saved", "")
	else:
		_row("Best score", _fmt(tracker.best_score))
	if asking_name and asking_in_page:
		_row("Leaderboard", "Type your name in the box", 22, Look.RED)
	elif asking_name:
		var ask := Label.new()
		ask.text = "Your name for the leaderboard"
		ask.add_theme_font_size_override("font_size", 22)
		ask.add_theme_color_override("font_color", Look.RED)
		_results_grid.add_child(ask)
		_name_edit = LineEdit.new()
		_name_edit.placeholder_text = "then press Enter"
		_name_edit.max_length = Leaderboard.NAME_LENGTH
		_name_edit.custom_minimum_size = Vector2(260, 0)
		_name_edit.add_theme_font_size_override("font_size", 22)
		# (Deferred: the answer rebuilds the results, and the box can't be freed while it's
		# still handling the Enter, or the Enter falls through and opens the garage.)
		_name_edit.text_submitted.connect(func(text: String): name_entered.emit(text), CONNECT_DEFERRED)
		_results_grid.add_child(_name_edit)
		_focus_name_box.call_deferred()  # (once the results are up: hidden, it can't take the focus)
	elif leaderboard_line != "":
		_row("Leaderboard", leaderboard_line, 22, Look.RED)
	if not touch:
		_row("R: run it again", "Enter / LB: change car    Esc: menu", 20)
	_results_buttons.visible = touch


## Ask for a name for the leaderboard on the results. In a browser with the touch controls
## up it's the page's own text box, so the phone's keyboard comes up for it.
func ask_name() -> void:
	asking_name = true
	leaderboard_line = ""
	asking_in_page = touch and OS.has_feature("web")
	if asking_in_page:
		_name_callback = JavaScriptBridge.create_callback(func(args: Array):
			name_entered.emit.call_deferred(str(args[0]) if args.size() > 0 else ""))
		JavaScriptBridge.get_interface("window").highwayAskName(Settings.player_name, _name_callback)
	_refresh_results()


## Into the name box, ready to type. A box that gets the focus while an arrow key's held
## (on the gas or steering with the arrows as the run ends) otherwise waits for an Enter,
## dropping whatever's typed till then: Godot's LineEdit, so the arrows can move past it.
func _focus_name_box() -> void:
	if is_instance_valid(_name_edit) and _name_edit.is_inside_tree():
		_name_edit.grab_focus()
		_name_edit.edit()


## Where the run placed on the leaderboard (or that it's on its way).
func set_leaderboard(text: String) -> void:
	asking_name = false
	asking_in_page = false
	leaderboard_line = text
	_refresh_results()


func clear_leaderboard() -> void:
	asking_name = false
	asking_in_page = false
	leaderboard_line = ""


## The touch controls came up or went away.
func set_touch(on: bool) -> void:
	touch = on
	_place_meters()
	_refresh_results()


## The speed, health and boost: bottom right, or with the pedals there, top right under
## the pause, camera and tow buttons.
func _place_meters() -> void:
	if touch:
		_put(_speed, Control.PRESET_TOP_RIGHT, Vector2(-28, 192), Control.GROW_DIRECTION_BEGIN, false)
		_put(_boost, Control.PRESET_TOP_RIGHT, Vector2(-30, 268), Control.GROW_DIRECTION_BEGIN, false)
		_put(_health, Control.PRESET_TOP_RIGHT, Vector2(-30, 288), Control.GROW_DIRECTION_BEGIN, false)
		_put(_boost_label, Control.PRESET_TOP_RIGHT, Vector2(-218, 262), Control.GROW_DIRECTION_BEGIN, false)
	else:
		_put(_speed, Control.PRESET_BOTTOM_RIGHT, Vector2(-28, -20), Control.GROW_DIRECTION_BEGIN)
		_put(_health, Control.PRESET_BOTTOM_RIGHT, Vector2(-30, -92), Control.GROW_DIRECTION_BEGIN)
		_put(_boost, Control.PRESET_BOTTOM_RIGHT, Vector2(-30, -112), Control.GROW_DIRECTION_BEGIN)
		_put(_boost_label, Control.PRESET_BOTTOM_RIGHT, Vector2(-218, -106), Control.GROW_DIRECTION_BEGIN)
	_put(_note, Control.PRESET_BOTTOM_LEFT, Vector2(24, -216 if touch else -66), Control.GROW_DIRECTION_END)  # over the wheel


func _put(c: Control, preset: Control.LayoutPreset, offset: Vector2, grow: Control.GrowDirection, up := true) -> void:
	c.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE)
	c.grow_horizontal = grow
	c.grow_vertical = Control.GROW_DIRECTION_BEGIN if up else Control.GROW_DIRECTION_END
	c.position += offset


func _refresh_results() -> void:
	if _results.visible:
		_fill_results()


## A line of the results: on paper, in ink unless `color` says otherwise; 30 and up in the wood type.
func _row(left: String, right: String, size := 22, color := Look.INK) -> void:
	for text in [left, right]:
		var label := Label.new()
		label.text = text
		label.add_theme_font_size_override("font_size", size)
		label.add_theme_color_override("font_color", color)
		if size >= 30:
			label.add_theme_font_override("font", Look.heading_font())
		_results_grid.add_child(label)
	_results_grid.get_child(_results_grid.get_child_count() - 1).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _results_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	Look.on_paper(panel, 28)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	panel.add_child(column)
	_results_grid = GridContainer.new()
	_results_grid.columns = 2
	_results_grid.add_theme_constant_override("h_separation", 60)
	column.add_child(_results_grid)
	_results_buttons = HBoxContainer.new()
	_results_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_results_buttons.add_theme_constant_override("separation", 16)
	for b: Array in [["Run it again", "restart"], ["Change car", "change_car"], ["Menu", "pause"]]:
		_results_buttons.add_child(_big_button(b[0], func(): Touch.tap(b[1])))
	_results_buttons.visible = false
	column.add_child(_results_buttons)
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.visible = false
	return panel


## A button big enough for a thumb (on paper: Look's buttons).
static func _big_button(text: String, pressed: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(190, 62)
	b.add_theme_font_size_override("font_size", 24)
	b.pressed.connect(pressed)
	return b


func _health_bar() -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(180, 12)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.35, 0.85, 0.35)
	bar.add_theme_stylebox_override("fill", fill)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.5)
	bar.add_theme_stylebox_override("background", bg)
	add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE)
	bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.position += Vector2(-30, -92)
	bar.value_changed.connect(func(v): fill.bg_color = Color(0.35, 0.85, 0.35).lerp(Color(0.95, 0.25, 0.2), 1.0 - v / 100.0))
	return bar


## The boost meter, over the health bar, with its name beside it.
func _boost_bar() -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = 0.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(180, 14)
	_boost_fill = StyleBoxFlat.new()
	_boost_fill.bg_color = Color(1.0, 0.62, 0.15)
	bar.add_theme_stylebox_override("fill", _boost_fill)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.5)
	bar.add_theme_stylebox_override("background", bg)
	add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE)
	bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.position += Vector2(-30, -112)
	_boost_label = _label(16, Control.PRESET_BOTTOM_RIGHT, Vector2(-218, -106))
	_boost_label.text = "BOOST"
	_boost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return bar


func _show(text: String, size: int) -> void:
	if _message.text != text:
		_message.text = text
		_message.add_theme_font_size_override("font_size", size)


func _label(size: int, preset: Control.LayoutPreset, offset: Vector2) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color(1, 1, 1))
	Look.over_world(label, size)
	add_child(label)
	label.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE)
	label.grow_horizontal = Control.GROW_DIRECTION_BEGIN if offset.x < 0 else Control.GROW_DIRECTION_END
	if preset == Control.PRESET_CENTER or preset == Control.PRESET_CENTER_TOP:
		label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.grow_vertical = Control.GROW_DIRECTION_BEGIN if offset.y < 0 and preset != Control.PRESET_CENTER \
		else Control.GROW_DIRECTION_END
	label.position += offset
	return label


## 12345 -> "12,345"
static func _fmt(n: int) -> String:
	var digits := str(absi(n))
	var out := ""
	while digits.length() > 3:
		out = "," + digits.substr(digits.length() - 3) + out
		digits = digits.substr(0, digits.length() - 3)
	return ("-" if n < 0 else "") + digits + out
