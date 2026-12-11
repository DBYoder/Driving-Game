extends "res://tests/test_case.gd"
## The drone's Route and A-B operations (scripts/drone/drone_route.gd, BACKLOG A23): the modes
## on the controller, the route planned and flown by itself with the stops at the truck, a
## stick stopping it at its breakpoint and go sending it back there, a crash's breakpoint, and
## A-B's passes from the line you mark.

const TICK := 1.0 / 60.0

var hw22 := RouteData.load_from(Routes.dir("highway22"))


func _flight() -> Array:
	var landmarks := Landmarks.new()
	landmarks.setup(hw22)
	var flight := DroneFlight.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(flight)
	flight.setup(hw22, landmarks.airpark)
	flight.day = "2026-07-13"
	flight.begin()
	flight.pilot = DronePilot.new()
	flight.drone.driver = flight.pilot
	_run(flight, TICK)  # (the pilot's given the job's route)
	return [landmarks, flight]


func _done(made: Array) -> void:
	Input.action_release("drone_forward")
	(made[1] as Node).free()
	(made[0] as Node).free()


## `seconds` of the job, a tick at a time (the drone, then the job).
func _run(flight: DroneFlight, seconds: float) -> void:
	for i in maxi(roundi(seconds / TICK), 1):
		flight.drone.step(TICK)
		flight._physics_process(TICK)


## The pilot presses `action` (T or B: drone_go; V or X: drone_mode) for a tick, and lets go.
func _press(flight: DroneFlight, action: String) -> void:
	Input.action_press(action)
	_run(flight, TICK)
	Input.action_release(action)
	_run(flight, TICK)


## Ticks till `done` says, or `limit` s; the seconds it took.
func _until(flight: DroneFlight, done: Callable, limit: float) -> float:
	var t := 0.0
	while not done.call() and t < limit:
		_run(flight, TICK)
		t += TICK
	return t


## Hovering at `p` (x/z), HOLD over what's under it, facing `facing`.
func _hover_at(flight: DroneFlight, p: Vector2, facing := Vector3.FORWARD) -> void:
	var at := Vector3(p.x, 0.0, p.y)
	at.y = flight.drone.surface(at) + SprayDrone.LEGS + SprayDrone.HOLD
	flight.drone.place_in_air(at, facing)
	_run(flight, 0.5)


func test_the_modes() -> void:
	var made := _flight()
	var flight: DroneFlight = made[1]
	var drone := flight.drone
	var keys := InputMap.action_get_events("drone_go")
	check(keys.any(func(e: InputEvent): return e is InputEventKey and (e as InputEventKey).physical_keycode == KEY_T)
		and keys.any(func(e: InputEvent): return e is InputEventJoypadButton and (e as InputEventJoypadButton).button_index == JOY_BUTTON_B),
		"go is T, or B on a pad")
	check(drone.mode == "M+", "M+ to start")
	var seen := []
	for i in 4:
		_press(flight, "drone_mode")
		seen.append(drone.mode)
	check(seen == ["Manual", "Route", "A-B", "M+"], "V or X steps through them: %s" % [seen])
	_press(flight, "drone_go")
	check(flight.hud._note == "Go (T or B) flies Route or A-B: V or X for the mode" and not flight.ops.running, "go in M+: %s" % flight.hud._note)
	check(flight.hud._keys().contains("T or B: go, stop (Route, A-B)") and flight.hud._keys().contains("V or X: the mode (M+, Manual, Route, A-B)"),
		"the keys say so")
	_done(made)


func test_the_route_flies_it() -> void:
	var made := _flight()
	var flight: DroneFlight = made[1]
	var drone := flight.drone
	var order := flight.order
	var ops := flight.ops
	drone.mode = "Route"
	flight.hud._show_job()
	check(flight.hud._job.text.ends_with("Route: the field's planned on the map. Go (T or B) to fly it"), flight.hud._job.text)
	_press(flight, "drone_go")
	var across := minf(order.rect.size.x, order.rect.size.y)
	check(ops.running and ops.kind == "Route" and ops.bot.passes.size() == ceili(across / order.swath),
		"go: it takes off and flies the route, %d passes" % ops.bot.passes.size())
	_run(flight, 20.0)
	flight.hud._show_job()
	check(not drone.on_ground and flight.hud._job.text.contains("Flying the route: pass 1 of %d" % ops.bot.passes.size()), flight.hud._job.text)
	# On, with a go at the truck each time it's full again.
	var stops := 0
	var t := 20.0
	var limit := order.par() * 1.6 + 60.0
	while not flight.paid and t < limit:
		_run(flight, TICK)
		t += TICK
		if not ops.running and flight.on_pad() and drone.tank >= 1.0 and drone.battery >= 1.0 and not order.done():
			stops += 1
			flight.hud._show_job()
			check(stops > 1 or flight.hud._job.text.ends_with("next. Go (T or B) to fly on"), flight.hud._job.text)
			_press(flight, "drone_go")
	_run(flight, TICK)
	check(flight.paid and order.coverage() >= WorkOrder.DONE_AT, "flown and landed: %d%% wet in %s (par %s)" % [
		floori(order.coverage() * 100.0), WorkOrder.clock(t), WorkOrder.clock(order.par())])
	check(stops >= 1, "back to the truck %d time(s), waiting there for go" % stops)
	check(t < order.par() * 1.25 and order.drift_share() < 0.08 and order.twice_share() < 0.35,
		"about its par, %d%% drifted, %d%% twice" % [roundi(order.drift_share() * 100.0), roundi(order.twice_share() * 100.0)])
	flight.hud._show_job()
	check(ops.status(drone, "Route") == "The route's flown", ops.status(drone, "Route"))
	_done(made)


func test_a_stick_stops_it() -> void:
	var made := _flight()
	var flight: DroneFlight = made[1]
	var drone := flight.drone
	var order := flight.order
	var ops := flight.ops
	drone.mode = "Route"
	_press(flight, "drone_go")
	_until(flight, func() -> bool: return ops.bot.state == "pass" and order.wet > 40, 120.0)
	check(ops.bot.state == "pass", "spraying its first pass")
	var at := Vector2(drone.global_position.x, drone.global_position.z)
	Input.action_press("drone_forward")
	_run(flight, TICK)
	check(not ops.running and ops.bot.resume.distance_to(at) < 0.5 and not drone.spray, "a touch of the stick: stopped, its breakpoint kept")
	check(flight.hud._note == "Stopped: it hovers there, its breakpoint kept", flight.hud._note)
	_run(flight, 2.0)
	Input.action_release("drone_forward")
	_run(flight, 3.0)
	var off := Vector2(drone.global_position.x, drone.global_position.z).distance_to(at)
	check(off > 5.0 and drone.speed() < 0.2, "flown off by hand %.0f m, and let go it hovers" % off)
	flight.hud._show_job()
	check(ops.status(drone, "Route") == "Stopped at its breakpoint: go (T or B) to fly back to it and on", ops.status(drone, "Route"))
	var wet := order.wet
	_press(flight, "drone_go")
	_until(flight, func() -> bool: return ops.bot.state == "pass", 30.0)
	var back := Vector2(drone.global_position.x, drone.global_position.z).distance_to(at)
	check(ops.running and back < 1.0, "go: back to its breakpoint (%.1f m off it) and on" % back)
	_run(flight, 6.0)
	check(order.wet > wet + 20, "spraying again (%d squares more)" % (order.wet - wet))
	# Go while it flies stops it too; a crash keeps where it crashed.
	_press(flight, "drone_go")
	check(not ops.running and flight.hud._note.begins_with("Stopped"), "go stops it")
	_press(flight, "drone_go")
	_until(flight, func() -> bool: return ops.bot.state == "pass", 30.0)
	_run(flight, 2.0)
	var crashed_at := Vector2(drone.global_position.x, drone.global_position.z)
	drone.crash("Flew into a tree")
	_run(flight, DroneFlight.RESET_AFTER + 0.5)
	check(flight.on_pad() and drone.mode == "Route" and not ops.running and ops.bot.resume.distance_to(crashed_at) < 1.0,
		"a crash: a new drone on the pad, still in Route, the crash its breakpoint")
	_done(made)


func test_a_b() -> void:
	var made := _flight()
	var flight: DroneFlight = made[1]
	var drone := flight.drone
	var order := flight.order
	var ops := flight.ops
	var r := order.rect
	var long_x := r.size.x >= r.size.y
	# The line: along the strip's long side, half a swath in from its edge, end to end.
	var a := r.position + (Vector2(2.0, SprayDrone.SWATH / 2.0) if long_x else Vector2(SprayDrone.SWATH / 2.0, 2.0))
	var b := a + (Vector2(r.size.x - 4.0, 0.0) if long_x else Vector2(0.0, r.size.y - 4.0))
	drone.mode = "A-B"
	flight.hud._show_job()
	check(flight.hud._job.text.ends_with("A-B: hover at one end of a pass, then go (T or B) to mark A"), flight.hud._job.text)
	_press(flight, "drone_go")
	check(ops.a == Vector2.INF and flight.hud._note == "Hover at one end of a pass to mark A", "on the pad: no A (%s)" % flight.hud._note)
	_hover_at(flight, a)
	_press(flight, "drone_go")
	check(ops.a.distance_to(a) < 0.5 and flight.hud._note.begins_with("A marked"), "A marked: %s" % flight.hud._note)
	_press(flight, "drone_go")
	check(ops.b == Vector2.INF and flight.hud._note == "B's too near A: fly on down the pass", flight.hud._note)
	_hover_at(flight, b)
	_press(flight, "drone_go")
	check(ops.b.distance_to(b) < 0.5 and flight.hud._note.begins_with("B marked: go (T or B) to fly the passes"), flight.hud._note)
	_press(flight, "drone_go")
	var across := minf(r.size.x, r.size.y)
	check(ops.running and ops.kind == "A-B" and absi(ops.bot.passes.size() - floori(across / order.swath)) <= 1,
		"go: the passes parallel to it, across the strip (%d)" % ops.bot.passes.size())
	var first: Array = ops.bot.passes[0]
	check(((first[0] as Vector2) - b).length() < order.swath + 0.5 and absf(((first[1] as Vector2) - (first[0] as Vector2)).length() - a.distance_to(b)) < 0.01,
		"the first from B a swath over, back toward A, as long as A-B")
	var toward := (r.get_center() - (a + b) / 2.0).normalized()
	check(((first[0] as Vector2) - b).normalized().dot(toward) > 0.9, "toward the field")
	var nose := ops.bot.nose
	var worst := 0.0
	var t := 0.0
	while t < 90.0:
		_run(flight, TICK)
		t += TICK
		if t > 10.0:
			worst = maxf(worst, absf(wrapf(drone.heading - nose, -PI, PI)))
	check(worst < 0.1, "its nose from A to B the whole way (%.2f rad off at most)" % worst)
	check(ops.bot.at_pass >= 2 and order.wet > 200, "pass after pass: %d flown, %d squares wet" % [ops.bot.at_pass, order.wet])
	# A line off the field, the passes going away from it: they'd miss it.
	ops.pause(drone)
	ops.kind = ""
	ops.a = r.position - (Vector2(0.0, 60.0) if long_x else Vector2(60.0, 0.0))
	ops.b = ops.a + (Vector2(80.0, 0.0) if long_x else Vector2(0.0, 80.0))
	var along := (ops.b - ops.a).normalized()
	ops.side = -1 if (r.get_center() - (ops.a + ops.b) / 2.0).dot(Vector2(-along.y, along.x)) > 0.0 else 1
	var said := ops.go(drone, "A-B")
	check(said == "Those passes miss the field: mark A again" and ops.a == Vector2.INF and not ops.running, said)
	_done(made)
