extends "res://tests/test_case.gd"
## The drone's jobs (docs/BACKLOG.md A21): strips of a field against a farmyard, the creek or
## the road, near the airpark, the truck parked beside each; the drone's par and pay.

var hw22 := RouteData.load_from(Routes.dir("highway22"))


func _airpark() -> Dictionary:
	var h := hw22.terrain.height_at(3164.0, -1820.0)
	return {"a": Vector3(3164.0, h, -2080.0), "b": Vector3(3164.0, h, -1560.0)}


func test_the_jobs() -> void:
	var fields := Fields.new(hw22)
	var t := Time.get_ticks_msec()
	var spots := DroneJob.candidates(hw22, fields, _airpark())
	var ms := Time.get_ticks_msec() - t
	var by := {}
	for s: Dictionary in spots:
		by[s.by] = by.get(s.by, 0) + 1
	print("    (%d strips in %d ms: %s)" % [spots.size(), ms, by])
	check(spots.size() >= 6 and by.size() >= 2, "drone jobs by the airpark, of more than one kind: %s" % [by])
	check(DroneJob.candidates(hw22, fields, _airpark()) == spots, "worked out once")


func test_each_strip() -> void:
	var fields := Fields.new(hw22)
	var spots := DroneJob.candidates(hw22, fields, _airpark())
	var bad := []
	for s: Dictionary in spots:
		var r: Rect2 = s.rect
		var c := r.get_center()
		var cell := fields.cell_at(c.x, c.y)
		var inner := Rect2(fields.offset + Vector2(cell) * Fields.FIELD_SIZE, Vector2.ONE * Fields.FIELD_SIZE).grow(-WorkOrder.HEADLAND)
		var size_ok := r.size.is_equal_approx(Vector2(DroneJob.WIDTH, DroneJob.LENGTH)) or r.size.is_equal_approx(Vector2(DroneJob.LENGTH, DroneJob.WIDTH))
		var t: Transform3D = s.truck
		var truck := Vector2(t.origin.x, t.origin.z)
		var near := r.grow(DroneJob.TRUCK_OUT[-1] + 1.0).has_point(truck) and not r.has_point(truck)
		var firm := hw22.terrain.road_distance_at(truck.x, truck.y) >= 9.0 and absf(t.origin.y - hw22.terrain.height_at(truck.x, truck.y)) < 0.01
		var off := DroneJob.off_the_crop(hw22, fields, truck)
		var crop := true  # (all of it crop, no tree in it)
		for i in 23:
			for j in 8:
				var p := r.position + r.size * Vector2(i / 22.0, j / 7.0)
				crop = crop and CornField.clearance(hw22.terrain, p.x, p.y) >= CornField.VERGE
		for k in hw22.trees.size() / 5:
			crop = crop and not r.grow(2.0).has_point(Vector2(hw22.trees[k * 5], hw22.trees[k * 5 + 1]))
		if not (size_ok and inner.encloses(r) and fields.crop_at(c.x, c.y) == s.crop and near and firm and off and crop):
			bad.append([s.by, c, size_ok, inner.encloses(r), near, firm, off, crop])
	check(bad.is_empty(), "each strip %d m by %d m inside a field's headland, all crop with no tree in it; the truck parked off the crop by it, on the ground off the road: %s"
		% [roundi(DroneJob.WIDTH), roundi(DroneJob.LENGTH), bad])


func test_a_job() -> void:
	var fields := Fields.new(hw22)
	var job: Dictionary = DroneJob.pick(hw22, fields, _airpark(), 3)
	var again: Dictionary = DroneJob.pick(hw22, fields, _airpark(), 3)
	var o: WorkOrder = job.order
	check(o.title == (again.order as WorkOrder).title and o.rect == (again.order as WorkOrder).rect, "the same job each time: %s" % o.title)
	check(o.machine == "drone" and o.swath == SprayDrone.SWATH and o.fall == DroneJob.FALL and o.crash_cost == DroneJob.CRASH_COST,
		"the drone's swath, its spray's fall and its parts")
	var by := ""
	for what: String in DroneJob.WHAT:
		if o.title.ends_with(DroneJob.WHAT[what]):
			by = what
	check(by != "" and not o.title.contains(o.neighbor), "what it's by in the title (%s), the neighbor someone else (%s)" % [o.title, o.neighbor])
	check(o.strip == Vector2((job.truck as Transform3D).origin.x, (job.truck as Transform3D).origin.z), "flown from the truck")
	var others := {}
	for n in 6:
		others[(DroneJob.pick(hw22, fields, _airpark(), n).order as WorkOrder).rect] = true
	check(others.size() >= 5, "one job after another, other strips (%d of 6)" % others.size())


func test_the_par() -> void:
	var o := WorkOrder.new(Rect2(0.0, 0.0, DroneJob.WIDTH, DroneJob.LENGTH), Fields.CORN, "a strip")
	o.machine = "drone"
	o.swath = SprayDrone.SWATH
	o.strip = Vector2(DroneJob.WIDTH + DroneJob.TRUCK_OUT[0], DroneJob.LENGTH / 2.0)
	var passes := 10.0
	var tanks := 2.0  # (3.8 acres: two 20 L tanks at 2 gallons an acre)
	var out := o.rect.get_center().distance_to(o.strip)
	check_near(o.par(), passes * (DroneJob.LENGTH / SprayDrone.MPLUS_SPEED + DroneJob.TURN) + tanks * 2.0 * out / SprayDrone.MPLUS_SPEED
		+ DroneJob.STOP, 0.01, "ten passes at 7 m/s, a turn at each end, two trips from the truck and a stop for the second tank")
	check(o.par() > 420.0 and o.par() < 540.0, "about eight minutes: %s" % WorkOrder.clock(o.par()))
	check_near(o.acres(), 3.8, 0.05, "3.8 acres")
