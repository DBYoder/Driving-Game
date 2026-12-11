extends "res://tests/test_case.gd"
## The crop duster's plane and how it flies (docs/BACKLOG.md A10: CropDuster).

const DT := 1.0 / 60.0


## A plane over flat ground at y = 0 (no physics: the ground's a function).
func _plane() -> CropDuster:
	var plane := CropDuster.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(plane)
	plane.ground_height = func(_p: Vector3) -> float: return 0.0
	plane.collide = false
	return plane


func _fly(plane: CropDuster, seconds: float) -> void:
	for i in roundi(seconds / DT):
		plane.step(DT)


func _heading(plane: CropDuster) -> float:
	var f := -plane.global_transform.basis.z
	return atan2(f.x, -f.z)


func test_it_takes_off() -> void:
	var plane := _plane()
	plane.place_on_ground(Vector3.ZERO, Vector3.FORWARD)
	check(plane.on_ground and absf(plane.height()) < 0.01, "on its wheels")
	check_near(plane.pitch(), CropDuster.TAIL_DOWN, 0.01, "sat back on its tailwheel")
	plane.throttle_in = 1.0
	_fly(plane, 3.0)
	check(plane.on_ground and plane.throttle == 1.0 and plane.speed() > 5.0, "full power: rolling (%.0f mph)" % (plane.speed() * Hud.MPH))
	var roll := 0.0
	var tail_up := false
	while plane.on_ground and roll < 2000.0:
		plane.pitch_in = 0.6 if plane.speed() > 26.0 else 0.0
		tail_up = tail_up or absf(plane.pitch()) < 0.01
		plane.step(DT)
		roll = -plane.global_position.z
	check(tail_up, "the tail comes up rolling")
	check(not plane.on_ground and roll > 100.0 and roll < 300.0, "eased back at 58 mph, it flies off a %.0f m roll" % roll)
	check(plane.speed() > 24.0 and plane.speed() < 35.0, "at %.0f mph" % (plane.speed() * Hud.MPH))
	plane.pitch_in = 0.3
	_fly(plane, 10.0)
	check(plane.height() > 30.0 and plane.wrecked == "", "and climbs away (%.0f m up)" % plane.height())
	plane.free()


func test_it_cruises_about_level() -> void:
	var plane := _plane()
	plane.place_in_air(Vector3(0.0, 300.0, 0.0), Vector3.FORWARD, 45.0)
	_fly(plane, 20.0)
	check(absf(plane.global_position.y - 300.0) < 40.0, "hands off at cruise power, it holds about level (%.0f m)" % plane.global_position.y)
	check(plane.speed() > 38.0 and plane.speed() < 55.0, "at about 100 mph (%.0f)" % (plane.speed() * Hud.MPH))
	check(absf(plane.bank()) < 0.02, "wings level")
	plane.throttle_in = 1.0
	_fly(plane, 2.0)
	plane.throttle_in = 0.0
	var y := plane.global_position.y
	_fly(plane, 10.0)
	check(plane.global_position.y > y + 10.0, "more power: it climbs (%.0f m)" % (plane.global_position.y - y))
	plane.free()


func test_banked_it_turns() -> void:
	var plane := _plane()
	plane.place_in_air(Vector3(0.0, 300.0, 0.0), Vector3.FORWARD, 45.0)
	plane.roll_in = 1.0
	_fly(plane, 0.3)
	check(plane.bank() > deg_to_rad(15.0) and plane.bank() < deg_to_rad(30.0), "full right stick: it rolls right (%.0f° in 0.3 s)" % rad_to_deg(plane.bank()))
	_fly(plane, 3.0)
	check_near(plane.bank(), CropDuster.MAX_BANK, 0.03, "to %.0f°, and no further" % rad_to_deg(CropDuster.MAX_BANK))
	plane.roll_in = 0.5
	_fly(plane, 3.0)
	check_near(plane.bank(), CropDuster.MAX_BANK / 2.0, 0.03, "half the stick: half the bank, held")
	var h0 := _heading(plane)
	var y0 := plane.global_position.y
	_fly(plane, 3.0)
	var turned := rad_to_deg(wrapf(_heading(plane) - h0, -PI, PI))
	check(turned > 16.0 and turned < 28.0, "the nose comes round to the right (%.0f° in 3 s)" % turned)
	check(absf(plane.global_position.y - y0) < 6.0, "holding its height (%+.1f m)" % (plane.global_position.y - y0))
	plane.roll_in = 0.0
	_fly(plane, 3.0)
	check(absf(plane.bank()) < deg_to_rad(2.0), "off the stick, it rolls itself level")
	plane.roll_in = -1.0
	_fly(plane, 2.0)
	check(plane.bank() < -deg_to_rad(50.0), "and the other way")
	plane.free()


func test_too_slow_it_stalls() -> void:
	var plane := _plane()
	plane.place_in_air(Vector3(0.0, 500.0, 0.0), Vector3.FORWARD, 40.0)
	plane.throttle = 0.0
	plane.pitch_in = 1.0
	var stalled := false
	var dropped := false
	var top_pitch := -1.0
	for i in roundi(20.0 / DT):
		plane.step(DT)
		top_pitch = maxf(top_pitch, plane.pitch())
		if plane.alpha > CropDuster.STALL_ALPHA:
			stalled = true
		if stalled and plane.pitch() < top_pitch - deg_to_rad(10.0):
			dropped = true
	check(stalled, "nose up, power off: it slows to a stall")
	check(dropped, "and past the stall the nose drops, stick and all")
	check(plane.velocity.y < -5.0, "falling (%.0f m/s)" % plane.velocity.y)
	plane.pitch_in = -0.3
	plane.throttle = 1.0
	_fly(plane, 3.0)
	plane.pitch_in = 0.0
	_fly(plane, 4.0)
	check(plane.alpha < CropDuster.STALL_ALPHA and plane.speed() > 30.0 and plane.wrecked == "", "nose down and power: flying again")
	plane.free()


func test_the_wing_and_the_engine() -> void:
	check_near(CropDuster.lift_coefficient(0.0), CropDuster.CL0, 0.001, "lift at no angle")
	check(CropDuster.lift_coefficient(deg_to_rad(20.0)) < CropDuster.lift_coefficient(deg_to_rad(14.0)), "past the stall the lift falls away")
	check(CropDuster.lift_coefficient(0.05, 1.0) > CropDuster.lift_coefficient(0.05) * 1.15, "low over the ground it lifts more")
	check_near(CropDuster.lift_coefficient(0.05, CropDuster.WINGSPAN), CropDuster.lift_coefficient(0.05), 0.001, "a wingspan up, no more")
	var full := CropDuster.EMPTY_MASS + CropDuster.HOPPER_KG
	var stall := sqrt(2.0 * full * CropDuster.G / (CropDuster.RHO * CropDuster.WING_AREA * CropDuster.lift_coefficient(CropDuster.STALL_ALPHA)))
	check(stall > 22.0 and stall < 28.0, "loaded, it stalls at %.0f mph" % (stall * Hud.MPH))
	var empty := sqrt(2.0 * CropDuster.EMPTY_MASS * CropDuster.G / (CropDuster.RHO * CropDuster.WING_AREA * CropDuster.lift_coefficient(CropDuster.STALL_ALPHA)))
	check(empty < stall - 3.0, "empty, slower: %.0f mph" % (empty * Hud.MPH))
	check(CropDuster.thrust(1.0, 0.0) == CropDuster.STATIC_THRUST and CropDuster.thrust(1.0, 60.0) < CropDuster.STATIC_THRUST * 0.8, "the prop pulls hardest slow")


func test_landing_and_crashing() -> void:
	var plane := _plane()
	plane.place_in_air(Vector3(0.0, CropDuster.GEAR_HEIGHT + 3.0, 0.0), Vector3.FORWARD, 30.0)
	plane.hopper = 0.0  # (back to load up)
	plane.velocity.y = -1.0
	plane.throttle = 0.0
	plane.pitch_in = 0.15  # (eased back)
	_fly(plane, 9.0)
	check(plane.on_ground and plane.wrecked == "", "eased down empty: landed %s" % plane.wrecked)
	plane.pitch_in = 0.0
	_fly(plane, 25.0)
	check(plane.speed() < 0.5 and plane.on_ground, "and rolls to a stop on the brakes")
	check_near(plane.pitch(), CropDuster.TAIL_DOWN, 0.01, "settled on its tailwheel")
	check(absf(plane.height()) < 0.01, "on its wheels")
	plane.place_in_air(Vector3(0.0, CropDuster.GEAR_HEIGHT + 2.0, 0.0), Vector3.FORWARD, 30.0)
	plane.velocity.y = -7.0
	_fly(plane, 1.0)
	check(plane.wrecked == "Landed too hard", "dropped in: %s" % plane.wrecked)
	plane.place_in_air(Vector3(0.0, CropDuster.GEAR_HEIGHT + 1.5, 0.0), Vector3.FORWARD, 35.0)
	plane.roll_in = 0.6
	_fly(plane, 1.0)
	check(plane.wrecked == "Caught a wingtip", "banked low over the ground: %s" % plane.wrecked)
	plane.roll_in = 0.0
	var wrecks: Array = []
	plane.crashed.connect(func(r: String): wrecks.append(r))
	plane.place_in_air(Vector3(0.0, 20.0, 0.0), Vector3.FORWARD, 45.0)
	plane.pitch_in = -1.0
	_fly(plane, 5.0)
	check(wrecks.size() == 1 and plane.wrecked != "", "dived in: %s" % plane.wrecked)
	plane.free()


func test_taxiing() -> void:
	var plane := _plane()
	plane.place_on_ground(Vector3.ZERO, Vector3.FORWARD)
	plane.throttle = 0.3
	plane.roll_in = 1.0
	var h0 := _heading(plane)
	_fly(plane, 4.0)
	check(plane.on_ground and rad_to_deg(wrapf(_heading(plane) - h0, -PI, PI)) > 30.0, "the rudder steers it on the ground")
	check(absf(plane.bank()) < 0.001 and plane.wrecked == "", "level on its wheels")
	plane.free()


func test_spraying_empties_the_hopper() -> void:
	var plane := _plane()
	plane.place_on_ground(Vector3.ZERO, Vector3.FORWARD)
	plane.spray = true
	_fly(plane, 1.0)
	check(plane.hopper == 1.0, "no spraying on the ground")
	plane.place_in_air(Vector3(0.0, 300.0, 0.0), Vector3.FORWARD, 45.0)
	var full := plane.mass()
	plane.spray = true
	_fly(plane, CropDuster.SPRAY_SECONDS / 2.0)
	check_near(plane.hopper, 0.5, 0.01, "half a load in %.0f s" % (CropDuster.SPRAY_SECONDS / 2.0))
	_fly(plane, CropDuster.SPRAY_SECONDS)
	check(plane.hopper == 0.0 and not plane.spraying() and plane.mass() == full - CropDuster.HOPPER_KG, "empty: lighter, and nothing more comes out")
	plane.free()


func test_the_model() -> void:
	var plane := _plane()
	var box := AABB()
	var first := true
	for child in plane.get_children():
		var mi := child as MeshInstance3D
		if mi and mi.mesh and mi.visible:  # (not the spray: it's only up spraying)
			var b := mi.transform * mi.mesh.get_aabb()
			box = b if first else box.merge(b)
			first = false
	check_near(box.size.x, CropDuster.WINGSPAN, 0.2, "the wings span %.1f m" % box.size.x)
	check(box.size.z > 7.0 and box.size.z < 8.5, "%.1f m long" % box.size.z)
	check_near(box.position.y, -CropDuster.GEAR_HEIGHT, 0.03, "its main wheels %.2f m under it" % -box.position.y)
	plane.place_on_ground(Vector3.ZERO, Vector3.FORWARD)
	var tail := plane.to_global(Vector3(0.0, CropDuster.TAIL_WHEEL.y, CropDuster.TAIL_WHEEL.x))
	var main := plane.to_global(Vector3(0.0, -CropDuster.GEAR_HEIGHT, CropDuster.MAIN_GEAR_Z))
	check(absf(tail.y) < 0.03 and absf(main.y) < 0.03, "sitting, both the tailwheel (%.2f) and the mains (%.2f) on the ground" % [tail.y, main.y])
	plane.free()


func test_flying_into_things() -> void:
	var plane := _plane()
	plane.collide = true
	var barn := StaticBody3D.new()
	barn.collision_layer = 1 << (Car.WORLD_LAYER - 1)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(30.0, 14.0, 10.0)
	barn.add_child(shape)
	barn.position = Vector3(0.0, 7.0, -60.0)  # (before it's in the world: a static body's not moved after)
	(Engine.get_main_loop() as SceneTree).root.add_child(barn)
	plane.place_in_air(Vector3(0.0, 8.0, 0.0), Vector3.FORWARD, 40.0)
	_fly(plane, 3.0)
	check(plane.wrecked == "Flew into a building", "low, into a barn: %s" % plane.wrecked)
	check(plane.global_position.z > -56.0, "and stopped at its wall (%.1f)" % plane.global_position.z)
	barn.set_meta("what", "a power pole")
	plane.place_in_air(Vector3(0.0, 8.0, 0.0), Vector3.FORWARD, 40.0)
	_fly(plane, 3.0)
	check(plane.wrecked == "Flew into a power pole", "what it's called: %s" % plane.wrecked)
	plane.place_in_air(Vector3(0.0, 30.0, 0.0), Vector3.FORWARD, 40.0)
	_fly(plane, 2.0)
	check(plane.wrecked == "" and plane.global_position.z < -70.0, "high enough, over it")
	barn.free()
	plane.free()
