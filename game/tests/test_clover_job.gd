extends "res://tests/test_case.gd"
## Your own pasture frost seeded with your own drone and its spreading system
## (scripts/drone/clover_job.gd, BACKLOG A22): the hangar selling the spreader, the work order
## that's the whole pasture, the drone with a hopper of seed in place of its tank, the bot
## flying part of it, what's seeded kept for the next flight, and the Pastures screen round it.

const TICK := 1.0 / 60.0
const DIR := "user://test_clover_job"

var hw22 := RouteData.load_from(Routes.dir("highway22"))
var market := CattleMarket.new()


## A pasture of the farm's, nothing seeded on it.
func _pasture(i := 0) -> Pasture:
	return Pasture.new(Farm.PASTURES[i][0], Farm.PASTURES[i][1])


func _records() -> String:
	DirAccess.make_dir_recursive_absolute(DIR)
	var records := DIR.path_join("records.cfg")
	FarmSave.erase(FarmSave.path_for(records))
	DirAccess.remove_absolute(records)
	return records


## A pass of seed along the pasture's west side, from its south end north, `length` m.
func _a_pass(o: WorkOrder, length: float, t: float) -> void:
	var x := o.rect.position.x + SprayDrone.SWATH / 2.0
	var steps := int(length / 2.0)
	for k in steps:
		var z := o.rect.end.y - 2.0 - k * 2.0
		var h := hw22.terrain.height_at(x, z)
		o.spray(Vector3(x, h + 3.0, z), Vector3.RIGHT, 3.0, SprayDrone.SWATH * 2.0 / SprayDrone.HOPPER_AREA, t + k * 0.3)


func test_the_order() -> void:
	var fields := Fields.new(hw22)
	var north := _pasture()
	var pick := CloverJob.make(hw22, fields, north, 0)
	var o: WorkOrder = pick.order
	check(o.seeding and o.own and o.machine == "drone" and o.title == "North pasture's clover" and o.product == "red clover seed, broadcast",
		"your own drone's seeding")
	check(o.want == o.cols * o.rows and o.targets.is_empty() and o.start_wet == 0 and o.wet == 0, "all of it to seed (%d squares)" % o.want)
	check(o.fall == CloverJob.SEED_FALL and o.drift(3.0).length() < 3.0, "seed hardly drifts (%.1f m from 3 m up)" % o.drift(3.0).length())
	check(absf(CloverJob.LOAD_AREA / WorkOrder.ACRE - 9.2) < 0.1, "a hopper of seed, 25 kg, does about 9 acres at 6 lb an acre")
	var par := o.par()
	check(par > 50.0 * 60.0 and par < 100.0 * 60.0, "about an hour and a quarter for all of it, with the trips back: %s" % WorkOrder.clock(par))
	_a_pass(o, 200.0, 1.0)
	check(o.wet > 0 and o.off_field == 0.0, "a pass: seeded (%d squares)" % o.wet)
	check_near(CloverJob.seeded(o), float(o.wet) / o.want, 0.00001, "the share seeded")
	var acres := o.sprayed_total() * SprayDrone.HOPPER_AREA / WorkOrder.ACRE
	check(acres > 0.3 and acres < 0.4, "about a third of an acre spread (%.2f)" % acres)
	check_near(CloverJob.cost(o), acres * Pasture.SEED_LB * Pasture.SEED_PRICE, 0.001, "its seed paid for ($%.2f)" % CloverJob.cost(o))
	o.crashes = 1
	check_near(CloverJob.cost(o), acres * Pasture.SEED_LB * Pasture.SEED_PRICE + DroneJob.CRASH_COST, 0.001, "and a crash's parts")
	var mask := CloverJob.mask(o)
	var n := 0
	for b in mask:
		n += b
	check(mask.size() == o.want and n == o.wet, "the squares seeded, kept")
	# The next flight: what's seeded's dark already, and its par's less.
	north.frost_seed("2027-02-11", CloverJob.seeded(o))
	north.seeded_mask = mask
	var again: WorkOrder = CloverJob.make(hw22, fields, north, 0).order
	check(again.start_wet == o.wet and again.wet == o.wet and again.painted.size() == o.wet and CloverJob.seeded(again) == 0.0,
		"the next flight starts with it seeded")
	check(CloverJob.mask(again) == mask and again.par() < par, "and less to fly: %s" % WorkOrder.clock(again.par()))
	check_near(CloverJob.estimate(north), north.seed_cost(false) * (1.0 - CloverJob.seeded(o)), 0.001, "the seed for the rest")
	_a_pass(again, 200.0, 100.0)
	check(again.wet == o.wet and again.twice > 0.0, "seeded over again: wasted")
	# The winter after next, it's a new seeding.
	north.clover_days = 300
	var later: WorkOrder = CloverJob.make(hw22, fields, north, 0).order
	check(later.start_wet == 0 and later.wet == 0 and CloverJob.estimate(north) == north.seed_cost(false), "a new winter: all of it again")
	var creek: WorkOrder = CloverJob.make(hw22, fields, _pasture(1), 1).order
	var found := false
	for k in 40:
		for j in 40:
			var p := creek.rect.position + creek.rect.size * Vector2(k / 39.0, j / 39.0)
			if hw22.terrain.bank_smooth(p.x, p.y) < 1.0:
				found = true
				check(creek.land.call(p) == "", "seed in the creek's no complaint")
				break
		if found:
			break
	check(found and creek.title == "Creek pasture's clover", "the creek pasture's")


func test_the_seeder() -> void:
	var d := SprayDrone.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(d)
	d.ground_height = func(_p: Vector3) -> float: return 0.0
	d.collide = false
	var sprayer := d.mass()
	d.set_seeder(true, CloverJob.LOAD_AREA)
	check(d.seeder and d.load_kg == SprayDrone.LOAD_SEED_KG and d.load_area == CloverJob.LOAD_AREA and d._spinner.visible, "the spreader on")
	check_near(d.mass() - sprayer, SprayDrone.LOAD_SEED_KG - SprayDrone.TANK_KG, 0.001, "25 kg of seed: heavier than a tank (%.0f kg)" % d.mass())
	d.place_in_air(Vector3(0, 3.0, 0), Vector3.FORWARD)
	d.spray = true
	d.forward_in = 1.0
	for i in int(13.0 / TICK):
		d.step(TICK)
		d._animate(TICK)
	var area := (1.0 - d.tank) * CloverJob.LOAD_AREA
	check(area > SprayDrone.SWATH * SprayDrone.MPLUS_SPEED * 9.0 and area < SprayDrone.SWATH * SprayDrone.MPLUS_SPEED * 13.0,
		"spread by the acre, a hopper's 9 of them (%.0f m², %.1f%% of it)" % [area, (1.0 - d.tank) * 100.0])
	check(d._fan.visible and not d._mist.any(func(m: MeshInstance3D): return m.visible), "the seed flung out, not a mist")
	d.set_seeder(false)
	d._animate(TICK)
	check(not d.seeder and d.load_kg == SprayDrone.TANK_KG and d.load_area == SprayDrone.TANK_AREA and not d._spinner.visible and not d._fan.visible,
		"back to the tank")
	d.free()


func test_flown_by_the_bot() -> void:
	var landmarks := Landmarks.new()
	landmarks.setup(hw22)
	var flight := DroneFlight.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(flight)
	flight.setup(hw22, landmarks.airpark)
	flight.day = "2027-02-11"
	flight.season_day = CattleMarket.day_of_year("2027-02-11")
	var pick := CloverJob.make(hw22, flight.fields, _pasture(), 0)
	flight.farm_job(pick)
	check(flight.drone.seeder and flight.drone.load_area == CloverJob.LOAD_AREA and flight.thistles == null, "the spreader, and no thistles in February")
	check(flight.order.land.call(flight.order.rect.position - Vector2(30.0, 30.0)) == "", "the order's own idea of what's round it (not the field's)")
	flight.begin()
	var order := flight.order
	var bot := DroneBot.new()
	bot.plan(order, flight.truck.pad())
	flight.pilot = bot
	flight.drone.driver = bot
	var fanned := false
	var t := 0.0
	while t < 150.0:
		flight.drone.step(TICK)
		flight._physics_process(TICK)
		fanned = fanned or flight.drone._fan.visible
		t += TICK
	var share := CloverJob.seeded(order)
	check(share > 0.04 and share < 0.2, "2½ minutes of it: some of it seeded (%.1f%%)" % (share * 100.0))
	check(fanned and order.twice_share() < 0.35 and order.drift_share() < 0.2, "spread a swath apart (%d%% twice, %d%% off it)" % [
		roundi(order.twice_share() * 100.0), roundi(order.drift_share() * 100.0)])
	check(flight.hud._how().begins_with("spread the seed 3 m over the ground"), flight.hud._how())
	var farm := Farm.start("2027-02-11", market, 7)
	var north := farm.pastures()[0] as Pasture
	var cash := farm.cash
	var cost := CloverJob.cost(order)
	var more := farm.drone_seed(north, share, cost, CloverJob.mask(order))
	check_near(more, Pasture.TAKE * share, 0.0001, "what's seeded takes")
	check(is_equal_approx(cash - farm.cash, cost) and cost > 10.0 and cost < 200.0, "for the seed: $%.2f" % cost)
	check(north.seeded_on == "2027-02-11" and north.seeded_mask.size() == order.want, "kept")
	flight.finish()
	check(not flight.drone.seeder, "the tank back on with the job done")
	var next: WorkOrder = CloverJob.make(hw22, flight.fields, north, 0).order
	check(next.start_wet == order.wet, "the next flight starts with what this one seeded")
	var all := bot.passes.size()
	var again := DroneBot.new()
	again.plan(next, flight.truck.pad())
	check(again.passes.size() < all and again.passes.size() > all * 0.7, "and the bot flies the rest: %d passes of %d" % [again.passes.size(), all])
	flight.free()
	landmarks.free()


func test_sold_in_the_hangar() -> void:
	var records := _records()
	var menus := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menus)
	menus.setup(records)
	var fm := menus.farm_game
	var hg := menus.hangar_game
	fm.farm = Farm.start("2027-02-11", fm.market, 7)
	fm.farm.cash = 500.0
	menus.open_duster(menus.hub)
	hg.open()
	var line := func() -> String: return String(hg.hangar.items[Menus._line(hg.hangar, "t25_spreader")].text)
	check(line.call() == "The T25's spreading system, a 35 L hopper and spinner, for seed: $999 on the farm's line, with the drone", line.call())
	check(hg.buy_drone_part("t25_spreader") == "The T25's spreading system is for the DJI Agras T25: buy it first" and Drones.parts(records).is_empty(),
		"not without the drone")
	Drones.add(records, "t25")
	hg.open()
	check(line.call() == "The T25's spreading system, a 35 L hopper and spinner, for seed: $999 on the farm's line", line.call())
	hg.hangar.open(Menus._line(hg.hangar, "t25_spreader"))
	hg.hangar.accept()
	check(hg.hangar._subtitle.text == "Bought the T25's spreading system on the farm's line: frost seed your pastures with it (Move cattle: the pastures)",
		hg.hangar._subtitle.text)
	check(fm.farm.cash == 500.0 - 999.0 and fm.farm.notes[0].contains("spreading system"), "financed: $%d on the loan (%s)" % [-fm.farm.cash, fm.farm.notes[0]])
	check(Drones.parts(records) == {"t25_spreader": true} and line.call() == "The T25's spreading system: yours", line.call())
	check(hg.buy_drone_part("t25_spreader") == "The T25's spreading system is yours already" and fm.farm.cash == 500.0 - 999.0, "once")
	check(hg.hangar.fits(), "the hangar fits 720 high with it (%d)" % hg.hangar._panel.get_combined_minimum_size().y)
	menus.free()
	check(Drones.parts("").is_empty(), "no records (tests): none")


func test_the_pastures_screen() -> void:
	var records := _records()
	var menus := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menus)
	menus.setup(records)
	var game := menus.farm_game
	game.farm = Farm.start("2027-02-11", game.market, 7)
	Drones.add(records, "t25")
	Drones.add_part(records, "t25_spreader")
	var screen := game.pastures_menu
	game.open_pastures(Menus._line(screen, "how"))
	screen.change(1)
	check(game.by_drone and screen.items[0].value == "your drone and its spreader: just the seed", screen.items[0].value)
	var creek := game.farm.pastures()[1] as Pasture
	check(screen.items[2].text == "Fly your drone over Creek pasture with clover seed: about %s of seed" % SaleRingScreen._money(creek.seed_cost(false)),
		screen.items[2].text)
	var flown := []
	menus.fly_pasture.connect(func(f: Farm, i: int): flown.append(i))
	screen.open(Menus._line(screen, "spray1"))
	screen.accept()
	check(flown == [1], "out to fly it over the creek pasture")
	# Back with half of it seeded.
	var order: WorkOrder = CloverJob.make(hw22, Fields.new(hw22), creek, 1).order
	for k in order.want / 2:
		order.sprayed[k] = 1.0
		order.coats[k] = 1
	order.wet = order.want / 2
	order.on_field = order.wet * WorkOrder.CELL * WorkOrder.CELL / SprayDrone.HOPPER_AREA
	var cash := game.farm.cash
	game.pasture_seeded(game.farm, 1, order)
	var cost := CloverJob.cost(order)
	check(screen.visible and screen.selected_id() == "spray1" and game.by_drone, "back on the Pastures screen")
	check(screen._subtitle.text == "Creek pasture, with your drone: 49%% of it seeded, for %s: 49%% of it all told. Fly it again for the rest (it'll come up in April)."
		% SaleRingScreen._money(cost), screen._subtitle.text)
	check_near(cash - game.farm.cash, cost, 0.01, "the seed paid for")
	check(screen.items[2].text == "Fly your drone over Creek pasture with clover seed: about %s of seed (49%% of it seeded)" % SaleRingScreen._money(
		creek.seed_cost(false) * creek.seed_left()), screen.items[2].text)
	var saved := FarmSave.load_farm(FarmSave.path_for(records), CattleMarket.new()).pastures()[1] as Pasture
	check(saved.seeded_mask == CloverJob.mask(order) and is_equal_approx(saved.seeded_share, creek.seeded_share), "and saved")
	check(screen.fits(), "fits 720 high (%d)" % screen._panel.get_combined_minimum_size().y)
	# Hired for the rest: just the rest paid for.
	screen.open(Menus._line(screen, "how"))
	screen.change(-1)
	check(not game.by_drone and screen.items[2].text == "Hire Creek pasture frost seeded with clover: %s" % SaleRingScreen._money(
		creek.seed_cost(true) * creek.seed_left()), screen.items[2].text)
	cash = game.farm.cash
	var rest := creek.seed_cost(true) * creek.seed_left()
	screen.open(Menus._line(screen, "spray1"))
	screen.accept()
	check_near(cash - game.farm.cash, rest, 0.01, "the rest of it hired: %s" % screen._subtitle.text)
	check(creek.seeded_all() and screen.items[2].text == "Creek pasture: all frost seeded this winter", screen.items[2].text)
	screen.accept()
	check(screen._subtitle.text == "Creek pasture's all frost seeded this winter.", screen._subtitle.text)
	# Flown again with nothing seeded.
	var none: WorkOrder = CloverJob.make(hw22, Fields.new(hw22), game.farm.pastures()[0] as Pasture, 0).order
	game.pasture_seeded(game.farm, 0, none)
	check(screen._subtitle.text == "North pasture, with your drone: 0% of it seeded, for $0: nothing seeded.", screen._subtitle.text)
	menus.free()
	FarmSave.erase(FarmSave.path_for(records))
	DirAccess.remove_absolute(records)


func test_late_winter() -> void:
	var c := Condition.preset("thaw")
	check(c.id == "thaw" and c.snow == 0.0 and c.snowfall == 0.0 and not Condition.IDS.has("thaw"), "the snow gone, and not a condition to drive in")
	var winter := Condition.preset("winter")
	check(c.display_name == "Late winter" and c.pasture != Condition.preset("summer").pasture and c.pasture.r > c.pasture.g, "the grass brown (%s)" % c.pasture)
	check(c.ice_grip > winter.ice_grip and c.ice_grip < 1.0 and c.fog_end > winter.fog_end, "frost in the ground, a gray day")
