extends "res://tests/test_case.gd"
## The day's wind and drift that matters (docs/BACKLOG.md A12): the wind from the date (Wind),
## the windsock turned to it, and the work order's spray landing on a farmyard, a pasture or
## the creek (WorkOrder.land): the complaints, the fines and the HUD's warning; what's where
## round the Kalona airpark (WorkOrder.lookup).

const DT := 1.0 / 60.0
const SPEED := 44.0


func _order(wind: Vector2) -> WorkOrder:
	var o := WorkOrder.new(Rect2(0, 0, 100, 200), Fields.SOYBEANS, "Test's west 20")
	o.wind = wind
	o.neighbor = "Nachbar"
	o.land = func(p: Vector2) -> String:  # (a farmyard east of the field, a pasture west of it)
		if p.x > 104.0:
			return "yard"
		if p.x < -4.0:
			return "pasture"
		return ""
	return o


## A pass down x = `x`, `height` m over the crop, spraying while over the field.
func _pass(o: WorkOrder, x: float, height: float) -> void:
	var t := o.elapsed
	var z := -10.0
	while z < 210.0:
		if o.rect.has_point(Vector2(x, z)):
			o.spray(Vector3(x, height, z), Vector3.RIGHT, height, DT / CropDuster.SPRAY_SECONDS, t)
		z += SPEED * DT
		t += DT
	o.elapsed = t


func test_the_days_wind() -> void:
	check(Wind.for_day("2026-07-13") == Wind.for_day("2026-07-13"), "the same day, the same wind")
	check(Wind.for_day("2026-07-13") != Wind.for_day("2026-07-14"), "the next day's another")
	var w := Wind.blowing(225.0, 8.0)
	check(w.x > 0.0 and w.y < 0.0 and absf(Wind.mph(w) - 8.0) < 0.01, "out of the south-west, it blows north-east: %s" % w)
	check(absf(Wind.out_of(w) - 225.0) < 0.01 and Wind.describe(w) == "SW 8 mph", Wind.describe(w))
	check(Wind.describe(Wind.blowing(0.0, 11.6)) == "N 12 mph" and Wind.describe(Wind.blowing(90.0, 0.5)) == "calm", "north; calm")
	var out_of := {}
	var calm := 0
	var most := 0.0
	for i in 365:
		var v := Wind.for_day(Time.get_date_string_from_unix_time(1767225600 + i * 86400))
		var said := Wind.describe(v).split(" ")[0]
		out_of[said] = out_of.get(said, 0) + 1
		calm += 1 if Wind.mph(v) < 2.0 else 0
		most = maxf(most, Wind.mph(v))
	check(out_of.get("S", 0) + out_of.get("SW", 0) > 120 and out_of.get("S", 0) > out_of.get("N", 0) * 2,
		"a year's: mostly out of the south and south-west %s" % out_of)
	check(calm > 15 and calm < 60 and most <= Wind.MOST, "some calm days (%d), none over %d mph (%.1f)" % [calm, Wind.MOST, most])


func test_the_windsock() -> void:
	var sock := Windsock.new()
	sock.set_wind(Wind.blowing(180.0, 15.0))
	var straight := sock.mesh.get_aabb()
	check(straight.end.y > -0.6 and straight.position.z < -2.5 and absf(straight.get_center().x) < 0.5,
		"a strong south wind: straight out north (%s)" % straight)
	sock.set_wind(Wind.blowing(270.0, 0.3))
	var limp := sock.mesh.get_aabb()
	check(limp.position.y < -2.3 and -limp.position.y > 2.0 * limp.end.x, "calm, it hangs limp (%s)" % limp)
	check(sock.points().is_equal_approx(Vector2(1, 0)), "pointing east, out of the west")
	sock.free()


func test_drift_onto_a_farmyard() -> void:
	var o := _order(Wind.blowing(270.0, 10.0))  # (out of the west: toward the farmyard)
	_pass(o, 95.0, 8.0)
	check(o.onto.get("yard", 0.0) > WorkOrder.COMPLAINT and not o.onto.has("pasture"), "the east edge, downwind: onto the yard (%s)" % [o.onto])
	var c := o.complaints()
	check(c.size() == 1 and c[0][0] == "yard" and c[0][1] == "The Nachbars' yard got some" and c[0][2] == WorkOrder.FINES.yard,
		"a complaint: %s" % [c])
	var pay := o.pay()
	check(pay.fines == WorkOrder.FINES.yard and absf(pay.total - (pay.fee - pay.wasted - pay.fines)) < 0.01, "a fine off the pay: %s" % pay)
	check(o.drifting_onto(o.onto_at + 0.5) == "Drifting onto a farmyard!" and o.drifting_onto(o.onto_at + WorkOrder.WARN_FOR + 0.1) == "",
		"the gauges warn while it happens")
	var upwind := _order(Wind.blowing(90.0, 10.0))  # (out of the east: away from it)
	_pass(upwind, 95.0, 8.0)
	check(upwind.onto.is_empty() and upwind.complaints().is_empty() and upwind.pay().fines == 0.0, "upwind of it: none (%s)" % [upwind.onto])
	var low := _order(Wind.blowing(270.0, 10.0))
	_pass(low, 91.0, 0.5)
	check(low.complaints().is_empty(), "low, and in from the edge: none (%s)" % [low.onto])


func test_drift_onto_a_pasture() -> void:
	var o := _order(Wind.blowing(90.0, 8.0))  # (out of the east: toward the pasture)
	_pass(o, 5.0, 8.0)
	var c := o.complaints()
	check(c.size() == 1 and c[0][0] == "pasture" and c[0][1].contains("Nachbars' pasture") and o.pay().fines == WorkOrder.FINES.pasture,
		"the west edge, downwind: onto the pasture (%s)" % [c])
	var high := _order(Wind.blowing(90.0, 8.0))
	_pass(high, 50.0, WorkOrder.TOP + 2.0)
	check(high.onto.is_empty() and high.off_field > 0.0, "too high, it blows away: on no one's in particular")


func test_whats_round_the_airpark() -> void:
	var hw22 := RouteData.load_from(Routes.dir("highway22"))
	var fields := Fields.new(hw22)
	var land := WorkOrder.lookup(hw22, fields)
	var found := {}
	var middle := Vector2(3164, -1820)
	for i in 120:
		for j in 120:
			var p := middle + Vector2(i - 60, j - 60) * 40.0
			if is_nan(hw22.terrain.height_at(p.x, p.y)):
				continue
			var what: String = land.call(p)
			found[what] = found.get(what, 0) + 1
			if what == "creek":
				check(hw22.terrain.bank_smooth(p.x, p.y) < WorkOrder.CREEK_NEAR, "the creek's where its water is")
			elif what == "yard":
				check(hw22.terrain.yard_distance_smooth(p.x, p.y) < WorkOrder.YARD_NEAR, "a farmyard's by the buildings")
			elif what == "pasture":
				check(fields.crop_at(p.x, p.y) == Fields.PASTURE, "a pasture's on pasture")
	check(found.get("creek", 0) > 0 and found.get("yard", 0) > 0 and found.get("pasture", 0) > 0 and found.get("", 0) > found.get("yard", 0) * 4,
		"within 2.4 km of the strip: some creek, farmyards and pasture, mostly crops (%s)" % [found])
	for job in 4:
		var o := WorkOrder.pick(hw22, fields, {"a": Vector3(3164, 0, -2080), "b": Vector3(3164, 0, -1560)}, job)
		check(o.neighbor != "" and not o.title.begins_with(o.neighbor + "'s"), "the neighbors aren't the farmer (%s, %s)" % [o.title, o.neighbor])
