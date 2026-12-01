extends "res://tests/test_case.gd"
## Phase 7: the side roads and town streets, lawns in town, and the power lines.

var route := RouteData.load_from("res://data/routes/highway1")


func _pieces(street_name: String) -> Array:
	return route.streets.filter(func(s: Dictionary): return s.name == street_name)


func test_streets_are_baked() -> void:
	var kinds := {}
	for s: Dictionary in route.streets:
		kinds[s.kind] = kinds.get(s.kind, 0) + 1
		check(s.points.size() % 5 == 0 and s.points.size() >= 15, "%s: x, 3 heights, z per point" % s.name)
	check(route.streets.size() > 50, "%d street pieces" % route.streets.size())
	check(kinds.has("paved") and kinds.has("gravel"), "paved and gravel roads: %s" % kinds)
	check(not _pieces("E Ave").is_empty() and not _pieces("Mormon Trek Blvd").is_empty(), "E Ave and Mormon Trek are there")
	for name: String in ["540th St SW", "500th St SW"]:
		var p := _pieces(name)
		check(not p.is_empty() and p.all(func(s: Dictionary): return s.kind == "gravel"), "%s is a gravel road" % name)


func test_streets_meet_ia1_at_its_edge_and_height() -> void:
	var joined := 0
	for s: Dictionary in route.streets:
		var flat: PackedFloat32Array = s.points
		for e in 2:
			if not s.joins[e]:
				continue
			joined += 1
			var i := 0 if e == 0 else flat.size() / 5 - 1
			var p := Vector3(flat[i * 5], flat[i * 5 + 2], flat[i * 5 + 4])
			var st := route.nearest_station(p, route.terrain.station_hint(p.x, p.z))
			var c := route.position_at(st)
			var lateral := Vector2(p.x - c.x, p.z - c.z).length()
			check(lateral > 3.5 and lateral < 5.5, "%s starts at IA 1's edge (%.1f m out)" % [s.name, lateral])
			check(absf(p.y - c.y) < 0.15, "%s meets IA 1 level (%.2f m)" % [s.name, p.y - c.y])
	check(joined > 20, "%d street ends meet IA 1" % joined)


func test_streets_sit_on_the_ground() -> void:
	var lowest := INF
	var where := ""
	for s: Dictionary in route.streets:
		var flat: PackedFloat32Array = s.points
		for i in flat.size() / 5:
			var ground := route.terrain.height_at(flat[i * 5], flat[i * 5 + 4])
			if is_nan(ground):
				continue
			var above := flat[i * 5 + 2] - ground
			if above < lowest:
				lowest = above
				where = s.name
	check(lowest > 0.05, "the middle of every street is above the ground (lowest %.2f m, %s)" % [lowest, where])


func test_street_meshes_and_lookup() -> void:
	var streets := Streets.new(route)
	check(streets.cell_count() > 20, "%d cells" % streets.cell_count())
	var e_ave: Dictionary = _pieces("E Ave")[0]
	var flat: PackedFloat32Array = e_ave.points
	var mid := flat.size() / 10
	var x := flat[mid * 5]
	var z := flat[mid * 5 + 4]
	check(streets.street_at(x, z).get("name", "") == "E Ave", "E Ave is under one of its own points")
	check(streets.street_at(x + 30.0, z + 30.0).is_empty() or streets.street_at(x + 30.0, z + 30.0).name != "E Ave",
		"and not 40 m off it")
	var cell := Vector2i(floori(x / Streets.CELL), floori(z / Streets.CELL))
	var mesh := streets.build_cell(streets.cells.find(cell))
	var names := []
	for k in mesh.get_surface_count():
		names.append(mesh.surface_get_name(k))
	check("asphalt" in names, "its cell has an asphalt surface (%s)" % [names])


func test_streets_are_driveable() -> void:
	# A street collider tells the tires what they're on.
	var car := Car.new()
	for surface: String in ["asphalt", "gravel"]:
		var body := StaticBody3D.new()
		body.set_meta("surface", surface)
		check(car._surface_at({"collider": body, "position": Vector3.ZERO}) == surface, "a %s street grips like %s" % [surface, surface])
		body.free()
	car.free()


func test_no_crops_in_town() -> void:
	# A block east of IA 1 in Kalona, and one in Iowa City near the finish.
	for at: Array in [[route.start_station + 150.0, 200.0], [route.finish_station - 200.0, 150.0]]:
		var station: float = at[0]
		var p := route.position_at(station) + route.right_at(station) * float(at[1])
		check(route.terrain.yard_distance_smooth(p.x, p.z) < 1.0, "in town is all lawn (station %.0f)" % at[0])
		check(CornField.clearance(route.terrain, p.x, p.z) < CornField.VERGE, "so no corn grows there")


func test_no_crops_in_the_woods() -> void:
	var t := route.terrain
	check(t.woods.size() == t.heights.size(), "the woods are baked for every terrain vertex (woods.bin)")
	# The first vertex well inside a woods, out of the yards (they're lawns anyway) and in
	# the corn's reach of the road (255: past it).
	var at := -1
	for k in range(0, t.woods.size(), 7):
		if t.woods[k] > 230 and t.yard_distance[k] > 60 and t.road_distance[k] > 60 and t.road_distance[k] < 200:
			at = k
			break
	check(at >= 0, "there are woods along the route")
	if at < 0:
		return
	var n := t.grid * t.grid
	var tile := at / n
	var row := (at % n) / t.grid
	var col := at % t.grid
	var x := t.coords[tile].x * t.size + col * t.step
	var z := t.coords[tile].y * t.size + row * t.step
	check(t.woods_smooth(x, z) > 0.85, "deep in the woods (%.2f)" % t.woods_smooth(x, z))
	check(CornField.clearance(t, x, z) < CornField.VERGE, "so no corn grows there")
	var uv2: PackedVector2Array = t.build_mesh(tile).surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	check(uv2[row * t.grid + col].x > 0.85, "and the ground there's drawn as the woods' floor")


func test_a_street_is_found_across_a_cell_border() -> void:
	# A street 258 m along (in the second 256 m cell) with its edge reaching 0.6 m over the
	# border: the first cell has to see it too (a sign was put on one, and a wheel on it
	# was on grass).
	var r := RouteData.new()
	var points := PackedFloat32Array()
	for x in range(100, 141, 10):
		points.append_array(PackedFloat32Array([float(x), 0.0, 0.0, 0.0, 258.0]))
	r.streets = [{"name": "Test Rd", "kind": "paved", "half_width": 3.6, "joins": [false, false], "points": points}]
	var streets := Streets.new(r)
	check(streets.street_at(120.0, 259.0).get("name", "") == "Test Rd", "on it, in its own cell")
	check(streets.street_at(120.0, 255.0).get("name", "") == "Test Rd", "and 3 m off its middle, over the border in the cell before")
	check(streets.street_at(120.0, 253.0).is_empty(), "but not 5 m off it")
	check(streets.street_at(160.0, 255.0).is_empty(), "nor past its end")


func test_poles_stand_aside_for_the_trees() -> void:
	var r := RouteData.new()
	var trees := PackedFloat32Array()
	# Eight trees in one 24 m cell, the last with its crown over (60, 60).
	for k in 7:
		trees.append_array(PackedFloat32Array([50.0 + k * 0.3, 50.0, 10.0, 3.0, 0.0]))
	trees.append_array(PackedFloat32Array([58.0, 58.0, 16.0, 4.5, 0.0]))
	r.trees = trees
	var lines := PowerLines.new()
	lines.route = r
	check(r.trees_near(60.0, 60.0).size() == 8, "all eight trees of the cell are found (%d)" % r.trees_near(60.0, 60.0).size())
	check(r.trees_near(500.0, -500.0).is_empty(), "and none where there are none")
	check(lines.crown_over(Vector3(60.0, 0.0, 60.0)), "a pole 2.8 m from a tree with a 4.5 m crown is under it (the last tree in its cell)")
	check(lines.crown_over(Vector3(52.0, 0.0, 53.5)), "and the first ones' too")
	check(not lines.crown_over(Vector3(66.0, 0.0, 66.0)), "11 m off it isn't")
	check(lines.crown_over(Vector3(63.0, 0.0, 58.0)), "5.0 m off is under it: a 4.5 m crown and the 0.6 m a pole keeps clear")
	check(not lines.crown_over(Vector3(63.5, 0.0, 58.0)), "5.5 m off isn't")
	lines.free()
	var real := PowerLines.new()
	real.setup(route, Streets.new(route))
	var under := 0
	for t: Transform3D in real.poles:
		under += int(real.crown_over(t.origin))
	check(under == 0, "no pole on Highway 1 stands in a tree (%d do)" % under)
	real.free()


func test_power_lines_follow_the_road() -> void:
	var lines := PowerLines.new()
	lines.setup(route, Streets.new(route))
	var n := lines.poles.size()
	check(n > 400, "%d poles" % n)
	var sides := {}
	var switches := 0
	var last_side := 0.0
	var worst_offset := 0.0
	var near_crossroad := 0
	for t: Transform3D in lines.poles:
		var s := route.nearest_station(t.origin, route.terrain.station_hint(t.origin.x, t.origin.z))
		var lateral := (t.origin - route.position_at(s)).dot(route.right_at(s))
		worst_offset = maxf(worst_offset, absf(absf(lateral) - PowerLines.OFFSET))
		var side := signf(lateral)
		if last_side != 0.0 and side != last_side:
			switches += 1
		last_side = side
		sides[side] = true
		for c: Dictionary in route.crossroads:
			if absf(float(c.station) - s) < PowerLines.CLEAR_OF_CROSSROADS - 1.0:
				near_crossroad += 1
	check(worst_offset < 0.6, "every pole %.1f m off the centerline (worst miss %.2f m)" % [PowerLines.OFFSET, worst_offset])
	check(sides.size() == 2 and switches >= 2, "it crosses the road now and then (%d times)" % switches)
	check(near_crossroad == 0, "no pole in a crossroad (%d)" % near_crossroad)
	for i in range(1, n):
		var gap := lines.poles[i].origin.distance_to(lines.poles[i - 1].origin)
		if gap < PowerLines.SPACING * 0.75:
			check(false, "poles %d and %d only %.1f m apart" % [i - 1, i, gap])
			break
	lines.free()


func test_town_streets_have_curbs_and_sidewalks() -> void:
	# A town's streets were country roads: asphalt straight into the lawn. Their sidewalks are
	# baked (RouteData.walks) and laid with the street; checked here with the game's own
	# lookups: never on a street or driveway, by a building, or on IA 1's shoulder.
	for id: String in ["highway1", "highway22"]:
		var r := RouteData.load_from(Routes.dir(id))
		check(r.walks.size() > 50, "%s: its town streets' sidewalks are baked (%d streets)" % [id, r.walks.size()])
		var s := Streets.new(r)
		var walk_verts := 0
		var curbed := 0
		var bad := []
		for i in s.cell_count():
			var mesh := s.build_cell(i)
			for k in mesh.get_surface_count():
				var a := mesh.surface_get_arrays(k)
				var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var uv2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
				for j in verts.size():
					if absf(uv2[j].x - Streets.CURBED) < 0.01:
						curbed += 1
					if uv2[j].x < 2.5:
						continue
					walk_verts += 1
					var v := verts[j]
					if not s.street_at(v.x, v.z).is_empty() or r.near_building(v.x, v.z, 0.3) \
							or r.terrain.road_distance_smooth(v.x, v.z) < 7.0:
						bad.append("(%.0f, %.0f)" % [v.x, v.z])
					elif absf(v.y - r.terrain.height_at(v.x, v.z) - Streets.WALK_UP) > 0.01:
						bad.append("(%.0f, %.0f) off the ground" % [v.x, v.z])
		check(walk_verts > 5000 and curbed > 5000, "%s: sidewalks and curbed streets in town (%d, %d vertices)" % [id, walk_verts, curbed])
		check(bad.is_empty(), "%s: every sidewalk on the ground and clear: %s" % [id, bad.slice(0, 5)])
	var code: String = preload("res://shaders/street.gdshader").code
	check(code.contains("info.x > 2.5") and code.contains("info.x > 0.1"), "the street shader draws them, and the gutters")


func test_side_streets_have_lights() -> void:
	# Only the main streets were lit: the side streets went dark a block off IA 1. Their lights
	# are baked (RouteData.street_lights) on the grass at the corners and along the blocks:
	# checked here with the game's own lookups, and built by Landmarks with the rest.
	for id: String in ["highway1", "highway22"]:
		var r := RouteData.load_from(Routes.dir(id))
		check(r.street_lights.size() > 150, "%s: its side streets' lights are baked (%d)" % [id, r.street_lights.size()])
		var s := Streets.new(r)
		var bad := []
		var over := 0
		for l: Array in r.street_lights:
			var x := float(l[0])
			var z := float(l[1])
			var yaw := float(l[2])
			var why := ""
			if not s.street_at(x, z).is_empty():
				why = "on a street"
			elif r.near_building(x, z, 1.0):
				why = "by a building"
			elif r.terrain.road_distance_smooth(x, z) < 15.0:
				why = "by IA 1"
			for i in r.trees.size() / 5:
				if Vector2(r.trees[i * 5] - x, r.trees[i * 5 + 1] - z).length() < r.trees[i * 5 + 3]:
					why = "under a tree"
					break
			if why != "":
				bad.append("(%.0f, %.0f) %s" % [x, z, why])
			var head := Vector2(x, z) + Vector2(sin(yaw), cos(yaw)) * (Landmarks.SIDE_LIGHT_ARM + 0.2)
			if not s.street_at(head.x, head.y).is_empty():
				over += 1
		check(bad.is_empty(), "%s: every light clear of the streets, buildings, trees and IA 1: %s" % [id, bad.slice(0, 5)])
		check(over == r.street_lights.size(), "%s: its head out over a street (%d of %d)" % [id, over, r.street_lights.size()])
		var landmarks := Landmarks.new()
		landmarks.setup(r)
		var built := 0
		var meshes := 0
		for child in landmarks.get_children():
			built += int(child.get_meta("side_street_lights", 0))
			if child.has_meta("side_street_lights"):
				meshes += 1
				check((child as GeometryInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "no shadows")
		check(built == r.street_lights.size(), "%s: Landmarks builds them all (%d of %d)" % [id, built, r.street_lights.size()])
		check(meshes <= 6, "%s: one mesh a town, a draw call or two (%d meshes)" % [id, meshes])
		check(landmarks.lamps.street.size() >= built, "%s: each lit at night" % id)
		landmarks.free()


func test_side_street_lights_group_by_town() -> void:
	var lights := [[0.0, 0.0, 0.0], [150.0, 0.0, 0.0], [300.0, 0.0, 0.0], [5000.0, 0.0, 0.0], [5100.0, 50.0, 0.0], [900.0, 0.0, 0.0]]
	var groups := Landmarks.side_light_groups(lights, 200.0)
	var sizes := groups.map(func(g: Array) -> int: return g.size())
	sizes.sort()
	check(sizes == [1, 2, 3], "a chain of lights is one town's, a far one its own (%s)" % [sizes])
	check(groups[0].has(2) and groups[0].has(0), "linked through the middle one")
