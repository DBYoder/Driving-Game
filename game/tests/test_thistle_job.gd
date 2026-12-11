extends "res://tests/test_case.gd"
## Your own pasture's thistles with your own drone (scripts/drone/thistle_job.gd, BACKLOG A22):
## the farm's pastures on Highway 22's map, the truck in each, the thistle patches and the work
## order that's just them, the bot flying it, and what the farm pays and gets for it.

const TICK := 1.0 / 60.0
const DIR := "user://test_thistle_job"

var hw22 := RouteData.load_from(Routes.dir("highway22"))
var market := CattleMarket.new()


## A pasture of the farm's with `share` of it in thistles.
func _pasture(share: float, i := 0) -> Pasture:
	var p := Pasture.new(Farm.PASTURES[i][0], Farm.PASTURES[i][1])
	p.thistles = share
	return p


func test_the_pastures_on_the_map() -> void:
	var fields := Fields.new(hw22)
	check(ThistleJob.available(hw22, fields), "the farm's pastures are on Highway 22's map")
	for i in ThistleJob.CELLS.size():
		var r := ThistleJob.field(fields, i)
		var c := r.get_center()
		check(fields.crop_at(c.x, c.y) == Fields.PASTURE and absf(r.get_area() / WorkOrder.ACRE - 36.9) < 0.1,
			"%s: a pasture, about 40 acres less its headland (%.1f)" % [Farm.PASTURES[i][0], r.get_area() / WorkOrder.ACRE])
		check(c.distance_to(HaulRun.FARM) < 2500.0, "not far from the farm (%.0f m)" % c.distance_to(HaulRun.FARM))
		var at := ThistleJob.truck(hw22, r)
		check(at != Transform3D() and r.has_point(Vector2(at.origin.x, at.origin.z)), "the truck's parked in it")
		var nearest := INF
		for k in 9:
			for j in 9:
				var p := r.position + r.size * Vector2(k / 8.0, j / 8.0)
				nearest = minf(nearest, hw22.terrain.bank_smooth(p.x, p.y))
		if i == 1:
			check(nearest < 0.0, "the creek runs through the creek pasture")
	var north := ThistleJob.field(fields, 0).get_center()
	var creek := ThistleJob.field(fields, 1).get_center()
	check(north.y < creek.y and north.y < HaulRun.FARM.y, "the north pasture's north of the farm and the creek's")


func test_the_patches() -> void:
	var fields := Fields.new(hw22)
	for i in ThistleJob.CELLS.size():
		var r := ThistleJob.field(fields, i)
		var at := ThistleJob.truck(hw22, r)
		var truck := Vector2(at.origin.x, at.origin.z)
		var few := ThistleJob.patches(hw22, r, 0.05, i, truck)
		var many := ThistleJob.patches(hw22, r, 0.2, i, truck)
		check(few == ThistleJob.patches(hw22, r, 0.05, i, truck), "the same each time")
		check(few.size() >= ThistleJob.PATCHES[0] and many.size() > few.size(), "more as they spread: %d, %d" % [few.size(), many.size()])
		var area := func(spots: Array) -> float:
			var a := 0.0
			for s: Array in spots:
				a += PI * float(s[1]) * float(s[1])
			return a
		check(absf(area.call(few) / r.get_area() - 0.05) < 0.02 and absf(area.call(many) / r.get_area() - 0.2) < 0.06,
			"as much of it as they're in: %.3f, %.3f" % [area.call(few) / r.get_area(), area.call(many) / r.get_area()])
		var worst := ThistleJob.patches(hw22, r, 0.6, i, truck)
		check(area.call(worst) / r.get_area() < ThistleJob.MOST + 0.05, "never more than MOST of it (%.2f)" % (area.call(worst) / r.get_area()))
		var bad := []
		for s: Array in many:
			var c: Vector2 = s[0]
			var rr: float = s[1]
			if not r.grow(-rr + 0.01).has_point(c) or c.distance_to(truck) < ThistleJob.CLEAR + rr or not ThistleJob._no_tree(hw22, c, rr):
				bad.append(c)
			for k in 24:  # (none of it in the creek or on its bank)
				var p := c + Vector2.from_angle(k * TAU / 24.0) * rr * (k % 3 + 1) / 3.0
				if hw22.terrain.bank_smooth(p.x, p.y) < 2.0:
					bad.append(p)
			for t: Array in many:
				if t != s and c.distance_to(t[0]) < rr + float(t[1]):
					bad.append(c)
		check(bad.is_empty(), "%s: each in it, clear of the truck, the creek, the trees and each other (%s)" % [Farm.PASTURES[i][0], bad])


func test_the_order() -> void:
	var fields := Fields.new(hw22)
	var pick := ThistleJob.make(hw22, fields, _pasture(0.1), 0)
	var o: WorkOrder = pick.order
	check(o.own and o.machine == "drone" and o.title == "North pasture's thistles" and o.swath == SprayDrone.SWATH, "your own drone's job")
	var area := 0.0
	for s: Array in o.spots:
		area += PI * float(s[1]) * float(s[1])
	check(absf(o.want * WorkOrder.CELL * WorkOrder.CELL - area) < area * 0.15, "the squares to spray are the patches' (%d, %.0f m²)" % [o.want, area])
	check_near(o.acres(), o.want * 16.0 / WorkOrder.ACRE, 0.001, "its acres the patches' (%.1f)" % o.acres())
	check(o.par() > 600.0 and o.par() < 1800.0, "par, 10%% of it in thistles: %s" % WorkOrder.clock(o.par()))
	var few: WorkOrder = ThistleJob.make(hw22, fields, _pasture(0.05), 0).order
	check(few.par() > 180.0 and few.par() < o.par() * 0.7, "half of that, a good deal less: %s" % WorkOrder.clock(few.par()))
	var c: Vector2 = o.spots[0][0]
	var right := Vector3(0.0, 0.0, 1.0)
	var h := hw22.terrain.height_at(c.x, c.y)
	o.spray(Vector3(c.x, h + 3.3, c.y), right, 3.0, 0.01, 1.0)
	check(o.coverage() > 0.0 and o.beside == 0.0, "over a patch: wet (%.3f)" % o.coverage())
	var off := o.rect.position + Vector2(2.0, 2.0)
	for s: Array in o.spots:
		check(off.distance_to(s[0]) > float(s[1]) + 4.0, "(the field's corner is off the patches)")
	var wet := o.wet
	o.spray(Vector3(off.x + 8.0, hw22.terrain.height_at(off.x, off.y) + 3.3, off.y + 8.0), right, 3.0, 0.01, 2.0)
	check(o.wet == wet and o.beside > 0.0 and o.beside_share() > 0.0, "off them: wasted, not wet")
	var yours := o.rect.position - Vector2(4.0, 4.0)
	check(o.land.call(yours) == "", "the pasture's headland is yours: no complaint")
	o.buzzed = WorkOrder.BUZZED + 5
	check(o.complaints().is_empty(), "your own cattle don't complain")
	check(o.pay().fee == 0.0 and o.pay().time == 0.0, "no fee, no time pay: it's yours")
	var cost := ThistleJob.cost(o)
	check_near(cost, o.sprayed_total() * SprayDrone.HOPPER_AREA / WorkOrder.ACRE * Pasture.PRODUCT, 0.001, "the 2,4-D sprayed ($%.2f)" % cost)
	o.crashes = 1
	check_near(ThistleJob.cost(o), cost + DroneJob.CRASH_COST, 0.001, "and a crash's parts")
	var creek := ThistleJob.make(hw22, fields, _pasture(0.1, 1), 1)
	check(creek.order.title == "Creek pasture's thistles" and creek.order.rect != o.rect, "the creek pasture's its own")
	var p := Vector2.ZERO
	var found := false
	for k in 40:
		for j in 40:
			p = creek.order.rect.position + creek.order.rect.size * Vector2(k / 39.0, j / 39.0)
			if hw22.terrain.bank_smooth(p.x, p.y) < 1.0:
				found = true
				break
		if found:
			break
	check(found and creek.order.land.call(p) == "creek", "but its creek's still the creek")
	check_near(ThistleJob.estimate(_pasture(0.1)), 40.0 * 0.1 * Pasture.PRODUCT, 0.001, "about what the 2,4-D costs")


func test_the_bot_plans_the_patches() -> void:
	var fields := Fields.new(hw22)
	var pick := ThistleJob.make(hw22, fields, _pasture(0.06), 0)
	var o: WorkOrder = pick.order
	var bot := DroneBot.new()
	var at: Transform3D = pick.truck
	bot.plan(o, at.origin)
	var n := 0
	for s: Array in o.spots:
		n += ceili(2.0 * float(s[1]) / o.swath)
	check(bot.passes.size() == n, "each patch's passes, a swath apart (%d)" % n)
	var outside := 0
	for line: Array in bot.passes:
		var mid: Vector2 = ((line[0] as Vector2) + (line[1] as Vector2)) / 2.0
		if not o.spots.any(func(s: Array): return mid.distance_to(s[0]) <= float(s[1])):
			outside += 1
	check(outside == 0, "every pass over a patch")
	var first: Vector2 = ThistleJob.tour(o.spots, o.strip)[0][0]
	check((bot.passes[0][0] as Vector2).distance_to(first) < 30.0, "the nearest patch first")


func test_flown_by_the_bot() -> void:
	var landmarks := Landmarks.new()
	landmarks.setup(hw22)
	var flight := DroneFlight.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(flight)
	flight.setup(hw22, landmarks.airpark)
	flight.day = "2027-05-06"
	flight.season_day = CattleMarket.day_of_year("2027-05-06")
	var done := []
	flight.job_done.connect(func(o: WorkOrder): done.append(o))
	flight.farm_job(ThistleJob.make(hw22, flight.fields, _pasture(0.04), 0))
	check(flight.thistles != null and flight.thistles.plants > 200, "the thistles growing in their patches (%d)" % flight.thistles.plants)
	flight.begin()
	var order := flight.order
	var bot := DroneBot.new()
	bot.plan(order, flight.truck.pad())
	flight.pilot = bot
	flight.drone.driver = bot
	var limit := order.par() * 1.6 + 60.0
	var t := 0.0
	while done.is_empty() and t < limit:
		flight.drone.step(TICK)
		flight._physics_process(TICK)
		t += TICK
	check(done.size() == 1 and order.coverage() >= WorkOrder.DONE_AT, "flown and landed: %d%% of the patches in %s (par %s)" % [
		floori(order.coverage() * 100.0), WorkOrder.clock(t), WorkOrder.clock(order.par())])
	check(t < order.par() * 1.6, "about its par")
	check(order.beside_share() < 0.25, "most of it on the patches (%d%% beside them)" % roundi(order.beside_share() * 100.0))
	var farm := Farm.start("2027-05-06", market, 7)
	var north := farm.pastures()[0] as Pasture
	north.thistles = 0.04
	var cash := farm.cash
	var cleared := farm.drone_spray(north, order.coverage(), ThistleJob.cost(order))
	check(cleared > 0.029 and north.thistles < Pasture.THISTLE_SEED + 0.0001, "most of them killed (%.3f left)" % north.thistles)
	check(cash - farm.cash < 30.0 and cash - farm.cash > 1.0, "for the 2,4-D: $%.2f" % (cash - farm.cash))
	flight.finish()
	check(flight.thistles == null, "the patches gone with the job")
	flight.free()
	landmarks.free()


func test_the_pastures_screen_with_a_drone() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var records := DIR.path_join("records.cfg")
	FarmSave.erase(FarmSave.path_for(records))
	DirAccess.remove_absolute(records)
	var menus := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menus)
	menus.setup(records)
	var game := menus.farm_game
	game.farm = Farm.start("2027-05-06", game.market, 7)
	var screen := game.pastures_menu
	game.open_pastures(Menus._line(screen, "how"))
	check(screen.items[0].value == "hired, a custom rig (or a drone of your own)", screen.items[0].value)
	screen.change(1)
	check(not game.by_drone and screen._subtitle.text.begins_with("A drone of your own: the hangar"), "no drone: hired it is")
	Drones.add(records, "t25")
	game.open_pastures(Menus._line(screen, "how"))
	screen.change(1)
	check(game.by_drone and screen.items[0].value == "your drone, patch by patch: just the 2,4-D", screen.items[0].value)
	check(screen.items[1].text == "Fly your drone over North pasture: about $8 of 2,4-D", screen.items[1].text)
	var flown := []
	menus.fly_pasture.connect(func(f: Farm, i: int): flown.append([f, i]))
	screen.open(Menus._line(screen, "spray1"))
	screen.accept()
	check(flown.size() == 1 and flown[0][1] == 1 and flown[0][0] == game.farm, "out to fly it over the creek pasture")
	var order: WorkOrder = ThistleJob.make(hw22, Fields.new(hw22), game.farm.pastures()[1] as Pasture, 1).order
	order.wet = ceili(order.want * 0.97)
	order.on_field = order.wet * WorkOrder.CELL * WorkOrder.CELL / SprayDrone.HOPPER_AREA
	var cash := game.farm.cash
	game.pasture_sprayed(game.farm, 1, order)
	var creek := game.farm.pastures()[1] as Pasture
	check(screen.visible and screen.selected_id() == "spray1" and game.by_drone, "back on the Pastures screen")
	check(screen._subtitle.text.begins_with("Creek pasture, with your drone: 97% of the patches, for $") and screen._subtitle.text.ends_with("about 1% now."),
		screen._subtitle.text)
	check(creek.sprayed_on == game.farm.date and game.farm.cash < cash, "sprayed, and the 2,4-D paid for")
	check(screen.items[2].text == "Creek pasture: sprayed this week", screen.items[2].text)
	check(FarmSave.load_farm(FarmSave.path_for(records), CattleMarket.new()).pastures()[1].sprayed_on == game.farm.date, "and saved")
	check(screen.fits(), "fits 720 high (%d)" % screen._panel.get_combined_minimum_size().y)
	menus.free()
	FarmSave.erase(FarmSave.path_for(records))
	DirAccess.remove_absolute(records)
