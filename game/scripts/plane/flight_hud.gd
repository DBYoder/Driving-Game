class_name FlightHud
extends CanvasLayer
## The crop duster's gauges over the world (Flight): the airspeed and the height over the ground
## at the bottom right, the throttle and the hopper at the bottom left, and in the middle the
## stall warning, a warning off the edge of the map and a crash's message; the keys for the
## first few seconds (and while paused), the camera's view when it changes. On a job (`order`),
## the work order at the top left: the field, which way it is (the pointer turns with the plane),
## how much of it's wet and how much has drifted off it, and what to do next.

const HINT_SHOWN := 12.0
const HINT_FADE := 1.5
const STALL_WARN := deg_to_rad(3.0)  ## this close to the stall, the warning's up
const MPH := 2.23694
const FEET := 3.28084

var plane: CropDuster
var warning := ""  ## Flight's (the edge of the map)
var touch := false
var order: WorkOrder  ## the job (Flight's; null: a free flight)
var loading := false  ## the tender truck's filling the hopper (Flight says)
var wind := Vector2.ZERO  ## the day's (Flight's: Wind)
var daily := false  ## the job's the daily job (Flight.daily)
var _job: Label
var _pointer: Control
var _speed: Label
var _height: Label
var _throttle: ProgressBar
var _hopper: ProgressBar
var _alert: Label
var _message: Label
var _hint: Label
var _view: Label
var _clock := 0.0
var _message_left := 0.0
var _view_left := 0.0


func setup(p: CropDuster) -> void:
	plane = p
	layer = 1
	process_mode = Node.PROCESS_MODE_ALWAYS
	_speed = _label(52, Control.PRESET_BOTTOM_RIGHT, Vector2(-28, -46))
	_speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_height = _label(26, Control.PRESET_BOTTOM_RIGHT, Vector2(-30, -16))
	_height.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_throttle = _bar(Vector2(24, -64), Color(1.0, 0.85, 0.3), "THROTTLE")
	_hopper = _bar(Vector2(24, -36), Color(0.45, 0.75, 1.0), "HOPPER")
	_alert = _label(34, Control.PRESET_CENTER_TOP, Vector2(0, 24))
	_alert.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message = _label(40, Control.PRESET_CENTER, Vector2(0, -200))
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_view = _label(22, Control.PRESET_CENTER_TOP, Vector2(0, 76))
	_view.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint = _label(15, Control.PRESET_BOTTOM_LEFT, Vector2(24, -96))
	_job = _label(20, Control.PRESET_TOP_LEFT, Vector2(64, 18))
	_pointer = Control.new()
	_pointer.position = Vector2(20, 20)
	_pointer.size = Vector2(32, 32)
	_pointer.pivot_offset = Vector2(16, 16)
	_pointer.draw.connect(_draw_pointer)
	add_child(_pointer)
	visible = false


## Back to the start: the keys again.
func restart() -> void:
	_clock = 0.0
	_message_left = 0.0
	_message.text = ""


func message(text: String, seconds := 4.0) -> void:
	_message.text = text
	_message_left = seconds


func show_view(text: String) -> void:
	_view.text = text
	_view_left = 2.5


func _process(delta: float) -> void:
	if plane == null or not visible:
		return
	if not get_tree().paused:
		_clock += delta
	_speed.text = "%d mph" % roundi(plane.speed() * MPH)
	var h := plane.height()
	_height.text = "%d ft up" % roundi(maxf(h, 0.0) * FEET) if is_finite(h) else ""
	_throttle.value = plane.throttle * 100.0
	_hopper.value = plane.hopper * 100.0
	var stalling := not plane.on_ground and plane.wrecked == "" and plane.alpha > CropDuster.STALL_ALPHA - STALL_WARN
	if stalling:
		_alert.text = "STALL"
		_alert.add_theme_color_override("font_color", Color(1.0, 0.35, 0.25) if fmod(_clock, 0.5) < 0.3 else Color(1, 1, 1))
	else:
		_alert.text = warning
		_alert.add_theme_color_override("font_color", Look.GOLD)
	_message_left -= delta
	if _message_left <= 0.0 and plane.wrecked == "":
		_message.text = ""
	_view_left -= delta
	_view.visible = _view_left > 0.0
	_hint.text = _keys()
	_show_job()
	_hint.modulate.a = 1.0 if get_tree().paused else clampf((HINT_SHOWN + HINT_FADE - _clock) / HINT_FADE, 0.0, 1.0)


func _keys() -> String:
	if touch:
		return "Slide on the left: bank    PULL UP / DIVE: the stick    POWER / IDLE: the throttle    SPRAY: hold"
	return "W/S or stick: nose down/up    A/D or stick: bank    Shift/Ctrl, E/Q or triggers: throttle    Space or A: spray\n" \
		+ "C or Y: camera    R or Back: back on the strip    Esc or Start: menu"


## The work order's lines, and the pointer turned toward the field.
func _show_job() -> void:
	_job.visible = order != null
	_pointer.visible = order != null
	if order == null:
		return
	var lines := ["%s%s: %s, %s" % ["Today's job, " if daily else "", order.title, order.crop, order.product]]
	var here := plane.global_position
	var way := order.bearing_from(here)
	lines.append("%s    Wind: %s" % ["Over the field" if way == "here" else "The field: " + way, Wind.describe(wind)])
	lines.append("Wet: %d%%    Drifted off: %d%%" % [floori(order.coverage() * 100.0), roundi(order.drift_share() * 100.0)])
	var onto := order.drifting_onto(order.elapsed)
	if onto != "":
		lines.append(onto)
	elif loading:
		lines.append("Loading the hopper: %d%%" % roundi(plane.hopper * 100.0))
	elif order.done():
		lines.append("Done: land on the strip to be paid")
	elif plane.hopper <= 0.0:
		lines.append("The hopper's empty: land on the strip to reload")
	elif order.coverage() == 0.0:
		lines.append("Spray it low, 10 to 15 ft over the crop")
	_job.text = "\n".join(lines)
	var to := order.rect.get_center() - Vector2(here.x, here.z)
	var ahead := -plane.global_basis.z
	_pointer.rotation = 0.0 if way == "here" else atan2(to.x, -to.y) - atan2(ahead.x, -ahead.z)
	_pointer.queue_redraw()


## A gold arrowhead in a dark ring: up is straight ahead.
func _draw_pointer() -> void:
	var c := Vector2(16, 16)
	_pointer.draw_circle(c, 15.0, Color(0, 0, 0, 0.45))
	_pointer.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -11), c + Vector2(8, 8), c + Vector2(0, 3), c + Vector2(-8, 8)]), Look.GOLD)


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


## A bar along the bottom left with its name over it.
func _bar(offset: Vector2, color: Color, text: String) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(200, 12)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	bar.add_theme_stylebox_override("fill", fill)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.5)
	bar.add_theme_stylebox_override("background", bg)
	add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE)
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.position += offset
	var name := _label(14, Control.PRESET_BOTTOM_LEFT, offset + Vector2(212, 4))
	name.text = text
	return bar
