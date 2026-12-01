// Side roads and town streets (scripts/world/streets.gd): asphalt or gravel, with grass
// skirts past the edges. Two-lane highways get a dashed yellow center line, four-lane
// roads a double yellow and white lane lines. Gravel roads have two paler wheel tracks and a looser middle.
// UV.x = meters from the middle, UV.y = meters along, UV2 = (kind, half width).
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
#include "res://shaders/sun.gdshaderinc"
#include "res://shaders/ground.gdshaderinc"

uniform vec3 asphalt : source_color = vec3(0.17, 0.17, 0.18);
uniform vec3 gravel : source_color = vec3(0.56, 0.51, 0.42);
uniform vec3 verge : source_color = vec3(0.40, 0.48, 0.24);
uniform vec3 yellow : source_color = vec3(0.95, 0.74, 0.10);
uniform vec3 white : source_color = vec3(0.92, 0.92, 0.92);

varying float lateral;
varying float along;
varying vec2 info;
varying vec3 world_pos;

float stripe(float x, float center, float hw) {
	float aa = fwidth(x) * 0.75;
	return 1.0 - smoothstep(hw - aa, hw + aa, abs(x - center));
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	lateral = UV.x;
	along = UV.y;
	info = UV2;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	sun_dist = length(VERTEX);
	float a = abs(lateral);
	float hw = info.y;
	bool on_road = a <= hw + 0.01;
	// Streets overlap where they cross: an up normal on the road itself shades every
	// overlapping piece the same, so the overlap can't flicker. The skirts are faceted.
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	n = dot(n, VIEW) < 0.0 ? -n : n;
	NORMAL = on_road ? normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz) : n;

	// Grain and stones in world space (shaders/ground.gdshaderinc), the same on overlapping
	// pieces.
	float px = g_pixel(world_pos);
	vec2 wp = world_pos.xz;
	vec3 col;
	if (info.x < 0.5) {
		col = g_asphalt(asphalt * 1.06, wp, px);
		// Edge wear: a little lighter at the very edge.
		col = mix(col, gravel * 0.8, smoothstep(hw - 0.25, hw, a) * 0.5);
		if (hw >= 3.8) {
			float dash = step(fract(along / 12.19), 0.25);
			float center = hw >= 5.0
				? max(stripe(lateral, 0.17, 0.06), stripe(lateral, -0.17, 0.06))
				: stripe(lateral, 0.0, 0.06) * dash;
			col = mix(col, yellow, center);
			if (hw >= 5.0) {
				col = mix(col, white, max(stripe(a, hw * 0.5, 0.06) * dash, stripe(a, hw - 0.3, 0.07)));
			}
		}
	} else {
		// Two wheel tracks packed paler, loose stone in the middle and at the edges.
		float tracks = info.x < 1.5 ? stripe(a, 1.0, 0.45) : stripe(a, 0.75, 0.3);
		col = g_gravel(gravel * 0.98, wp, px) * mix(0.93, 1.07, tracks);
	}
	col = on_road ? col : g_grass(verge * 0.97, wp, px);
	col = mix(col, SNOW, on_road ? g_plowed(hw - a, along, lateral) : 0.0);  // (plowed to the curbs)
	float soaked = on_road && info.x < 0.5 ? g_soaked(wp) : 0.0;  // (wet: the paved streets)
	col *= 1.0 - WET_DARK * soaked;
	ALBEDO = col;
	// (The sky's reflection, as the sun's fix needs to know it: shaders/sun.gdshaderinc.)
	SPECULAR = 0.0;
	EMISSION = sun_encode(sun_decode(g_emission(ALBEDO, world_pos, 1.0)) + g_wet_shine(soaked, NORMAL, VIEW));
}
