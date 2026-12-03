extends "res://tests/test_case.gd"

var route := RouteData.load_from("res://data/routes/highway1")


func test_route_is_the_real_length() -> void:
	check(route != null, "route loads")
	var miles := route.mile_at(route.finish_station)
	check(miles > 14.8 and miles < 15.5, "Kalona to US 218 is ~15 mi, got %.2f" % miles)
	check(route.start_station > 100.0, "there is road behind the start line")
	check(route.length - route.finish_station > 100.0, "there is road past the finish line")


func test_position_at_interpolates_between_samples() -> void:
	var a := route.points[100]
	var b := route.points[101]
	var mid := route.position_at(100.5 * route.spacing)
	check(mid.is_equal_approx(a.lerp(b, 0.5)), "halfway between samples")
	check(route.position_at(-50.0).is_equal_approx(route.points[0]), "clamped before the start")
	check(route.position_at(route.length + 50.0).is_equal_approx(route.points[-1]), "clamped past the end")


func test_directions() -> void:
	var s := route.start_station + 1000.0
	var t := route.tangent_at(s)
	check_near(t.length(), 1.0, 1e-4, "tangent is a unit vector")
	check(t.z < -0.95, "first miles run due north (-z), got %s" % t)
	check(route.right_at(s).x > 0.95, "right of northbound is east (+x)")


func test_nearest_station_round_trips() -> void:
	for s in [0.0, 1234.0, 9876.0, route.length]:
		var pos := route.position_at(s) + route.right_at(s) * 3.0
		check_near(route.nearest_station(pos), s, route.spacing, "global search near %d" % s)
		check_near(route.nearest_station(pos, s + 80.0), s, route.spacing, "hinted search near %d" % s)


func test_grades_are_highway_like() -> void:
	var worst := 0.0
	for i in route.points.size() - 1:
		worst = maxf(worst, absf(route.points[i + 1].y - route.points[i].y) / route.spacing)
	check(worst < 0.08, "steepest grade %.1f%% (real highways stay under ~7%%)" % (worst * 100.0))


func test_crossroads_are_in_order_and_named() -> void:
	var last := -1.0
	var names := []
	for c in route.crossroads:
		check(c.station >= last, "crossroads sorted by station")
		last = c.station
		names.append(c.name)
	for expected in ["Johnson-Washington Rd SW", "540th St SW", "Sharon Center Rd SW", "Naples Ave SW"]:
		check(expected in names, "%s is on the route" % expected)
	check(route.next_crossroad(route.start_station + 1.0).name == "E Ave", "the 4-way stop at the start")
	check(route.next_crossroad(route.start_station + 20.0).name == "W H Ave", "then the first crossroad out of it")


func test_passing_zones() -> void:
	check(route.no_passing(route.start_station + 50.0, 1.0), "no passing leaving Kalona")
	check(route.no_passing(route.finish_station - 100.0, 1.0), "no passing at the interchange")
	var solid := 0
	var samples := 0
	var s := route.start_station
	while s < route.finish_station:
		solid += int(route.no_passing(s, 1.0))
		samples += 1
		s += 50.0
	var share := float(solid) / samples
	check(share > 0.1 and share < 0.6, "some but not most of the road is no-passing (%.0f%%)" % (share * 100.0))


func test_snowbanks() -> void:
	check(RoadMesher.SECTION.size() == RoadMesher.DECK_SECTION.size()
		and RoadMesher.BANKED_SECTION.size() == RoadMesher.BANKED_DECK_SECTION.size(), "a bridge's rows meet the road's")
	for p: Array in RoadMesher.BANKED_SECTION:
		check(absf(RoadMesher.surface_height(p[0]) - float(p[1])) < 0.001, "the bank's points lie on the road (%.1f m out)" % p[0])
	var mesher := RoadMesher.new(route)
	check(mesher.build_chunk(3).surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() % RoadMesher.SECTION.size() == 0,
		"without snow, the road's built as ever (no more triangles)")
	mesher.banks = true
	var open := route.start_station + 2000.0
	while mesher.bank_at(open, 1) < 1.0 or mesher.bank_at(open, -1) < 1.0:
		open += 10.0
	check(open < route.finish_station, "the open road's banked both sides (from %.0f)" % open)
	var deck: Array = route.decks[0]
	check(mesher.bank_at((float(deck[0]) + float(deck[1])) / 2.0, 1) == 0.0, "none on a bridge")
	var main_street: Array = route.town_streets.filter(func(t: Array) -> bool: return t[2])[0]
	check(mesher.bank_at((float(main_street[0]) + float(main_street[1])) / 2.0, -1) == 0.0, "or along a curbed main street")
	var cross: Dictionary = route.crossroads.filter(func(c: Dictionary) -> bool: return c.side == "both")[2]
	for past: float in [0.0, Cops.PARK_PAST + 3.0, -Cops.PARK_PAST - 3.0]:
		for side: int in [-1, 1]:
			check(mesher.bank_at(float(cross.station) + past, side) == 0.0, "or across %s (%.0f m along)" % [cross.name, past])
	var driveways := 0
	for st: Dictionary in route.streets:
		if st.get("driveway", false) and st.joins[0]:
			var flat: PackedFloat32Array = st.points
			var at := mesher._station_side(Vector3(flat[0], 0.0, flat[4]))
			if at.y != 0.0:
				driveways += 1
				check(mesher.bank_at(at.x, int(at.y)) == 0.0, "or across a driveway (%s)" % st.name)
	check(driveways > 20, "the driveways are found (%d)" % driveways)
	var chunk := mesher.build_chunk(int(open / route.spacing) / RoadMesher.CHUNK_SAMPLES)
	var arrays := chunk.surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var row := -1
	for i in uvs.size():
		if absf(uvs[i].y - roundf(open / route.spacing) * route.spacing) < 0.01:
			row = i
			break
	check(row >= 0 and colors[row].b == 1.0 and colors[row + RoadMesher.BANKED_SECTION.size() - 1].b == 1.0, "the mesh says so (COLOR.b)")
	check(colors[row + RoadMesher.BANKED_SECTION.size() / 2].b == 0.0, "(not down the middle)")
	var shader: String = preload("res://shaders/road.gdshader").code
	check(shader.contains("VERTEX.y += banked * bank_height") and shader.contains("ground_snow > 0.0 && COLOR.b > 0.0"), "winter lifts them; summer doesn't")


func test_rumble_strips() -> void:
	var s := route.start_station + 2000.0
	while not route.deck_at(s).is_empty() or route.curbed(s) or route.in_junction(s):
		s += 25.0
	check(RoadMesher.rumble_strip(route, s, 0.0) and RoadMesher.rumble_strip(route, s, -0.15), "down the middle of the road")
	check(RoadMesher.rumble_strip(route, s, 4.0) and RoadMesher.rumble_strip(route, s, -4.0), "and on both paved shoulders")
	for lateral: float in [1.0, -1.83, 3.6, 3.74]:
		check(not RoadMesher.rumble_strip(route, s, lateral), "not in a lane or under the edge line (%.2f m)" % lateral)
	check(not RoadMesher.rumble_strip(route, s, 5.0) and not RoadMesher.rumble_strip(route, s, -8.0), "not on the gravel or the grass")
	check(RoadMesher.EDGE_STRIP.y < RoadMesher.PAVED_HALF_WIDTH, "the shoulder's strip is on the pavement")
	var deck: Array = route.decks[0]
	check(not RoadMesher.rumble_strip(route, (float(deck[0]) + float(deck[1])) / 2.0, 0.0), "none on a bridge")
	var main_street: Array = route.town_streets.filter(func(t: Array) -> bool: return t[2])[0]
	check(not RoadMesher.rumble_strip(route, (float(main_street[0]) + float(main_street[1])) / 2.0, 4.0), "or along a town's curbed main street")
	if route.junction_gap.x >= 0.0:
		check(not RoadMesher.rumble_strip(route, (route.junction_gap.x + route.junction_gap.y) / 2.0, 0.0), "or across the 4-way")
	var shader: String = preload("res://shaders/road.gdshader").code
	check(shader.contains("strip_pitch") and shader.contains("strip_zone"), "the road paints the grooves")
