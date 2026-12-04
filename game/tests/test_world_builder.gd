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
