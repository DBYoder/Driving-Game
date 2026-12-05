extends "res://tests/test_case.gd"
## The world built around a point with no car in it (WorldBuilder, docs/COLLECTION_PLAN.md
## §7, item 10): what another scene does to show the real world, from a camera of its own.


func test_the_world_around_a_camera() -> void:
	var r := RouteData.load_route("highway22")
	var world := WorldBuilder.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(world)
	world.build(r)
	var at := r.position_at(r.start_station)  # Kalona's four-way
	world.warm_up(at)
	check(world.focus == at, "built around the point it's given")
	check(world.streamer.loaded_tile_count() > 0 and world.streamer.collider_count() > 0, "the ground and the road, streamed in (%d tiles)"
		% world.streamer.loaded_tile_count())
	check(world.scenery.instance_count() > 50, "the buildings and the trees (%d)" % world.scenery.instance_count())
	check(world.fields != null and world.streamer.fields == world.fields, "one patchwork of fields")
	world.apply_settings()
	world.apply_condition(Condition.preset("night"))
	check(world.condition.id == "night" and world.night_lamps.lit, "a condition over it: night, the lamps lit")
	var glow: Vector4 = world.sky_material.get_shader_parameter("glow_b")
	check(glow.z > 0.0, "the glow of the town at the far end on the haze (%.2f)" % glow.z)
	check(world.environment.fog_depth_end == Condition.preset("night").fog_end, "its haze")
	world.apply_condition(Condition.preset("summer"))
	check(not world.night_lamps.lit and world.weather == null, "summer: lamps off; and no weather of its own (that's the drive's)")
	world.free()


## Kalona baked in full (tools/bake_town.py, docs/COLLECTION_PLAN.md §8 item 11): the ground,
## the streets, the buildings and the trees all across its 3 km square, past the drive's
## corridor: round the Casey's on E Ave, across east Kalona, and out to the square's far corner.
func test_kalona_all_the_way_across() -> void:
	var r := RouteData.load_route("highway22")
	var caseys := Vector2(5960.0, -1140.0)
	var corner := Vector2(6500.0, 300.0)  # (1.6 km from the road: outside the corridor)
	for p: Vector2 in [caseys, corner]:
		check(not is_nan(r.terrain.height_at(p.x, p.y)), "the ground at (%d, %d)" % [p.x, p.y])
	var start := r.position_at(0.0)
	check(Vector2(start.x, start.z).distance_to(corner) > 1500.0, "the corner's well off the road")
	var e_ave := r.streets.filter(func(s: Dictionary): return s.name == "E Ave")
	var past_start := e_ave.any(func(s: Dictionary):
		var pts: PackedFloat32Array = s.points
		return pts[0] < start.x + 5.0 and pts[pts.size() - 5] > caseys.x + 500.0 or pts[pts.size() - 5] < start.x + 5.0 and pts[0] > caseys.x + 500.0)
	check(past_start, "E Ave carries on east from where the drive starts, past the Casey's")
	var east_side := Vector2(6400.0, -1700.0)  # (the far side of town: past the corridor too)
	check(Vector2(start.x, start.z).distance_to(east_side) > 1150.0, "east Kalona's well off the road")
	var there := r.buildings.filter(func(b: Dictionary): return Vector2(b.x, b.z).distance_to(east_side) < 300.0)
	check(there.size() > 20, "its houses (%d)" % there.size())
	var world := WorldBuilder.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(world)
	world.build(r)
	world.warm_up(world.over_ground([east_side.x, east_side.y], 2.0))
	check(world.streamer.loaded_tile_count() > 0 and world.scenery.instance_count() > 50,
		"the world built round them: %d tiles, %d buildings and trees" % [world.streamer.loaded_tile_count(), world.scenery.instance_count()])
	world.free()
