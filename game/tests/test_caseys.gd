extends "res://tests/test_case.gd"
## The Casey's at 601 E Ave in Kalona (Highway 22's landmarks, scripts/world/caseys.gd): on
## the 6th St corner north of E Ave, where the lidar's store and canopy were; built solid,
## off both streets, with its name on the sign, the canopy and the price sign.

var hw22 := RouteData.load_from(Routes.dir("highway22"))


func _caseys() -> Dictionary:
	for l: Dictionary in hw22.landmarks:
		if l.id == "caseys":
			return l
	return {}


func _street(name: String) -> Dictionary:
	var best := {}
	var nearest := INF
	for s: Dictionary in hw22.streets:
		if s.name != name:
			continue
		var p: PackedFloat32Array = s.points
		for i in p.size() / 5:
			var d := Vector2(p[i * 5], p[i * 5 + 4]).distance_to(Vector2(5960.0, -1140.0))
			if d < nearest:
				nearest = d
				best = s
	return best


## How far (x, z) is from a street's edge (negative: on it).
func _off(s: Dictionary, at: Vector2) -> float:
	var p: PackedFloat32Array = s.points
	var nearest := INF
	for i in p.size() / 5 - 1:
		var q := Geometry2D.get_closest_point_to_segment(at, Vector2(p[i * 5], p[i * 5 + 4]),
			Vector2(p[i * 5 + 5], p[i * 5 + 9]))
		nearest = minf(nearest, q.distance_to(at))
	return nearest - float(s.half_width)


func test_it_is_on_the_corner_of_e_ave_and_6th_st() -> void:
	var l := _caseys()
	check(not l.is_empty(), "the Casey's is in Highway 22's data")
	if l.is_empty():
		return
	var e_ave := _street("E Ave")
	var sixth := _street("6th St")
	check(not e_ave.is_empty() and not sixth.is_empty(), "E Ave and 6th St are baked")
	if e_ave.is_empty() or sixth.is_empty():
		return
	var at := Vector2(l.x, l.z)
	check(at.y < -1102.0 and _off(e_ave, at) > 50.0 and _off(e_ave, at) < 70.0, "north of E Ave (%.0f m)" % _off(e_ave, at))
	check(at.x > 5937.0 and _off(sixth, at) > 15.0 and _off(sixth, at) < 25.0, "east of 6th St (%.0f m)" % _off(sixth, at))
	var start := hw22.position_at(hw22.start_station)
	var away := at.distance_to(Vector2(start.x, start.z))
	check(away > 780.0 and away < 900.0, "840 m east of the four-way where the runs start (%.0f m)" % away)
	check(not is_nan(hw22.terrain.height_at(at.x, at.y)), "on the baked ground")


func test_the_lidar_store_and_canopy_make_way() -> void:
	var l := _caseys()
	var lidar := 0
	for b: Dictionary in hw22.buildings:
		if Vector2(b.x, b.z).distance_to(Vector2(l.x, l.z)) < 40.0:
			lidar += 1
	check(lidar == 0, "the lidar's boxes for the store and canopy are gone (%d left)" % lidar)
	for i in hw22.trees.size() / 5:
		check(not hw22.in_landmark(hw22.trees[i * 5], hw22.trees[i * 5 + 1]) or hw22.trees[i * 5] < 5900.0
			or hw22.trees[i * 5] > 6000.0, "a tree in the lot")
	for lot: Dictionary in hw22.lots:
		var o: PackedFloat32Array = PackedFloat32Array(lot.outline)
		for k in o.size() / 2:
			check(not (o[k * 2] > 5941.0 and o[k * 2] < 5981.0 and o[k * 2 + 1] > -1178.0 and o[k * 2 + 1] < -1106.5),
				"a baked parking lot under the Casey's")


func test_it_is_built_solid_and_off_the_streets() -> void:
	var l := _caseys()
	var landmarks := Landmarks.new()
	landmarks.setup(hw22)
	var boxes := landmarks.building_boxes(Vector3(l.x, 0, l.z), 60.0)
	check(boxes.size() >= 20, "the store, the pumps, the canopy's posts, the bollards and the sign (%d)" % boxes.size())
	var store := false
	for box: Array in boxes:
		var xf: Transform3D = box[0]
		var half: Vector3 = box[1]
		for corner: Vector3 in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1)]:
			var p := xf * (corner * half)
			for name: String in ["E Ave", "6th St"]:
				check(_off(_street(name), Vector2(p.x, p.z)) > 1.0, "a solid box on %s at %.1f, %.1f" % [name, p.x, p.z])
		if half.x > 13.0 and half.z > 6.5:
			store = true
			var ground := hw22.terrain.height_at(xf.origin.x, xf.origin.z)
			check(xf.origin.y - half.y < ground - 0.2, "the store's walls reach into the ground")
			check_near(xf.origin.y + half.y - ground, 4.5, 0.4, "the store's roof, as the lidar has it")
	check(store, "the store's own box")
	var names := 0
	var prices := false
	for child: Node in landmarks.get_children():
		if child is Label3D:
			var label := child as Label3D
			if label.text == CaseysLandmark.NAME and label.modulate == Landmarks.LETTERS:
				names += 1
				check(not label.shaded, "the name's lit at night")
			prices = prices or label.text.contains("DIESEL")
	check(names == 7, "the name on the store, the canopy's four sides and the price sign's two (%d)" % names)
	check(prices, "the prices")
	var lamps := 0
	for p: Vector3 in landmarks.lamps.lot:
		if Vector2(p.x - l.x, p.z - l.z).length() < 60.0:
			lamps += 1
	check(lamps == 8, "the canopy's lights and the lot's two (%d)" % lamps)
	landmarks.free()
