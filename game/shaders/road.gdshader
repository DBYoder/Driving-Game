// Two-lane rural highway: asphalt, gravel shoulders, white edge lines, and a yellow
// center line that's solid where you can't pass and dashed where you can.
// UV.x is meters from the centerline (negative = left), UV.y is the station, and
// UV2 is 1 where the line is solid for (northbound, southbound) traffic, COLOR.r is
// 1 on a bridge's deck (concrete shoulders and edges), COLOR.g is 1 on a town's main
// street (a parking lane and a concrete gutter where the gravel would be), and COLOR.b
// how much of a snowbank there's room for (RoadMesher.BANK: lifted here in winter).
// Close up (shaders/ground.gdshaderinc) the asphalt has its grain, lighter worn wheel paths
// and a darker strip down the middle of each lane, tar-sealed cracks and the odd patch; the
// shoulders are loose stones, the grass in patches.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
#define RETROREFLECTIVE
#include "res://shaders/sun.gdshaderinc"
#include "res://shaders/ground.gdshaderinc"

uniform vec3 asphalt : source_color = vec3(0.17, 0.17, 0.18);
uniform vec3 gravel : source_color = vec3(0.56, 0.51, 0.42);
uniform vec3 verge : source_color = vec3(0.40, 0.48, 0.24);
uniform vec3 concrete : source_color = vec3(0.58, 0.58, 0.55);
uniform vec3 yellow : source_color = vec3(0.95, 0.74, 0.10);
uniform vec3 white : source_color = vec3(0.92, 0.92, 0.92);
uniform float lane_width = 3.66;
uniform float paved_half_width = 4.26;
uniform float gravel_half_width = 6.5;
// Rumble strips (RoadMesher.rumble_strip): grooves `strip_pitch` m apart, down the middle
// (within `center_strip` of it) and on the paved shoulder (between edge_strip.x and .y).
uniform float center_strip = 0.22;
uniform vec2 edge_strip = vec2(3.83, 4.21);
uniform float strip_pitch = 0.3;
// Winter's snowbank (RoadMesher.BANK): from bank.x m out, highest at .y, gone by .z.
uniform vec3 bank = vec3(5.3, 6.5, 7.7);
uniform float bank_height = 0.65;
// Black ice (winter): 1 along the stations where it is, a texel per ICE_STEP meters.
uniform sampler2D ice_mask : filter_linear, repeat_disable;
uniform float ice_length = 1.0;  // meters the mask covers; 0 = no ice

varying float lateral;
varying float station;
varying vec2 solid;
varying float deck;
varying float town;
varying vec3 world_pos;
varying float banked;  // the snowbank here, 0-1 of bank_height
const float DRIFT_SPEED = 6.0;  // m/s the snow snakes across the road (slower than what blows over it: Weather.DRIFT_SPEED)

// 1 inside a stripe of half-width `hw` around `center`, antialiased by screen-space width.
float stripe(float x, float center, float hw) {
	float aa = fwidth(x) * 0.75;
	return 1.0 - smoothstep(hw - aa, hw + aa, abs(x - center));
}

void vertex() {
	lateral = UV.x;
	station = UV.y;
	solid = UV2;
	deck = COLOR.r;
	town = COLOR.g;
	// The snowbank: rounded across, lumpy along (the plow's load spilling unevenly), as
	// deep as the snow is.
	banked = 0.0;
	if (ground_snow > 0.0 && COLOR.b > 0.0) {
		float t = clamp((abs(UV.x) - bank.x) / (bank.z - bank.x), 0.0, 1.0);
		float lumps = 0.65 + 0.7 * g_noise(vec2(UV.y / 6.0, sign(UV.x) * 5.3));
		banked = pow(max(sin(PI * t), 0.0), 0.8) * COLOR.b * lumps * min(ground_snow / 0.85, 1.0);
		VERTEX.y += banked * bank_height;
	}
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}


// Tar-sealed cracks across the lanes, now and then, wandering a little, and along the
// paving seam by the centerline for a stretch. `s` is the station, `x` m from the
// centerline: 1 on one.
float tar(float s, float x, float px) {
	float cell = floor(s / 13.0);
	float h = g_hash(vec2(cell, 7.0));
	float line = 0.0;
	if (h < 0.5) {
		float at = (cell + 0.2 + 0.6 * g_hash(vec2(cell, 9.0))) * 13.0
			+ sin(x * 1.3 + h * 40.0) * 0.35 + sin(x * 4.1 + h * 17.0) * 0.08;
		float from = -4.3 + 3.0 * g_hash(vec2(cell, 11.0));
		float to = 4.3 - 3.0 * g_hash(vec2(cell, 13.0));
		float aa = fwidth(s) + 0.01;
		line = (1.0 - smoothstep(0.035, 0.035 + aa, abs(s - at))) * step(from, x) * step(x, to);
	}
	float run = floor(s / 41.0);
	if (g_hash(vec2(run, 21.0)) < 0.45) {
		float seam = 0.42 * sign(g_hash(vec2(run, 23.0)) - 0.5) + sin(s * 0.35 + run) * 0.12 + sin(s * 1.7) * 0.03;
		line = max(line, 1.0 - smoothstep(0.03, 0.03 + fwidth(x) + 0.01, abs(x - seam)));
	}
	return line * g_fine(0.6, px);
}

// 1 on a patch of newer (darker) asphalt, every so often in one lane.
float patch(float s, float x) {
	float cell = floor(s / 47.0);
	if (g_hash(vec2(cell, 31.0)) > 0.2) {
		return 0.0;
	}
	float s0 = (cell + 0.1 + 0.5 * g_hash(vec2(cell, 33.0))) * 47.0;
	float len = 2.5 + 6.0 * g_hash(vec2(cell, 35.0));
	float xs = x * (g_hash(vec2(cell, 37.0)) < 0.5 ? -1.0 : 1.0);
	float x0 = 0.4 + 1.2 * g_hash(vec2(cell, 39.0));
	float x1 = x0 + 1.0 + 1.5 * g_hash(vec2(cell, 41.0));
	return step(s0, s) * step(s, s0 + len) * step(x0, xs) * step(xs, x1);
}

void fragment() {
	sun_dist = length(VERTEX);
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = dot(n, VIEW) < 0.0 ? -n : n;

	float a = abs(lateral);
	float px = g_pixel(world_pos);
	vec2 wp = world_pos.xz;
	vec3 col;
	if (a <= paved_half_width) {
		col = g_asphalt(asphalt, wp, px);
		float lane = a - lane_width * 0.5;  // m from the middle of the lane (either way)
		float in_lane = step(a, lane_width);
		float tracks = exp(-pow((abs(lane) - 0.86) / 0.34, 2.0)) * in_lane;
		float oil = exp(-pow(lane / 0.3, 2.0)) * in_lane;
		col *= 1.0 + 0.11 * tracks - 0.10 * oil * g_fade(0.6, px);
		col = mix(col, col * 0.84, patch(station, lateral));
		col = mix(col, asphalt * 0.62, tar(station, lateral, px) * 0.85);
	} else if (a <= gravel_half_width) {
		col = g_gravel(gravel, wp, px);
	} else {
		col = g_grass(verge, wp, px);
	}
	col = mix(col, concrete * (1.0 + (g_noise(wp / 2.3) - 0.5) * 0.08), step(0.5, deck) * step(paved_half_width, a));
	float curbed = step(0.5, town) * step(paved_half_width, a) * step(a, gravel_half_width);
	col = mix(col, asphalt, curbed * step(a, gravel_half_width - 0.6));
	col = mix(col, concrete * 1.15, curbed * step(gravel_half_width - 0.6, a));
	// US marking: 10 ft dashes every 40 ft. Each driver obeys the line nearer their lane
	// (northbound drive on the +x side); if both may pass, it's one dashed line.
	float dash = step(fract(station / 12.19), 0.25);
	float north_line = stripe(lateral, 0.17, 0.06) * max(solid.x, dash);
	float south_line = stripe(lateral, -0.17, 0.06) * max(solid.y, dash);
	float both_may_pass = (1.0 - solid.x) * (1.0 - solid.y);
	float center_lines = mix(max(north_line, south_line), stripe(lateral, 0.0, 0.06) * dash, both_may_pass);
	float edge_line = stripe(a, lane_width + 0.08, 0.075);
	col = mix(col, yellow, center_lines);
	col = mix(col, white, edge_line);
	// Rumble strips: milled grooves (painted over), shadowed in their dip; a darker band from afar.
	float strip_zone = (1.0 - smoothstep(center_strip - 0.02, center_strip + 0.02, a))
		+ smoothstep(edge_strip.x - 0.02, edge_strip.x + 0.02, a) * (1.0 - smoothstep(edge_strip.y - 0.02, edge_strip.y + 0.02, a));
	float groove = 1.0 - smoothstep(0.18, 0.32, abs(fract(station / strip_pitch) - 0.5));
	col *= 1.0 - 0.24 * strip_zone * mix(0.45, groove, g_fade(strip_pitch, px)) * (1.0 - step(0.5, deck)) * (1.0 - step(0.5, town));
	// Ice: a dark, glassy glaze over the pavement, easy to see if you're looking.
	float ice = ice_length > 0.0 ? texture(ice_mask, vec2(station / ice_length, 0.5)).r : 0.0;
	ice *= 1.0 - smoothstep(paved_half_width - 0.3, paved_half_width + 0.3, a);
	col = mix(col, vec3(0.10, 0.12, 0.15), ice * 0.65);
	// Wet: darker, in patches where the water lies (the paved part; the gravel soaks it up).
	float soaked = g_soaked(wp) * (1.0 - smoothstep(paved_half_width, paved_half_width + 0.4, a)) * (1.0 - ice);
	col *= 1.0 - WET_DARK * soaked;
	// Snow: plowed off the lanes onto the shoulders in a ridge, drifting back over the
	// edges in wisps (g_plowed); and the lanes salted pale but for the wheel tracks.
	float plowed = 0.0;
	if (ground_snow > 0.0) {  // (a global: summer's pixels skip all of it)
		float lane_m = a - lane_width * 0.5;
		float bare = exp(-pow((abs(lane_m) - 0.86) / 0.34, 2.0)) * step(a, lane_width);
		col = mix(col, vec3(0.58, 0.58, 0.59) * (0.9 + 0.2 * g_noise(wp / 3.0)),
			ground_snow * 0.3 * (1.0 - bare) * step(a, paved_half_width) * (1.0 - max(center_lines, edge_line)));
		plowed = g_plowed(lane_width + 0.35 - a, station, lateral) * (1.0 - curbed * 0.5);  // (the ridge past the edge line)
		// Snow snaking over the pavement with the wind (from the west: Weather.WIND_FROM):
		// thin streams drawn out along it, wavering, sliding across, thicker where a gust
		// carries more. (From afar, only a faint haze of them.)
		float x = wp.x - world_clock * DRIFT_SPEED;
		float waver = (g_noise(vec2(x / 3.5, wp.y / 2.0)) - 0.5) * 6.0;
		float snake = smoothstep(0.58, 0.9, g_noise(vec2(x / 1.8, wp.y / 0.45 + waver)) * 0.75
			+ g_noise(vec2(x / 0.7, wp.y / 0.25)) * 0.25 * g_fine(0.25, px));
		float gusts = smoothstep(0.3, 0.75, g_noise(vec2(x / 14.0, wp.y / 11.0) + 3.0));
		float snakes = mix(0.18, snake, g_fade(0.5, px)) * gusts * step(a, paved_half_width + 0.3);
		col = mix(col, SNOW, snakes * 0.6 * ground_snow);
		plowed = max(plowed, snakes * 0.6 * ground_snow);
		col = mix(col, SNOW, plowed);
		// The bank: snow, gray in blotches low down on its side toward the road, with the
		// slush the traffic's thrown up at it.
		if (banked > 0.0) {
			float blotch = smoothstep(0.3, 0.75, g_noise(vec2(station / 1.3, a * 4.0)) * 0.75 + g_noise(wp / 0.45) * 0.25 * g_fine(0.45, px));
			float slush = (1.0 - smoothstep(bank.x, bank.y + 0.3, a)) * (1.0 - smoothstep(0.2, 0.7, banked)) * (0.35 + 0.65 * blotch);
			col = mix(col, SNOW * mix(vec3(1.0), vec3(0.68, 0.68, 0.66), slush), smoothstep(0.0, 0.1, banked));
		}
	}
	ALBEDO = col;
	retro = max(center_lines, edge_line) * (1.0 - ice) * (1.0 - plowed);
	// (The sky's reflection, as the sun's fix needs to know it: shaders/sun.gdshaderinc. Ice
	// keeps the renderer's own: it's a mirror.)
	ROUGHNESS = mix(1.0, 0.12, ice);
	SPECULAR = 0.9 * ice;
	EMISSION = sun_encode(sun_decode(g_emission(ALBEDO, world_pos, 1.0 - ice)) + g_wet_shine(soaked, NORMAL, VIEW));
}
