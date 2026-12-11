extends "res://tests/test_case.gd"
## The Kalona Sales Barn at 121 9th St (Highway 22's landmarks, scripts/world/sale_barn.gd): on
## the east side of 9th St between A and B Ave, where the lidar's sale building, pen sheds and
## lean-tos were; built solid, its name across the north side, cattle in the pens, and its
## unloading chutes open to the yard for a trailer to back into (the haul).

var hw22 := RouteData.load_from(Routes.dir("highway22"))


func _barn() -> Dictionary:
	for l: Dictionary in hw22.landmarks:
		if l.id == "sale_barn":
			return l
	return {}


## The piece of `name` nearest the barn.
func _street(name: String) -> Dictionary:
	var best := {}
	var nearest := INF
	for s: Dictionary in hw22.streets:
		if s.name != name:
			continue
		var p: PackedFloat32Array = s.points
		for i in p.size() / 5:
			var d := Vector2(p[i * 5], p[i * 5 + 4]).distance_to(Vector2(6274.0, -762.0))
			if d < nearest:
				nearest = d
				best = s
	return best


## How far (x, z) is from a street's edge (negative: on it).
func _off(s: Dictionary, at: Vector2) -> float:
	var p: PackedFloat32Array = s.points
	var nearest := INF
	for i in p.size() / 5 - 1:
		var q := Geometry2D.get_closest_point_to_segment(at, Vector2(p[i * 5], p[i * 5 + 4]), Vector2(p[i * 5 + 5], p[i * 5 + 9]))
		nearest = minf(nearest, q.distance_to(at))
	return nearest - float(s.half_width)


func _rect(r: Array) -> Rect2:
	return Rect2(float(r[0]), float(r[1]), float(r[2]) - float(r[0]), float(r[3]) - float(r[1]))


func test_it_is_on_9th_st_between_a_and_b_ave() -> void:
	var l := _barn()
	check(not l.is_empty(), "the sale barn is in Highway 22's data")
	if l.is_empty():
		return
	var ninth := _street("9th St")
	var a_ave := _street("A Ave")
	check(not ninth.is_empty() and not a_ave.is_empty(), "9th St and A Ave are baked")
	if ninth.is_empty() or a_ave.is_empty():
		return
	var barn := _rect(l.barn)
	var pens := _rect(l.pens)
	var west := Vector2(barn.position.x, barn.get_center().y)
	check(_off(ninth, west) > 2.0 and _off(ninth, west) < 12.0, "the sale building's west wall on 9th St (%.1f m off it)" % _off(ninth, west))
	check(barn.position.x > 6250.0, "east of 9th St")
	check(barn.position.y > -805.0 and barn.position.y < -790.0, "its north side about on B Ave's line (z %.0f)" % barn.position.y)
	var yard := Vector2(pens.get_center().x, pens.end.y + 20.0)
	check(_off(a_ave, yard) > 15.0 and yard.y < -660.0, "the yard north of A Ave (%.0f m)" % _off(a_ave, yard))
	var start := hw22.position_at(hw22.start_station)
	var away := Vector2(l.x, l.z).distance_to(Vector2(start.x, start.z))
	check(away > 1100.0 and away < 1300.0, "1.2 km east of the four-way where the runs start (%.0f m)" % away)
	for r: Rect2 in [barn, pens, _rect(l.east_pens)]:
		for c: Vector2 in [r.position, r.end]:
			check(not is_nan(hw22.terrain.height_at(c.x, c.y)), "on the baked ground at %.0f, %.0f" % [c.x, c.y])


func test_the_lidar_buildings_make_way() -> void:
	var l := _barn()
	if l.is_empty():
		return
	var areas: Array[Rect2] = [_rect(l.barn), _rect(l.wing), _rect(l.pens), _rect(l.east_pens)]
	for sh: Array in l.sheds:
		areas.append(_rect(sh))
	for b: Dictionary in hw22.buildings:
		for r: Rect2 in areas:
			check(not r.has_point(Vector2(b.x, b.z)), "a lidar building inside the barn at %.0f, %.0f" % [b.x, b.z])
	# Nothing in the way of a trailer backing up to a chute: 20 m of yard in front of each.
	for d: Array in l.docks:
		var lane := Rect2(float(d[0]) - 3.0, float(d[1]), 6.0, 20.0)
		for b: Dictionary in hw22.buildings:
			var reach := maxf(float(b.length), float(b.width)) / 2.0
			check(not lane.grow(reach).has_point(Vector2(b.x, b.z)), "a building in front of the chute at %.0f, %.0f" % [b.x, b.z])


func test_it_is_built_solid_with_its_chutes_open() -> void:
	var l := _barn()
	if l.is_empty():
		return
	var landmarks := Landmarks.new()
	landmarks.setup(hw22)
	var ninth := _street("9th St")
	# Its own boxes: those over its ground (not the side streets' light poles by it).
	var site := _rect(l.barn).merge(_rect(l.pens)).merge(_rect(l.east_pens)).merge(_rect(l.wing))
	for d: Array in l.docks:
		site = site.expand(Vector2(float(d[0]), float(d[1]) + 1.0))
	var boxes := landmarks.building_boxes(Vector3(l.x, 0, l.z), 120.0).filter(
		func(box: Array) -> bool: return site.grow(1.0).has_point(Vector2((box[0] as Transform3D).origin.x, (box[0] as Transform3D).origin.z)))
	check(boxes.size() >= 20, "the buildings, the pens' outer fences, the chutes' sides and the bumper posts (%d)" % boxes.size())
	var barn := _rect(l.barn)
	var building := false
	for box: Array in boxes:
		var xf: Transform3D = box[0]
		var half: Vector3 = box[1]
		for corner: Vector3 in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1)]:
			var p := xf * (corner * half)
			check(_off(ninth, Vector2(p.x, p.z)) > 1.0, "a solid box on 9th St at %.1f, %.1f" % [p.x, p.z])
		if half.x > 12.0 and half.z > 9.0:
			building = true
			check_near(xf.origin.x, barn.get_center().x, 0.5, "the sale building's box over its footprint")
			var ground := hw22.terrain.height_at(xf.origin.x, xf.origin.z)
			check(xf.origin.y - half.y < ground - 0.2, "its walls reach into the ground")
			check(xf.origin.y + half.y - ground > 6.0, "two stories (%.1f m)" % (xf.origin.y + half.y - ground))
	check(building, "the sale building's own box")
	# The chutes: one per dock, at its mouth, facing the yard (south), a trailer's floor up,
	# and nothing solid between its sides or in front of it.
	var docks: Array = landmarks.sale_barn.get("docks", [])
	check(docks.size() == l.docks.size() and docks.size() >= 2, "a chute for each dock (%d)" % docks.size())
	for i in docks.size():
		var dock: Transform3D = docks[i]
		var mouth := Vector2(float(l.docks[i][0]), float(l.docks[i][1]))
		check(Vector2(dock.origin.x, dock.origin.z).distance_to(mouth) < 0.1, "chute %d at its mouth" % (i + 1))
		check(dock.basis.z.dot(Vector3.BACK) > 0.99, "chute %d faces the yard" % (i + 1))
		var up := dock.origin.y - hw22.terrain.height_at(mouth.x, mouth.y)
		check(up > 0.3 and up < 0.8, "chute %d's floor at a trailer's (%.2f m up)" % [i + 1, up])
		var way := Rect2(mouth.x - 1.2, _rect(l.pens).end.y + 0.3, 2.4, mouth.y + 15.0 - _rect(l.pens).end.y)
		for box: Array in boxes:
			var xf: Transform3D = box[0]
			var half: Vector3 = box[1]
			var foot := Rect2(xf.origin.x - half.x, xf.origin.z - half.z, half.x * 2.0, half.z * 2.0)
			check(not foot.intersects(way), "chute %d is open: a solid box at %.1f, %.1f" % [i + 1, xf.origin.x, xf.origin.z])
	# The name across the north side, the chutes' numbers.
	var names := 0
	var numbers := 0
	for child: Node in landmarks.get_children():
		if child is Label3D:
			var label := child as Label3D
			if label.text == "KALONA SALES BARN":
				names += 1
				check(label.position.z < barn.position.y, "the name's on the north side")
				check(is_equal_approx(absf(label.rotation.y), PI), "facing north")
			numbers += int(label.text in ["1", "2"] and Vector2(label.position.x, label.position.z).distance_to(Vector2(l.x, l.z)) < 80.0)
	check(names == 1, "the name once (%d)" % names)
	check(numbers == docks.size(), "each chute's number (%d)" % numbers)
	landmarks.free()


func test_there_are_cattle_in_the_pens() -> void:
	var l := _barn()
	if l.is_empty():
		return
	var landmarks := Landmarks.new()
	landmarks.setup(hw22)
	var cattle := 0
	var pens := _rect(l.pens)
	var east := _rect(l.east_pens)
	for child: Node in landmarks.get_children():
		if child is MultiMeshInstance3D:
			var node := child as MultiMeshInstance3D
			if node.transform.origin.distance_to(Vector3(l.x, node.transform.origin.y, l.z)) > 1.0:
				continue
			check(node.visibility_range_end > 0.0, "drawn only near the barn")
			for i in node.multimesh.instance_count:
				var p := node.transform * node.multimesh.get_instance_transform(i).origin
				check(pens.grow(-0.5).has_point(Vector2(p.x, p.z)) or east.grow(-0.5).has_point(Vector2(p.x, p.z)),
					"a cow out of the pens at %.1f, %.1f" % [p.x, p.z])
				cattle += 1
	check(cattle >= 30 and cattle <= 160, "a sale's worth of cattle in the pens (%d)" % cattle)
	landmarks.free()
