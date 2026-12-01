extends "res://tests/test_case.gd"
## The scenery's models (SceneryMeshes, shaders/scenery.gdshader), each building fitted to
## its own roof, and things along the road keeping out of each other's way.

var hw1 := RouteData.load_from(Routes.dir("highway1"))
var hw22 := RouteData.load_from(Routes.dir("highway22"))


## Every vertex's part (UV.x, less the window sets) and where it is.
func _parts(mesh: ArrayMesh) -> Dictionary:
	var arrays := mesh.surface_get_arrays(0)
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var uv2: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var out := {"parts": {}, "sets": {}, "roof_slopes": 0, "roof_above": true, "walls_below": true, "verts": verts.size()}
	for i in verts.size():
		var code := uv[i].x
		var part := int(fmod(code, 10.0))
		out.parts[part] = true
		out.sets[int(code / 10.0)] = true
		if part == int(SceneryMeshes.ROOF):
			if uv2[i].x > 0.0 and uv2[i].y > 0.0:
				out.roof_slopes += 1
			if verts[i].y < 0.8:
				out.roof_above = false
		elif part == int(SceneryMeshes.WALLS) and verts[i].y > 2.0001:
			out.walls_below = false
	return out


func test_buildings_are_built_in_two_stretches() -> void:
	for kind: String in ["house", "barn", "shed"]:
		for lod in 2:
			var p := _parts(SceneryMeshes.build(kind, lod))
			var label := "%s lod %d" % [kind, lod]
			check(p.parts.has(int(SceneryMeshes.WALLS)) and p.parts.has(int(SceneryMeshes.ROOF)), label + ": walls and a roof")
			check(p.roof_slopes > 0 and p.roof_above, label + ": the roof up top (y 1 to 2), its slope with it")
			check(p.walls_below, label + ": nothing over the ridge but a chimney or cupola")
	var house := _parts(SceneryMeshes.build("house", 0))
	check(house.sets.has(3), "a house has a door and porch, for the shader to fit")
	check(house.parts.has(int(SceneryMeshes.ROOF_TRIM)) and house.parts.has(int(SceneryMeshes.WALL_TRIM)), "and trim")
	for kind: String in ["tree", "conifer", "bin", "elevator", "yard_light"]:
		var verts: PackedVector3Array = SceneryMeshes.build(kind, 0).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var top := 0.0
		for v in verts:
			top = maxf(top, v.y)
		check(top <= 1.0001, "a %s has no roof stretch: all of it under y = 1 (%.3f)" % [kind, top])


func test_houses_windows_are_drawn_by_the_meter() -> void:
	# They were patches at fixed shares of the wall: a 30 m house had 4 m-wide windows, a
	# 9 m one narrow slits. The shader draws them now, the same size on any house.
	var long_wall := SceneryMeshes.window_centers(30.0)
	var short_wall := SceneryMeshes.window_centers(9.0)
	check(long_wall.size() == 10 and short_wall.size() == 3, "more windows on a longer wall (%d, %d), not wider ones" % [long_wall.size(), short_wall.size()])
	for wall_m: float in [6.0, 9.0, 12.5, 17.0, 30.0]:
		var at := SceneryMeshes.window_centers(wall_m)
		check(not at.is_empty() and absf(at[0] + at[at.size() - 1]) < 0.001, "%.1f m: centered on the wall" % wall_m)
		for k in at.size():
			check(wall_m / 2.0 - absf(at[k]) >= SceneryMeshes.WINDOW_CORNER - 0.001, "%.1f m: clear of the corners" % wall_m)
			if k > 0:
				check(is_equal_approx(at[k] - at[k - 1], SceneryMeshes.WINDOW_EVERY), "%.1f m: evenly apart" % wall_m)
	var front := 12.0
	var door := SceneryMeshes.DOOR_X * front
	var by_door := SceneryMeshes.window_centers(front, door)
	check(by_door.size() == SceneryMeshes.window_centers(front).size() - 1, "none at the front door (%s)" % [by_door])
	for at: float in by_door:
		check(absf(at - door) >= SceneryMeshes.WINDOW_DOOR, "a window %.1f m from the door's middle" % absf(at - door))
	# The model's left with just the attic windows up in its gables.
	var colors: PackedColorArray = SceneryMeshes.build("house", 0).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var glass := 0
	for c: Color in colors:
		glass += int(absf(c.a - SceneryMeshes.WINDOW.a) < 0.05)
	check(glass == 12, "no window patches on the walls: the two attic windows' (%d vertices)" % glass)
	var code: String = preload("res://shaders/scenery.gdshader").code
	for pair: Array in [["WINDOW_EVERY = ", SceneryMeshes.WINDOW_EVERY], ["WINDOW_CORNER = ", SceneryMeshes.WINDOW_CORNER],
			["WINDOW_DOOR = ", SceneryMeshes.WINDOW_DOOR], ["DOOR_X = ", SceneryMeshes.DOOR_X]]:
		check(code.contains(pair[0] + str(pair[1])), "the shader draws them the same way (%s%s)" % pair)
	check(code.contains("vec2 WINDOW_SIZE = vec2(%.1f, %.1f)" % [SceneryMeshes.WINDOW_SIZE.x, SceneryMeshes.WINDOW_SIZE.y]), "the same size")
	check(code.contains("const float FOUNDATION_M = 0.45;") and code.contains("if (siding.z > 0.5 && siding.z < 2.5) {"),
		"and a foundation showing under a house's and a barn's siding")


func test_silos_are_silos_not_tall_bins() -> void:
	# A silo was a corrugated grain bin stretched tall, its cone and vent with it. The shader
	# makes a bin that tall (and no wider than a silo) a concrete-stave or blue steel tower under
	# a dome, from a ring of vertices up the bin's cone that sits in line with the cone on
	# every other bin, so they look as they did.
	var verts: PackedVector3Array = SceneryMeshes.build("bin", 0).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var ring := 0
	for v in verts:
		var r := Vector2(v.x, v.z).length()
		if v.y > SceneryMeshes.BIN_EAVES + 0.01 and v.y < SceneryMeshes.BIN_PEAK - 0.01 and r > 0.15:
			ring += 1
			var t := (v.y - SceneryMeshes.BIN_EAVES) / (SceneryMeshes.BIN_PEAK - SceneryMeshes.BIN_EAVES)
			check(is_equal_approx(t, SceneryMeshes.BIN_ROOF_RING) and absf(r - 0.5 * (1.0 - t)) < 0.002,
				"the ring's on the cone's line (y %.3f, r %.3f)" % [v.y, r])
	check(ring >= 14 * 3, "a ring of vertices up the cone (%d)" % ring)
	var code: String = preload("res://shaders/scenery.gdshader").code
	for pair: Array in [["SILO_RATIO = ", SceneryMeshes.SILO_RATIO], ["SILO_MAX_SIDE = ", SceneryMeshes.SILO_MAX_SIDE],
			["BIN_EAVES = ", SceneryMeshes.BIN_EAVES], ["BIN_PEAK = ", SceneryMeshes.BIN_PEAK], ["BIN_ROOF_RING = ", SceneryMeshes.BIN_ROOF_RING]]:
		check(code.contains("%s%.2f" % pair) or code.contains("%s%.1f" % pair), "the shader and the model agree on %s%s" % pair)
	for r: RouteData in [hw1, hw22]:
		var silos := r.buildings.filter(func(b: Dictionary) -> bool:
			var side := maxf(float(b.length), float(b.width))
			return b.kind == "bin" and float(b.height) >= SceneryMeshes.SILO_RATIO * side and side <= SceneryMeshes.SILO_MAX_SIDE)
		check(silos.size() >= 2, "%s: some of its bins are silos (%d)" % [r.id, silos.size()])


func test_a_coop_elevator_is_its_bins_and_its_leg() -> void:
	# It was a white box with a smaller one on top: now its walls are fluted into the round
	# bins a slip-formed elevator is, and its leg rises past the roof.
	check(SceneryMeshes.SIDING.get("elevator", 0.0) == 8.0, "an elevator's walls have their own siding")
	var code: String = preload("res://shaders/scenery.gdshader").code
	check(code.contains("} else if (at.z > 7.5) {") and code.contains("round(wall_m / 7.0)"), "the shader flutes them, a bin every 7 m or so")
	var arrays := SceneryMeshes.build("elevator", 0).surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var leg_top := 0.0
	for i in verts.size():
		if absf(uv[i].x - SceneryMeshes.WALL_TRIM) < 0.01 and absf(verts[i].x) > 0.4:
			leg_top = maxf(leg_top, verts[i].y)
	check(leg_top > 0.9 and leg_top <= 1.0, "a leg up past the roof (%.2f), under the model's top" % leg_top)


func test_each_kind_has_its_siding() -> void:
	for kind: String in ["house", "barn", "shed", "store", "bin", "elevator"]:
		var arrays := SceneryMeshes.build(kind, 0).surface_get_arrays(0)
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var uv2: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		var want: float = SceneryMeshes.SIDING.get(kind, 0.0)
		var walls := 0
		var right := 0
		for i in uv.size():
			if absf(uv[i].x - SceneryMeshes.WALLS) < 0.01:  # (the walls themselves: not trim, a roof or a row of windows)
				walls += 1
				right += int(absf(uv2[i].x - want) < 0.01)
		check(walls > 0 and right == walls, "%s: its walls have siding %d for the shader (%d of %d)" % [kind, want, right, walls])
	check(SceneryMeshes.SIDING.house != SceneryMeshes.SIDING.shed and SceneryMeshes.SIDING.barn != SceneryMeshes.SIDING.shed,
		"a house's, a barn's and a steel shed's differ")


func test_some_houses_have_hip_roofs() -> void:
	var scenery := Scenery.new()
	scenery.route = hw1
	var hips := 0
	var houses := 0
	var by_kind := {}
	for b: Dictionary in hw1.buildings:
		var c := scenery._roof(b, b.kind, Scenery.building_seed(b), 0.2, float(b.height) + 0.2)
		var hip := c.a > 7.0 and c.a < 15.0  # (+8; a steel barn's plain gable is +16)
		by_kind[b.kind] = by_kind.get(b.kind, 0) + int(hip)
		if b.kind == "house" and str(b.get("roof", "gable")) == "gable":
			houses += 1
			hips += int(hip)
			if hip:
				check(c.a - 8.0 > 0.04 and c.a - 8.0 <= 1.0, "a hip roof's eaves are still its own (%.3f)" % (c.a - 8.0))
	var share := float(hips) / maxf(houses, 1)
	check(share > 0.15 and share < 0.5, "some of the houses have hip roofs (%d of %d)" % [hips, houses])
	check(by_kind.get("barn", 0) == 0 and by_kind.get("shed", 0) == 0, "no barns or sheds: %s" % by_kind)
	scenery.free()
	# The model marks its gable ends for the shader, and the shader has the house's overhangs.
	var arrays := SceneryMeshes.build("house", 0).surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var uv2: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var ends := 0
	for i in verts.size():
		if absf(uv[i].x - SceneryMeshes.WALLS) < 0.01 and uv2[i].y > 0.5:
			ends += 1
			check(absf(absf(verts[i].x) - 0.5) < 0.001 and verts[i].y >= 0.999, "a gable end is up under the roof at an end")
	check(ends >= 6, "the house's gable ends are marked (%d)" % ends)
	var code: String = preload("res://shaders/scenery.gdshader").code
	check(code.contains("HOUSE_EAVES = %s;" % str(SceneryMeshes.HOUSE_EAVES)) and code.contains("HOUSE_ENDS = %s;" % str(SceneryMeshes.HOUSE_ENDS)),
		"the shader's overhangs are the model's")


func test_steel_barns_have_plain_gables() -> void:
	var scenery := Scenery.new()
	scenery.route = hw1
	var steel := 0
	var barns := 0
	for b: Dictionary in hw1.buildings:
		var seed := Scenery.building_seed(b)
		var c := scenery._roof(b, b.kind, seed, 0.2, float(b.height) + 0.2)
		if b.kind == "barn" and str(b.get("roof", "gable")) == "gable":
			barns += 1
			var plain := c.a > 15.0
			steel += int(plain)
			check(plain == Scenery.steel_barn(scenery._building_color("barn", seed)), "a steel barn's plain, a red one's a gambrel")
			check(not plain or (c.a - 16.0 > 0.04 and c.a - 16.0 <= 1.0), "and keeps its own eaves")
		elif b.kind != "barn":
			check(c.a < 15.0, "only barns")
	check(steel > barns / 5 and steel < barns * 3 / 5, "some barns are steel (%d of %d)" % [steel, barns])
	check(not Scenery.steel_barn(Scenery.BARN_COLORS[0]) and Scenery.steel_barn(Scenery.BARN_COLORS[3]), "red's a painted barn, white steel")
	scenery.free()
	var code: String = preload("res://shaders/scenery.gdshader").code
	var knee: Vector2 = SceneryMeshes.GAMBREL[1]
	check(code.contains("az > %.2f" % knee.x) and code.contains("%.1f +" % knee.y), "the shader straightens the model's own gambrel")


func test_some_sheds_are_quonsets() -> void:
	# Every shed had a pitched roof; a Quonset's arch is common on Iowa farms. A Quonset is
	# its own model (a draw call where one stands), so no other shed carries the arch's points.
	for p: Vector2 in SceneryMeshes.QUONSET_GABLE + SceneryMeshes.QUONSET_GABLE_FAR:
		check(absf(p.y - (1.0 + (0.5 - p.x) * 2.0)) < 0.001, "a Quonset's roof points are in line with a gable (%s)" % p)
	check(SceneryMeshes.QUONSET_GABLE.size() >= 5 and SceneryMeshes.QUONSET_GABLE_FAR.size() >= 3, "points enough along each slope to bend")
	check("quonset" in Scenery.KINDS and "quonset" in Scenery.BUILDING_KINDS, "a kind of its own, and a building (QA's clip probe)")
	for lod in 2:
		var verts: PackedVector3Array = SceneryMeshes.build("shed", lod).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var mid_slope := 0
		for v in verts:
			mid_slope += int(v.y > 1.05 and v.y < 1.95 and absf(v.x) < 0.5)
		check(mid_slope == 0, "a shed's roof is a plain gable again, lod %d (%d points up its slopes)" % [lod, mid_slope])
	for r: RouteData in [hw1, hw22]:
		var scenery := Scenery.new()
		scenery.route = r
		var quonsets := 0
		var could := 0
		for b: Dictionary in r.buildings:
			var seed := Scenery.building_seed(b)
			var kind := Scenery.kind_of(b, seed)
			var c := scenery._roof(b, kind, seed, 0.2, float(b.height) + 0.2)
			var round_roof := c.a > 31.0
			quonsets += int(round_roof)
			check(round_roof == (kind == "quonset"), "the arch's flag on a Quonset and only on one")
			if kind == "quonset":
				check(b.kind == "shed" and str(b.get("roof", "gable")) == "gable" and Scenery.quonset(b, seed), "a gable-roofed shed, picked by Scenery.quonset")
			var span := minf(float(b.length), float(b.width))
			var long := maxf(float(b.length), float(b.width))
			if b.kind == "shed" and str(b.get("roof", "gable")) == "gable" and span >= Scenery.QUONSET_SPAN.x \
					and span <= Scenery.QUONSET_SPAN.y and long <= Scenery.QUONSET_MAX:
				could += 1
			check(not round_roof or (long <= Scenery.QUONSET_MAX and c.a - 32.0 > 0.04 and c.a - 32.0 <= 1.0), "never a hog barn's length, and keeps its eaves")
		check(quonsets > 0 and quonsets < could * 0.3, "%s: some of the sheds that could be are Quonsets (%d of %d)" % [r.id, quonsets, could])
		scenery.free()
	var code: String = preload("res://shaders/scenery.gdshader").code
	check(code.contains("float quonset = step(31.0, ea);") and code.contains("ea -= 32.0 * quonset;"), "the shader reads the flag")


func test_trees_take_their_own_forms() -> void:
	# Every broadleaf was the same rounded crown, give or take: now about one in ten is
	# columnar and one in ten spreading, never wider than drawn.
	var columnar := 0
	var spreading := 0
	var n := 2000
	for i in n:
		var form := Scenery.crown_form(i)
		check(form.x >= 0.0 and form.x < 1.0 and form.y >= 0.0 and form.y < 1.0, "in the instance's color range")
		columnar += int(form.x < Scenery.COLUMNAR)
		spreading += int(form.x > 1.0 - Scenery.SPREADING)
	check(columnar > n * 0.07 and columnar < n * 0.13 and spreading > n * 0.07 and spreading < n * 0.13,
		"about a tenth each (%d and %d of %d)" % [columnar, spreading, n])
	var code: String = preload("res://shaders/scenery.gdshader").code
	check(code.contains("COLUMNAR = %.1f" % Scenery.COLUMNAR) and code.contains("SPREADING = %.1f" % Scenery.SPREADING), "the shader and Scenery agree")
	check(code.contains("float form = INSTANCE_CUSTOM.g;") and code.contains("narrow = mix(narrow, 1.0, spreading);")
		and code.contains("1.0 / narrow)"), "read once per tree, and never wider than drawn")


func test_far_models_are_lighter() -> void:
	for kind: String in Scenery.KINDS:
		var near := SceneryMeshes.build(kind, 0).surface_get_array_len(0)
		var far := SceneryMeshes.build(kind, 1).surface_get_array_len(0)
		check(far < near, "%s: %d vertices far off, %d near" % [kind, far, near])
	check(SceneryMeshes.build("tree", 1).surface_get_array_len(0) <= 30, "a far tree is a handful of triangles")


func test_each_building_gets_its_roof() -> void:
	var scenery := Scenery.new()
	scenery.route = hw22
	var photo := {"x": 0.0, "z": 0.0, "length": 12.0, "width": 8.0, "yaw": 0.0, "height": 8.0, "eave": 4.0,
		"roof": "gable", "kind": "house", "roof_color": [120, 60, 50]}
	var c := scenery._roof(photo, "house", 1, 0.2, 8.2)
	check(c.r > c.g and c.g > 0.1, "the photo's roof color (%s)" % c)
	check(absf(c.a - 4.2 / 8.2) < 0.001, "the eaves' share of the height, walls under the ground and all (%.3f)" % c.a)
	var flat := photo.duplicate()
	flat.roof = "flat"
	check(scenery._roof(flat, "house", 1, 0.2, 8.2).a == 1.0, "a flat roof: the walls go all the way up")
	var lean := photo.duplicate()
	lean.roof = "lean"
	lean.high = -1
	var l := scenery._roof(lean, "house", 1, 0.2, 8.2).a
	check(l > 4.0 and l < 5.0, "a lean-to up to its -z side: 4 plus the eaves' share (%.3f)" % l)
	lean.high = 1
	l = scenery._roof(lean, "house", 1, 0.2, 8.2).a
	check(l > 2.0 and l < 3.0, "up to its +z side: 2 plus (%.3f)" % l)
	var none := photo.duplicate()
	none.erase("roof_color")
	none.erase("eave")
	var picked := scenery._roof(none, "house", 1, 0.2, 8.2)
	check(picked.a > 0.3 and picked.a < 0.9, "no photo, no eaves in the data: still a roof (%s)" % picked)
	check(scenery._roof(photo, "bin", 1, 0.2, 8.2) == Color(1, 1, 1, 1), "a bin has no roof stretch")
	scenery.free()


func test_the_bake_found_roofs_and_their_colors() -> void:
	for r: RouteData in [hw1, hw22]:
		var shapes := {}
		var colored := 0
		for b: Dictionary in r.buildings:
			shapes[str(b.get("roof", "?"))] = int(shapes.get(str(b.get("roof", "?")), 0)) + 1
			if b.has("roof_color"):
				colored += 1
			check(float(b.get("eave", 0.0)) <= float(b.height) + 0.01, "%s: eaves under the ridge" % r.id)
		check(shapes.get("gable", 0) > r.buildings.size() / 3, "%s: mostly pitched roofs (%s)" % [r.id, shapes])
		check(colored > r.buildings.size() / 2, "%s: most roofs colored from the photos (%d of %d)" % [r.id, colored, r.buildings.size()])


func test_trees_and_yard_lights_stand_clear_of_the_buildings() -> void:
	for r: RouteData in [hw1, hw22]:
		var trunks := 0
		for i in r.trees.size() / 5:
			if r.near_building(r.trees[i * 5], r.trees[i * 5 + 1], 0.3):
				trunks += 1
		check(trunks == 0, "%s: no tree trunk in a building (%d)" % [r.id, trunks])
		var lights := 0
		var bad := 0
		for b: Dictionary in r.buildings:
			if b.get("light") != null:
				lights += 1
				if r.near_building(float(b.light[0]), float(b.light[1]), 1.5):
					bad += 1
		check(lights > 0 and bad == 0, "%s: %d yard lights out in the yards (%d by a wall)" % [r.id, lights, bad])


func test_power_poles_step_round_buildings() -> void:
	var r := hw1
	check(r.near_building(float(r.buildings[0].x), float(r.buildings[0].z), 0.5), "the middle of a building is near it")
	check(not r.near_building(float(r.buildings[0].x) + 500.0, float(r.buildings[0].z) + 500.0, 2.0) \
		or r.buildings.size() > 0, "far off isn't (or there's another there)")
	for route: RouteData in [hw1, hw22]:
		var lines := PowerLines.new()
		lines.route = route
		lines._place(Streets.new(route))
		var hits := 0
		for pole: Transform3D in lines.poles:
			if route.near_building(pole.origin.x, pole.origin.z, PowerLines.CLEAR_OF_BUILDINGS - 0.01):
				hits += 1
		check(lines.poles.size() > 100 and hits == 0, "%s: %d poles, none by a building (%d)" % [route.id, lines.poles.size(), hits])
		lines.free()


func test_kalonas_stores_face_the_road_on_their_lots() -> void:
	for r: RouteData in [hw1, hw22]:
		var stores := r.buildings.filter(func(b): return b.kind == "store")
		check(stores.size() >= 50, "%s: stores in town (%d)" % [r.id, stores.size()])
		var mesh := SceneryMeshes.build("store", 0)
		check(mesh.surface_get_array_len(0) > 0, "a store has a model")
		check(r.lots.size() >= 50, "%s: parking lots off the photos (%d)" % [r.id, r.lots.size()])
		var lots := Lots.new()
		lots.setup(r)
		check(lots.triangle_count > 1000 and lots.get_child_count() > 0, "%s: laid on the ground (%d triangles)" % [r.id, lots.triangle_count])
		lots.free()
		# No tree standing in a lot.
		var trunks := 0
		for lot: Dictionary in r.lots:
			var outline := PackedVector2Array()
			for i in lot.outline.size() / 2:
				outline.append(Vector2(lot.outline[i * 2], lot.outline[i * 2 + 1]))
			var box := Rect2(outline[0], Vector2.ZERO)
			for p in outline:
				box = box.expand(p)
			for i in r.trees.size() / 5:
				var t := Vector2(r.trees[i * 5], r.trees[i * 5 + 1])
				if box.has_point(t) and Geometry2D.is_point_in_polygon(t, outline):
					trunks += 1
		check(trunks == 0, "%s: no tree in a lot (%d)" % [r.id, trunks])
	# The stores round the Kalona 4-way, where both runs start.
	var near := hw1.buildings.filter(func(b): return b.kind == "store" \
		and Vector2(b.x, b.z).distance_to(Vector2(-1080.9, 11689.8)) < 250.0)
	check(near.size() >= 3, "stores by the 4-way in Kalona (%d)" % near.size())
