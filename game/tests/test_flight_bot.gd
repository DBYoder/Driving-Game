extends "res://tests/test_case.gd"
## The QA walk's pilot (FlightBot): off the strip one way, round, and back down onto it the
## other, over flat ground (docs/BACKLOG.md A10).

const DT := 1.0 / 60.0
const START := Vector3(0.0, 0.0, 0.0)
const FAR := Vector3(0.0, 0.0, -520.0)


func test_round_the_circuit_and_down() -> void:
	var plane := CropDuster.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(plane)
	plane.ground_height = func(_p: Vector3) -> float: return 0.0
	plane.collide = false
	plane.place_on_ground(START + Vector3.FORWARD * 15.0, Vector3.FORWARD)
	var bot := FlightBot.new(START, FAR)
	plane.driver = bot
	var t := 0.0
	var trace := []
	var last := ""
	while t < 420.0 and bot.phase != "stopped" and plane.wrecked == "":
		plane.step(DT)
		t += DT
		if bot.phase != last or fmod(t, 10.0) < DT:
			trace.append("%.0fs %s leg %d: (%.0f, %.0f) %.0f m up, %.0f mph, bank %.0f°" % [t, bot.phase, bot.leg,
				plane.global_position.x, plane.global_position.z, plane.height(), plane.speed() * Hud.MPH, rad_to_deg(plane.bank())])
			last = bot.phase
	var flown := "\n            ".join(trace)
	check(plane.wrecked == "", "no crash (%s)\n            %s" % [plane.wrecked, flown])
	check(bot.seen == ["takeoff", "climb", "circuit", "final", "flare", "rollout", "stopped"], "took off, flew the circuit, landed: %s" % [bot.seen])
	check(bot.top_height > 80.0 and bot.top_height < 130.0, "the circuit about 330 ft up (%.0f m)" % bot.top_height)
	var p := plane.global_position
	check(absf(p.x) < 10.0 and p.z < 0.0 and p.z > FAR.z, "stopped on the strip (%.1f, %.1f)" % [p.x, p.z])
	check(plane.velocity.length() < 0.5 and (-plane.global_basis.z).z > 0.95, "landed back the other way")
	check(plane.hopper < 0.5, "and sprayed most of the load out on the way round (%.0f%% left)" % (plane.hopper * 100.0))
	check(t < 360.0, "in %.0f s" % t)
	plane.free()


## A spraying pass (fly_line, the QA walk's): low and straight over rolling ground, on the line.
func test_a_low_pass() -> void:
	var plane := CropDuster.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(plane)
	var ground := func(p: Vector3) -> float: return 3.0 * sin(p.z / 120.0)
	plane.ground_height = ground
	plane.collide = false
	var bot := FlightBot.new(START, FAR)
	var from := Vector3(10.0, 0.0, 0.0)
	var to := Vector3(10.0, 0.0, -600.0)
	plane.place_in_air(Vector3(4.0, ground.call(from) + 4.0 + CropDuster.GEAR_HEIGHT, 0.0), Vector3.FORWARD, FlightBot.CRUISE)
	bot.fly_line(from, to, 4.0)
	plane.driver = bot
	var t := 0.0
	var lowest := INF
	var highest := 0.0
	var widest := 0.0
	while bot.phase == "line" and t < 30.0 and plane.wrecked == "":
		plane.step(DT)
		t += DT
		if plane.global_position.z < -150.0:  # (settled on the line)
			lowest = minf(lowest, plane.height())
			highest = maxf(highest, plane.height())
			widest = maxf(widest, absf(plane.global_position.x - 10.0))
	check(plane.wrecked == "" and bot.phase == "lined", "flew the pass to its end (%s, %s)" % [plane.wrecked, bot.phase])
	check(lowest > 2.0 and highest < 7.0, "low over the ground, up and down with it: %.1f to %.1f m" % [lowest, highest])
	check(widest < 2.0, "on the line (%.1f m off at most)" % widest)
	plane.free()
