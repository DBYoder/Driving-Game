class_name Condition
extends RefCounted
## The five ways to drive the road (PLAN.md §4.6): the light and weather, what's growing,
## what's on the road, how much grip there is. Pure data; main.gd's apply_condition()
## hands it to the systems it touches. Each has its own records.

const IDS := ["summer", "harvest", "night", "storm", "winter"]
## [saturation, contrast, brightness] per condition (see `saturation`).
const GRADES := {"summer": [1.04, 1.03, 1.0], "harvest": [1.06, 1.04, 1.0], "night": [0.85, 1.0, 1.03],
	"storm": [0.66, 1.05, 0.96], "winter": [0.88, 1.03, 1.0]}

var id := "summer"
var display_name := "Summer afternoon"
var tagline := "Tall green corn, full grip."

# Sky and light
var sky_top := Color(0.36, 0.55, 0.82)
var sky_horizon := Color(0.78, 0.83, 0.86)
var haze := Color(0.76, 0.81, 0.85)  ## fog, and the sky below the horizon
var ambient := Color(0.82, 0.82, 0.78)
var ambient_energy := 0.55
var sun_rotation := Vector3(-48.0, -35.0, 0.0)  ## degrees
var sun_color := Color(1.0, 1.0, 1.0)
var sun_energy := 1.1
var fog_begin := 450.0
var fog_end := 3000.0
var cloud_cover := 0.32  ## share of the sky (sky.gdshader)
var cloud_color := Color(1.0, 1.0, 1.0)  ## sunlit
var cloud_shade := Color(0.70, 0.74, 0.80)  ## underneath
var cloud_shadows := 0.7  ## of the sun's light a cloud's shadow keeps off the land (0: none: overcast, night)
var stars := 0.0
## The sun's shadows (the Shadows setting): how dark (0: none, as at night), and how much
## of the sun's and the sky's light to use with them. The renderer draws a light that
## casts shadows in a pass of its own, added on top, which comes out brighter than the
## same light without them: these bring each condition back to how it looks without
## (matched by eye and by the picture's average brightness, within a few percent).
var shadow := 0.75
var shadow_sun := 0.33  ## of sun_energy
var shadow_ambient := 0.85  ## of ambient_energy
## The sky's faint reflection on the ground, the roads and the buildings (linear light,
## added to them): what the renderer's own came to, measured, now that the lit shaders
## draw it themselves (shaders/sun.gdshaderinc: the shadows' fix has to know it).
var sky_sheen := Vector3(0.0043, 0.0080, 0.0134)
var clock := 16 * 60 + 12  ## the time on the dash clock (minutes after midnight) as the run starts
## The picture's color, graded per condition (the Environment's adjustments, done in the
## tonemapping pass the renderer runs anyway): how colorful, how contrasty, how bright.
## A storm's washed out, night's a little cold, a summer afternoon's crisp.
var saturation := 1.0
var contrast := 1.0
var brightness := 1.0

# The land (a July afternoon's: deep green corn, beans a shade lighter, the grass greener
# than either, not lime)
var corn_leaf := Color(0.20, 0.40, 0.12)
var corn_tassel := Color(0.62, 0.58, 0.36)
var corn_ground := Color(0.21, 0.35, 0.12)  ## corn fields from afar (terrain.gdshader): as dark as the corn's own top
var soybeans := Color(0.26, 0.43, 0.13)
var hay := Color(0.58, 0.60, 0.30)
var pasture := Color(0.33, 0.46, 0.18)
var verge := Color(0.36, 0.50, 0.20)
var stubble := Color(0.62, 0.55, 0.38)  ## a harvested field
var harvested := 0.0  ## share of the corn fields already cut (no corn standing)
var leaf := Color(0.25, 0.42, 0.17)  ## tree leaves; brown-gray is bare branches
var fall := 0.0  ## the leaves turned, each tree its own color (yellow, orange, red; some still green)
var bare := 0.0  ## the broadleaf trees bare: smaller, twiggy crowns (conifers keep their needles)
var snow := 0.0  ## on roofs, trees and the ground
var asphalt := Color(0.17, 0.17, 0.18)
var gravel := Color(0.56, 0.51, 0.42)
var road_verge := Color(0.34, 0.45, 0.19)

# Driving
var grip := 1.0  ## all surfaces
var ice_grip := 1.0  ## on bridges and where trees shade the road (winter's black ice)
var wind_gusts := 0.0  ## peak side pressure, N per square meter of the car's side
var night := 0.0  ## headlights, lit windows, yard lights, lanterns
var rain := 0.0
var snowfall := 0.0
var lightning := false

# Traffic and deer
var deer_rate := 1.0
var deer_coat := Deer.SUMMER_COAT  ## gray-brown from the fall on
var same_direction := {"buggy": 0.0, "tractor": 0.3, "semi": 0.12, "car": 0.58}  ## mix after the buggies
var oncoming := {"semi": 0.2, "pickup": 0.3, "car": 0.5}


static func preset(condition_id: String) -> Condition:
	if condition_id == "thaw":
		return _thaw()
	var c := Condition.new()
	c.id = condition_id
	match condition_id:
		"harvest":
			c.display_name = "Harvest dusk"
			c.clock = 19 * 60 + 5
			c.tagline = "Brown corn, stubble, combines and grain trucks. More deer."
			c.sky_top = Color(0.28, 0.34, 0.55)
			c.sky_horizon = Color(0.95, 0.62, 0.38)
			c.haze = Color(0.78, 0.62, 0.50)
			c.ambient = Color(0.85, 0.70, 0.60)
			c.ambient_energy = 0.42
			c.sun_rotation = Vector3(-9.0, -78.0, 0.0)
			c.sun_color = Color(1.0, 0.68, 0.42)
			c.sun_energy = 0.95
			c.shadow = 0.8  # long ones, across the road
			c.shadow_sun = 0.49
			c.sky_sheen = Vector3(0.0039, 0.0035, 0.0065)
			c.fog_begin = 350.0
			c.fog_end = 2600.0
			c.cloud_cover = 0.3
			c.cloud_shadows = 0.6  # (the low sun: softer)
			c.cloud_color = Color(1.0, 0.72, 0.52)
			c.cloud_shade = Color(0.50, 0.42, 0.50)
			c.corn_leaf = Color(0.52, 0.42, 0.24)
			c.corn_tassel = Color(0.66, 0.56, 0.36)
			c.corn_ground = Color(0.55, 0.46, 0.28)
			c.soybeans = Color(0.60, 0.48, 0.22)
			c.hay = Color(0.60, 0.56, 0.32)
			c.pasture = Color(0.48, 0.48, 0.26)
			c.verge = Color(0.52, 0.52, 0.30)
			c.road_verge = Color(0.46, 0.45, 0.27)
			c.harvested = 0.45
			c.leaf = Color(0.72, 0.42, 0.16)
			c.fall = 1.0
			c.deer_rate = 1.6
			c.deer_coat = Deer.WINTER_COAT
			c.same_direction = {"buggy": 0.0, "combine": 0.3, "tractor": 0.2, "grain_truck": 0.2, "car": 0.3}
			c.oncoming = {"grain_truck": 0.3, "semi": 0.15, "pickup": 0.25, "car": 0.3}
		"night":
			c.display_name = "Night"
			c.clock = 23 * 60 + 47
			c.tagline = "Headlights only. Buggy lanterns, yard lights, deer ×3."
			c.sky_top = Color(0.02, 0.03, 0.07)
			c.sky_horizon = Color(0.06, 0.07, 0.12)
			c.haze = Color(0.04, 0.05, 0.08)
			c.ambient = Color(0.40, 0.45, 0.65)
			c.ambient_energy = 0.12
			c.sun_rotation = Vector3(-35.0, 140.0, 0.0)  # the moon
			c.sun_color = Color(0.55, 0.62, 0.85)
			c.sun_energy = 0.28  # (a bright one: the fields and the barns' shapes stand out from the dark)
			c.shadow = 0.0
			c.sky_sheen = Vector3.ZERO
			c.fog_begin = 250.0
			c.fog_end = 2400.0
			c.cloud_cover = 0.22
			c.cloud_shadows = 0.0  # (no sun to cast them)
			c.cloud_color = Color(0.13, 0.15, 0.21)
			c.cloud_shade = Color(0.04, 0.05, 0.08)
			c.stars = 1.0
			c.night = 1.0
			c.deer_rate = 3.0
		"storm":
			c.display_name = "Thunderstorm"
			c.clock = 14 * 60 + 31
			c.tagline = "Rain, wet grip, lightning, gusts. Bad news for the Windstar."
			c.sky_top = Color(0.20, 0.23, 0.26)
			c.sky_horizon = Color(0.40, 0.44, 0.44)
			c.haze = Color(0.38, 0.42, 0.42)
			c.ambient = Color(0.70, 0.75, 0.75)
			c.ambient_energy = 0.45
			c.sun_rotation = Vector3(-60.0, -20.0, 0.0)
			c.sun_color = Color(0.80, 0.86, 0.88)
			c.sun_energy = 0.45
			c.shadow = 0.3  # faint, under the overcast
			c.shadow_sun = 0.38
			c.shadow_ambient = 0.92
			c.sky_sheen = Vector3(0.0024, 0.0030, 0.0033)
			c.fog_begin = 120.0
			c.fog_end = 1500.0
			c.cloud_cover = 0.95
			c.cloud_shadows = 0.0  # (overcast: the light comes from all over)
			c.cloud_color = Color(0.40, 0.43, 0.46)
			c.cloud_shade = Color(0.20, 0.22, 0.24)
			c.corn_leaf = Color(0.16, 0.33, 0.12)
			c.corn_ground = Color(0.26, 0.36, 0.16)
			# Under the overcast the land's darker and duller than a sunny day's, the grass and
			# the leaves a deep wet green, not lime; the hay and the gravel darker for the rain.
			c.soybeans = Color(0.21, 0.33, 0.13)
			c.hay = Color(0.42, 0.43, 0.25)
			c.pasture = Color(0.24, 0.34, 0.16)
			c.verge = Color(0.25, 0.35, 0.17)
			c.road_verge = Color(0.24, 0.33, 0.16)
			c.leaf = Color(0.19, 0.32, 0.14)
			c.gravel = Color(0.42, 0.39, 0.33)
			c.asphalt = Color(0.10, 0.10, 0.11)
			c.grip = 0.72
			c.wind_gusts = 260.0
			c.rain = 1.0
			c.lightning = true
		"winter":
			c.display_name = "Winter"
			c.clock = 8 * 60 + 13
			c.tagline = "Snow, black ice on bridges and in the shade, snowplows, whiteout."
			c.sky_top = Color(0.62, 0.66, 0.72)
			c.sky_horizon = Color(0.86, 0.88, 0.90)
			c.haze = Color(0.86, 0.88, 0.90)
			c.ambient = Color(0.85, 0.88, 0.95)
			c.ambient_energy = 0.6
			c.sun_rotation = Vector3(-22.0, -20.0, 0.0)
			c.sun_color = Color(0.95, 0.96, 1.0)
			c.sun_energy = 0.7
			c.shadow = 0.35
			c.shadow_sun = 0.14  # (snow's nearly white already: any more and it's all one white)
			c.shadow_ambient = 0.7
			c.sky_sheen = Vector3(0.0090, 0.0104, 0.0120)
			c.fog_begin = 60.0
			c.fog_end = 900.0
			c.cloud_cover = 0.8
			c.cloud_shadows = 0.0  # (overcast)
			c.cloud_color = Color(0.88, 0.90, 0.93)
			c.cloud_shade = Color(0.64, 0.67, 0.72)
			c.corn_ground = Color(0.86, 0.87, 0.88)
			c.soybeans = Color(0.88, 0.89, 0.90)
			c.hay = Color(0.84, 0.85, 0.85)
			c.pasture = Color(0.87, 0.88, 0.89)
			c.verge = Color(0.90, 0.91, 0.92)
			c.stubble = Color(0.86, 0.87, 0.88)  # (snow: the stalks through it are terrain.gdshader's)
			c.harvested = 1.0
			c.deer_coat = Deer.WINTER_COAT
			c.road_verge = Color(0.88, 0.89, 0.91)
			c.gravel = Color(0.76, 0.75, 0.73)
			c.asphalt = Color(0.25, 0.25, 0.27)
			c.leaf = Color(0.38, 0.33, 0.28)  # bare branches
			c.bare = 1.0
			c.snow = 0.85
			c.grip = 0.82
			c.ice_grip = 0.3
			c.snowfall = 1.0
			c.same_direction = {"buggy": 0.0, "snowplow": 0.12, "tractor": 0.05, "semi": 0.1, "car": 0.73}
			c.oncoming = {"snowplow": 0.08, "semi": 0.17, "pickup": 0.35, "car": 0.4}
	var grade: Array = GRADES.get(condition_id, [1.0, 1.0, 1.0])
	c.saturation = grade[0]
	c.contrast = grade[1]
	c.brightness = grade[2]
	return c


## The sun's and the sky's light, with the sun's shadows or without: {shadows, sun,
## ambient} (the energies main gives the sun and the environment).
func light(with_shadows: bool) -> Dictionary:
	var on := with_shadows and shadow > 0.0
	return {"shadows": on, "sun": sun_energy * (shadow_sun if on else 1.0),
		"ambient": ambient_energy * (shadow_ambient if on else 1.0)}


## How lit the (unshaded) corn should look: roughly what the sky and sun give a lit
## surface, relative to summer's.
func corn_light() -> Color:
	var lit := ambient * ambient_energy + sun_color * sun_energy * 0.6
	return Color(lit.r / 1.11, lit.g / 1.11, lit.b / 1.08)


## Key for this condition's records on the route that's on (Routes.records_key): the
## plain car name for summer (the records from before conditions existed),
## "car|condition" for the others.
func records_key(car_name: String) -> String:
	return Routes.records_key(car_name if id == "summer" else "%s|%s" % [car_name, id])


## Late winter with the snow gone (not one of the garage's IDS: frost seeding's, BACKLOG A22):
## winter's gray sky and bare trees over dormant brown grass and bare fields, the ground frozen.
static func _thaw() -> Condition:
	var c := preset("winter")
	c.id = "thaw"
	c.display_name = "Late winter"
	c.tagline = "The snow's gone, the ground's frozen: frost seeding time."
	c.snow = 0.0
	c.snowfall = 0.0
	c.fog_begin = 200.0
	c.fog_end = 2200.0
	c.cloud_cover = 0.6
	c.shadow_sun = 0.3
	c.corn_ground = Color(0.40, 0.34, 0.26)
	c.soybeans = Color(0.50, 0.44, 0.33)
	c.stubble = Color(0.58, 0.50, 0.36)
	c.hay = Color(0.55, 0.50, 0.34)
	c.pasture = Color(0.52, 0.48, 0.31)
	c.verge = Color(0.56, 0.52, 0.36)
	c.road_verge = Color(0.52, 0.48, 0.34)
	c.gravel = Color(0.62, 0.60, 0.56)
	c.grip = 0.95
	c.ice_grip = 0.6
	return c
