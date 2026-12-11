class_name WorldBuilder
extends Node3D
## The real world, built around a point (docs/COLLECTION_PLAN.md §7, item 10): the sky, the
## sun and the haze; the ground, the road and its streets, streamed in around `focus`; the
## fields' patchwork; the buildings and the trees; the landmarks, the roadside, the lots, the
## junctions, the crossroads, the bridges, the power lines and the night's lamps; and one of
## the five conditions over it all. The drive (main.gd) builds it around the car; another
## scene can build it around a camera of its own.
##
## What the drive adds on top (it follows the car and the run): the corn, the props, the
## livestock, the traffic, the deer, the cops and the weather. Hand the world the weather
## (`weather`) and it's given each condition and lit with the rest.

const TOWN_GLOW := {"Iowa City": 1.0, "Kalona": 0.45, "Wellman": 0.35}  ## each town's lights on the night sky
const GLOW_REAIM_M := 400.0
const FOG_BEGIN := 450.0
const FOG_END := 3000.0  ## nothing past this is visible

var route: RouteData
var fields: Fields
var streamer: WorldStreamer
var scenery: Scenery
var landmarks: Landmarks
var roadside: Roadside
var lots: Lots
var junction: Junction
var intersections: Intersections
var bridges: Bridges
var power_lines: PowerLines
var night_lamps: NightLamps
var environment: Environment
var sky_material: ShaderMaterial  ## shaders/sky.gdshader
var sun: DirectionalLight3D
var condition: Condition
var weather: Weather  ## (optional) the drive's: given each condition, and the sky's light between flashes
var focus := Vector3.ZERO  ## where the world's built around: set it every physics frame
var still := false  ## --still: the corn's sway and the water's ripples held still
var _clock := 0.0
var _glow_at := Vector3.INF  ## where the focus was when the towns' glow was last aimed


## Builds it all for `r`. The settings (Settings) are read as they are now: load them first.
func build(r: RouteData) -> void:
	route = r
	fields = Fields.new(route)
	_add_environment()
	streamer = WorldStreamer.new()
	streamer.setup(route)
	streamer.fields = fields  # one patchwork, so harvest cuts the same fields everywhere
	add_child(streamer)
	scenery = Scenery.new()
	add_child(scenery)
	scenery.setup(route)
	scenery.density = Settings.scenery
	landmarks = Landmarks.new()
	add_child(landmarks)
	landmarks.setup(route)
	if not landmarks.airpark.is_empty():
		streamer.set_airstrip(landmarks.airpark.a, landmarks.airpark.b, landmarks.airpark.half_width)
	roadside = Roadside.new()
	add_child(roadside)
	roadside.setup(route, streamer.streets)
	lots = Lots.new()
	add_child(lots)
	lots.setup(route)
	junction = Junction.new()
	add_child(junction)
	junction.setup(route)
	intersections = Intersections.new()
	add_child(intersections)
	intersections.setup(route)
	bridges = Bridges.new()
	add_child(bridges)
	bridges.setup(route)
	power_lines = PowerLines.new()
	add_child(power_lines)
	power_lines.setup(route, streamer.streets)
	night_lamps = NightLamps.new()
	add_child(night_lamps)
	night_lamps.add_all(Scenery.yard_lamps(route), "yard")
	for kind: String in landmarks.lamps:
		night_lamps.add_all(landmarks.lamps[kind], kind)


## Builds everything around `at` right away (the ground, the road, the buildings and the
## trees), and makes it the focus.
func warm_up(at: Vector3) -> void:
	focus = at
	streamer.warm_up(at)
	scenery.warm_up(at)


## The clock the corn and the water move by (the world_clock shader global, as TIME but
## held still with `still`), wrapped the way TIME rolls over.
func _process(delta: float) -> void:
	if not still:
		_clock = fposmod(_clock + delta, 3600.0)
		RenderingServer.global_shader_parameter_set("world_clock", _clock)


func _physics_process(_delta: float) -> void:
	streamer.focus = focus
	scenery.focus = focus
	aim_town_glow()


## The graphics settings, applied to the world and the view of it (and again whenever they
## change): the 3D resolution, anti-aliasing, how much scenery and how detailed, the ground's
## detail, the night's lamps, the sun's shadows.
func apply_settings() -> void:
	var vp := get_viewport()
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = Settings.render_scale
	vp.msaa_3d = Viewport.MSAA_2X if Settings.msaa() else Viewport.MSAA_DISABLED
	scenery.near_lod = Settings.detail_distance()
	if scenery.density != Settings.scenery:
		scenery.density = Settings.scenery
	RenderingServer.global_shader_parameter_set("ground_detail", Settings.ground_detail())
	night_lamps.max_lamps = 6 if Settings.preset == "low" else NightLamps.MAX_LAMPS
	apply_light()


## The sun and the sky's light for the condition, with the sun's shadows if the setting's
## on and the condition has any (Condition.light: the light's turned down to suit them).
## Trees, buildings, poles, signs, fences and everything on the road cast them; the ground,
## the road and the corn don't.
func apply_light() -> void:
	if condition == null:
		return
	var light := condition.light(Settings.shadows)
	sun.light_energy = light.sun
	environment.ambient_light_energy = light.ambient
	if weather:
		weather.base_ambient = light.ambient
	sky_material.set_shader_parameter("sun_energy", condition.sun_energy)  # (the disk in the sky stays as bright)
	sun.shadow_enabled = light.shadows
	# For the lit shaders' fix (shaders/sun.gdshaderinc): what the two passes are drawn with.
	var sky := condition.ambient.srgb_to_linear()
	var haze := condition.haze.srgb_to_linear()
	RenderingServer.global_shader_parameter_set("sun_shadow_scale", condition.shadow_sun if light.shadows else 0.0)
	RenderingServer.global_shader_parameter_set("sky_light_drawn", Vector3(sky.r, sky.g, sky.b) * float(light.ambient))
	RenderingServer.global_shader_parameter_set("sky_light_full", Vector3(sky.r, sky.g, sky.b) * condition.ambient_energy)
	RenderingServer.global_shader_parameter_set("haze_color", Vector3(haze.r, haze.g, haze.b))
	RenderingServer.global_shader_parameter_set("haze_range", Vector2(condition.fog_begin, condition.fog_end))
	RenderingServer.global_shader_parameter_set("sky_sheen", condition.sky_sheen)
	RenderingServer.global_shader_parameter_set("cloud_shadows", cloud_shadows(condition))
	RenderingServer.global_shader_parameter_set("ground_wet", condition.rain)
	RenderingServer.global_shader_parameter_set("ground_snow", condition.snow)
	if light.shadows:
		sun.shadow_opacity = condition.shadow
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if Settings.shadow_splits() >= 4 \
			else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = Settings.shadow_distance()


## The clouds' shadows for the shaders (clouds.gdshaderinc): the share of the ground under
## one and how much of the sun one keeps off; none where the preset leaves them out.
static func cloud_shadows(c: Condition) -> Vector2:
	return Vector2(c.cloud_cover, c.cloud_shadows if Settings.cloud_shadows() else 0.0)


## One of the five conditions over the world: the sky, the haze, the sun, the ground and
## the road, the leaves and the snow, the lots, the landmarks, the junction, the bridges,
## the weather (if it's been handed one), the light, the towns' glow and the lamps.
func apply_condition(c: Condition) -> void:
	condition = c
	for pair: Array in [["sky_top_color", c.sky_top], ["sky_horizon_color", c.sky_horizon],
			["ground_horizon_color", c.haze], ["ground_bottom_color", c.haze], ["cloud_cover", c.cloud_cover],
			["cloud_color", c.cloud_color], ["cloud_shade", c.cloud_shade], ["stars", c.stars]]:
		sky_material.set_shader_parameter(pair[0], pair[1])
	environment.ambient_light_color = c.ambient
	environment.adjustment_enabled = true
	environment.adjustment_saturation = c.saturation
	environment.adjustment_contrast = c.contrast
	environment.adjustment_brightness = c.brightness
	environment.fog_light_color = c.haze
	environment.fog_depth_begin = c.fog_begin
	environment.fog_depth_end = c.fog_end
	sun.rotation_degrees = c.sun_rotation
	sun.light_color = c.sun_color
	streamer.apply_condition(c)
	scenery.set_look(c.leaf, c.snow, c.night, c.fall, c.bare, c.haze)
	lots.set_look(c.asphalt, c.snow)
	landmarks.set_look(c.snow, c.night)
	junction.apply_condition(c)
	bridges.set_look(c.snow)
	if weather:
		weather.apply(c)
	apply_light()  # (after the weather's had the condition: it flashes the sky's light)
	aim_town_glow(true)
	RenderingServer.global_shader_parameter_set("lamp_glow", c.night)
	night_lamps.set_lit(c.night > 0.5)


## The towns at each end of the route, lighting the haze over them at night: a glow along
## the horizon toward each in the sky (sky.gdshader), brighter the bigger and nearer the
## town, fading out as you come into it (you're among its lights then). Aimed again only
## when the focus has come GLOW_REAIM_M on (the sky's lighting is drawn again when it
## changes), and never by day.
func aim_town_glow(force := false) -> void:
	if condition == null:
		return
	var here := focus
	if not force and (condition.night <= 0.0 or here.distance_to(_glow_at) < GLOW_REAIM_M):
		return
	_glow_at = here
	var ends := [[String(route.info.get("from", "")), route.position_at(route.start_station)],
		[String(route.info.get("to", "")), route.position_at(route.road_end)]]
	for k in 2:
		var away := Vector2(ends[k][1].x - here.x, ends[k][1].z - here.z)
		var dist := maxf(away.length(), 1.0)
		var strength := condition.night * float(TOWN_GLOW.get(ends[k][0], 0.3)) \
			* clampf(2500.0 / dist, 0.5, 1.5) * clampf(dist / 600.0, 0.0, 1.0)
		sky_material.set_shader_parameter("glow_a" if k == 0 else "glow_b",
			Vector4(away.x / dist, away.y / dist, strength, 0.0))


## A point `up` meters over the ground at [x, z] (over the road's height where there's no
## ground baked).
func over_ground(xz: Array, up: float) -> Vector3:
	var x := float(xz[0])
	var z := float(xz[1])
	var h := route.terrain.height_at(x, z)
	if is_nan(h):
		h = route.position_at(route.nearest_station(Vector3(x, 0.0, z))).y
	return Vector3(x, h + up, z)


func _add_environment() -> void:
	sky_material = ShaderMaterial.new()
	sky_material.shader = preload("res://shaders/sky.gdshader")
	# Below the horizon the sky only shows past the edge of the terrain; it's haze (each
	# condition sets its own: apply_condition).
	var sky := Sky.new()
	sky.sky_material = sky_material

	var env := Environment.new()
	environment = env
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	# Neutral fill light; sky-colored ambient turns the asphalt blue.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.82, 0.82, 0.78)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# Summer haze: a long view over the fields that fades out before the world ends
	# (the coarse horizon ground reaches ~4 km past the road) and hides things arriving.
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.76, 0.81, 0.85)
	env.fog_depth_begin = FOG_BEGIN
	env.fog_depth_end = FOG_END
	env.fog_sky_affect = 0.25

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -35.0, 0.0)
	sun.light_energy = 1.1
	sun.shadow_enabled = false  # (the Shadows setting turns them on: apply_light)
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 1.5
	add_child(sun)
