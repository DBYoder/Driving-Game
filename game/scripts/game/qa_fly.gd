class_name QaFly
extends Node
## A scripted walk through the crop duster's free flight (docs/BACKLOG.md A10), the way a player
## would go:
##   HighwayOne --headless --fixed-fps 60 -- --qa-fly --route=highway22
## The hub's Crop dusting line → in the plane on the airpark's strip, a job to do → the bot
## (FlightBot) takes off, flies a circuit and lands back on the strip, where the tender fills the
## hopper → the job's field sprayed pass by pass, low (landing to reload when the hopper runs dry),
## and paid on the strip (the job card) → the next job → flown into the hangar (back on the strip a
## few seconds later) → low under the power line by the strip (the bonus) and into it at the wires'
## height → off the north edge of the map (the warning, then back on the strip) → the
## pause menu's lines for a flight, Start over on the strip, Back to Kalona (the car and the hub
## put back) → in again and Drive a car instead (the garage). Checks each does what it should;
## prints a report and exits 0/1.

const FLY_LIMIT := 420.0  ## s: the bot's circuit should be flown in this
const PASS_GAP := 18.0  ## m between the passes over the field: a swath apart
const LEAD_IN := 200.0  ## m: each pass starts this far short of the field
const SPRAY_OVER := 4.0  ## m: the wheels over the crop on a pass
const DAY := "2026-07-13"  ## the day's wind (Wind): south-west at 7 mph, a crosswind on the passes
const UNDER_OVER := 3.0  ## m: the wheels over the ground, under the wires
const UNDER_LEAD := 160.0  ## m short of the span to start
const UNDER_PAST := 70.0  ## m past it to fly on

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
var _passes: Array = []  ## [from, to] (x/z on the ground): over the field and on past it
var _pass := -1  ## the pass being flown (-1: none)
var _resume := -INF  ## m along the pass: spray from here (after a reload, where it ran dry)
var _reloading := false
var _reloads := 0
var _passes_done := false
var _job_title := ""
var _job_rect := Rect2()
var _hopper_left := 1.0  ## (what's left in it, from pass to pass)
var _paid := {}
var _before := [0.0, 0.0, 0.0]  ## the order's on_field, twice and off_field before the passes
var _under := []  ## the span flown under: [its index, from, to] (_span_to_fly_under)
var _said_under := false  ## the gauges said so
var _crab := Vector3.ZERO  ## on the passes, settled: the crab angle's error off the wind's (sum), the crab wanted (sum), ticks
var _widest := 0.0  ## m: on the passes, settled, the furthest off the line


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var flight: Flight = main.flight
	flight.crashed.connect(func(why: String): _crash = why)
	_steps = [
		func():
			_expect(flight.available(), "this route has the airpark")
			var hub: Menu = main.menus.hub
			_expect(hub.visible, "the game's at the hub")
			flight.day = DAY
			hub.open(QaMenus._line(hub, "duster"))
			hub.accept()
			var title: Menu = main.menus.duster_title
			_expect(title.visible and not hub.visible and title.items.map(func(it): return it.id) == ["today", "free", "drone", "fields", "hangar", "back"]
				and _texts(title).contains("Today's job, "), "Crop dusting: today's job, free jobs, drone jobs, whole fields or the hangar")
			title.open(QaMenus._line(title, "free"))
			title.accept()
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
			_expect(main.livestock.flying == plane and flight.livestock == main.livestock, "the herds and the flock follow the plane")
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
			# The job.
			var order := flight.order
			_expect(order != null and flight.marker != null and order.wet == 0,
				"a job: %s (%d acres of %s, %s), %s" % [order.title, roundi(order.acres()), order.crop, order.product,
				order.bearing_from(plane.global_position)] if order != null else "a job")
			_expect(order != null and order.off_field > 0.0 and order.onto.is_empty(),
				"the bot's spray round the circuit all drifted off (from 380 ft up), and blew away")
			var sock: Windsock = flight.airpark.windsock
			_expect(order != null and order.wind.is_equal_approx(Wind.for_day(DAY)) and sock.wind == order.wind
				and flight.hud._job.text.contains("Wind: " + Wind.describe(order.wind)),
				"the day's wind, %s: the job's, the windsock's and on the gauges" % Wind.describe(Wind.for_day(DAY)))
			_expect(order != null and plane.wind.is_equal_approx(Vector3(order.wind.x, 0.0, order.wind.y)), "and the plane flies in it")
			_expect(flight.hud.loading and flight.hud._job.text.contains("Loading the hopper"),
				"stopped on the strip, the tender fills the hopper (\"%s\")" % flight.hud._job.text.get_slice("\n", 3))
			_hold(Flight.RELOAD_SECONDS + 1.0, func() -> bool: return plane.hopper >= 1.0),
		func():
			var plane := flight.plane
			_expect(plane.hopper >= 1.0, "full again")
			_before = [flight.order.on_field, flight.order.twice, flight.order.off_field]
			# Pass after pass up and down the field, low (the plane flies through any fence-row trees
			# on the way in: this checks the job, not the flying).
			_job_title = flight.order.title
			_job_rect = flight.order.rect
			_plan_passes(flight.order)
			plane.collide = false
			_pass = 0
			_fly_pass()
			_hold(900.0, func() -> bool: return _passes_done),
		func():
			var plane := flight.plane
			var order := flight.order
			plane.collide = true
			plane.spray = false
			_expect(_pass >= _passes.size() and flight._since_crash < 0.0, "%d passes over the field, no crash" % _passes.size())
			_expect(_reloads >= 1, "landed to reload when the hopper ran dry (%d time%s)" % [_reloads, "" if _reloads == 1 else "s"])
			_expect(order.done(), "the field's done: %d%% of it wet" % floori(order.coverage() * 100.0))
			var on: float = order.on_field - _before[0]
			var twice: float = order.twice - _before[1]
			var off: float = order.off_field - _before[2]
			var total := on + twice + off
			_expect(off / total < 0.12 and twice / total < 0.3, "on the passes, %d%% drifted off it and %d%% went on twice (where they overlap), of %.1f hoppers"
				% [roundi(off / total * 100.0), roundi(twice / total * 100.0), total])
			_expect(order.complaints().is_empty(), "the passes laid upwind of the drift: no complaints (%s)" % [order.onto])
			var crab_off := _crab.x / maxf(_crab.z, 1.0)
			_expect(_crab.z > 600.0 and crab_off < deg_to_rad(1.5) and _widest < 3.0,
				"the bot held the passes' lines in the crosswind (never %.1f m off), crabbed %.1f° into it" % [_widest, rad_to_deg(_crab.y / maxf(_crab.z, 1.0))])
			_expect(flight.hud._job.text.contains("land on the strip to be paid"), "the gauges say to land and be paid")
			# Down on the strip.
			plane.driver = null
			var at := flight.start_spot()
			plane.place_on_ground(at.origin + Vector3.UP * 2.0, -at.basis.z)
			_hold(2.0),
		func():
			var card: Menu = main.menus.job_card
			_expect(flight.paid and card.visible and get_tree().paused, "stopped on the strip: paid, the job card's up")
			_paid = flight.order.pay()
			var text := _texts(card)
			_expect(text.contains("The pay") and text.contains(DusterRecords.money(_paid.total)),
				"the job card: %s for %s (%s flying it, %s of product wasted)" % [DusterRecords.money(_paid.total), _job_title,
				DusterRecords.money(_paid.fee), DusterRecords.money(_paid.wasted)])
			_expect(_paid.total > 0.0, "it paid")
			var order: WorkOrder = flight.order
			_expect(_paid.time > 0.0 and text.contains("Done in %s, par %s" % [WorkOrder.clock(order.elapsed), WorkOrder.clock(order.par())]),
				"done in %s against a par of %s: %s for the time" % [WorkOrder.clock(order.elapsed), WorkOrder.clock(order.par()), DusterRecords.money(_paid.time)])
			_expect(text.contains("Held for your farm") and main.menus.farm_game.held() == _paid.total,
				"no farm yet: the pay's held for one (%s)" % DusterRecords.money(main.menus.farm_game.held()))
			card.open(QaMenus._line(card, "next"))
			card.accept()
			_hold(1.0),
		func():
			var plane := flight.plane
			var order := flight.order
			_expect(not main.menus.job_card.visible and not get_tree().paused and order != null and order.wet == 0 and not flight.paid
				and order.rect != _job_rect, "Take the next job: %s" % (order.title if order != null else "none"))
			_expect(plane.on_ground and plane.global_position.distance_to(flight.start_spot().origin) < 3.0 and plane.hopper >= 1.0,
				"on the strip, the hopper full")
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
			# Low under the power line's nearest span, on the bot.
			_under = _span_to_fly_under()
			_expect(not _under.is_empty(), "a span of the power line near the strip, open ground to fly under it")
			if _under.is_empty():
				_finish()
				return
			var from: Vector3 = _under[1]
			from.y = flight.route.terrain.height_at(from.x, from.z) + UNDER_OVER + CropDuster.GEAR_HEIGHT
			main.world.warm_up(from)
			_crash = ""
			_said_under = false
			plane.place_in_air(from, _under[2] - _under[1], FlightBot.CRUISE)
			plane.spray = false
			_bot.fly_line(_under[1], _under[2], UNDER_OVER)
			plane.driver = _bot
			_hold(15.0, func() -> bool: return _crash != "" or _bot.phase == "lined"),
		func():
			var plane := flight.plane
			var i: int = _under[0]
			_expect(_crash == "" and _bot.phase == "lined", "flown under the wires, %.0f m up: no crash (\"%s\")" % [UNDER_OVER, _crash])
			_expect(flight.order.under.has(i) and _said_under, "the gauges say \"Under the wires!\", the job's bonus counts it (%d)"
				% flight.order.under.size())
			# Back, and into them: level at the wires' height, hands off.
			var wires: PowerLines = flight.airspace.wires
			var w := wires.wires_at(i, 0.5)
			var across: Vector3 = (_under[2] - _under[1]).normalized()
			var at := _span_middle(wires, i) - across * 40.0
			at.y = (w.x + w.y) / 2.0
			main.world.warm_up(at)
			plane.driver = null
			plane.pitch_in = 0.0
			plane.roll_in = 0.0
			plane.throttle_in = 0.0
			_crash = ""
			plane.place_in_air(at, across, FlightBot.CRUISE)
			_hold(5.0, func() -> bool: return _crash != ""),
		func():
			_expect(_crash == "Flew into the wires", "flown into them at their height: \"%s\"" % _crash)
			_hold(Flight.RESET_AFTER + 1.0),
		func():
			var plane := flight.plane
			_expect(plane.wrecked == "" and plane.on_ground and plane.global_position.distance_to(flight.start_spot().origin) < 3.0,
				"back on the strip")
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
			_expect(main.livestock.flying == null, "the herds and the flock back with the car")
			_expect(main.menus.driving.pause.items[_line("restart")].text == "Restart the run", "the pause menu's the driving game's again")
			hub.accept()
			var title: Menu = main.menus.duster_title
			title.open(QaMenus._line(title, "today"))
			title.accept()
			_hold(1.0),
		func():
			var today := Challenge.today()
			var order := flight.order
			var todays := WorkOrder.pick(flight.route, flight.fields, flight.airpark, Flight.daily_job(today))
			_expect(flight.active and flight.daily == today and order != null and order.title == todays.title and order.rect == todays.rect,
				"Crop dusting again, today's job: %s" % (order.title if order != null else "none"))
			_expect(flight.hud._job.text.begins_with("Today's job, "), "the gauges say it's today's")
			# Done (the field filled in, not flown: the free job's passes did that), stopped on the strip.
			order.wet = order.cols * order.rows
			order.on_field = 1.0
			_hold(2.0, func() -> bool: return flight.paid),
		func():
			var card: Menu = main.menus.job_card
			_expect(flight.paid and card.visible and card._title.text == "TODAY'S JOB DONE" and card.items[_card_line("next")].text == "Free jobs",
				"today's job paid: its card, and Free jobs next")
			card.open(_card_line("next"))
			card.accept()
			_hold(1.0),
		func():
			var order := flight.order
			_expect(flight.active and flight.daily == "" and order != null and not flight.paid and not flight.hud._job.text.begins_with("Today's"),
				"Free jobs: %s" % (order.title if order != null else "none"))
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
	if _bot != null and flight.plane.driver == _bot and _pass < 0:
		_flown += delta
	_drive_passes()
	if flight.hud.warning != "":
		_warned = flight.hud.warning
	if flight.hud._message.visible and flight.hud._message.text == "Under the wires!":
		_said_under = true


## Where the job card's line `id` is.
func _card_line(id: String) -> int:
	return QaMenus._line(main.menus.job_card, id)


## The strung span of the power line nearest the strip with open ground across it (no trees,
## buildings or the hangar near the line): [its index, from, to], from UNDER_LEAD m short of
## its middle across it at a right angle to UNDER_PAST m past it (y 0); [] if there's none.
func _span_to_fly_under() -> Array:
	var flight: Flight = main.flight
	var wires: PowerLines = flight.airspace.wires
	if wires == null:
		return []
	var strip: Vector3 = (flight.airpark.a + flight.airpark.b) / 2.0
	strip.y = 0.0
	var spans := []
	for i in wires.poles.size() - 1:
		if wires.strung(i):
			spans.append(i)
	spans.sort_custom(func(i: int, j: int) -> bool:
		return _span_middle(wires, i).distance_to(strip) < _span_middle(wires, j).distance_to(strip))
	for i: int in spans.slice(0, 60):
		var m := _span_middle(wires, i)
		var along := wires.poles[i + 1].origin - wires.poles[i].origin
		var across := Vector3(-along.z, 0.0, along.x).normalized()
		for side: float in [1.0, -1.0]:
			var from := m - across * side * UNDER_LEAD
			var to := m + across * side * UNDER_PAST
			if _open_ground(from, to):
				return [i, from, to]
	return []


## Span `i`'s middle, on the ground (y 0).
func _span_middle(wires: PowerLines, i: int) -> Vector3:
	var m := (wires.poles[i].origin + wires.poles[i + 1].origin) / 2.0
	return Vector3(m.x, 0.0, m.z)


## Nothing to fly into low from `from` to `to`: no tree's crown within a wing (and a bit) of
## the line, no farmyard, clear of the hangar, on the map all the way.
func _open_ground(from: Vector3, to: Vector3) -> bool:
	var flight: Flight = main.flight
	var route := flight.route
	var trees := route.trees
	var hangar: Rect2 = flight.airpark.hangar.grow(60.0)
	var steps := ceili(from.distance_to(to) / 4.0)
	for n in steps + 1:
		var p := from.lerp(to, float(n) / steps)
		if is_nan(route.terrain.height_at(p.x, p.z)) or hangar.has_point(Vector2(p.x, p.z)):
			return false
		if route.terrain.yard_distance_smooth(p.x, p.z) < 30.0:
			return false
		for k: int in route.trees_near(p.x, p.z):
			var d := Vector2(p.x - trees[k * 5], p.z - trees[k * 5 + 1]).length()
			if d < Scenery.crown_radius(trees, k) + CropDuster.WINGSPAN / 2.0 + 4.0:
				return false
	return true


## The passes over `order`'s field: north and south (its long way), PASS_GAP apart, each from
## LEAD_IN short of it to just past it; laid upwind by the drift from SPRAY_OVER, as a pilot
## would, so the spray lands on the field.
func _plan_passes(order: WorkOrder) -> void:
	_passes.clear()
	var r := order.rect
	r.position.x -= order.drift(SPRAY_OVER).x
	var x := r.position.x + PASS_GAP / 2.0
	var south := true
	while x < r.end.x + PASS_GAP / 2.0 - 2.0:
		var x_ := minf(x, r.end.x - PASS_GAP / 2.0)
		var north_end := Vector3(x_, 0.0, r.position.y)
		var south_end := Vector3(x_, 0.0, r.end.y)
		if south:
			_passes.append([north_end + Vector3(0, 0, -LEAD_IN), south_end + Vector3(0, 0, 10.0)])
		else:
			_passes.append([south_end + Vector3(0, 0, LEAD_IN), north_end + Vector3(0, 0, -10.0)])
		south = not south
		x += PASS_GAP


## Onto pass `_pass`, at its start (or LEAD_IN short of where it ran dry), low and level.
func _fly_pass() -> void:
	var flight: Flight = main.flight
	var plane := flight.plane
	var from: Vector3 = _passes[_pass][0]
	var to: Vector3 = _passes[_pass][1]
	var along := (to - from).normalized()
	var start := from
	if _resume > -INF:
		start = from + along * maxf(_resume - LEAD_IN, 0.0)
	var over := flight.order.top + SPRAY_OVER
	start.y = flight.route.terrain.height_at(start.x, start.z) + over + CropDuster.GEAR_HEIGHT
	main.world.warm_up(start)
	plane.place_in_air(start, along, FlightBot.CRUISE)
	plane.hopper = _hopper_left
	plane.spray = false
	_bot.fly_line(from, to, over)
	plane.driver = _bot


## The passes, flown a tick at a time: the spray on over the field, a landing to reload when the
## hopper runs dry, and on to the next pass at the end of one.
func _drive_passes() -> void:
	if _pass < 0 or _passes_done:
		return
	var flight: Flight = main.flight
	var plane := flight.plane
	if flight._since_crash >= 0.0:
		_passes_done = true
		return
	if _reloading:
		if plane.hopper >= 1.0:
			_reloading = false
			_hopper_left = 1.0
			_fly_pass()
		return
	var p := plane.global_position
	var from: Vector3 = _passes[_pass][0]
	var to: Vector3 = _passes[_pass][1]
	var along := (to - from).normalized()
	var done_along := (Vector3(p.x, 0.0, p.z) - from).dot(along)
	var lands := Vector2(p.x, p.z) + flight.order.drift(plane.height() + Flight.BOOM_UP - flight.order.top)
	plane.spray = flight.order.rect.has_point(lands) and done_along >= _resume  # (on where it'll land)
	_hopper_left = plane.hopper
	if plane.hopper <= 0.0:
		# Dry: down on the strip (stopped, empty) for the tender, then back where it ran dry.
		_reloads += 1
		_reloading = true
		_resume = done_along - 2.0
		plane.spray = false
		plane.driver = null
		plane.pitch_in = 0.0
		plane.roll_in = 0.0
		plane.throttle_in = 0.0
		var at := flight.start_spot()
		plane.place_on_ground(at.origin + Vector3.UP * 2.0, -at.basis.z)
		plane.hopper = 0.0
		return
	if _bot.phase == "line" and done_along > LEAD_IN and done_along < (to - from).length() - LEAD_IN:
		# The crab (the nose off the way it's going), against the wind's across the pass.
		var nose := -plane.global_basis.z
		var crab := wrapf(atan2(nose.x, -nose.z) - atan2(plane.velocity.x, -plane.velocity.z), -PI, PI)
		var want := -asin(clampf(plane.wind.dot(Vector3(-along.z, 0.0, along.x)) / plane.airspeed(), -1.0, 1.0))
		_crab += Vector3(absf(crab - want), absf(want), 1.0)
		_widest = maxf(_widest, absf((Vector3(p.x, 0.0, p.z) - Vector3(from.x, 0.0, from.z)).dot(Vector3(-along.z, 0.0, along.x))))
	if _bot.phase == "lined":
		_pass += 1
		_resume = -INF
		if _pass >= _passes.size():
			_passes_done = true
			plane.spray = false
			return
		_fly_pass()


## Every label's text in a menu (its body included), one string.
func _texts(node: Node) -> String:
	var out := ""
	for child in node.get_children():
		if child is Label:
			out += (child as Label).text + "\n"
		out += _texts(child)
	return out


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
