class_name QaFly
extends Node
## A scripted walk through the crop duster's free flight (docs/BACKLOG.md A10), the way a player
## would go:
##   HighwayOne --headless --fixed-fps 60 -- --qa-fly --route=highway22
## The hub's Crop dusting line → in the plane on the airpark's strip → the bot (FlightBot) takes
## off, flies a circuit and lands back on the strip → flown into the hangar (back on the strip a
## few seconds later) → off the north edge of the map (the warning, then back on the strip) → the
## pause menu's lines for a flight, Start over on the strip, Back to Kalona (the car and the hub
## put back) → in again and Drive a car instead (the garage). Checks each does what it should;
## prints a report and exits 0/1.

const FLY_LIMIT := 420.0  ## s: the bot's circuit should be flown in this

var main: Node
var _steps: Array[Callable] = []
var _wait := 0.0
var _until := Callable()  ## (while waiting) done early when this says so
var _problems: Array[String] = []
var _log: Array[String] = []
var _bot: FlightBot
var _flown := 0.0
var _crash := ""  ## the last crash's reason
var _warned := ""  ## the edge-of-the-map warning, once it's up


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var flight: Flight = main.flight
	flight.crashed.connect(func(why: String): _crash = why)
	_steps = [
		func():
			_expect(flight.available(), "this route has the airpark")
			var hub: Menu = main.menus.hub
			_expect(hub.visible, "the game's at the hub")
			hub.open(QaMenus._line(hub, "duster"))
			hub.accept()
			_hold(1.0),
		func():
			var plane := flight.plane
			var start := flight.start_spot()
			_expect(flight.active and plane.visible and plane.driver == flight.pilot and not main.menus.any_open(),
				"Crop dusting: in the plane, flying it yourself, the menus down")
			_expect(plane.on_ground and plane.global_position.distance_to(start.origin) < 3.0 and plane.speed() < 0.5,
				"sitting on the strip at its start (%.1f m off)" % plane.global_position.distance_to(start.origin))
			_expect(absf(plane.pitch() - CropDuster.TAIL_DOWN) < 0.02, "on its tailwheel (%.1f° nose up)" % rad_to_deg(plane.pitch()))
			_expect(flight.camera.current and flight.hud.visible and not main.hud.visible, "the plane's camera and gauges, not the car's")
			_expect(not main.car.visible and main.car.process_mode == Node.PROCESS_MODE_DISABLED and main.car.driver == null,
				"the car's parked out of it")
			_expect(not main.cops.enabled and not main.deer.enabled and main.tracker.demo, "no speed traps or deer, nothing saved")
			_expect(flight.sound.on and flight.sound.playing, "the engine's running")
			_expect(main.touch_pad.flying and main.touch_pad.pads.gas.action == "throttle_up", "the touch buttons fly it")
			_expect(main.world.focus.distance_to(plane.global_position) < 1.0, "the world's built round the plane")
			# The bot's circuit: off the strip, round and back down on it.
			_bot = FlightBot.new(flight.airpark.a, flight.airpark.b)
			plane.driver = _bot
			_flown = 0.0
			_hold(FLY_LIMIT, func() -> bool: return _bot.phase == "stopped" or _crash != ""),
		func():
			var plane := flight.plane
			_expect(_crash == "", "no crash round the circuit%s" % ("" if _crash == "" else " (" + _crash + ")"))
			_expect(_bot.seen == ["takeoff", "climb", "circuit", "final", "flare", "rollout", "stopped"],
				"took off, climbed, flew the circuit, came down on final and landed (%s)" % ", ".join(_bot.seen))
			_expect(_bot.top_height > 70.0 and _bot.top_height < 140.0, "the circuit at %.0f m up" % _bot.top_height)
			var a: Vector3 = flight.airpark.a
			var b: Vector3 = flight.airpark.b
			var along := (b - a).normalized()
			var off := Vector2(plane.global_position.x - a.x, plane.global_position.z - a.z)
			var side := absf(off.dot(Vector2(-along.z, along.x)))
			var down := off.dot(Vector2(along.x, along.z))
			_expect(plane.on_ground and side < float(flight.airpark.half_width) and down > 0.0 and down < a.distance_to(b),
				"stopped on the strip (%.0f m from its middle, %.0f m down it)" % [side, down])
			_expect(_flown < FLY_LIMIT, "in %.0f s" % _flown)
			# Into the hangar, low, hands off.
			plane.driver = null
			plane.pitch_in = 0.0
			plane.roll_in = 0.0
			plane.throttle_in = 0.0
			var hangar: Rect2 = flight.airpark.hangar
			var door := Vector3(hangar.position.x, 0.0, hangar.get_center().y)
			var from := door + Vector3(-90.0, 0.0, 0.0)
			main.world.warm_up(door)
			from.y = flight.route.terrain.height_at(from.x, from.z) + 3.0
			_crash = ""
			plane.place_in_air(from, Vector3.RIGHT, 35.0)
			_hold(6.0, func() -> bool: return _crash != ""),
		func():
			_expect(_crash.begins_with("Flew into"), "flown into the hangar: \"%s\"" % _crash)
			_expect(flight.hud._message.text == _crash, "the gauges say so")
			_hold(Flight.RESET_AFTER + 1.0),
		func():
			var plane := flight.plane
			_expect(plane.wrecked == "" and plane.on_ground and plane.global_position.distance_to(flight.start_spot().origin) < 3.0,
				"back on the strip a few seconds later")
			# Off the north edge of the map.
			var north := Vector3(flight.airpark.a.x, 0.0, -2330.0)
			north.y = flight.route.terrain.height_at(north.x, north.z) + 120.0
			_crash = ""
			_warned = ""
			plane.place_in_air(north, Vector3.FORWARD, 42.0)
			plane.throttle = 0.6
			_hold(20.0, func() -> bool: return _crash != ""),
		func():
			_expect(_warned.contains("edge of the map"), "a warning on the way: \"%s\"" % _warned)
			_expect(_crash == "Flew off the map", "flown off the map: \"%s\"" % _crash)
			_hold(Flight.RESET_AFTER + 1.0),
		func():
			var plane := flight.plane
			_expect(plane.on_ground and plane.global_position.distance_to(flight.start_spot().origin) < 3.0 and flight.hud.warning == "",
				"back on the strip, the warning gone")
			# The pause menu.
			plane.throttle = 1.0
			_hold(3.0),
		func():
			main.toggle_pause()
			var pause: Menu = main.menus.driving.pause
			_expect(pause.visible and get_tree().paused and pause.items[_line("restart")].text == "Start over on the strip"
				and pause.items[_line("garage")].text == "Drive a car instead" and pause.items[_line("title")].text == "Back to Kalona",
				"the pause menu's for the flight")
			main.menus.driving._on_pause("restart")
			_hold(1.0),
		func():
			var plane := flight.plane
			_expect(flight.active and not get_tree().paused and plane.speed() < 0.5
				and plane.global_position.distance_to(flight.start_spot().origin) < 3.0, "Start over on the strip: stopped at its start")
			main.toggle_pause()
			main.menus.driving._on_pause("title")
			_hold(1.0),
		func():
			var hub: Menu = main.menus.hub
			_expect(not flight.active and not flight.plane.visible and not flight.hud.visible and not flight.sound.on,
				"Back to Kalona: out of the plane")
			_expect(hub.visible and hub.selected_id() == "duster", "at the hub, on Crop dusting")
			_expect(main.car.visible and main.car.process_mode == Node.PROCESS_MODE_INHERIT and main.cops.enabled == main._flight_was.cops
				and main.deer.enabled == main._flight_was.deer and not main.touch_pad.flying, "the car, the speed traps and the deer put back")
			_expect(main.menus.driving.pause.items[_line("restart")].text == "Restart the run", "the pause menu's the driving game's again")
			hub.accept()
			_hold(1.0),
		func():
			_expect(flight.active, "Crop dusting again")
			main.toggle_pause()
			main.menus.driving._on_pause("garage")
			_hold(1.0),
		func():
			_expect(not flight.active and main.garage.visible and main.camera.current and main.car.visible,
				"Drive a car instead: the garage, the car's camera")
			_finish(),
	]


func _physics_process(delta: float) -> void:
	var flight: Flight = main.flight
	if not flight.active:
		return
	if _bot != null and flight.plane.driver == _bot:
		_flown += delta
	if flight.hud.warning != "":
		_warned = flight.hud.warning


func _process(delta: float) -> void:
	if _wait > 0.0:
		_wait -= delta
		if _until.is_valid() and _until.call():
			_wait = 0.0
		else:
			return
	if _steps.is_empty():
		return
	_until = Callable()
	var step: Callable = _steps.pop_front()
	step.call()
	_wait = maxf(_wait, 0.25)


func _line(id: String) -> int:
	return QaMenus._line(main.menus.driving.pause, id)


## Wait `seconds`, or till `until` says (checked every frame).
func _hold(seconds: float, until := Callable()) -> void:
	_wait = seconds
	_until = until


func _expect(ok: bool, what: String) -> void:
	_log.append(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_problems.append(what)


func _finish() -> void:
	print("QA fly:")
	for line in _log:
		print(line)
	if _problems.is_empty():
		print("QA OK")
		get_tree().quit(0)
	else:
		print("QA FAIL: %d problems" % _problems.size())
		get_tree().quit(1)
