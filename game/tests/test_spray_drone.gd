extends "res://tests/test_case.gd"
## The DJI Agras T25 and how it flies (docs/BACKLOG.md A21): position mode (it holds its place
## hands off, in the wind it can), the radar's height over the crop in M+ and the barometer's
## in Manual, its speeds, the tank sprayed by the acre and the battery by the weight, taking
## off and landing, and what it can fly into. And the hangar selling it.

const DT := 1.0 / 60.0
const DIR := "user://test_spray_drone"


func _drone(ground := func(_p: Vector3) -> float: return 0.0) -> SprayDrone:
	var d := SprayDrone.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(d)
	d.ground_height = ground
	d.collide = false
	return d


func _fly(d: SprayDrone, seconds: float) -> void:
	for i in int(seconds / DT):
		d.step(DT)


func test_it_hovers_hands_off() -> void:
	var d := _drone()
	d.place_in_air(Vector3(10, 3.5, 20), Vector3.FORWARD)
	check(is_equal_approx(d.height(), 3.0) and is_equal_approx(d.hold, 3.0), "3 m over the ground (%.2f)" % d.height())
	_fly(d, 10.0)
	check(d.global_position.distance_to(Vector3(10, 3.5, 20)) < 0.05 and d.speed() < 0.01 and d.wrecked == "", "hands off: it hovers where it is")
	# A breeze it holds against; past its limit it's carried.
	d.wind = Vector3(4.5, 0, 0)
	_fly(d, 10.0)
	check(d.global_position.distance_to(Vector3(10, 3.5, 20)) < 0.05, "in 10 mph of wind: still where it was")
	d.wind = Vector3(SprayDrone.WIND_LIMIT + 2.0, 0, 0)
	_fly(d, 10.0)
	check(d.velocity.x > 1.9 and d.velocity.x < 2.1 and d.global_position.x > 25.0, "past 6 m/s of wind: carried with what it can't hold (%.1f m/s)" % d.velocity.x)
	d.free()


func test_the_sticks() -> void:
	var d := _drone()
	d.place_in_air(Vector3(0, 3.5, 0), Vector3.FORWARD)
	d.forward_in = 1.0
	_fly(d, 1.0)
	var early := d.speed()
	_fly(d, 4.0)
	check(early > 2.5 and early < 3.5 and is_equal_approx(d.speed(), SprayDrone.MPLUS_SPEED), "M+: 7 m/s, about 3 m/s² to get there (%.1f after a second)" % early)
	check(d.velocity.z < -6.9 and absf(d.velocity.x) < 0.01, "forward's its nose's way (north)")
	check(d.global_basis.z.y > 0.1 and d.global_basis.z.y < sin(SprayDrone.MAX_TILT) + 0.01,
		"leaning into it, nose down (%.0f°)" % rad_to_deg(asin(d.global_basis.z.y)))
	d.forward_in = 0.0
	var from := d.global_position
	_fly(d, 4.0)
	var stopped := d.global_position.distance_to(from)
	check(d.speed() < 0.01 and stopped > 6.0 and stopped < 14.0, "let go: it brakes to a hover in %.1f m" % stopped)
	# Sideways, turning, Manual's 10 m/s.
	d.side_in = 1.0
	_fly(d, 4.0)
	check(d.velocity.x > 6.9, "the right stick right: sideways to the right")
	d.side_in = 0.0
	d.yaw_in = 1.0
	_fly(d, 1.0)
	check(absf(d.heading + PI / 2.0) < 0.05 and d.forward().dot(Vector3.RIGHT) > 0.99, "a second on the left stick: turned 90° right (%.2f)" % d.heading)
	d.yaw_in = 0.0
	d.mode = "Manual"
	d.forward_in = 1.0
	_fly(d, 6.0)
	check(is_equal_approx(d.speed(), SprayDrone.MAX_SPEED) and d.velocity.x > 9.9, "Manual: 10 m/s, east now")
	d.free()


func test_the_height_it_holds() -> void:
	# Ground rising 1 in 10 to the north, corn on it from z < -50.
	var d := _drone(func(p: Vector3) -> float: return maxf(-p.z, 0.0) * 0.1)
	d.canopy = func(_x: float, z: float) -> float: return 2.4 if z < -50.0 else 0.0
	d.place_in_air(Vector3(0, 3.5, 0), Vector3.FORWARD)
	d.forward_in = 1.0
	_fly(d, 20.0)
	check(d.global_position.z < -100.0 and absf(d.height() - 3.0) < 0.5 and d.wrecked == "",
		"M+: the radar holds it 3 m over the corn's top, up the hill (%.2f m)" % d.height())
	check(absf(d.global_position.y - (-d.global_position.z * 0.1 + 2.4 + 3.5)) < 0.5, "that's over the corn, not the ground")
	d.forward_in = 0.0
	d.climb_in = 1.0
	_fly(d, 1.0)
	d.climb_in = 0.0
	_fly(d, 3.0)
	check(absf(d.hold - 7.0) < 0.1 and absf(d.height() - 7.0) < 0.2, "the left stick up a second: 4 m higher over it (%.1f)" % d.height())
	# Manual holds its height over sea level: on up the hill, the ground comes up to it.
	d.mode = "Manual"
	d.altitude = d.global_position.y
	d.forward_in = 1.0
	_fly(d, 15.0)
	check(d.wrecked != "", "Manual up a hill: into it (%s)" % d.wrecked)
	d.free()


func test_take_off_and_land() -> void:
	var d := _drone()
	d.place_on_ground(Vector3(5, 0, 5), Vector3.RIGHT)
	check(d.on_ground and not d.motors and is_equal_approx(d.global_position.y, SprayDrone.LEGS) and d.forward().dot(Vector3.RIGHT) > 0.99,
		"on its skids, facing east, the motors off")
	_fly(d, 1.0)
	check(d.on_ground and d.global_position.y == SprayDrone.LEGS, "hands off: it sits")
	d.climb_in = 1.0
	_fly(d, 0.5)
	d.climb_in = 0.0
	_fly(d, 4.0)
	check(not d.on_ground and d.motors and absf(d.height() - SprayDrone.HOLD - 2.0) < 0.3, "left stick up: off, and up to the height it's held at (%.1f)" % d.height())
	d.climb_in = -1.0
	_fly(d, 8.0)
	check(d.on_ground and d.wrecked == "" and not d.motors, "left stick down: down to 0 over the ground, and landed; the motors stop")
	# Too fast at the ground: a crash.
	d.place_in_air(Vector3(0, 4.0, 0), Vector3.FORWARD)
	d.mode = "Manual"
	d.forward_in = 1.0
	d.climb_in = -1.0
	_fly(d, 4.0)
	check(d.wrecked == "Hit the ground", "into the ground at speed: %s" % d.wrecked)
	d.free()


func test_the_tank_and_the_battery() -> void:
	var d := _drone()
	d.place_in_air(Vector3(0, 3.5, 0), Vector3.FORWARD)
	check(absf(SprayDrone.TANK_AREA / WorkOrder.ACRE - 2.64) < 0.01, "a tank does 2.6 acres at 2 gallons an acre")
	d.spray = true
	_fly(d, 2.0)
	check(d.tank == 1.0 and d.sprayed == 0.0, "spraying, hovering: nothing out (the flow follows the speed)")
	d.forward_in = 1.0
	_fly(d, 3.0)
	d.tank = 1.0
	_fly(d, 10.0)
	var area := (1.0 - d.tank) * SprayDrone.TANK_AREA
	check(absf(area - SprayDrone.SWATH * SprayDrone.MPLUS_SPEED * 10.0) < 5.0, "10 s at 7 m/s: 490 m² sprayed (%.0f)" % area)
	check(absf(d.sprayed - SprayDrone.SWATH * SprayDrone.MPLUS_SPEED * DT) < 0.01, "and a tick's worth each tick")
	d.tank = 1.0
	d.battery = 1.0
	var t := 0.0
	while d.tank > 0.0 and t < 600.0:
		d.step(DT)
		t += DT
	check(absf(t - SprayDrone.TANK_AREA / (SprayDrone.SWATH * SprayDrone.MPLUS_SPEED)) < 1.0, "a tank lasts %.0f s at full speed" % t)
	check(d.battery > 0.55 and d.battery < 0.75, "...and that's about a third of a battery (%.2f left)" % d.battery)
	# Hovering: full, about 8 minutes; empty, longer.
	d.spray = false
	d.forward_in = 0.0
	_fly(d, 4.0)
	d.tank = 1.0
	var full := d.drain()
	d.tank = 0.0
	var empty := d.drain()
	check(absf(1.0 / full - SprayDrone.HOVER_FULL) < 1.0 and 1.0 / empty > 900.0 and 1.0 / empty < 1100.0,
		"a battery hovering: %d s full, %d s empty" % [roundi(1.0 / full), roundi(1.0 / empty)])
	# Low: it comes down by itself; flat, it falls.
	d.battery = SprayDrone.CRITICAL - 0.01
	d.forward_in = 1.0
	_fly(d, 6.0)
	check(d.on_ground and d.wrecked == "" and d.speed() == 0.0, "under 10%: it stops and comes down where it is")
	d.climb_in = 1.0
	_fly(d, 1.0)
	check(d.on_ground and not d.motors, "and won't take off again on it")
	d.place_in_air(Vector3(0, 20, 0), Vector3.FORWARD)
	d.battery = 0.0005
	_fly(d, 1.0)
	check(d.wrecked == "The battery went flat", "flat in the air: %s" % d.wrecked)
	d.free()


func test_what_it_flies_into() -> void:
	var hw22 := RouteData.load_from(Routes.dir("highway22"))
	var trees := hw22.trees
	var k := -1
	for i in trees.size() / 5:
		if trees[i * 5 + 2] > 14.0 and Scenery.crown_radius(trees, i) > 4.0 and trees[i * 5 + 4] < 0.5 \
				and not is_nan(hw22.terrain.height_at(trees[i * 5], trees[i * 5 + 1])):
			k = i
			break
	check(k >= 0, "a big broadleaf tree on Highway 22")
	if k < 0:
		return
	var tree := Vector3(trees[k * 5], 0.0, trees[k * 5 + 1])
	tree.y = hw22.terrain.height_at(tree.x, tree.z) + trees[k * 5 + 2] * 0.65
	var air := Airspace.new(hw22)
	check(air.in_a_crown([tree]), "its crown")
	var d := _drone(func(p: Vector3) -> float: return hw22.terrain.height_at(p.x, p.z))
	d.airspace = air
	d.place_in_air(tree + Vector3(0, 0, 40), Vector3.FORWARD)
	d.forward_in = 1.0
	_fly(d, 12.0)
	var off := Vector2(d.global_position.x - tree.x, d.global_position.z - tree.z).length()
	check(d.wrecked == "" and d.speed() < 0.05 and d.braking and off > Scenery.crown_radius(trees, k) * Airspace.CROWN_SOLID,
		"the radar stops it short of a tree's crown (%.1f m from its trunk)" % off)
	d.forward_in = 0.0
	d.side_in = 1.0
	_fly(d, 1.0)
	check(d.speed() > 2.0 and not d.braking and d.wrecked == "", "and it'll go round it")
	d.free()
	var hangar := Node3D.new()  # (a wall, solid, as the world's are)
	(Engine.get_main_loop() as SceneTree).root.add_child(hangar)
	var wall := StaticBody3D.new()
	wall.collision_layer = 1 << (Car.WORLD_LAYER - 1)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40, 20, 1)
	shape.shape = box
	wall.add_child(shape)
	wall.position = Vector3(0, 10, -40)
	hangar.add_child(wall)
	d = _drone()
	d.collide = true
	await (Engine.get_main_loop() as SceneTree).physics_frame
	d.place_in_air(Vector3(0, 4.0, 0), Vector3.FORWARD)
	d.forward_in = 1.0
	_fly(d, 12.0)
	check(d.wrecked == "" and d.braking and d.global_position.z > -39.0, "and short of a wall (%.1f m off)" % (d.global_position.z + 39.5))
	d.mode = "Manual"
	d.free()
	hangar.free()


func test_sold_in_the_hangar() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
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
	menus.open_duster(menus.hub)
	var title := menus.duster_title
	var flew := []
	menus.fly_drone.connect(func(kind: String): flew.append(kind))
	title.open(Menus._line(title, "drone"))
	title.accept()
	check(flew.is_empty() and title._subtitle.text == "Drone jobs need a drone: the hangar sells one, once you've passed Part 107",
		"Drone jobs, with no drone: %s" % title._subtitle.text)
	hg.open()
	var line := func() -> String: return String(hg.hangar.items[Menus._line(hg.hangar, "t25")].text)
	check(line.call() == "The DJI Agras T25, a 20 L spray drone ready to fly: $18,989 on the farm's line, with Part 107", line.call())
	check(hg.buy_drone("t25") == "A drone's pilot needs the Part 107 certificate first: take the test" and Drones.owned(records).is_empty(),
		"not without the certificate")
	Part107.record(records, "2026-12-10")
	hg.open()
	check(line.call() == "The DJI Agras T25, a 20 L spray drone ready to fly: $18,989 on the farm's line", line.call())
	hg.hangar.open(Menus._line(hg.hangar, "t25"))
	hg.hangar.accept()
	check(hg.hangar._subtitle.text == "Bought the DJI Agras T25 on the farm's line: fly it from Crop dusting's screen", hg.hangar._subtitle.text)
	check(fm.farm.cash == 4000.0 - 18989.0 and fm.farm.notes[0].contains("a DJI Agras T25 spray drone"), "financed: $%d on the loan" % -fm.farm.cash)
	check(Drones.owned(records) == {"t25": true} and line.call() == "The DJI Agras T25 spray drone: yours", line.call())
	check(hg.buy_drone("t25") == "The DJI Agras T25's yours already" and fm.farm.cash == 4000.0 - 18989.0, "once")
	check(hg.hangar.fits(), "the hangar fits 720 high with it (%d)" % hg.hangar._panel.get_combined_minimum_size().y)
	hg.hangar.back()
	check(title.visible and title.selected_id() == "hangar", "back to Crop dusting")
	title.open(Menus._line(title, "drone"))
	title.accept()
	check(flew == ["strip"], "Drone jobs: out to fly it")
	# Not past the line.
	fm.farm.cash = -fm.farm.bank.line + 10000.0
	Drones.add(records, "t25")
	var cfg := ConfigFile.new()
	cfg.load(records)
	cfg.set_value(DusterRecords.SECTION, "drone_t25", false)
	cfg.save(records)
	check(hg.buy_drone("t25").ends_with("it'd be over your line") and Drones.owned(records).is_empty(), "not past the farm's line")
	menus.free()
	check(Drones.owned("").is_empty(), "no records (tests): none")
