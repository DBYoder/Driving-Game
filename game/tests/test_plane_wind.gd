extends "res://tests/test_case.gd"
## The crop duster in the wind (docs/BACKLOG.md A16): it flies in the air, so the wind carries
## it; a line across the wind is flown crabbed into it (FlightBot), a headwind gets it off the
## ground sooner, and the circuit's flown and landed in a crosswind.

const DT := 1.0 / 60.0
const START := Vector3(0.0, 0.0, 0.0)
const FAR := Vector3(0.0, 0.0, -520.0)
const EAST := Vector3(5.0, 0.0, 0.0)  ## a west wind, 11 mph (blowing east, across a north line)


func _plane(wind := Vector3.ZERO) -> CropDuster:
	var plane := CropDuster.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(plane)
	plane.ground_height = func(_p: Vector3) -> float: return 0.0
	plane.collide = false
	plane.wind = wind
	return plane


## The nose's angle off the way it's going over the ground, flat (rad, + to the right).
func _crab(plane: CropDuster) -> float:
	var nose := -plane.global_basis.z
	var track := plane.velocity
	return atan2(nose.x, -nose.z) - atan2(track.x, -track.z)


func test_carried_by_the_wind() -> void:
	var calm := _plane()
	var windy := _plane(EAST)
	for p: CropDuster in [calm, windy]:
		p.place_in_air(Vector3(0, 60, 0), Vector3.FORWARD, 45.0)
	check(windy.airspeed() == calm.airspeed() and windy.speed() > calm.speed(), "placed at the same airspeed, moving with the air")
	for i in 600:
		calm.step(DT)
		windy.step(DT)
	var drift := windy.global_position.x - calm.global_position.x
	check_near(drift, EAST.x * 10.0, 5.0, "hands off for 10 s, carried %.0f m downwind" % drift)
	check_near(windy.airspeed(), calm.airspeed(), 0.5, "at the same airspeed")
	check_near(windy.global_position.z, calm.global_position.z, 5.0, "as far along")
	check_near(windy.global_position.y, calm.global_position.y, 2.0, "as high")
	check((-windy.global_basis.z).dot(Vector3.FORWARD) > 0.999, "its nose still north: it doesn't turn into the wind by itself")
	var still := _plane(EAST)
	still.place_on_ground(Vector3.ZERO, Vector3.FORWARD)
	for i in 300:
		still.step(DT)
	var moved := Vector2(still.global_position.x, still.global_position.z).length()
	check(moved < 0.05 and still.on_ground, "stopped on the ground, the brakes hold it (%.2f m)" % moved)
	for p: CropDuster in [calm, windy, still]:
		p.free()


func test_crabbing_down_a_line() -> void:
	var plane := _plane(EAST)
	var bot := FlightBot.new(START, FAR)
	var from := Vector3(10.0, 0.0, 0.0)
	var to := Vector3(10.0, 0.0, -1500.0)
	plane.place_in_air(Vector3(10.0, 4.0 + CropDuster.GEAR_HEIGHT, 0.0), Vector3.FORWARD, FlightBot.CRUISE)
	bot.fly_line(from, to, 4.0)
	plane.driver = bot
	var widest := 0.0
	var crab := 0.0
	var n := 0
	var t := 0.0
	while bot.phase == "line" and t < 40.0 and plane.wrecked == "":
		plane.step(DT)
		t += DT
		if plane.global_position.z < -300.0:  # (settled on the line)
			widest = maxf(widest, absf(plane.global_position.x - 10.0))
			crab += _crab(plane)
			n += 1
	check(plane.wrecked == "" and bot.phase == "lined", "down the line (%s)" % plane.wrecked)
	check(widest < 3.0, "on the line in the crosswind: never more than %.1f m off" % widest)
	var want := -asin(EAST.x / FlightBot.CRUISE)
	check_near(crab / n, want, deg_to_rad(1.5), "the nose crabbed %.1f° into the wind (%.1f° wanted)" % [rad_to_deg(crab / n), rad_to_deg(want)])
	plane.free()


## Off the ground: how far it rolled, into a wind of `wind` (null: none).
func _roll_to_lift_off(wind: Vector3) -> float:
	var plane := _plane(wind)
	plane.place_on_ground(START + Vector3.FORWARD * 15.0, Vector3.FORWARD)
	var bot := FlightBot.new(START, FAR)
	plane.driver = bot
	var t := 0.0
	while plane.on_ground and t < 60.0:
		plane.step(DT)
		t += DT
	var rolled := -(plane.global_position.z + 15.0)
	plane.free()
	return rolled


func test_off_the_ground_sooner_into_the_wind() -> void:
	var calm := _roll_to_lift_off(Vector3.ZERO)
	var into := _roll_to_lift_off(Vector3(0.0, 0.0, 5.0))  # (a north wind, down the strip at it)
	check(into < calm * 0.8, "into an 11 mph wind it's off in %.0f m, against %.0f m in a calm" % [into, calm])


func test_round_the_circuit_in_a_crosswind() -> void:
	var plane := _plane(Vector3(3.0, 0.0, -2.0))  # (a south-west wind, 8 mph, the QA walk's kind)
	plane.place_on_ground(START + Vector3.FORWARD * 15.0, Vector3.FORWARD)
	var bot := FlightBot.new(START, FAR)
	plane.driver = bot
	var t := 0.0
	var crabbed := 0.0
	while t < 420.0 and bot.phase != "stopped" and plane.wrecked == "":
		plane.step(DT)
		t += DT
		if bot.phase == "final" and plane.height() < 40.0:
			crabbed = maxf(crabbed, absf(_crab(plane)))
	check(plane.wrecked == "", "no crash (%s)" % plane.wrecked)
	check(bot.seen == ["takeoff", "climb", "circuit", "final", "flare", "rollout", "stopped"], "took off, flew the circuit, landed: %s" % [bot.seen])
	var p := plane.global_position
	check(absf(p.x) < 10.0 and p.z < 0.0 and p.z > FAR.z, "stopped on the strip (%.1f, %.1f)" % [p.x, p.z])
	check(crabbed > deg_to_rad(2.0), "crabbed on final (%.1f°)" % rad_to_deg(crabbed))
	plane.free()
