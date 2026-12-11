extends "res://tests/test_case.gd"
## The 40 L drone (docs/BACKLOG.md A24, DRONE_PLAN.md step 5): the DJI Agras T50 by its own
## figures and look, the truck's batteries charging, whole fields for it, the hangar's line and
## Crop dusting's, which drone flies which job, and the T50 over your own pastures.

const TICK := 1.0 / 60.0
const DIR := "user://test_drone_t50"

var hw22 := RouteData.load_from(Routes.dir("highway22"))


func _airpark() -> Dictionary:
	var h := hw22.terrain.height_at(3164.0, -1820.0)
	return {"a": Vector3(3164.0, h, -2080.0), "b": Vector3(3164.0, h, -1560.0)}


func _flight(kind: String) -> Array:
	var landmarks := Landmarks.new()
	landmarks.setup(hw22)
	var flight := DroneFlight.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(flight)
	flight.setup(hw22, landmarks.airpark)
	flight.day = "2026-07-13"
	flight.kind = kind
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


func test_the_t50() -> void:
	var t25 := SprayDrone.new()
	var t50 := SprayDrone.new()
	t50.set_model("t50")
	check(t50.model == "t50" and t50.mass() == 92.0 and t50.swath == 8.5 and t50.fill == 100.0,
		"the T50: 92 kg with a full 40 L tank (DJI's takeoff weight spraying), an 8.5 m swath")
	check_near(t50.tank_area / WorkOrder.ACRE, 5.28, 0.02, "a tank does 5.3 acres at 2 gallons an acre (the T25's 2.6)")
	t50.motors = true
	t50.on_ground = false
	var full := t50.seconds_left() / (1.0 - SprayDrone.CRITICAL)
	t50.tank = 0.0
	var empty := t50.seconds_left() / (1.0 - SprayDrone.CRITICAL)
	check(absf(full - 420.0) < 1.0 and empty > 900.0 and empty < 1080.0,
		"a battery hovers %.1f min full, %.1f empty (DJI's 7 and 18)" % [full / 60.0, empty / 60.0])
	t50.set_seeder(true, CloverJob.load_area("t50"))
	t50.tank = 1.0
	check(t50.mass() == 102.0 and is_equal_approx(CloverJob.load_area("t50"), 2.0 * CloverJob.LOAD_AREA),
		"its spreading system: 50 kg of seed (102 kg, DJI's 103 at the most), twice the T25's acres a load")
	# Its look: bigger, two rotors to an arm.
	var root := (Engine.get_main_loop() as SceneTree).root
	root.add_child(t25)
	root.add_child(t50)
	check(t25._rotors.size() == 4 and t50._rotors.size() == 8, "the T25's four rotors, the T50's eight (%d)" % t50._rotors.size())
	var tip := 0.0
	for r: Node3D in t50._rotors:
		tip = maxf(tip, absf(r.position.x) + t50.rotor)
	check(absf(tip * 2.0 - t50.span) < 0.05 and t50.span > t25.span, "its rotors' tips %.1f m across" % (tip * 2.0))
	t50.set_model("t25")
	check(t50._rotors.size() == 4 and t50.mass() == SprayDrone.EMPTY_KG + SprayDrone.TANK_KG and not t50.seeder, "made a T25 again")
	t25.free()
	t50.free()


func test_the_spares() -> void:
	var truck := DroneTruck.new()
	check(truck.spares == [1.0, 1.0], "two spares, charged")
	check(truck.swap(0.3) == 1.0 and truck.spares.has(0.3), "the drone's out, a full one in")
	check(truck.swap(1.0) == 1.0 and truck.spares.has(0.3), "a full one stays in")
	truck.spares = [0.3, 0.6]
	truck.charge(DroneTruck.CHARGE * 0.2)
	check(is_equal_approx(truck.spares[1], 0.8) and truck.spares[0] == 0.3, "the fullest charges first: %s" % [truck.spares])
	truck.charge(DroneTruck.CHARGE * 0.2)
	truck.charge(DroneTruck.CHARGE * 0.2)
	check(truck.spares[1] == 1.0 and is_equal_approx(truck.spares[0], 0.5), "then the next: %s" % [truck.spares])
	check(truck.best() == 1.0, "the best")
	truck.fresh()
	check(truck.spares == [1.0, 1.0], "a new day's job: charged overnight")
	truck.free()


func test_whole_fields() -> void:
	var fields := Fields.new(hw22)
	var spots := DroneJob.fields_for(hw22, fields, _airpark())
	print("    (%d whole fields)" % spots.size())
	check(spots.size() >= 6, "whole fields round the airpark: %d" % spots.size())
	var bad := []
	for s: Dictionary in spots:
		var r: Rect2 = s.rect
		var t: Transform3D = s.truck
		var truck := Vector2(t.origin.x, t.origin.z)
		var acres := r.get_area() / WorkOrder.ACRE
		var near := r.grow(DroneJob.TRUCK_OUT[-1] + 1.0).has_point(truck) and not r.has_point(truck)
		if not (DroneJob._clear(hw22, r) and absf(acres - 17.7) < 0.2 and near and DroneJob.off_the_crop(hw22, fields, truck)):
			bad.append([r, acres, near])
	check(bad.is_empty(), "each a farmer's 18 acres, all crop with no tree in it, the truck off the crop beside it: %s" % [bad])
	var job := DroneJob.pick_field(hw22, fields, _airpark(), 2)
	var again := DroneJob.pick_field(hw22, fields, _airpark(), 2)
	var o: WorkOrder = job.order
	check(o.title == (again.order as WorkOrder).title and o.title.ends_with(" 20"), "the same job each time: %s" % o.title)
	check(o.machine == "drone" and o.drone == "t50" and o.swath == 8.5 and o.crash_cost == 3800.0, "flown by the T50")
	var minutes := o.par() / 60.0
	check(minutes > 25.0 and minutes < 40.0, "its par: %.1f minutes, real time (about 34 acres an hour)" % minutes)
	var strip: WorkOrder = DroneJob.pick(hw22, fields, _airpark(), 2, "t50").order
	var t25_strip: WorkOrder = DroneJob.pick(hw22, fields, _airpark(), 2).order
	check(strip.drone == "t50" and strip.swath == 8.5 and strip.par() < t25_strip.par(),
		"a strip with the T50: %s against the T25's %s" % [WorkOrder.clock(strip.par()), WorkOrder.clock(t25_strip.par())])


func test_a_whole_field() -> void:
	var made := _flight("field")
	var flight: DroneFlight = made[1]
	var drone := flight.drone
	var order := flight.order
	check(order != null and order.drone == "t50" and drone.model == "t50" and drone._rotors.size() == 8, "Whole fields: the T50 at the truck")
	flight.hud._process(0.1)
	check(flight.hud._readout.text.contains("T50    M+") and flight.hud._readout.text.ends_with("SPARES 100% 100%"), flight.hud._readout.text)
	check(flight.hud._how().ends_with("a swath (8.5 m) apart"), flight.hud._how())
	# Flown by its route: on the pad for a tank, the batteries swapped and charging.
	drone.mode = "Route"
	_press(flight, "drone_go")
	var t := 0.0
	var landed := false
	while t < 900.0 and not landed:
		_run(flight, TICK * 6.0)
		t += TICK * 6.0
		landed = not flight.ops.running and flight.on_pad() and order.wet > 0
	check(landed and (drone.tank < 0.05 or drone.battery < SprayDrone.LOW + DroneBot.SPARE),
		"a tank and a battery flown (%s): back on the pad with %d%% in the tank, %d%% of the battery" % [WorkOrder.clock(t),
			roundi(drone.tank * 100.0), roundi(drone.battery * 100.0)])
	var had := drone.battery
	_run(flight, DroneFlight.SWAP + 0.5)
	check(drone.battery == 1.0 and flight.truck.spares.min() > had and flight.truck.spares.min() < had + 0.01,
		"a fresh battery in, the flown one (%d%%) on the charger" % roundi(had * 100.0))
	flight.hud._process(0.1)
	check(flight.hud._readout.text.contains("(charging)"), flight.hud._readout.text)
	_run(flight, 60.0)
	check(drone.tank < 1.0 and flight.hud.loading, "the 40 L tank's still filling a minute on (%d%%)" % roundi(drone.tank * 100.0))
	_run(flight, 45.0)
	check(drone.tank == 1.0 and not flight.hud.loading, "full in %d s" % roundi(drone.fill))
	# With no battery charged, it waits for one.
	flight.truck.spares = [0.5, 0.4]
	drone.battery = 0.2
	flight._at_truck = 0.0
	_run(flight, DroneFlight.SWAP + 0.5)
	check(drone.battery > 0.5 and drone.battery < 0.53, "the fullest spare in (charging till then): %d%%" % roundi(drone.battery * 100.0))
	drone.tank = 0.5
	_run(flight, TICK)
	flight.hud._show_job()
	check(flight.hud._job.text.contains("At the truck: the batteries charging (the best's"), flight.hud._job.text)
	_run(flight, DroneTruck.CHARGE * 0.6 + 1.0)
	check(drone.battery == 1.0, "a spare charged full: swapped in")
	_done(made)


func test_the_hangar_and_the_lines() -> void:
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
	menus.open_duster(menus.hub)
	var title := menus.duster_title
	var flew := []
	menus.fly_drone.connect(func(kind: String): flew.append(kind))
	title.open(Menus._line(title, "fields"))
	title.accept()
	check(flew.is_empty() and title._subtitle.text == "Whole fields need a bigger drone: the hangar sells the T50 and the AG-272", title._subtitle.text)
	check(title.fits(), "Crop dusting's screen fits 720 high with its six lines (%d)" % title._panel.get_combined_minimum_size().y)
	hg.open()
	var line := func() -> String: return String(hg.hangar.items[Menus._line(hg.hangar, "t50")].text)
	check(line.call() == "The DJI Agras T50, a 40 L drone for whole fields, its spreader too: $28,693 on the farm's line", line.call())
	check(hg.hangar.fits(), "the hangar fits 720 high with it (%d)" % hg.hangar._panel.get_combined_minimum_size().y)
	check(hg.buy_drone("t50") == "Bought the DJI Agras T50 on the farm's line: fly it from Crop dusting's screen"
		and fm.farm.cash == 4000.0 - 28693.0 and Drones.owned(records) == {"t50": true}, "bought, financed")
	hg.hangar.back()
	title.open(Menus._line(title, "fields"))
	title.accept()
	title.open(Menus._line(title, "drone"))
	title.accept()
	check(flew == ["field", "strip"], "Whole fields, and Drone jobs, out to fly them: %s" % [flew])
	# Which drone flies what.
	check(Drones.flies({"t50": true}, "strip") == "t50" and Drones.flies({"t25": true, "t50": true}, "strip") == "t25"
		and Drones.flies({"t25": true, "t50": true}, "farm") == "t50" and Drones.flies({"t25": true}, "farm") == "t25"
		and Drones.flies({}, "strip") == "t25" and Drones.flies({}, "field") == "t50",
		"the strips: the T25 if you've one; your pastures: the bigger; whole fields: the T50")
	check(Drones.spreads({"t50": true}, {}) and not Drones.spreads({"t25": true}, {}) and Drones.spreads({"t25": true}, {"t25_spreader": true}),
		"the T50 spreads seed with its own; the T25 with its part")
	menus.free()
	FarmSave.erase(FarmSave.path_for(records))
	DirAccess.remove_absolute(records)


func test_your_pastures() -> void:
	var fields := Fields.new(hw22)
	var p := Pasture.new(Farm.PASTURES[0][0], Farm.PASTURES[0][1])
	p.thistles = 0.16
	var with_t25: WorkOrder = ThistleJob.make(hw22, fields, p, 0).order
	var with_t50: WorkOrder = ThistleJob.make(hw22, fields, p, 0, "t50").order
	check(with_t50.drone == "t50" and with_t50.swath == 8.5 and with_t50.par() < with_t25.par(),
		"the thistles with the T50: %s against the T25's %s" % [WorkOrder.clock(with_t50.par()), WorkOrder.clock(with_t25.par())])
	var seed_t25: WorkOrder = CloverJob.make(hw22, fields, p, 0).order
	var seed_t50: WorkOrder = CloverJob.make(hw22, fields, p, 0, "t50").order
	check(seed_t50.drone == "t50" and seed_t50.fall == CloverJob.SEED_FALL and seed_t50.par() < seed_t25.par() * 0.97,
		"frost seeding with the T50: %s against %s" % [WorkOrder.clock(seed_t50.par()), WorkOrder.clock(seed_t25.par())])
