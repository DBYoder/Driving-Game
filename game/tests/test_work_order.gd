extends "res://tests/test_case.gd"
## The crop duster's work order (scripts/plane/work_order.gd, BACKLOG A10 part 3): the swath and
## its drift, what's wet, sprayed twice or blown off, done and the pay; the jobs picked round the
## Kalona airpark; the field's marking draped on the ground; the records.

const DT := 1.0 / 60.0
const SPEED := 44.0


func _order() -> WorkOrder:
	return WorkOrder.new(Rect2(0, 0, 100, 200), Fields.SOYBEANS, "Test's west 20")


## A pass along x = `x` from z = `z0` to `z1`, `height` m up (the boom), spraying over the field
## only, starting at `t0` s. Returns the time at its end.
func _pass(o: WorkOrder, x: float, z0: float, z1: float, height: float, t0: float) -> float:
	var t := t0
	var z := z0
	var step := SPEED * DT * signf(z1 - z0)
	while (z1 - z) * signf(z1 - z0) > 0.0:
		var p := Vector3(x, height, z)
		if o.rect.has_point(Vector2(x, z)):
			o.spray(p, Vector3.RIGHT, height, DT / CropDuster.SPRAY_SECONDS, t)
		z += step
		t += DT
	return t


func test_a_swath_down_the_middle() -> void:
	var o := _order()
	check(o.cols == 25 and o.rows == 50 and o.coverage() == 0.0, "a 100 by 200 m field in 4 m squares, dry")
	var drift := o.drift(3.0 - o.top)
	check(drift.distance_to(o.wind * (3.0 - o.top) / WorkOrder.FALL) < 0.001 and drift.y < 0.0, "from 3 m it lands downwind (%.1f m)" % drift.length())
	_pass(o, 50.0, -10.0, 210.0, 3.0, 0.0)
	var share := float(WorkOrder.SWATH) / 100.0
	check(o.coverage() > share * 0.95 and o.coverage() < share * 1.4, "one pass wets an 18 m swath: %d%% of it" % roundi(o.coverage() * 100.0))
	check(o.twice == 0.0 and o.drift_share() < 0.05, "none twice, little off it (%.1f%%)" % (o.drift_share() * 100.0))
	check(o.changed, "the marking wants redrawing")
	var wet := o.wet
	_pass(o, 50.0, 210.0, -10.0, 3.0, 20.0)
	check(o.wet == wet and o.twice > 0.0 and o.twice_share() > 0.4, "back over it: nothing new, all of it twice (%d%%)" % roundi(o.twice_share() * 100.0))


func test_drift_and_too_high() -> void:
	var o := _order()
	_pass(o, 1.0, -10.0, 210.0, 3.0, 0.0)
	check(o.drift_share() > 0.3, "down the edge, the swath's outer half's off it (%d%%)" % roundi(o.drift_share() * 100.0))
	var high := _order()
	_pass(high, 50.0, -10.0, 210.0, WorkOrder.TOP + 1.0, 0.0)
	check(high.wet == 0 and high.drift_share() == 1.0, "from over %d m it all blows away" % roundi(WorkOrder.TOP))
	var near := _order()
	var far := _order()
	_pass(near, 50.0, -10.0, 210.0, 2.0, 0.0)
	_pass(far, 50.0, -10.0, 210.0, 12.0, 0.0)
	check(far.drift_share() > near.drift_share(), "higher, more drifts off (%.1f%% at 12 m, %.1f%% at 2 m)"
		% [far.drift_share() * 100.0, near.drift_share() * 100.0])


func test_the_whole_field_and_the_pay() -> void:
	var o := _order()
	var t := 0.0
	var x := 8.0
	var south := true
	while x < 100.0:
		t = _pass(o, minf(x, 92.0), -10.0 if south else 210.0, 210.0 if south else -10.0, 3.0, t) + 10.0
		south = not south
		x += 16.0
	check(o.done(), "pass after pass, 16 m apart: done (%d%% wet)" % floori(o.coverage() * 100.0))
	var pay := o.pay()
	check(absf(pay.fee - o.acres() * WorkOrder.RATE) < 0.01, "flying it pays %s for %.1f acres" % [DusterRecords.money(pay.fee), o.acres()])
	check(pay.wasted > 0.0 and pay.wasted < pay.fee * 0.5 and pay.total > 0.0, "less the product wasted (%s): %s" % [DusterRecords.money(pay.wasted),
		DusterRecords.money(pay.total)])
	o.crashes = 1
	check(absf(o.pay().total - (pay.total - WorkOrder.CRASH_COST)) < 0.01, "and a crash")
	var half := _order()
	_pass(half, 50.0, -10.0, 210.0, 3.0, 0.0)
	check(not half.done() and absf(half.pay().fee - half.acres() * WorkOrder.RATE * half.coverage()) < 0.01, "not done: paid for what's wet")


func test_which_way() -> void:
	var o := _order()
	check(o.bearing_from(Vector3(-950, 0, 100)) == "1.0 km east", o.bearing_from(Vector3(-950, 0, 100)))
	check(o.bearing_from(Vector3(50, 0, 600)) == "500 m north", o.bearing_from(Vector3(50, 0, 600)))
	check(o.bearing_from(Vector3(450, 0, -300)) == "570 m south-west", o.bearing_from(Vector3(450, 0, -300)))
	check(o.bearing_from(Vector3(50, 0, 50)) == "here", "over it")


func test_jobs_round_the_airpark() -> void:
	var hw22 := RouteData.load_from(Routes.dir("highway22"))
	var fields := Fields.new(hw22)
	var a := Vector3(3164, hw22.terrain.height_at(3164, -2080), -2080)
	var b := Vector3(3164, hw22.terrain.height_at(3164, -1560), -1560)
	var park := {"a": a, "b": b}
	var spots := WorkOrder.candidates(hw22, fields, park)
	check(spots.size() >= 6, "fields to spray round the airpark (%d)" % spots.size())
	var rects := {}
	for job in 6:
		var o := WorkOrder.pick(hw22, fields, park, job)
		check(o != null, "job %d" % job)
		if o == null:
			continue
		var middle := Vector2(3164, -1820)
		var d := o.rect.get_center().distance_to(middle)
		check(d > WorkOrder.NEAREST - 300.0 and d < WorkOrder.FURTHEST + 300.0, "%s, %.1f km out" % [o.title, d / 1000.0])
		check(o.crop == fields.crop_at(o.rect.get_center().x, o.rect.get_center().y) and o.crop in [Fields.CORN, Fields.SOYBEANS],
			"on %s" % o.crop)
		check(absf(o.acres() - 17.7) < 1.0, "about 18 acres (%.1f)" % o.acres())
		check(o.top == (CornCanopy.HEIGHT if o.crop == Fields.CORN else 0.3), "sprayed over the crop's top")
		for corner: Vector2 in [o.rect.position, o.rect.end]:
			check(not is_nan(hw22.terrain.height_at(corner.x, corner.y)), "on the map")
		for bl: Dictionary in hw22.buildings:
			check(not o.rect.has_point(Vector2(bl.x, bl.z)), "no building in it")
		rects[o.rect] = true
		check(WorkOrder.pick(hw22, fields, park, job).rect == o.rect, "the same job, the same field")
	check(rects.size() >= 4, "the jobs are on different fields (%d of 6)" % rects.size())


func test_the_field_marked() -> void:
	var hw22 := RouteData.load_from(Routes.dir("highway22"))
	var r := Rect2(3300.3, -1500.7, 185.0, 386.0)
	var mesh := FieldMarker.drape(r, hw22.terrain, 0.35)
	var verts: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var worst := 0.0
	var inside := true
	for v in verts:
		worst = maxf(worst, absf(v.y - 0.35 - hw22.terrain.height_at(v.x, v.z)))
		inside = inside and r.grow(0.01).has_point(Vector2(v.x, v.z))
	check(verts.size() > 100 and inside, "a sheet over the field (%d corners)" % verts.size())
	check(worst < 0.01, "on the ground's own grid, just over it (%.3f m out at worst)" % worst)
	var lattice := FieldMarker._lattice(3.0, 20.0, 4.0)
	check(lattice == PackedFloat32Array([3.0, 4.0, 8.0, 12.0, 16.0, 20.0]), "its corners: the ends and the grid's lines between (%s)" % lattice)
	var o := WorkOrder.new(r, Fields.SOYBEANS, "Test")
	var marker := FieldMarker.new()
	marker.setup(o, hw22.terrain)
	o.spray(Vector3(r.get_center().x, 3, r.get_center().y), Vector3.RIGHT, 3.0, 0.01, 0.0)
	marker.refresh()
	check(not o.changed and marker._image.get_pixel(o.cols / 2, o.rows / 2).r < 0.5, "refresh() draws what's wet")
	var k := o.cell(Vector2(r.get_center().x, r.get_center().y) + o.drift(3.0 - o.top))
	check(k >= 0 and marker._image.get_pixel(k % o.cols, k / o.cols).r > 0.9, "where it landed")
	marker.free()


func test_records() -> void:
	var path := "user://test_duster_records.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	check(DusterRecords.describe(path).begins_with("No jobs yet"), "none yet")
	var o := _order()
	o.on_field = 1.0
	o.wet = o.cols * o.rows
	check(DusterRecords.add_job(path, o), "the first job's the best")
	var worse := _order()
	worse.wet = worse.cols * worse.rows
	worse.crashes = 1
	check(not DusterRecords.add_job(path, worse), "a worse one isn't")
	var r := DusterRecords.read(path)
	check(r.jobs == 2 and absf(r.acres - 2.0 * o.acres()) < 0.01 and r.best_field == "Test's west 20", "kept: %s" % r)
	check(DusterRecords.describe(path).contains("2 jobs"), DusterRecords.describe(path))
	check(not DusterRecords.add_job("", o), "nothing kept in tests")
	check(DusterRecords.money(-1234.4) == "−$1,234" and DusterRecords.money(560.0) == "$560", "the money")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
