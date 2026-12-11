class_name DroneHud
extends CanvasLayer
## The drone's gauges (docs/DRONE_PLAN.md, "The views"; BACKLOG A21). The controller's
## screen at the bottom right, as on the real one (the DJI RC Plus has a 7-inch screen): a
## map of the job's field, north up, with what's wet, the drone and which way it's facing,
## and the truck. Under the map: the tank, the battery and the time it's got, the speed, the
## height over the crop, the mode and the spray. The job is at the top left, as the plane's is
## (FlightHud); warnings are in the middle, and the keys show for the first few seconds. In
## Route and A-B (DroneRoute, A23) the map has the route's passes, its breakpoint and A and B,
## and the job's lines say where it's got to. Under the gauges, the batteries on the truck's
## charger (A24: DroneTruck.spares).

const HINT_SHOWN := 14.0
const HINT_FADE := 1.5
const MAP := Vector2(250, 170)
const SCREEN := Vector2(270, 284)
const FIELD := Color(0.24, 0.36, 0.2)
const WET := Color(0.3, 0.62, 0.95)
const TWICE := Color(0.55, 0.85, 1.0)
const PATCH := Color(0.62, 0.3, 0.6)  ## spot work: a thistle patch to spray
const ROUTE := Color(1.0, 1.0, 1.0, 0.35)  ## the route's passes
const POINT := Color(1.0, 0.85, 0.2)  ## A, B and the breakpoint
const NOTE_FOR := 4.0  ## s a note from the controller shows

var drone: SprayDrone
var order: WorkOrder  ## the job (DroneFlight's)
var ops: DroneRoute  ## its Route and A-B (DroneFlight's)
var truck_at := Vector3.ZERO  ## the pad by the truck
var rig: DroneTruck  ## the truck: its batteries charging
var warning := ""  ## DroneFlight's (out of sight, the edge of the map)
var loading := false  ## at the truck: the battery swapped and the tank filling (DroneFlight says)
var wind := Vector2.ZERO
var _screen: Panel
var _map: Control
var _readout: Label
var _job: Label
var _alert: Label
var _message: Label
var _hint: Label
var _view: Label
var _clock := 0.0
var _message_left := 0.0
var _view_left := 0.0
var _redrawn := 0.0
var _note := ""
var _note_left := 0.0


func setup(d: SprayDrone) -> void:
	drone = d
	layer = 1
	process_mode = Node.PROCESS_MODE_ALWAYS
	_screen = Panel.new()
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(0.05, 0.06, 0.07, 0.86)
	frame.border_color = Color(0.2, 0.21, 0.22)
	frame.set_border_width_all(6)
	frame.set_corner_radius_all(10)
	_screen.add_theme_stylebox_override("panel", frame)
	_screen.custom_minimum_size = SCREEN
	add_child(_screen)
	_screen.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE)
	_screen.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_screen.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_screen.position += Vector2(-18, -18)
	_map = Control.new()
	_map.position = Vector2(10, 10)
	_map.size = MAP
	_map.clip_contents = true
	_map.draw.connect(_draw_map)
	_screen.add_child(_map)
	_readout = Label.new()
	_readout.add_theme_font_size_override("font_size", 15)
	_readout.add_theme_color_override("font_color", Color(0.92, 0.95, 0.92))
	_readout.position = Vector2(12, MAP.y + 14)
	_screen.add_child(_readout)
	_alert = _label(30, Control.PRESET_CENTER_TOP, Vector2(0, 24))
	_alert.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message = _label(40, Control.PRESET_CENTER, Vector2(0, -200))
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_view = _label(22, Control.PRESET_CENTER_TOP, Vector2(0, 72))
	_view.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint = _label(15, Control.PRESET_BOTTOM_LEFT, Vector2(24, -24))
	_job = _label(20, Control.PRESET_TOP_LEFT, Vector2(24, 18))
	visible = false


## Back to the start: the keys again.
func restart() -> void:
	_clock = 0.0
	_message_left = 0.0
	_message.text = ""
	_note_left = 0.0


func message(text: String, seconds := 4.0) -> void:
	_message.text = text
	_message_left = seconds


## What the controller says (DronePilot.said: A marked, stopped...), on the job's lines a
## few seconds.
func note(text: String) -> void:
	_note = text
	_note_left = NOTE_FOR


func show_view(text: String) -> void:
	_view.text = text
	_view_left = 2.5


func _process(delta: float) -> void:
	if drone == null or not visible:
		return
	if not get_tree().paused:
		_clock += delta
	var left := drone.seconds_left()
	_readout.text = "%s %d%%    BATTERY %d%% (%s)\n%.1f m/s    %s\n%s    %s    %s %s\n%s" % ["SEED" if drone.seeder else "TANK", roundi(drone.tank * 100.0),
		roundi(drone.battery * 100.0), WorkOrder.clock(left) if drone.motors else "--:--", drone.speed(),
		"on the ground" if drone.on_ground else "%.1f m over the %s" % [maxf(drone.height(), 0.0), "ground" if drone.seeder else "crop"],
		SprayDrone.spec(drone.model).name, drone.mode, "SPREAD" if drone.seeder else "SPRAY", "ON" if drone.spraying() else ("on" if drone.spray else "off"),
		_spares()]
	var low := not drone.on_ground and drone.battery < SprayDrone.LOW
	if drone.wrecked == "" and low:
		_alert.text = "LOW BATTERY: bring it back" if drone.battery >= SprayDrone.CRITICAL else "BATTERY CRITICAL: coming down"
		_alert.add_theme_color_override("font_color", Color(1.0, 0.35, 0.25) if fmod(_clock, 0.5) < 0.3 else Color(1, 1, 1))
	elif drone.braking:
		_alert.text = "Obstacle ahead: stopped"
		_alert.add_theme_color_override("font_color", Look.GOLD)
	else:
		_alert.text = warning
		_alert.add_theme_color_override("font_color", Look.GOLD)
	_message_left -= delta
	if _message_left <= 0.0 and drone.wrecked == "":
		_message.text = ""
	_view_left -= delta
	_view.visible = _view_left > 0.0
	_note_left -= delta
	_hint.text = _keys()
	_hint.modulate.a = 1.0 if get_tree().paused else clampf((HINT_SHOWN + HINT_FADE - _clock) / HINT_FADE, 0.0, 1.0)
	_show_job()
	_redrawn += delta
	if _redrawn > 0.2:
		_redrawn = 0.0
		_map.queue_redraw()


## "SPARES 100% 62% (charging)": the truck's batteries.
func _spares() -> String:
	if rig == null:
		return ""
	var each := []
	var charging := false
	for b: float in rig.spares:
		each.append("%d%%" % floori(b * 100.0))
		charging = charging or b < 1.0
	return "SPARES %s%s" % [" ".join(each), " (charging)" if charging else ""]  # (the AG-272's three, charging, still fit)


func _keys() -> String:
	return "W A S D or the right stick: move    Shift / Ctrl, ↑ ↓ or the left stick: up, down (left stick up: take off)\n" \
		+ "Q / E, ← → or the left stick: turn    Space or A: %s    V or X: the mode (M+, Manual, Route, A-B)    C or Y: camera\n" % (
			"spread" if drone.seeder else "spray") \
		+ "T or B: go, stop (Route, A-B)    R or Back: back to the truck    Esc or Start: menu"


## The work order's lines (as the plane's).
func _show_job() -> void:
	_job.visible = order != null
	if order == null:
		return
	var lines := ["%s: %d acres, %s" % [order.title, roundi(order.acres()), order.product]]
	var here := drone.global_position
	var way := order.bearing_from(here)
	lines.append("%s    Wind: %s" % ["Over the field" if way == "here" else "The field: " + way, Wind.describe(wind)])
	if order.seeding:
		lines.append("Seeded: %d%%    Time: %s of %s" % [floori(order.coverage() * 100.0), WorkOrder.clock(order.elapsed), WorkOrder.clock(order.par())])
	else:
		lines.append("Wet: %d%%    Drifted off: %d%%    Time: %s of %s" % [floori(order.coverage() * 100.0), roundi(order.drift_share() * 100.0),
			WorkOrder.clock(order.elapsed), WorkOrder.clock(order.par())])
	var tank := "hopper" if order.seeding else "tank"
	var onto := order.drifting_onto(order.elapsed)
	var flying := ops.status(drone, drone.mode) if ops != null else ""
	if _note_left > 0.0 and _note != "":
		lines.append(_note)
	elif onto != "":
		lines.append(onto)
	elif loading and rig != null and drone.battery < 1.0 and rig.best() < 1.0:
		lines.append("At the truck: the batteries charging (the best's %d%%), the %s filling: %d%%" % [floori(rig.best() * 100.0), tank,
			roundi(drone.tank * 100.0)])
	elif loading:
		lines.append("At the truck: a fresh battery, and the %s filling: %d%%" % [tank, roundi(drone.tank * 100.0)])
	elif flying != "" and ops.running:
		lines.append(flying)
	elif order.done():
		lines.append("Done: land on the pad by the truck" + ("" if order.own else " to be paid"))
	elif flying != "":
		lines.append(flying)
	elif drone.tank <= 0.0:
		lines.append("The %s's empty: land on the pad by the truck to fill it" % tank)
	elif drone.battery < SprayDrone.LOW:
		lines.append("The battery's low: land on the pad by the truck for a fresh one")
	elif drone.on_ground and order.wet == order.start_wet:
		lines.append("Left stick up (Shift) to take off, then " + _how())
	elif order.wet == order.start_wet:
		lines.append(_how().left(1).to_upper() + _how().substr(1))
	_job.text = "\n".join(lines)


## How it's sprayed: "spray it 3 m over the crop, a swath (7 m) apart", or the patches, or
## the seed spread.
func _how() -> String:
	var apart := "a swath (%s m) apart" % String.num(drone.swath, 1)
	if order.seeding:
		return "spread the seed 3 m over the ground, " + apart + (
			": the dark's seeded already" if order.start_wet > 0 else "")
	if not order.spots.is_empty():
		return "spray the purple patches on the map, 3 m over them, " + apart
	return "spray it 3 m over the crop, " + apart


## The map: the field, what's wet, the truck and the drone, north up.
func _draw_map() -> void:
	_map.draw_rect(Rect2(Vector2.ZERO, MAP), Color(0.11, 0.13, 0.11))
	if order == null:
		return
	var bounds := order.rect.expand(Vector2(truck_at.x, truck_at.z)).grow(12.0)
	var scale := minf(MAP.x / bounds.size.x, MAP.y / bounds.size.y)
	var off := (MAP - bounds.size * scale) / 2.0
	var to_map := func(p: Vector2) -> Vector2: return off + (p - bounds.position) * scale
	_map.draw_rect(Rect2(to_map.call(order.rect.position), order.rect.size * scale), FIELD)
	for spot: Array in order.spots:
		_map.draw_circle(to_map.call(spot[0]), float(spot[1]) * scale, PATCH)
	var cell := Vector2.ONE * WorkOrder.CELL * scale
	for k: int in order.painted:
		var at := order.rect.position + Vector2(k % order.cols, k / order.cols) * WorkOrder.CELL
		_map.draw_rect(Rect2(to_map.call(at), cell), WET if order.coats[k] == 1 else TWICE)
	_map.draw_rect(Rect2(to_map.call(order.rect.position), order.rect.size * scale), Color(1.0, 0.6, 0.15), false, 1.5)
	if ops != null and drone.mode in ["Route", "A-B"]:
		_draw_route(to_map)
	var t: Vector2 = to_map.call(Vector2(truck_at.x, truck_at.z))
	_map.draw_rect(Rect2(t - Vector2(5, 5), Vector2(10, 10)), Color(0.85, 0.85, 0.8))
	var d: Vector2 = to_map.call(Vector2(drone.global_position.x, drone.global_position.z))
	d = d.clamp(Vector2(6, 6), MAP - Vector2(6, 6))
	var f := Vector2(drone.forward().x, drone.forward().z)
	var r := Vector2(-f.y, f.x)
	_map.draw_colored_polygon(PackedVector2Array([d + f * 9.0, d - f * 6.0 + r * 6.0, d - f * 3.0, d - f * 6.0 - r * 6.0]),
		Color(1.0, 0.85, 0.2) if drone.wrecked == "" else Color(1.0, 0.3, 0.2))


## The route on the map: the passes left, the breakpoint, and A-B's points.
func _draw_route(to_map: Callable) -> void:
	if ops.kind == drone.mode:
		for i in range(ops.bot.at_pass, ops.bot.passes.size()):
			var line: Array = ops.bot.passes[i]
			var from: Vector2 = ops.bot.resume if i == ops.bot.at_pass and ops.bot.resume != Vector2.INF else line[0]
			_map.draw_line(to_map.call(from), to_map.call(line[1]), ROUTE, 1.0)
		if ops.bot.resume != Vector2.INF:
			var at: Vector2 = to_map.call(ops.bot.resume)
			_map.draw_line(at - Vector2(4, 4), at + Vector2(4, 4), POINT, 2.0)
			_map.draw_line(at - Vector2(4, -4), at + Vector2(4, -4), POINT, 2.0)
	if drone.mode == "A-B":
		for p: Vector2 in [ops.a, ops.b]:
			if p != Vector2.INF:
				_map.draw_circle(to_map.call(p), 4.0, POINT)
		if ops.a != Vector2.INF and ops.b != Vector2.INF:
			_map.draw_line(to_map.call(ops.a), to_map.call(ops.b), POINT, 1.5)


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
