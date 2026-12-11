extends "res://tests/test_case.gd"
## The crop duster and what's living out there (docs/BACKLOG.md A15): cattle spooked by a low
## pass trot away from it (Livestock.scare) and stay in their pasture, the flock follows the
## plane, a bird in its way is a bird strike (the engine coughs, the windshield cracks: not a
## crash), and spooking a herd again and again on a job is a complaint.

const DT := 1.0 / 60.0

var route := RouteData.load_from(Routes.dir("highway1"))


func _livestock() -> Livestock:
	var l := Livestock.new()
	var car := Car.new()
	l.add_child(car)
	(Engine.get_main_loop() as SceneTree).root.add_child(l)
	l.setup(route, Fields.new(route), car)
	return l


## A cow out in a pasture, with the stretches built round it (the first herd up the road).
func _a_cow(l: Livestock) -> Dictionary:
	var s := route.start_station
	while s < route.length:
		l.car.station = s
		l.refresh()
		for cattle: Array in l._cattle.values():
			if not cattle.is_empty():
				return cattle[0]
		s += Livestock.CHUNK_LENGTH * 4.0
	return {}


func _plane() -> CropDuster:
	var plane := CropDuster.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(plane)
	plane.ground_height = func(_p: Vector3) -> float: return 0.0
	return plane


func test_cattle_trot_away_from_a_low_pass() -> void:
	var l := _livestock()
	var cow := _a_cow(l)
	check(not cow.is_empty(), "a herd somewhere along the road")
	var at: Vector3 = (cow.xf as Transform3D).origin
	var plane := at + Vector3(-20.0, 0.0, 0.0)  # (just west of it)
	check(l.scare(plane, Livestock.SCARE_HEIGHT + 5.0) == 0, "too high to bother them")
	var spooked := l.scare(plane, 6.0)
	check(spooked >= 1 and cow.left > 0.0, "low and close: spooked (%d head)" % spooked)
	check(l.scare(plane, 6.0) == 0, "the same ones again while they're running: not counted twice")
	var spots := []  # (each cow and where it was)
	var running := []
	for cattle: Array in l._cattle.values():
		for c: Dictionary in cattle:
			var p: Vector3 = (c.xf as Transform3D).origin
			spots.append([c, p])
			var close := Vector2(p.x - plane.x, p.z - plane.z).length() <= Livestock.SCARE_RADIUS
			check(close == (c.left > 0.0), "the ones close under it spooked, and only those (%.0f m off)" % Vector2(p.x - plane.x, p.z - plane.z).length())
			if c.left > 0.0:
				running.append(c)
	check(running.size() == spooked, "as many as it said")
	for i in int((Livestock.RUN_SECONDS + 1.0) / 0.1):
		l._process(0.1)
	var now: Vector3 = (cow.xf as Transform3D).origin
	check(Vector2(now.x - plane.x, now.z - plane.z).length() > Vector2(at.x - plane.x, at.z - plane.z).length() + 2.0,
		"it trotted away from the plane (%.0f m to %.0f m)" % [Vector2(at.x - plane.x, at.z - plane.z).length(), Vector2(now.x - plane.x, now.z - plane.z).length()])
	check(now.distance_to(at) <= Livestock.TROT * Livestock.RUN_SECONDS + 0.5, "a trot, not a stampede (%.1f m)" % now.distance_to(at))
	check(l._running.is_empty() and cow.left == 0.0, "and stopped again")
	var moved := 0
	for spot: Array in spots:
		var c: Dictionary = spot[0]
		var p: Vector3 = (c.xf as Transform3D).origin
		if p.distance_to(spot[1]) > 0.01:
			moved += 1
			check(running.any(func(r: Dictionary) -> bool: return is_same(r, c)), "only the spooked ones moved")
			check(l._pasture(p), "still in the pasture")
			check(absf(p.y - route.terrain.height_at(p.x, p.z)) < 0.01, "on the ground")
	check(moved >= 1, "they moved (%d of %d)" % [moved, spooked])
	l.car.station += Livestock.VISIBLE_RADIUS * 3.0
	l.refresh()
	check(l._running.is_empty() and not l._cattle.values().any(func(c: Array) -> bool: return c.has(cow)), "dropped with its stretch")
	l.free()


func test_the_flock_and_the_herds_follow_the_plane() -> void:
	var l := _livestock()
	l.apply_condition(Condition.preset("summer"))
	l.car.station = route.start_station
	var s := route.start_station + 6000.0
	var plane := Node3D.new()
	l.add_child(plane)
	plane.global_position = route.position_at(s) + route.right_at(s) * 100.0 + Vector3.UP * 40.0
	var along := route.position_at(s + 10.0) - route.position_at(s)
	plane.look_at(plane.global_position + Vector3(along.x, 0.0, along.z))
	l.follow(plane)
	l._process(0.1)
	check(absf(l._station - s) < 100.0, "the herds kept round the plane's stretch of road (%.0f, it's at %.0f)" % [l._station, s])
	for c: int in l._chunks:
		check(absf(c * Livestock.CHUNK_LENGTH - s) < Livestock.VISIBLE_RADIUS + Livestock.CHUNK_LENGTH, "the stretches near it")
	var off := l._anchor - plane.global_position
	var ahead := off.dot(-plane.global_basis.z)
	check(ahead >= Livestock.FLOCK_AHEAD_FLYING.x - 1.0 and ahead <= Livestock.FLOCK_AHEAD_FLYING.y + 1.0,
		"the flock's up ahead of it (%.0f m)" % ahead)
	var first := l._anchor
	plane.global_position += -plane.global_basis.z * (Livestock.FLOCK_AHEAD_FLYING.y + Livestock.FLOCK_BEHIND_FLYING + 100.0)
	l._process(0.1)
	check(l._anchor.distance_to(first) > 100.0 and (l._anchor - plane.global_position).dot(-plane.global_basis.z) > 0.0,
		"once it's flown on past, up ahead again")
	l.follow(null)
	l._process(0.1)
	check(l._station == l.car.station and l._anchor_station > l.car.station, "back with the car when it lands")
	l.free()


func test_a_bird_strike() -> void:
	var plane := _plane()
	var still := _plane()
	for p: CropDuster in [plane, still]:
		p.place_in_air(Vector3(0, 40, 0), Vector3.FORWARD, 45.0)
		p.throttle = 0.8
	var struck := []
	plane.bird_struck.connect(func(): struck.append(true))
	check(plane.power() == 1.0 and not plane.cracked, "all its power")
	check(plane.strike_bird() and struck.size() == 1, "a bird strike")
	check(not plane.strike_bird() and struck.size() == 1, "one at a time")
	check(plane.cracked, "the windshield's cracked")
	var least := 1.0
	var most := 0.0
	var sum := 0.0
	var n := int(CropDuster.COUGH_SECONDS / DT) - 1
	for i in n:
		plane.step(DT)
		still.step(DT)
		least = minf(least, plane.power())
		most = maxf(most, plane.power())
		sum += plane.power()
	check(sum / n < 0.5 and most - least > 0.2, "the engine coughs: %.0f%% of its power, sputtering %.0f-%.0f%%" % [sum / n * 100.0, least * 100.0, most * 100.0])
	check(plane.speed() < still.speed() - 2.0, "losing speed (%.0f against %.0f mph)" % [plane.speed() * 2.237, still.speed() * 2.237])
	for i in 30:
		plane.step(DT)
	check(plane.power() == 1.0 and plane.wrecked == "", "then it catches again: not a crash")
	check(plane.cracked, "the crack stays")
	check(plane.strike_bird(), "and another bird can hit it")
	plane.place_on_ground(Vector3(0, 0, 0), Vector3.FORWARD)
	check(not plane.cracked and plane.power() == 1.0, "back on the strip: a new windshield")
	var sound := PlaneSound.new()
	check(PlaneSound.rpm_for(0.8 * 0.35, 40.0) < PlaneSound.rpm_for(0.8, 40.0), "the engine's note drops with its power")
	sound.free()
	plane.free()
	still.free()


func test_flying_into_the_flock_and_over_the_herd() -> void:
	var l := _livestock()
	l.apply_condition(Condition.preset("summer"))
	var cow := _a_cow(l)
	l._process(0.1)
	var flight := Flight.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(flight)
	flight.setup(route, {}, l.fields)
	flight.livestock = l
	flight.order = WorkOrder.new(Rect2(0, 0, 400, 200), Fields.CORN, "Test's west 20")
	flight.order.neighbor = "Brucklin"
	var bird := l._bird_at(0, l._t)
	flight.plane.place_in_air(bird + Vector3(0, 0, Flight.NOSE), Vector3.FORWARD, 45.0)
	flight._wildlife()
	check(flight.plane.cough > 0.0 and flight.hud._message.text == "Bird strike!", "a bird in front of the nose: a bird strike (\"%s\")" % flight.hud._message.text)
	flight.plane.place_in_air(bird + Vector3(40, 0, 0), Vector3.FORWARD, 45.0)
	flight._wildlife()
	check(flight.plane.cough == 0.0, "the flock off to the side: nothing")
	var at: Vector3 = (cow.xf as Transform3D).origin
	flight.plane.place_in_air(at + Vector3(-15, 8, 0), Vector3.FORWARD, 45.0)
	flight.plane.ground_height = func(_p: Vector3) -> float: return at.y
	flight._wildlife()
	var buzzed := flight.order.buzzed
	check(buzzed >= 1 and flight.hud._message.text == "Spooked the cattle!", "a low pass over the herd: spooked (%d head)" % buzzed)
	check(flight.order.complaints().is_empty(), "once: no complaint")
	flight.order.buzzed = WorkOrder.BUZZED
	var said: Array = flight.order.complaints()
	check(said.size() == 1 and said[0][0] == "cattle" and said[0][1] == "The Brucklins' cattle got spooked" and said[0][2] == WorkOrder.FINES.cattle,
		"again and again: the Brucklins complain (%s)" % [said])
	check_near(flight.order.pay().fines, WorkOrder.FINES.cattle, 0.01, "and it's fined")
	flight.plane.place_on_ground(at + Vector3(-15, 0, 0), Vector3.FORWARD)
	flight.order.buzzed = 0
	for c: Dictionary in l._running.duplicate():
		c.left = 0.0
	l._running.clear()
	flight._wildlife()
	check(flight.order.buzzed == 0, "taxiing past: they're used to that")
	flight.free()
	l.free()


func test_the_cracked_windshield_in_the_cockpit() -> void:
	var plane := _plane()
	var hud := FlightHud.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(hud)
	hud.setup(plane)
	hud.visible = true
	plane.place_in_air(Vector3(0, 40, 0), Vector3.FORWARD, 45.0)
	hud._process(0.1)
	check(not hud._crack.visible, "no crack")
	plane.strike_bird()
	hud._process(0.1)
	check(not hud._crack.visible, "from behind it you can't see the windshield")
	hud.show_view("Cockpit")
	hud._process(0.1)
	check(hud._crack.visible, "from the cockpit: cracked")
	hud.show_view("Chase")
	hud._process(0.1)
	check(not hud._crack.visible, "and behind again")
	hud.free()
	plane.free()
