extends "res://tests/test_case.gd"
## A drone job (scripts/drone/drone_flight.gd, BACKLOG A21): the truck parked by the job's
## strip with the drone on its pad, the battery and the tank at the truck, paid on the pad
## with the strip done, a crash back on the pad, out of sight, the next job somewhere else.

const TICK := 1.0 / 60.0

var hw22 := RouteData.load_from(Routes.dir("highway22"))


func _flight() -> Array:
	var landmarks := Landmarks.new()
	landmarks.setup(hw22)
	var flight := DroneFlight.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(flight)
	flight.setup(hw22, landmarks.airpark)
	flight.day = "2026-07-13"
	flight.begin()
	return [landmarks, flight]


func _done(made: Array) -> void:
	(made[1] as Node).free()
	(made[0] as Node).free()


## `seconds` of the job, a tick at a time (the drone, then the job).
func _run(flight: DroneFlight, seconds: float) -> void:
	for i in roundi(seconds / TICK):
		flight.drone.step(TICK)
		flight._physics_process(TICK)


func test_a_job_by_its_truck() -> void:
	var made := _flight()
	var flight: DroneFlight = made[1]
	var order := flight.order
	check(flight.active and order != null and order.machine == "drone", "a drone job")
	if order == null:
		_done(made)
		return
	var pad := flight.truck.pad()
	var off := order.rect.grow(DroneJob.TRUCK_OUT[-1] + 8.0)
	check(off.has_point(Vector2(pad.x, pad.z)) and not order.rect.has_point(Vector2(pad.x, pad.z)),
		"the truck's pad just off the strip (%.0f m from its middle)" % order.rect.get_center().distance_to(Vector2(pad.x, pad.z)))
	var eye := flight.truck.pilot_eye()
	check(DroneJob.off_the_crop(hw22, flight.fields, Vector2(eye.x, eye.z)) and DroneJob.off_the_crop(hw22, flight.fields, Vector2(pad.x, pad.z)),
		"the truck, its pad and the pilot off the crop (%s, %.0f m from the road)" % [flight.fields.crop_at(eye.x, eye.z),
		CornField.clearance(hw22.terrain, eye.x, eye.z)])
	var to_field := Vector3(order.rect.get_center().x, 0.0, order.rect.get_center().y) - flight.truck.global_position
	var pad_side := pad - flight.truck.global_position
	check(Vector2(to_field.x, to_field.z).dot(Vector2(pad_side.x, pad_side.z)) > 0.0, "the pad on the field's side of the truck")
	check(flight.on_pad() and not flight.drone.motors and flight.drone.tank == 1.0 and flight.drone.battery == 1.0,
		"the drone on the pad, full")
	var to := Vector2(to_field.x, to_field.z).normalized()
	var nose := Vector2(flight.drone.forward().x, flight.drone.forward().z)
	check(nose.dot(to) > 0.9, "facing the field")
	check(flight.camera.view_name() == "From the truck" and flight.camera.eye.distance_to(flight.truck.pilot_eye()) < 0.01,
		"the pilot's view from the truck")
	check(order.wind.is_equal_approx(Wind.for_day("2026-07-13")) and flight.drone.wind.is_equal_approx(Vector3(order.wind.x, 0.0, order.wind.y)),
		"the day's wind on the job and the drone")
	_done(made)


func test_the_crop_under_it() -> void:
	var made := _flight()
	var flight: DroneFlight = made[1]
	var c := flight.order.rect.get_center()
	var top := CornCanopy.HEIGHT if flight.order.crop == Fields.CORN else 0.3
	check(flight.drone.canopy.call(c.x, c.y) == top, "the radar reads the crop's top under the strip (%.1f m)" % flight.drone.canopy.call(c.x, c.y))
	var pad := flight.truck.pad()
	check(flight.drone.canopy.call(pad.x, pad.z) == 0.0, "and the ground by the truck")
	_done(made)


func test_at_the_truck() -> void:
	var made := _flight()
	var flight: DroneFlight = made[1]
	var drone := flight.drone
	drone.tank = 0.0
	drone.battery = 0.35
	_run(flight, DroneFlight.SWAP - 1.0)
	check(drone.battery == 0.35 and flight.hud.loading, "landed, the battery's swapped... (%.2f)" % drone.battery)
	_run(flight, 2.0)
	check(drone.battery == 1.0, "...after %d s" % roundi(DroneFlight.SWAP))
	check_near(drone.tank, (DroneFlight.SWAP + 1.0) / DroneFlight.FILL, 0.02, "and the tank fills as it's swapped")
	_run(flight, DroneFlight.FILL)
	check(drone.tank == 1.0 and not flight.hud.loading, "full in %d s" % roundi(DroneFlight.FILL))
	# Not with the motors running.
	drone.tank = 0.5
	drone.motors = true
	flight._work(1.0)
	check(drone.tank == 0.5, "nothing while the motors run")
	_done(made)


func test_paid_on_the_pad() -> void:
	var made := _flight()
	var flight: DroneFlight = made[1]
	var paid := []
	flight.job_done.connect(func(o: WorkOrder): paid.append(o))
	var order := flight.order
	order.wet = order.cols * order.rows
	order.on_field = 1.0
	flight.drone.place_in_air(flight.drone.global_position + Vector3(0.0, 4.0, 0.0), flight.drone.forward())
	_run(flight, 0.1)
	check(paid.is_empty(), "not paid in the air over the pad")
	flight.reset()
	_run(flight, 0.1)
	check(paid == [order] and flight.paid, "the strip done, landed on the pad: paid")
	_run(flight, 0.5)
	check(paid.size() == 1, "once")
	check(order.pay().total > 0.0 and order.par() > 300.0 and order.par() < 900.0,
		"%s for %.1f acres, par %s" % [DusterRecords.money(order.pay().total), order.acres(), WorkOrder.clock(order.par())])
	_done(made)


func test_a_crash() -> void:
	var made := _flight()
	var flight: DroneFlight = made[1]
	var why := []
	flight.crashed.connect(func(r: String): why.append(r))
	var drone := flight.drone
	drone.place_in_air(drone.global_position + Vector3(0.0, 8.0, 0.0), drone.forward())
	drone.crash("Flew into a tree")
	check(why == ["Flew into a tree"] and flight.order.crashes == 1, "a crash, on the job")
	check(flight.hud._message.text == "Flew into a tree", "the gauges say so")
	check(flight.order.pay().crashes == DroneJob.CRASH_COST, "its parts cost $%d" % roundi(DroneJob.CRASH_COST))
	_run(flight, DroneFlight.RESET_AFTER - 0.5)
	check(drone.wrecked != "", "still down a few seconds")
	_run(flight, 1.0)
	check(drone.wrecked == "" and flight.on_pad() and drone.mode == "M+", "then a drone on the pad again")
	_done(made)


func test_out_of_sight() -> void:
	var made := _flight()
	var flight: DroneFlight = made[1]
	var drone := flight.drone
	var away := (Vector3(flight.order.rect.get_center().x, 0.0, flight.order.rect.get_center().y) - flight.truck.global_position).normalized()
	var p := flight.camera.eye + away * (DroneFlight.SIGHT + 30.0)
	p.y = hw22.terrain.height_at(p.x, p.z) + 20.0
	drone.place_in_air(p, away)
	flight._physics_process(TICK)
	check(flight.hud.warning.contains("keep it in sight"), "past %d m from the pilot: \"%s\"" % [roundi(DroneFlight.SIGHT), flight.hud.warning])
	drone.place_in_air(flight.camera.eye + away * 60.0 + Vector3.UP * 20.0, away)
	flight._physics_process(TICK)
	check(flight.hud.warning == "", "back in sight")
	_done(made)


func test_the_next_job() -> void:
	var made := _flight()
	var flight: DroneFlight = made[1]
	var first := flight.order
	var at := flight.truck.global_position
	flight.next_job()
	flight.reset()
	check(flight.order != first and flight.order.rect != first.rect and flight.order.wet == 0, "another strip: %s" % flight.order.title)
	check(flight.truck.global_position.distance_to(at) > 50.0 and flight.on_pad(), "the truck there, the drone on its pad")
	flight.finish()
	check(not flight.active and not flight.drone.visible and not flight.truck.visible and not flight.hud.visible and flight.order == null,
		"done: all put away")
	_done(made)


func test_the_swath_across_the_way_it_goes() -> void:
	var made := _flight()
	var flight: DroneFlight = made[1]
	var drone := flight.drone
	var order := flight.order
	var r := order.rect
	var long_x := r.size.x >= r.size.y
	var along := Vector3(1.0, 0.0, 0.0) if long_x else Vector3(0.0, 0.0, 1.0)
	var side := Vector3(along.z, 0.0, along.x)
	var c := r.get_center()
	var start := Vector3(c.x, 0.0, c.y) - along * 40.0
	start.y = drone.surface(start) + SprayDrone.LEGS + SprayDrone.HOLD
	# Nose across the pass, flown sideways along it (the right stick to the side).
	drone.place_in_air(start, side)
	drone.wind = Vector3.ZERO
	drone.velocity = along * SprayDrone.MPLUS_SPEED
	drone.side_in = -1.0 if drone.right().dot(along) < 0.0 else 1.0
	drone.spray = true
	flight.pilot = null
	drone.driver = null
	_run(flight, 8.0)
	var rows := {}
	for k in order.cols * order.rows:
		if order.coats[k] > 0:
			rows[(k / order.cols) if long_x else (k % order.cols)] = true
	check(rows.size() >= 2, "flown sideways, its swath's still across the way it goes (%d rows of %d m cells, %.0f m flown)"
		% [rows.size(), roundi(WorkOrder.CELL), drone.global_position.distance_to(start)])
	_done(made)
