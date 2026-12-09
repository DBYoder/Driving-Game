extends "res://tests/test_case.gd"
## Phase 6: settings, menus, practice runs, sounds, the horn and the run's title.

const SettingsScript := preload("res://scripts/autoload/settings.gd")
const TEMP_SETTINGS := "user://test_settings.cfg"

var route := RouteData.load_from("res://data/routes/highway1")


func test_presets_set_everything_and_the_rest_can_change() -> void:
	var s = SettingsScript.new()
	s.set_preset("low", false)
	check(s.render_scale < 1.0 and s.scenery == 0.5 and s.particles() < 1.0 and not s.msaa(), "Low: lower resolution, half the trees, less rain")
	s.set_preset("high", false)
	check(s.render_scale == 1.0 and s.msaa() and s.detail_distance() > Scenery.NEAR_LOD, "High: anti-aliasing, detail further out")
	s.step("render_scale", -1)
	check(s.render_scale == 0.9 and s.preset == "high", "the resolution changes on its own; the preset stays")
	s.step("scenery", 1)
	check(s.scenery == 0.5, "scenery: everything -> half")
	s.step("scenery", 1)
	s.step("scenery", 1)
	check(s.scenery == 1.0, "and round again")
	s.step("master_volume", -1)
	s.step("master_volume", -1)
	check_near(s.master_volume, 0.8, 0.001, "volume in 10% steps")
	for i in 20:
		s.step("radio_volume", -1)
	check(s.radio_volume == 0.0 and s.describe("radio_volume") == "0%", "down to 0, no further")
	s.step("rumble", 1)
	check(not s.rumble and s.describe("rumble") == "Off", "rumble switches off")
	check(s.shake and s.describe("shake") == "On", "the camera shakes, to start with")
	s.step("shake", 1)
	check(not s.shake and s.describe("shake") == "Off", "and that switches off")
	s.free()


func test_settings_are_saved_and_come_back() -> void:
	var s = SettingsScript.new()
	s.save_path = TEMP_SETTINGS
	s.set_preset("low", false)
	s.step("effects_volume", -1)
	s.step("fullscreen", 1)
	s.step("shake", 1)
	s.save()
	var t = SettingsScript.new()
	t.load_file(TEMP_SETTINGS)
	check(t.preset == "low" and t.render_scale == s.render_scale and t.scenery == 0.5, "graphics come back")
	check_near(t.effects_volume, 0.9, 0.001, "volumes come back")
	check(t.fullscreen, "full screen comes back")
	check(not t.shake, "camera shake off comes back")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_SETTINGS))
	t.load_file(TEMP_SETTINGS)
	check(t.preset == "medium" and t.rumble, "no file: the defaults")
	s.free()
	t.free()


func test_a_menu_moves_chooses_and_changes() -> void:
	var m := Menu.new()
	m.setup("TEST")
	m.add_button("a", "First")
	m.add_option("b", "Second", "On")
	m.add_button("c", "Third")
	var chosen := []
	var adjusted := []
	var closed := []
	m.chosen.connect(func(id): chosen.append(id))
	m.adjusted.connect(func(id, d): adjusted.append([id, d]))
	m.closed.connect(func(): closed.append(true))
	m.open()
	m.move(-1)
	check(m.selected_id() == "c", "▲ from the top wraps to the bottom")
	m.accept()
	check(chosen == ["c"], "Enter chooses a button")
	m.move(-1)
	m.change(-1)
	m.accept()
	check(adjusted == [["b", -1], ["b", 1]], "◀ ▶ and Enter change a setting")
	m.change(1)
	m.move(-1)
	m.change(1)
	check(adjusted.size() == 3, "◀ ▶ do nothing on a button")
	m.back()
	check(closed.size() == 1, "Esc backs out")
	m.set_value("b", "Off")
	check(m.items[1].value == "Off", "settings show their value")
	m.free()


func test_practice_runs_save_nothing() -> void:
	var path := "user://test_practice_records.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var t := RunTracker.new(100.0, 1000.0, "Test car", path)
	t.practice = true
	t.update(500.0, 0.0)
	check(t.running(), "a practice run starts wherever it starts")
	t.update(1000.0, 30.0)
	t.record_score(5000)
	check(t.best_time == 0.0 and t.best_score == 0 and not t.new_best, "nothing's saved")
	check(RunTracker.saved_records(path, "Test car") == [0, 0.0], "not even on disk")
	var real := RunTracker.new(100.0, 1000.0, "Test car", path)
	real.update(150.0, 0.0)
	real.update(1000.0, 600.0)
	real.record_score(4321)
	check(RunTracker.saved_records(path, "Test car") == [4321, 600.0], "a real run is")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_sounds_are_made_from_scratch() -> void:
	for id: String in ["crunch", "thud", "clang", "crack", "whoosh"]:
		var w := Sfx.get_stream(id)
		var seconds := w.data.size() / 2.0 / Sfx.RATE
		check(seconds > 0.2 and seconds < 1.0 and w.loop_mode == AudioStreamWAV.LOOP_DISABLED, "%s: %.2f s, once" % [id, seconds])
		var loudest := 0
		for i in range(0, w.data.size(), 2):
			loudest = maxi(loudest, absi(w.data.decode_s16(i)))
		check(loudest > 20000, "%s isn't silent" % id)
	for car_id: String in CarStats.CARS:
		var horn := Sfx.get_stream("horn_" + car_id)
		check(horn.loop_mode == AudioStreamWAV.LOOP_FORWARD, "%s's horn loops while held" % car_id)
	check(Sfx.get_stream("horn_tercel") != Sfx.get_stream("horn_windstar"), "each car has its own horn")


func test_the_horn_spooks_deer_ahead() -> void:
	var car := Car.new()
	car.stats = CarStats.preset("legend")
	car.route = route
	car.station = 5000.0
	car.lateral = 1.83
	var run := Run.new()
	var deer := Deer.new()
	deer.setup(route, car, run, PropField.new(), Traffic.new(), 1)
	deer.spots.clear()
	# One frozen in the lane 60 m ahead, one coming in from the field 100 m ahead, one
	# behind the car, one far up the road.
	var frozen := deer._add_animal(deer.add_spot(5060.0, 1.0, 1, false), 0, 1.83)  # in the right lane
	frozen.frozen = true
	var coming := deer._add_animal(deer.add_spot(5100.0, 1.0, 1, false), 0, 80.0)
	var behind := deer._add_animal(deer.add_spot(4950.0, 1.0, 1, false), 0, 80.0)
	var far := deer._add_animal(deer.add_spot(5600.0, 1.0, 1, false), 0, 80.0)
	var coming_dir := coming.dir
	check(deer.spook(Deer.HORN_RANGE) == 2, "a honk spooks the two deer ahead in range")
	check(not frozen.frozen and frozen.spooked, "the one in the road snaps out of it")
	var right := route.right_at(frozen.station)
	check(frozen.dir.dot(right) > 0.9, "and runs for the nearer ditch (the right)")
	check(coming.dir.is_equal_approx(-coming_dir), "the one coming turns back")
	check(not behind.spooked and not far.spooked, "the ones behind and far ahead don't care")
	check(deer.honked_off == 2, "counted")
	deer.free()
	run.free()
	car.free()


func test_runs_get_a_title() -> void:
	check(Awards.title_for({"wreck": "You hit an Amish buggy"}) == "The horse saw that coming.", "the buggy")
	check(Awards.title_for({"wreck": "Rolled it", "car": "windstar"}).begins_with("Minivan gymnastics"), "rolling the Windstar")
	check(Awards.title_for({"wreck": "Head-on with a semi"}).begins_with("Two lanes"), "a head-on")
	check(Awards.title_for({"raw": {"Corn": 2000}}).contains("400 m of corn"), "plowing corn (5 points a meter)")
	check(Awards.title_for({"counts": {"Mailbox": 9}}).begins_with("Federal mailbox offender"), "mailboxes")
	check(Awards.title_for({"counts": {"Lost the cop": 1, "Jurisdiction": 1}}) == "The Dukes of Washington County.", "two escapes")
	check(Awards.title_for({"finished": true, "seconds": 600.0, "score": 20000}) == "Hauling cheese curds.", "a fast finish")
	check(Awards.title_for({"finished": true, "seconds": 900.0, "score": 1000}) == "Drove it like a rental.", "a timid finish")
	check(Awards.title_for({}) == "Just another day on Highway 1.", "nothing much")


func test_the_score_counts_what_happened() -> void:
	var s := ScoreKeeper.new()
	s.car_multiplier = 1.5
	s.add("Mailbox", 50)
	s.add("Mailbox", 50)
	s.add("Corn", 25, false)
	check(s.counts.Mailbox == 2 and s.raw.Mailbox == 100, "two mailboxes, 100 points before multipliers")
	check(s.raw.Corn == 25, "5 m of corn")
	s.reset()
	check(s.counts.is_empty() and s.raw.is_empty(), "a new run starts from nothing")


func test_the_suns_shadows_are_a_setting() -> void:
	var s = SettingsScript.new()
	s.set_preset("low", false)
	check(not s.shadows, "Low: no shadows (they cost half as many draw calls again)")
	s.set_preset("medium", false)
	check(s.shadows and s.describe("shadows") == "On", "Medium: shadows")
	s.set_preset("high", false)
	check(s.shadows and s.shadow_distance() > 200.0 and s.shadow_splits() == 4, "High: further out, in more detail")
	s.step("shadows", 1)
	check(not s.shadows and s.preset == "high" and s.describe("shadows").begins_with("Off"), "they switch off on their own; the preset stays")
	s.save_path = TEMP_SETTINGS
	s.save()
	var t = SettingsScript.new()
	t.load_file(TEMP_SETTINGS)
	check(not t.shadows, "and that's saved")
	var old := ConfigFile.new()
	old.set_value("graphics", "preset", "medium")
	old.save(TEMP_SETTINGS)
	t.load_file(TEMP_SETTINGS)
	check(t.shadows == SettingsScript.preset_shadows("medium"), "a settings file from before shadows takes its preset's")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_SETTINGS))
	s.free()
	t.free()


func test_each_condition_is_lit_for_its_shadows() -> void:
	for id: String in Condition.IDS:
		var c := Condition.preset(id)
		var without: Dictionary = c.light(false)
		var with: Dictionary = c.light(true)
		check(not without.shadows and is_equal_approx(without.sun, c.sun_energy) and is_equal_approx(without.ambient, c.ambient_energy),
			"%s without shadows: its own light" % id)
		if c.shadow > 0.0:
			check(with.shadows and with.sun < c.sun_energy and with.ambient <= c.ambient_energy,
				"%s with shadows: the light turned down to suit them (sun %.2f, sky %.2f)" % [id, with.sun, with.ambient])
		else:
			check(not with.shadows and is_equal_approx(with.sun, c.sun_energy), "%s: no shadows (by moonlight)" % id)
	check(Condition.preset("night").shadow == 0.0 and Condition.preset("harvest").shadow > Condition.preset("storm").shadow,
		"none at night; long dark ones at dusk, faint ones under the storm")


func test_the_ground_eases_its_facets_and_keeps_its_detail_off_on_low() -> void:
	var mesh := route.terrain.build_mesh(0)
	var arrays := mesh.surface_get_arrays(0)
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	check(normals.size() == (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), "the terrain has a normal per vertex")
	check(normals.size() > 0 and normals[normals.size() / 2].y > 0.8, "pointing up off gentle ground (%s)" % normals[normals.size() / 2])
	var far := route.horizon.build_mesh(0).surface_get_arrays(0)
	check((far[Mesh.ARRAY_NORMAL] as PackedVector3Array).size() > 0, "so has the ground out to the horizon")
	var s = SettingsScript.new()
	s.set_preset("low", false)
	check(s.ground_detail() == 0.0, "Low: only the broad patches on the ground")
	s.set_preset("medium", false)
	check(s.ground_detail() == 1.0, "Medium: the rows, grain and stones too")
	s.free()


func test_no_cloud_shadows_on_low() -> void:
	var was := [Settings.preset, Settings.render_scale, Settings.scenery, Settings.shadows]
	var summer := Condition.preset("summer")
	Settings.set_preset("low", false)
	check(not Settings.cloud_shadows() and WorldBuilder.cloud_shadows(summer).y == 0.0, "Low: no clouds' shadows")
	Settings.set_preset("medium", false)
	check(Settings.cloud_shadows() and WorldBuilder.cloud_shadows(summer) == Vector2(summer.cloud_cover, summer.cloud_shadows),
		"Medium: the summer's (%s)" % WorldBuilder.cloud_shadows(summer))
	check(summer.cloud_shadows > 0.0, "which has some")
	Settings.set_preset(was[0], false)
	Settings.render_scale = was[1]
	Settings.scenery = was[2]
	Settings.shadows = was[3]


func test_the_lamps_light_the_ground_at_night() -> void:
	var yard := Scenery.yard_lamps(route)
	check(yard.size() > 500, "a yard light at most farmhouses (%d)" % yard.size())
	var lamps := NightLamps.new()
	lamps.add_all(yard, "yard")
	lamps.add(Vector3(10, 8, 10), "street")
	check(lamps.lamp_count() == yard.size() + 1, "all of them kept")
	lamps._ready()
	lamps.pick(Vector3(10, 0, 10))
	check(lamps.count >= 1 and lamps.count <= NightLamps.MAX_LAMPS, "the nearest picked, at most %d (%d)" % [NightLamps.MAX_LAMPS, lamps.count])
	var first: Color = lamps._image.get_pixel(0, 0)
	check(Vector3(first.r, first.g, first.b).distance_to(Vector3(10, 8, 10)) < 0.01, "the nearest first")
	lamps.max_lamps = 6
	lamps.pick(yard[0])
	check(lamps.count <= 6, "fewer on Low")
	lamps.set_lit(false)
	check(lamps.count == 0, "none by day")
	lamps.free()


func test_brake_lights() -> void:
	var model := CarModel.new()
	var stats := CarStats.preset("legend")
	var wheels := []
	for i in 4:
		var w := Car.Wheel.new()
		w.mount = Vector3(-0.7 if i % 2 == 0 else 0.7, stats.mount_y, -1.3 if i < 2 else 1.3)
		w.front = i < 2
		wheels.append(w)
	model.build(stats, wheels)
	model.set_brake(1.0, false)
	var lights: ShaderMaterial = model._lights
	check(lights.get_shader_parameter("brake") == 1.0 and lights.get_shader_parameter("reversing") == 0.0, "the brake lights come on")
	model.set_brake(0.0, true)
	check(lights.get_shader_parameter("reversing") == 1.0, "and the reversing lights going backward")
	model.set_headlights(true)
	check(model._halos != null and model._halos.multimesh.instance_count == 4, "two headlights and two tail lights glow at night")
	model.set_headlights(false)
	check(not model._halos.visible, "and not by day")
	model.free()


func test_the_records_headers_line_up() -> void:
	var menus := Menus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menus)
	menus.setup("")
	var grid := menus.driving.records_table()
	menus.add_child(grid)
	grid.size = grid.get_combined_minimum_size()
	grid.notification(Container.NOTIFICATION_SORT_CHILDREN)
	var headers: Array = grid.get_children().slice(1, Condition.IDS.size() + 1)
	check(headers.any(func(l: Label): return l.text.contains("\n")) and headers.any(func(l: Label): return not l.text.contains("\n")),
		"one-line and two-line headers")
	var bottom: float = headers[0].position.y + headers[0].size.y
	for l: Label in headers:
		check(l.vertical_alignment == VERTICAL_ALIGNMENT_BOTTOM and is_equal_approx(l.position.y + l.size.y, bottom),
			"%s sits on the same bottom line" % l.text.replace("\n", " "))
	menus.free()
