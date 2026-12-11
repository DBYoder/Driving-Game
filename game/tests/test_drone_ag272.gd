extends "res://tests/test_case.gd"
## The US-made big drone (docs/BACKLOG.md A25, DRONE_PLAN.md step 6): the Hylio AG-272 by its
## spec sheet and look, its kit's batteries and chargers on the truck, whole fields flown by
## it, the hangar's line, which drone flies which job, and it over your own pastures.

const TICK := 1.0 / 60.0
const DIR := "user://test_drone_ag272"

var hw22 := RouteData.load_from(Routes.dir("highway22"))


func _airpark() -> Dictionary:
	var h := hw22.terrain.height_at(3164.0, -1820.0)
	return {"a": Vector3(3164.0, h, -2080.0), "b": Vector3(3164.0, h, -1560.0)}


func _flight(model: String) -> Array:
	var landmarks := Landmarks.new()
	landmarks.setup(hw22)
	var flight := DroneFlight.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(flight)
	flight.setup(hw22, landmarks.airpark)
	flight.day = "2026-07-13"
	flight.kind = "field"
	flight.model = model
	flight.begin()
	flight.pilot = DronePilot.new()
	flight.drone.driver = flight.pilot
	_run(flight, TICK)
	return [landmarks, flight]


func _done(made: Array) -> void:
	(made[1] as Node).free()
	(made[0] as Node).free()


func _run(flight: DroneFlight, seconds: float) -> void:
	for i in maxi(roundi(seconds / TICK), 1):
		flight.drone.step(TICK)
		flight._physics_process(TICK)


func _press(flight: DroneFlight, action: String) -> void:
	Input.action_press(action)
	_run(flight, TICK)
	Input.action_release(action)
	_run(flight, TICK)


func test_the_ag272() -> void:
	var ag := SprayDrone.new()
	ag.set_model("ag272")
	check(ag.model == "ag272" and ag.mass() == 148.0 and ag.swath == 12.2 and ag.fill == 170.0,
		"the AG-272: 148 kg with a full 18 gal tank (53 kg, its two 13.5 kg batteries, 68 L), a 40 ft swath")
	check(ag.mass() < 181.0, "under Hylio's 181 kg most at takeoff")
	check_near(ag.tank_area / WorkOrder.ACRE, 8.97, 0.02, "a tank does 9 acres at 2 gallons an acre (the T50's 5.3)")
	ag.motors = true
	ag.on_ground = false
	var full := ag.seconds_left() / (1.0 - SprayDrone.CRITICAL)
	ag.tank = 0.0
	var empty := ag.seconds_left() / (1.0 - SprayDrone.CRITICAL)
	check(absf(full - 480.0) < 1.0 and empty > 1100.0 and empty < 1300.0,
		"its batteries hover %.1f min full, %.1f empty (Hylio's about 8, about 20 empty)" % [full / 60.0, empty / 60.0])
	# Its look: eight arms round it, a rotor on each, 120 in across.
	var root := (Engine.get_main_loop() as SceneTree).root
	root.add_child(ag)
	check(ag._rotors.size() == 8 and ag._mist.size() == 8, "eight rotors, a nozzle's spray under each (%d, %d)" % [ag._rotors.size(), ag._mist.size()])
	var tip := 0.0
	var heights := {}
	for r: Node3D in ag._rotors:
		tip = maxf(tip, Vector2(r.position.x, r.position.z).length() + ag.rotor)
		heights[snappedf(r.position.y, 0.01)] = true
	check(absf(tip * 2.0 - 3.05) < 0.05 and heights.size() == 1, "its rotors' tips %.2f m across, all at one height (not stacked)" % (tip * 2.0))
	var gap := INF
	for i in 8:
		var a: Node3D = ag._rotors[i]
		var b: Node3D = ag._rotors[(i + 1) % 8]
		gap = minf(gap, a.position.distance_to(b.position) - 2.0 * ag.rotor)
	check(gap > 0.0, "its rotors clear each other (%.2f m)" % gap)
	ag.set_model("t25")
	ag.tank = 1.0
	check(ag._rotors.size() == 4 and ag.mass() == SprayDrone.EMPTY_KG + SprayDrone.TANK_KG, "made a T25 again")
	ag.free()


func test_its_batteries() -> void:
	var truck := DroneTruck.new()
	truck.fresh("ag272")
	check(truck.spares == [1.0, 1.0, 1.0] and truck.charge_time == 1800.0 and truck.chargers == 4,
		"four pairs (three on the truck), four chargers, half an hour a pair")
	truck.spares = [0.3, 0.3, 0.6]
	truck.charge(360.0)
	check(is_equal_approx(truck.spares[0], 0.5) and is_equal_approx(truck.spares[1], 0.5) and is_equal_approx(truck.spares[2], 0.8),
		"all three charging at once: %s" % [truck.spares])
	truck.fresh("t50")
	truck.spares = [0.3, 0.6]
	truck.charge(DroneTruck.CHARGE * 0.2)
	check(truck.spares[0] == 0.3 and is_equal_approx(truck.spares[1], 0.8) and truck.chargers == 1,
		"the T50's one charger: one at a time, as it was: %s" % [truck.spares])
	truck.free()


func test_whole_fields_with_it() -> void:
	var fields := Fields.new(hw22)
	var o: WorkOrder = DroneJob.pick_field(hw22, fields, _airpark(), 2, "ag272").order
	var t50: WorkOrder = DroneJob.pick_field(hw22, fields, _airpark(), 2).order
	check(o.title == t50.title and o.drone == "ag272" and o.swath == 12.2 and o.crash_cost == 9500.0, "the same field, flown by the AG-272")
	var minutes := o.par() / 60.0
	check(minutes > 12.0 and minutes < 25.0 and o.par() < t50.par() * 0.75,
		"its par: %.1f minutes against the T50's %.1f" % [minutes, t50.par() / 60.0])


func test_a_whole_field_flown() -> void:
	var made := _flight("ag272")
	var flight: DroneFlight = made[1]
	var drone := flight.drone
	var order := flight.order
	check(order != null and order.drone == "ag272" and drone.model == "ag272" and drone._rotors.size() == 8, "the AG-272 at the truck")
	flight.hud._process(0.1)
	check(flight.hud._readout.text.contains("AG-272    M+") and flight.hud._readout.text.ends_with("SPARES 100% 100% 100%"),
		flight.hud._readout.text)
	# All of it by its route, to the end, with a go at the truck each time it's full again.
	drone.mode = "Route"
	_press(flight, "drone_go")
	var stops := 0
	var t := 0.0
	var limit := order.par() * 1.6 + 60.0
	while not flight.paid and drone.wrecked == "" and t < limit:
		_run(flight, TICK * 6.0)
		t += TICK * 6.0
		if not flight.ops.running and flight.on_pad() and drone.tank >= 1.0 and drone.battery >= 1.0 and not order.done():
			stops += 1
			_press(flight, "drone_go")
	_run(flight, TICK)
	print("    (the whole field by the AG-272: %s, par %s, %d stops at the truck)" % [WorkOrder.clock(t), WorkOrder.clock(order.par()), stops])
	check(drone.wrecked == "", "no crash: %s" % drone.wrecked)
	check(flight.paid and order.coverage() >= WorkOrder.DONE_AT and stops >= 1,
		"flown and landed: %d%% wet in %s, %d stop(s) at the truck" % [floori(order.coverage() * 100.0), WorkOrder.clock(t), stops])
	check(t < order.par() * 1.25 and order.drift_share() < 0.08, "about its par (%s), %d%% drifted" % [WorkOrder.clock(order.par()),
		roundi(order.drift_share() * 100.0)])
	_done(made)


func test_the_hangar_and_which_flies() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)  # (its own folder: the farm's save goes beside the records)
	var records := DIR.path_join("records.cfg")
	FarmSave.erase(FarmSave.path_for(records))
	DirAccess.remove_absolute(records)
	var menus := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menus)
	menus.setup(records)
	var fm := menus.farm_game
	var hg := menus.hangar_game
	fm.farm = Farm.start("2026-12-10", fm.market, 7)
	fm.farm.cash = 4000.0
	Part107.record(records, "2026-12-10")
	hg.open()
	var line := func() -> String: return String(hg.hangar.items[Menus._line(hg.hangar, "ag272")].text)
	check(line.call() == "The Hylio AG-272, an 18 gal drone built in Texas, for whole fields: $72,000 on the farm's line", line.call())
	check(hg.hangar.fits(), "the hangar fits 720 high with its eight lines (%d)" % hg.hangar._panel.get_combined_minimum_size().y)
	check(hg.buy_drone("ag272") == "Bought the Hylio AG-272 on the farm's line: fly it from Crop dusting's screen"
		and fm.farm.cash == 4000.0 - 72000.0 and Drones.owned(records) == {"ag272": true}, "bought, financed")
	hg._refresh()
	check(line.call() == "The Hylio AG-272 spray drone: yours", line.call())
	hg.hangar.back()
	var flew := []
	menus.fly_drone.connect(func(kind: String): flew.append(kind))
	var title := menus.duster_title
	title.open(Menus._line(title, "fields"))
	title.accept()
	check(flew == ["field"], "Whole fields, with it: %s" % [flew])
	# Which drone flies what.
	check(Drones.flies({"ag272": true}, "field") == "ag272" and Drones.flies({"t50": true, "ag272": true}, "field") == "ag272"
		and Drones.flies({"t50": true}, "field") == "t50", "whole fields: the AG-272 if you've one")
	check(Drones.flies({"ag272": true}, "strip") == "ag272" and Drones.flies({"t50": true, "ag272": true}, "strip") == "t50"
		and Drones.flies({"t25": true, "ag272": true}, "strip") == "t25", "the strips: the smallest you've got")
	check(Drones.flies({"t25": true, "ag272": true}, "farm") == "ag272" and Drones.flies({"t25": true, "ag272": true}, "seed") == "t25"
		and Drones.flies({"t50": true, "ag272": true}, "seed") == "t50", "your pastures sprayed by the biggest, seeded by one that spreads")
	check(not Drones.spreads({"ag272": true}, {}) and Drones.spreads({"t50": true, "ag272": true}, {}), "the AG-272 spreads no seed here")
	menus.free()
	FarmSave.erase(FarmSave.path_for(records))
	DirAccess.remove_absolute(records)


func test_your_pastures() -> void:
	var fields := Fields.new(hw22)
	var p := Pasture.new(Farm.PASTURES[0][0], Farm.PASTURES[0][1])
	p.thistles = 0.16
	var with_t50: WorkOrder = ThistleJob.make(hw22, fields, p, 0, "t50").order
	var with_ag: WorkOrder = ThistleJob.make(hw22, fields, p, 0, "ag272").order
	check(with_ag.drone == "ag272" and with_ag.swath == 12.2 and with_ag.par() < with_t50.par(),
		"the thistles with the AG-272: %s against the T50's %s" % [WorkOrder.clock(with_ag.par()), WorkOrder.clock(with_t50.par())])
