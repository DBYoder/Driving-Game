extends "res://tests/test_case.gd"
## Amish buggies: out on the shoulder, both ways, thick near Kalona. The shoulder's no
## free way round the traffic, and a buggy's no reason for the lane's traffic to slow.

const DT := 1.0 / 60.0


class Road:
	var root: Node3D
	var route: RouteData
	var car: Car
	var run: Run
	var traffic: Traffic

	func _init(route_id := "highway1") -> void:
		route = RouteData.load_route(route_id)
		root = Node3D.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(root)
		car = Car.new()
		root.add_child(car)
		car.setup(CarStats.preset("legend"), route)
		var tracker := RunTracker.new(route.start_station, route.finish_station, "Test car", "")
		run = Run.new()
		root.add_child(run)
		run.setup(car, tracker)
		traffic = Traffic.new()
		root.add_child(traffic)
		traffic.setup(route, car, run)

	## The player's car at `station`, `lateral` m right of the centerline, standing still.
	func park(station: float, lateral: float) -> void:
		car.place_at(station, lateral)
		car.station = station
		car.lateral = lateral

	func drive(seconds: float) -> void:
		for i in int(seconds * 60.0):
			for v: Traffic.Vehicle in traffic.vehicles:
				traffic._drive(v, DT)

	func destroy() -> void:
		root.free()


func test_buggies_keep_to_the_shoulder_both_ways() -> void:
	var r := Road.new()
	var s := r.route.start_station + 1500.0
	r.park(s - 400.0, RouteData.LANE)
	r.traffic._add("buggy", 1.0, s)
	r.traffic._add("buggy", -1.0, s + 300.0)
	check(r.traffic.vehicles.size() == 2, "one each way")
	var half: float = Traffic.KINDS.buggy.width / 2.0
	for v: Traffic.Vehicle in r.traffic.vehicles:
		var way := "going your way" if v.direction > 0.0 else "coming at you"
		var lateral := (v.node.global_position - r.route.position_at(v.station)).dot(r.route.right_at(v.station))
		check(signf(lateral) == v.direction, "%s: on its own side of the road" % way)
		check(absf(lateral) - half > RoadMesher.LANE_WIDTH, "%s: clear of the lane, past the white line (%.2f m out)" % [way, absf(lateral) - half])
		check(absf(lateral) + half < RoadMesher.GRAVEL_HALF_WIDTH, "%s: and still on the shoulder (%.2f m out)" % [way, absf(lateral) + half])
		check(v.on_shoulder(), "%s: counted as on the shoulder" % way)
		var ground := r.route.position_at(v.station).y + RoadMesher.surface_height(absf(lateral))
		check(absf(v.node.global_position.y - ground) < 0.05, "%s: wheels on the gravel (%.3f m)" % [way, v.node.global_position.y - ground])
	r.destroy()


func test_traffic_near_shows_one_each_way() -> void:
	var r := Road.new()
	r.park(r.route.start_station + 2000.0, RouteData.LANE)
	r.traffic.populate_near()
	var ways := []
	for v: Traffic.Vehicle in r.traffic.vehicles:
		if v.kind == "buggy":
			ways.append(v.direction)
			check(v.on_shoulder() and v.station > r.car.station and v.station < r.car.station + 300.0,
				"a buggy %.0f m ahead on the shoulder (%+.1f m)" % [v.station - r.car.station, v.offset])
	check(ways.has(1.0) and ways.has(-1.0), "--traffic-near: a buggy each way (%s)" % [ways])
	r.destroy()


func test_they_turn_up_both_ways_thickest_near_kalona() -> void:
	# A buggy took every other turn of the lane's traffic near Kalona; out on the shoulder, that
	# left the lanes there nearly empty. They come on a clock of their own now, as often as
	# before, and every turn of the lanes' is a car, a truck or a tractor.
	var r := Road.new()
	var near_kalona := r.route.start_station + 1000.0
	var far_off := r.route.start_station + 10.0 * RouteData.MILE_M
	check(r.traffic.buggy_odds_at(near_kalona) == 0.5 and r.traffic.buggy_odds_at(far_off) == 0.15,
		"Highway 1: thick out of Kalona, thinner toward Iowa City")
	# Each way, a buggy every 17 and 28 s by Kalona (as half of the old 8.5 and 14 s turns were),
	# every 57 and 93 s far off.
	for at: float in [near_kalona, far_off]:
		r.park(at, RouteData.LANE)
		for i in 2:
			var total := 0.0
			for k in 200:
				r.traffic._oncoming_timer = 99.0
				r.traffic._same_timer = 99.0
				r.traffic._buggy_timers = [99.0, 99.0]
				r.traffic._buggy_timers[i] = 0.0
				r.traffic._spawn(0.0)
				total += r.traffic._buggy_timers[i]
				r.traffic.reset()
			var expect: float = Traffic.BUGGY_SECONDS[i] / r.traffic.buggy_odds_at(at)
			check(absf(total / 200.0 - expect) < expect * 0.12, "%s, %s: a buggy every %.0f s (want %.0f)" % [
				"by Kalona" if at == near_kalona else "far off", "coming at you" if i == 0 else "going your way", total / 200.0, expect])
	# The lanes' own turns: no buggies, the mix's proportions.
	r.park(near_kalona, RouteData.LANE)
	var kinds := {}
	var gaps := 0
	var waits := 0.0
	for k in 300:
		r.traffic._oncoming_timer = 0.0
		r.traffic._same_timer = 99.0
		r.traffic._buggy_timers = [99.0, 99.0]
		r.traffic._spawn(0.0)
		for v: Traffic.Vehicle in r.traffic.vehicles:
			kinds[v.kind] = kinds.get(v.kind, 0) + 1
		waits += r.traffic._oncoming_timer
		gaps += int(r.traffic._oncoming_timer >= Traffic.ONCOMING_GAP.x)
		r.traffic.reset()
	check(not kinds.has("buggy"), "no buggy takes the lane's turn (%s)" % [kinds])
	check(kinds.get("car", 0) > 300 * 0.4 and kinds.get("car", 0) < 300 * 0.6, "half the oncoming are cars (%d of 300)" % kinds.get("car", 0))
	check(waits / 300.0 < 8.5, "one coming at you every %.1f s on average (was every 8.5, half of them buggies)" % (waits / 300.0))
	check(gaps > 300 * 0.2 and gaps < 300 * 0.4, "in bunches, with a window to pass in about three times in ten (%d of 300)" % gaps)
	r.destroy()
	var back := Road.new("highway1_south")
	check(back.traffic.buggy_odds_at(back.route.finish_station - 1000.0) == 0.5
		and back.traffic.buggy_odds_at(back.route.start_station + 1000.0) == 0.15,
		"the way back: thick coming into Kalona at the end, not out of Iowa City")
	back.destroy()


func test_traffic_drifts_round_its_own_speed() -> void:
	# Each car, truck and tractor drifts a few percent either side of its own speed, slowly, so
	# the gaps open and close; a buggy keeps its trot. Some going your way nearly keep up.
	var r := Road.new()
	var s := r.route.start_station + 1500.0
	r.park(s - 900.0, RouteData.LANE)
	var keeping_up := 0
	for k in 40:
		r.traffic._add("car", 1.0, s + k * 100.0)
		r.traffic._add("car", -1.0, s + k * 100.0 + 50.0)
	r.traffic._add("buggy", -1.0, s + 4500.0)
	var lo := {}
	var hi := {}
	for v: Traffic.Vehicle in r.traffic.vehicles:
		lo[v] = v.cruise
		hi[v] = v.cruise
		keeping_up += int(v.direction > 0.0 and v.base_cruise >= 23.0)
	for i in 60 * 40:
		for v: Traffic.Vehicle in r.traffic.vehicles:
			r.traffic._drive(v, DT)
			lo[v] = minf(lo[v], v.cruise)
			hi[v] = maxf(hi[v], v.cruise)
	var drifting := 0
	for v: Traffic.Vehicle in r.traffic.vehicles:
		var spread: float = (hi[v] - lo[v]) / v.base_cruise
		if v.kind == "buggy":
			check(spread == 0.0, "a buggy keeps its trot")
		else:
			drifting += int(spread > 0.04 and spread < 0.17)
	check(drifting > 70, "the cars' speeds drift (%d of 80 by 4-17%% over 40 s)" % drifting)
	check(keeping_up > 8 and keeping_up < 28, "some going your way nearly keep up (%d of 40 at 51 mph or more)" % keeping_up)
	r.destroy()


func test_the_lanes_traffic_drives_on_by() -> void:
	var r := Road.new()
	var s := r.route.start_station + 1500.0
	r.park(s - 600.0, RouteData.LANE)
	r.traffic._add("buggy", 1.0, s)
	r.traffic._add("car", 1.0, s - 100.0)
	var buggy: Traffic.Vehicle = r.traffic.vehicles[0]
	var sedan: Traffic.Vehicle = r.traffic.vehicles[1]
	check(r.traffic.leader(s - 100.0, 1.0, 150.0) == null, "nothing in the lane ahead of the car")
	check(r.traffic.leader(s - 100.0, 1.0, 150.0, true, true) == buggy, "the buggy's on the shoulder ahead")
	r.drive(12.0)
	check(sedan.station > buggy.station + 20.0 and sedan.speed > sedan.cruise - 0.5,
		"the car goes by at its own speed (%.1f of %.1f m/s, %.0f m past)" % [sedan.speed, sedan.cruise, sedan.station - buggy.station])
	r.traffic.reset()
	r.park(s - 200.0, RouteData.LANE)
	r.traffic._add("buggy", -1.0, s)
	check(r.traffic.oncoming_clear(s - 200.0, 500.0), "a buggy coming down the far shoulder doesn't stop you passing")
	r.destroy()


func test_the_shoulder_is_no_way_round() -> void:
	var r := Road.new()
	var s := r.route.start_station + 1500.0
	# Coming down the shoulder at a buggy coming the other way: it stops, you steer.
	r.traffic._add("buggy", -1.0, s + 20.0)
	var buggy: Traffic.Vehicle = r.traffic.vehicles[0]
	r.park(s, -Traffic.SHOULDER_LANE)
	r.car.linear_velocity = -r.car.global_transform.basis.z * 25.0  # (on your way, not stopped)
	r.drive(3.0)
	var gap: float = buggy.station - Traffic.KINDS.buggy.length / 2.0 - r.car.station
	check(buggy.speed < 0.5 and gap > 12.0 and absf(buggy.offset + Traffic.SHOULDER_LANE) < 0.01,
		"it pulls up in front of you, on its shoulder (%.1f m/s, %.1f m off)" % [buggy.speed, gap])
	# In your lane, it carries on.
	r.park(s, -RouteData.LANE)
	r.car.linear_velocity = -r.car.global_transform.basis.z * 25.0
	r.drive(2.0)
	check(buggy.speed > 3.0, "you in the lane: it carries on down its shoulder (%.1f m/s)" % buggy.speed)
	r.destroy()


func test_a_buggy_goes_round_a_deputy_on_the_shoulder() -> void:
	var r := Road.new()
	var s := r.route.start_station + 1500.0
	r.park(s - 600.0, RouteData.LANE)
	var cruiser := Car.new()
	r.root.add_child(cruiser)
	cruiser.setup(CarStats.preset("legend"), r.route)
	cruiser.place_at(s + 40.0, 6.0)  # (where Cops parks one at a speed trap)
	cruiser.station = s + 40.0
	cruiser.lateral = 6.0
	r.traffic.other_cars.append(cruiser)
	r.traffic._add("buggy", 1.0, s)
	var buggy: Traffic.Vehicle = r.traffic.vehicles[0]
	var widest := 0.0
	var inside := INF
	for i in 60 * 30:
		r.traffic._drive(buggy, DT)
		if absf(buggy.station - cruiser.station) < 6.0:
			inside = minf(inside, buggy.offset)
		widest = maxf(widest, buggy.offset)
	var gap: float = 6.0 - inside - (cruiser.stats.body_size.x + Traffic.KINDS.buggy.width) / 2.0
	check(buggy.station > cruiser.station + 20.0, "it gets by (%.0f m past)" % (buggy.station - cruiser.station))
	check(gap > 0.3, "pulled in round it with room to spare (%.2f m between them)" % gap)
	check(absf(buggy.offset - Traffic.SHOULDER_LANE) < 0.01, "and back out on the shoulder after")
	r.traffic.other_cars.clear()
	r.destroy()


func test_a_buggy_is_seen_to_be_on_the_move() -> void:
	# A buggy at a trot (4-5 m/s) out on the shoulder read as parked: one stiff model, from a
	# car doing 70. Its horse's legs swing now and its spoked wheels turn, by how far it's gone.
	var r := Road.new()
	var s := r.route.start_station + 1500.0
	r.park(s - 400.0, RouteData.LANE)
	r.traffic._add("buggy", 1.0, s)
	var v: Traffic.Vehicle = r.traffic.vehicles[0]
	var from := v.station
	r.drive(10.0)
	check(v.station - from > 35.0 and v.station - from < 55.0, "it goes 9-11 mph down the shoulder (%.0f m in 10 s)" % (v.station - from))
	var m := v.node.mesh.surface_get_material(0) as ShaderMaterial
	check(m != null and m.shader.resource_path.ends_with("buggy.gdshader"), "drawn by buggy.gdshader")
	if m:
		check_near(float(m.get_shader_parameter("travel")), v.station - from, 0.5, "its horse's stride and wheels go by how far it's gone")
	var legs := {}
	var wheels := 0
	var arrays := v.node.mesh.surface_get_arrays(0)
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in uvs.size():
		if absf(uvs[i].x) == 1.0:
			legs[Vector2(signf(verts[i].x), uvs[i].y)] = uvs[i].x
		elif uvs[i].x == 2.0:
			wheels += 1
			check(absf(verts[i].z - uvs[i].y) <= TrafficModels.BUGGY_WHEEL + 0.05, "a wheel turns about its own axle")
	check(legs.size() == 4, "four legs swing (%d)" % legs.size())
	var fore: float = TrafficModels.BUGGY_LEGS[0]
	var hind: float = TrafficModels.BUGGY_LEGS[1]
	check(legs.get(Vector2(-1, fore)) == legs.get(Vector2(1, hind)) and legs.get(Vector2(1, fore)) == legs.get(Vector2(-1, hind))
		and legs.get(Vector2(-1, fore)) != legs.get(Vector2(1, fore)), "a trot: the diagonal pairs together, the pairs opposite")
	check(wheels > 400, "and four spoked wheels turn (%d vertices)" % wheels)
	r.destroy()
	var stopped := TrafficModels.build("buggy", RandomNumberGenerator.new())
	var still = (stopped.surface_get_material(0) as ShaderMaterial).get_shader_parameter("travel")
	check(still == null or float(still) == 0.0, "one that hasn't gone anywhere (the 4-way stop's) stands still")


func test_brake_lights_come_on_as_it_slows() -> void:
	var r := Road.new()
	var s := r.route.start_station + 1500.0
	r.park(s - 600.0, RouteData.LANE)
	r.traffic._add("car", 1.0, s)
	r.traffic._add("tractor", 1.0, s + 700.0)
	var sedan: Traffic.Vehicle = r.traffic.vehicles[0]
	var tractor: Traffic.Vehicle = r.traffic.vehicles[1]
	check(sedan.brakes != null and not sedan.brakes.visible, "a car has brake lights, off as it cruises")
	check(tractor.brakes == null, "a tractor has none")
	var lit := 0.0
	while tractor.station - sedan.station > 55.0:
		r.drive(0.5)
		lit = maxf(lit, float(sedan.brakes.visible))
	check(lit == 0.0, "off while its speed drifts on the open road (%.1f m/s)" % sedan.speed)
	for i in 10:
		r.drive(0.5)
		lit = maxf(lit, float(sedan.brakes.visible))
	check(lit == 1.0, "coming up on a tractor: on (%.1f m/s)" % sedan.speed)
	r.drive(20.0)
	check(not sedan.brakes.visible, "settled in behind it: off again (%.1f vs %.1f m/s)" % [sedan.speed, tractor.speed])
	r.destroy()


func test_spray_off_a_wet_road() -> void:
	var r := Road.new()
	var s := r.route.start_station + 1500.0
	r.park(s - 600.0, RouteData.LANE)
	r.traffic._add("car", 1.0, s)
	check(r.traffic.vehicles[0].spray == null, "a dry road: no spray")
	var storm := Condition.new()
	storm.rain = 1.0
	r.traffic.apply_condition(storm)
	r.traffic._add("semi", 1.0, s + 300.0)
	r.traffic._add("buggy", 1.0, s + 900.0)
	var semi: Traffic.Vehicle = r.traffic.vehicles[1]
	var buggy: Traffic.Vehicle = r.traffic.vehicles[2]
	check(semi.spray != null and buggy.spray == null, "in the rain a semi throws up spray, a buggy doesn't")
	check(TrafficModels.spray_material.get_shader_parameter("strength") > 0.0, "and it shows")
	r.drive(0.5)
	check(semi.spray.visible, "at %.0f m/s it's out behind it" % semi.speed)
	var long := semi.spray.scale.z
	semi.base_cruise = 5.0
	semi.wander = 0.0
	r.drive(10.0)
	check(not semi.spray.visible, "slowed to %.0f m/s, it's gone" % semi.speed)
	semi.speed = 30.0
	r.traffic._drive(semi, DT)
	check(semi.spray.scale.z > long, "faster, it trails further back")
	check(semi.spray.position.z > 8.0, "it starts from the back of the trailer (%.1f m)" % semi.spray.position.z)
	r.destroy()


func test_high_beams_dip_for_others() -> void:
	var r := Road.new()
	var s := r.route.start_station + 1500.0
	r.park(s, RouteData.LANE)
	r.car.headlights = true
	r.traffic.night = true
	for i in 70:
		r.traffic._physics_process(DT)
	check(r.car.high_beams, "an empty road at night: high beams")
	r.traffic._add("car", -1.0, s + 250.0)
	r.traffic._physics_process(DT)
	check(not r.car.high_beams, "dipped for a car coming the other way")
	r.traffic.vehicles[0].station = s - 20.0
	r.traffic._physics_process(DT)
	check(not r.car.high_beams, "not straight back on as it goes by")
	for i in 70:
		r.traffic._physics_process(DT)
	check(r.car.high_beams or r.traffic.vehicles.size() > 1, "back on a moment after")
	r.traffic.reset()
	r.traffic._add("car", 1.0, s + 60.0)
	check(not r.traffic.beams_clear(r.car), "dipped for one you're following")
	r.traffic.vehicles[0].station = s + 300.0
	check(r.traffic.beams_clear(r.car), "but not one far up the road")
	r.car.headlights = false
	r.traffic._physics_process(DT)
	check(not r.car.high_beams, "by day: none")
	r.destroy()
