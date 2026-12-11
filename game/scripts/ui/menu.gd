class_name Menu
extends CanvasLayer
## A panel of choices: the title screen, the pause menu, the settings, the records. On paper,
## like a sale bill (Look): the heading in red wood type, the chosen line underlined in red.
## ▲ ▼ (W / S, stick, D-pad) picks a line, ◀ ▶ changes a setting, Enter / Space / A
## chooses, Esc / Backspace / B goes back. The mouse and touch work too: tap a line to
## choose it, tap the left or right of a setting to step it back or on.

signal chosen(id: String)  ## a button line was chosen
signal adjusted(id: String, direction: int)  ## a setting line was changed (±1)
signal closed  ## backed out
signal moved(id: String)  ## a line was picked (▲ ▼, the mouse) or the menu opened on one

var selected := 0
var row_size := 26  ## the lines' font size
var tight := false  ## the lines without the buttons' padding above and below (a menu with a lot on it)
var side := "center"  ## where the panel is: "center", or "left" (beside what's behind it)
var items: Array[Dictionary] = []  ## {id, text, option: bool, value: String}
var _rows: Array[Button] = []
var _panel: PanelContainer
var _style: StyleBoxFlat
var _column: VBoxContainer
var _title: Label
var _subtitle: Label
var _body: Control  ## optional extra content between the title and the lines (a table)
var _list: VBoxContainer
var _footer: Label
var _keys_footer := "▲ ▼ choose     Enter / A: OK     Esc / B: back"  ## shown unless the touch controls are up


## `side_`: "center", or "left" to leave the right of the screen to what's behind (the car, the yard).
func setup(title: String, subtitle := "", side_ := "center", title_size := 40, panel_layer := 6) -> void:
	layer = panel_layer
	side = side_
	process_mode = Node.PROCESS_MODE_ALWAYS
	_panel = PanelContainer.new()
	_style = Look.on_paper(_panel, 26)
	add_child(_panel)
	if side_ == "left":
		_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE)
		_panel.grow_horizontal = Control.GROW_DIRECTION_END
		_panel.position.x += 32
	else:
		_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
		_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 10)
	_panel.add_child(_column)
	_title = Look.heading(CarSelect._label(title, title_size))
	_column.add_child(_title)
	_column.add_child(Look.rule())
	_subtitle = CarSelect._label(subtitle, 18, Look.SOFT)
	_subtitle.visible = subtitle != ""
	_column.add_child(_subtitle)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 2)
	_column.add_child(_list)
	_footer = CarSelect._label(_keys_footer, 14, Look.KEYS)
	_column.add_child(_footer)
	Touch.changed.connect(func(_on): set_footer(_keys_footer))
	visible = false


## The lines' font size (smaller, for a menu with a lot on it).
func set_row_size(size: int) -> void:
	row_size = size
	for b: Button in _rows:
		b.add_theme_font_size_override("font_size", size)


## The lines without the buttons' padding above and below them, for a menu with a lot on it.
func set_tight() -> void:
	tight = true
	_refresh()


## How far across the screen a panel on the left reaches, as a share of its width (0 for one
## in the middle, or closed): what's behind it is framed right of that (CaseysInside, FarmYard).
func panel_share() -> float:
	if not visible or side != "left" or not _panel.is_inside_tree():
		return 0.0
	return clampf((_panel.position.x + _panel.size.x) / _panel.get_viewport_rect().size.x, 0.0, 0.9)


## The panel's no taller than the screen at its shortest: 720 high (the project's size; a wider
## window's laid out 720 high, a taller one taller), less a margin.
func fits() -> bool:
	return _panel.get_combined_minimum_size().y <= float(ProjectSettings.get_setting("display/window/size/viewport_height", 720)) - 16.0


## How much the panel hides what's behind it (0 to 1; 0.98 unless set).
func set_backdrop(alpha: float) -> void:
	_style.bg_color.a = alpha


func add_button(id: String, text: String) -> void:
	items.append({"id": id, "text": text, "option": false, "value": ""})
	_add_row()


## A setting: "text: value", changed with ◀ ▶.
func add_option(id: String, text: String, value: String) -> void:
	items.append({"id": id, "text": text, "option": true, "value": value})
	_add_row()


## A line's text (a button's, or a setting's name).
func set_text(id: String, text: String) -> void:
	for i in items.size():
		if items[i].id == id:
			items[i].text = text
	_refresh()


func set_value(id: String, value: String) -> void:
	for i in items.size():
		if items[i].id == id:
			items[i].value = value
	_refresh()


func set_footer(text: String) -> void:
	_keys_footer = text
	if Touch.active:
		var options := items.any(func(it): return it.option)
		_footer.text = "Tap a line     Tap the left or right of a setting to change it" if options else "Tap a line"
	else:
		_footer.text = text


func set_title(text: String) -> void:
	_title.text = text


func set_subtitle(text: String) -> void:
	_subtitle.text = text
	_subtitle.visible = text != ""


## Extra content (a table) between the title and the lines.
func set_body(control: Control) -> void:
	if _body:
		_column.remove_child(_body)  # (now: freed at the frame's end, it'd be laid out with the new one till then)
		_body.queue_free()
	_body = control
	_column.add_child(control)
	_column.move_child(control, _list.get_index())


func open(at := 0) -> void:
	selected = clampi(at, 0, items.size() - 1)
	visible = true
	set_footer(_keys_footer)  # (for keys or touch, whichever's in use now)
	_refresh()
	moved.emit(selected_id())


func close() -> void:
	visible = false


func selected_id() -> String:
	return items[selected].id if not items.is_empty() else ""


## The same as pressing a direction or a button (keyboard, gamepad and tests).
func move(step: int) -> void:
	selected = posmod(selected + step, items.size())
	_refresh()
	moved.emit(selected_id())


func change(direction: int) -> void:
	if items[selected].option:
		adjusted.emit(items[selected].id, direction)


func accept() -> void:
	if items[selected].option:
		adjusted.emit(items[selected].id, 1)
	else:
		chosen.emit(items[selected].id)


func back() -> void:
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or items.is_empty() or event.is_echo():
		return
	if event.is_action_pressed("menu_up"):
		move(-1)
	elif event.is_action_pressed("menu_down"):
		move(1)
	elif event.is_action_pressed("menu_left"):
		change(-1)
	elif event.is_action_pressed("menu_right"):
		change(1)
	elif event.is_action_pressed("menu_accept"):
		accept()
	elif event.is_action_pressed("menu_back"):
		back()
	else:
		return
	get_viewport().set_input_as_handled()


func _add_row() -> void:
	var i := _rows.size()
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", row_size)
	b.mouse_entered.connect(func():
		if visible and selected != i:
			selected = i
			_refresh()
			moved.emit(selected_id()))
	b.pressed.connect(func():
		selected = i
		# A setting: the left of the line steps it back, the rest steps it on.
		if items[i].option and b.get_local_mouse_position().x < b.size.x * 0.4:
			change(-1)
		else:
			accept())
	_list.add_child(b)
	_rows.append(b)
	_refresh()


func _refresh() -> void:
	for i in _rows.size():
		var item: Dictionary = items[i]
		var here := i == selected
		var text: String = item.text
		if item.option:
			text = "%s:   %s" % [item.text, "◀  %s  ▶" % item.value if here else item.value]
		_rows[i].text = text
		var color := Look.RED if here else Look.INK
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			_rows[i].add_theme_color_override(state, color)
		var box := Look.line_box(here, tight)
		for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			_rows[i].add_theme_stylebox_override(state, box)
