extends "res://tests/test_case.gd"

var route := RouteData.load_from("res://data/routes/highway1")


func test_every_condition_is_complete() -> void:
	for id: String in Condition.IDS:
		var c := Condition.preset(id)
		check(c.id == id, "%s: id" % id)
		check(c.display_name != "" and c.tagline != "", "%s: has a name and a tagline" % id)
		check(c.fog_end > c.fog_begin, "%s: fog thickens with distance" % id)
		check(c.grip > 0.5 and c.grip <= 1.0, "%s: grip %.2f" % [id, c.grip])
		check(c.ice_grip > 0.0 and c.ice_grip <= 1.0, "%s: ice grip" % id)
		check(c.deer_rate >= 1.0, "%s: deer rate" % id)
		for mix: Dictionary in [c.same_direction, c.oncoming]:
			for kind: String in mix:
				check(Traffic.KINDS.has(kind), "%s: unknown vehicle %s" % [id, kind])


func test_records_are_kept_per_condition() -> void:
	check(Condition.preset("summer").records_key("1993 Acura Legend") == "1993 Acura Legend",
		"summer keeps the records from before conditions")
	var keys := {}
	for id: String in Condition.IDS:
		keys[Condition.preset(id).records_key("1993 Acura Legend")] = true
	check(keys.size() == Condition.IDS.size(), "each condition has its own records")


func test_the_named_conditions_do_what_they_say() -> void:
	check(Condition.preset("night").deer_rate == 3.0, "night: deer x3")
	check(Condition.preset("storm").grip < 1.0 and Condition.preset("storm").lightning, "storm: wet, lightning")
	check(Condition.preset("winter").ice_grip < 0.5 and Condition.preset("winter").harvested == 1.0,
		"winter: black ice, the corn's all in")
	check(Condition.preset("harvest").same_direction.has("combine"), "harvest: combines")
	check(Condition.preset("winter").same_direction.has("snowplow"), "winter: snowplows")


func test_harvest_cuts_some_corn_fields() -> void:
	var fields := Fields.new(route)
	var corn := 0
	var cut := 0
	fields.harvested = 0.45
	for cx in 40:
		for cz in 40:
			var x := fields.offset.x + (cx + 0.5) * Fields.FIELD_SIZE
			var z := fields.offset.y + (cz + 0.5) * Fields.FIELD_SIZE
			var h := Fields.cell_hash(cx, cz)
			if h < 0.45:
				corn += 1
				if fields.crop_at(x, z) == Fields.STUBBLE:
					cut += 1
	check(corn > 500, "plenty of corn fields to look at (%d)" % corn)
	check(cut > corn * 0.3 and cut < corn * 0.6, "about 45%% of the corn cut (%d of %d)" % [cut, corn])
	fields.harvested = 0.0
	var x0 := fields.offset.x + 0.5 * Fields.FIELD_SIZE
	check(fields.crop_at(x0, fields.offset.y + 0.5 * Fields.FIELD_SIZE) != Fields.STUBBLE, "summer: nothing cut")


func test_traffic_mix_matches_the_old_summer_odds() -> void:
	var mix := {"tractor": 0.3, "car": 0.7}
	check(Traffic._pick(mix, 0.55, 0.5) == "tractor", "just past the buggies: a tractor")
	check(Traffic._pick(mix, 0.85, 0.5) == "car", "past the tractors: a car")
	var oncoming := {"semi": 0.2, "pickup": 0.3, "car": 0.5}
	check(Traffic._pick(oncoming, 0.1, 0.0) == "semi", "semi under 0.2")
	check(Traffic._pick(oncoming, 0.4, 0.0) == "pickup", "pickup under 0.5")
	check(Traffic._pick(oncoming, 0.99, 0.0) == "car", "car for the rest")
	check(Traffic._pick({"buggy": 0.0, "snowplow": 0.35, "car": 0.6}, 0.2, 0.15) == "snowplow", "zero shares skipped")


func test_radio_titles() -> void:
	check(Radio.title_of("/x/radio/03 - Some Song.mp3") == "Some Song", "track number dropped")
	check(Radio.title_of("/x/radio/KCJJ_ad.ogg") == "KCJJ ad", "underscores to spaces")
	check(Radio.find_songs("/nonexistent/radio").is_empty(), "no folder, no songs")


func test_each_condition_has_its_own_grade() -> void:
	for id: String in Condition.IDS:
		var c := Condition.preset(id)
		check(c.saturation > 0.5 and c.saturation < 1.3 and c.contrast >= 1.0 and c.contrast < 1.2
			and c.brightness > 0.8 and c.brightness <= 1.05, "%s: a gentle grade (%s, %s, %s)" % [id, c.saturation, c.contrast, c.brightness])
	check(Condition.preset("storm").saturation < Condition.preset("summer").saturation - 0.2, "the storm's washed out")
	check(Condition.preset("night").saturation < 1.0, "night's a little cold")
	check(Condition.preset("night").sun_energy >= 0.2, "and the moon's bright enough to see the fields by")


func test_the_trees_through_the_year() -> void:
	check(Condition.preset("harvest").fall == 1.0 and Condition.preset("summer").fall == 0.0, "fall colors at harvest")
	check(Condition.preset("winter").bare == 1.0 and Condition.preset("harvest").bare == 0.0, "bare branches in winter")


func test_the_summer_fields_are_deep_green() -> void:
	var c := Condition.preset("summer")
	var lum := func(k: Color) -> float: return 0.2126 * k.r + 0.7152 * k.g + 0.0722 * k.b
	check(lum.call(c.corn_ground) < lum.call(c.soybeans) and lum.call(c.soybeans) < lum.call(c.verge),
		"corn darker than beans, beans than the grass: a patchwork from above")
	for k: Color in [c.corn_ground, c.soybeans, c.pasture, c.verge]:
		check(k.g < 0.55 and k.r < k.g * 0.8, "green, not lime or straw (%s)" % k)


func test_winter_roads_are_plowed() -> void:
	check(ProjectSettings.has_setting("shader_globals/ground_snow"), "the ground's snow is a shader global (Main sets it from Condition.snow)")
	check(Condition.preset("winter").snow > 0.5 and Condition.preset("summer").snow == 0.0, "snow in winter only")
	var road: String = preload("res://shaders/road.gdshader").code
	var street: String = preload("res://shaders/street.gdshader").code
	check(road.contains("g_plowed(") and street.contains("g_plowed("), "the road and the streets plowed, the snow on their edges")
	check(road.contains("* (1.0 - plowed)"), "and a line under the snow doesn't shine in the headlights")


func test_rain_and_snow_are_unseen_at_the_lens() -> void:
	# A drop falling a meter from the camera was a white bar across the screen (and in the
	# in-car view they fell through the roof).
	var w := Weather.new()
	w.setup(null, null, null, null)
	for p: CPUParticles3D in [w._rain, w._snow, w._drift]:
		var m := (p.mesh as QuadMesh).material as StandardMaterial3D
		check(m.distance_fade_mode == BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA, "faded by distance")
		check(m.distance_fade_min_distance >= 1.0, "unseen within a meter (%.1f)" % m.distance_fade_min_distance)
		check(m.distance_fade_max_distance > m.distance_fade_min_distance and m.distance_fade_max_distance <= 5.0,
			"and whole a few meters out (%.1f)" % m.distance_fade_max_distance)
	w.free()


func test_bare_crowns_let_the_sky_through_at_their_edges() -> void:
	# A bare tree was a solid brown pod. Without transparency (it would cost every crown its
	# early depth test) the twigs thin toward the outline, where the haze shows through.
	var scenery := Scenery.new()
	scenery.material = ShaderMaterial.new()
	scenery.material.shader = load("res://shaders/scenery.gdshader")
	var winter := Condition.preset("winter")
	scenery.set_look(winter.leaf, winter.snow, winter.night, winter.fall, winter.bare, winter.haze)
	check(scenery.material.get_shader_parameter("behind") == winter.haze, "the season's haze is behind the twigs")
	var code: String = scenery.material.shader.code
	check(code.contains("if (twiggy > 0.0) {") and code.contains("+ behind * 0.75 * thin"), "only on bare crowns: summer's leaves pay nothing")
	check(not code.contains("discard"), "no alpha test")
	scenery.free()


func test_pictures_can_be_held_still() -> void:
	# For a before and after that differ only where the change did (--still): everything that
	# moves by the clock moves by world_clock, which Main holds still; no shader uses TIME.
	check(ProjectSettings.has_setting("shader_globals/world_clock"), "the world_clock shader global")
	var moving := 0
	for file: String in DirAccess.get_files_at("res://shaders"):
		if file.ends_with(".gdshader") or file.ends_with(".gdshaderinc"):
			var code := FileAccess.get_file_as_string("res://shaders/" + file)
			check(not code.contains("TIME"), "%s moves by world_clock, not TIME" % file)
			moving += int(code.contains("world_clock"))
	check(moving >= 2, "the corn and the water move by it (%d)" % moving)
	var w := Weather.new()
	w.still = true
	(Engine.get_main_loop() as SceneTree).root.add_child(w)  # (its rain's hiss plays)
	w.setup(null, null, null, null)
	w.apply(Condition.preset("storm"))
	check(not w._rain.visible and not w._rain.emitting, "no falling rain in a still picture")
	w.free()


func test_the_storm_dulls_the_land() -> void:
	# Under a black sky the verge was summer's lime green, as if the sun were out.
	var summer := Condition.preset("summer")
	var storm := Condition.preset("storm")
	for field: String in ["verge", "road_verge", "pasture", "soybeans", "hay", "leaf", "gravel"]:
		var sunny: Color = summer.get(field)
		var wet: Color = storm.get(field)
		check(wet.v < sunny.v * 0.9, "%s: darker in the storm (%.2f vs %.2f)" % [field, wet.v, sunny.v])
		check(wet.s <= sunny.s + 0.01, "%s: no more colorful" % field)


func test_winter_stubble_and_blowing_snow() -> void:
	var winter := Condition.preset("winter")
	check(winter.stubble.s < 0.05, "the cut fields are under snow...")
	var terrain: String = preload("res://shaders/terrain.gdshader").code
	check(terrain.contains("crop = mix(crop, STALKS,") and terrain.contains("if (ground_snow > 0.0) {"), "...with the stalks standing up through it in their rows")
	var w := Weather.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(w)
	w.setup(null, null, null, null)
	w.apply(winter)
	check(w._drift.emitting and w._drift.visible, "in the snow, more of it blows low over the ground")
	check(w._drift.direction.dot(-Weather.WIND_FROM) > 0.9 and w._drift.initial_velocity_min >= 5.0, "fast, with the wind")
	w.apply(Condition.preset("summer"))
	check(not w._drift.emitting and not w._drift.visible, "not in the summer")
	w.free()
	var road: String = preload("res://shaders/road.gdshader").code
	check(road.contains("world_clock * DRIFT_SPEED") and road.contains("float snakes"), "and it snakes across the road")


func test_clouds_cast_shadows_on_fair_days() -> void:
	check(ProjectSettings.has_setting("shader_globals/cloud_shadows"), "cloud shadows are a shader global (Main sets it from the condition)")
	check(Condition.preset("summer").cloud_shadows > 0.5 and Condition.preset("harvest").cloud_shadows > 0.3, "a summer afternoon's and harvest dusk's clouds cast shadows")
	for id: String in ["night", "storm", "winter"]:
		check(Condition.preset(id).cloud_shadows == 0.0, "%s: none (no sun, or overcast)" % id)
	var sun: String = preload("res://shaders/sun.gdshaderinc").code
	check(sun.contains("clouds_at("), "the lit shaders take them off the sun's light")
	for path: String in ["res://shaders/corn.gdshader", "res://shaders/corn_canopy.gdshader"]:
		check((load(path) as Shader).code.contains("clouds_at("), "and the corn dims under them (%s)" % path.get_file())
