// Farmland: a patchwork of quarter-quarter-section fields with grass along the roads, and
// mown lawns around the farmsteads and all through town. Close up (shaders/ground.gdshaderinc)
// the crops are in rows (soybeans and cut corn, each field its own way), hay lies in mown
// swaths, the combine's passes show on a cut field, the grass is in patches, and a fence row
// of rougher grass runs between fields. The ground's faceted, softened by the mesh's own
// normals so the big triangles don't show from up high.
// UV.x = meters from the road, UV.y = meters from the nearest building (0 in town).
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
#include "res://shaders/sun.gdshaderinc"
#include "res://shaders/ground.gdshaderinc"

uniform vec3 corn : source_color = vec3(0.32, 0.43, 0.18);  // about corn_canopy's top from afar
uniform vec3 stubble : source_color = vec3(0.62, 0.55, 0.38);  // a corn field after harvest
uniform float harvested = 0.0;  // share of corn fields cut (Fields.harvested)
uniform vec3 soybeans : source_color = vec3(0.34, 0.50, 0.17);
uniform vec3 hay : source_color = vec3(0.58, 0.60, 0.30);
uniform vec3 pasture : source_color = vec3(0.42, 0.50, 0.24);
uniform vec3 verge : source_color = vec3(0.47, 0.57, 0.29);
// A quarter of a quarter section (1/4 mile), the classic Iowa field. Offset lines the
// field edges up with the real section-line roads.
uniform float field_size = 402.336;
uniform vec2 field_offset = vec2(0.0);
uniform float verge_width = 16.0;
uniform float yard_width = 24.0;
uniform float facets = 0.45;  // how much of the faceted look stays (1: all, 0: smooth)
// The airpark's (Fields.hay_cells, AirparkLandmark): the fields round it are hay whatever their
// hash says (cells x0, z0 to x1, z1, inclusive), and the strip's mown down its middle (its
// ends, x z x z, and half its width; 0: none).
uniform vec4 hay_cells = vec4(1e6, 1e6, -1e6, -1e6);
uniform vec4 airstrip = vec4(0.0);
uniform float airstrip_half = 0.0;
const float ROW_M = 0.76;  // 30-inch rows
const float COMBINE_M = 9.14;  // a 30-foot head's passes
const float SWATH_M = 4.2;  // a mower-conditioner's
const float FENCE_ROW_M = 2.6;  // the rough grass between fields
const vec3 STALKS = vec3(0.44, 0.37, 0.26);  // corn stubble standing up through the snow
const float BANK_FAR = 20.5;  // UV2.y: (BANK_FAR - meters from a creek's water) / 25.5 (TerrainTiles.banks)
const float BANK_MUD = 1.0;  // bare mud this far up from the water...
const float BANK_GRASS = 9.0;  // ...damp grass to here

varying vec3 world_pos;
varying float road_dist;
varying float yard_dist;
varying float woods;
varying float drift;  // the ground's broad tone (see vertex()), 0-1
varying float bank;  // meters from the nearest creek's or river's water (BANK_FAR: none near)

// 32-bit integer hash of a field cell to [0, 1). Must match Fields.cell_hash() in
// scripts/world/fields.gd so game logic (corn to plow) agrees with what's drawn.
float cell_hash(vec2 cell) {
	uvec2 c = uvec2(ivec2(cell));
	uint h = (c.x * 73856093u) ^ (c.y * 19349663u);
	h = (h ^ (h >> 13u)) * 0x5bd1e995u;
	h ^= h >> 15u;
	return float(h & 0xFFFFFFu) / 16777216.0;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	road_dist = UV.x;
	yard_dist = UV.y;
	woods = UV2.x;
	bank = BANK_FAR - UV2.y * 25.5;  // (the horizon's ground has no UV2: 0, far from any water)
	// Broad drift across the ground, as it reads from a rise or from the air: the low ground
	// wetter and darker, the knolls drier and yellower (two scales: 170 and 61 m). It's
	// smooth against the 8 m vertices, so it's worked out here and interpolated: nothing per
	// pixel (an earlier version did it per pixel and cost the terrain a seventh of its
	// frame rate on a software renderer).
	drift = g_noise(world_pos.xz / 170.0) * 0.6 + g_noise(world_pos.xz / 61.0 + 7.0) * 0.4;
}

void fragment() {
	sun_dist = length(VERTEX);
	// Face normal from screen-space derivatives for the low-poly look, eased toward the
	// mesh's smooth one.
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	n = dot(n, VIEW) < 0.0 ? -n : n;
	vec3 smooth_n = length(NORMAL) > 0.5 ? normalize(NORMAL) : n;
	NORMAL = normalize(mix(smooth_n, n, facets));

	float px = g_pixel(world_pos);
	vec2 wp = world_pos.xz;
	vec2 local = (wp - field_offset) / field_size;
	vec2 cell = floor(local);
	float h = cell_hash(cell);
	if (all(greaterThanEqual(cell, hay_cells.xy)) && all(lessThanEqual(cell, hay_cells.zw))) {
		h = 0.89;  // (hay: see Fields.crop_at)
	}
	// Each field's rows run one way or the other.
	float along = cell_hash(cell + vec2(5.0, 91.0)) < 0.5 ? wp.x : wp.y;
	float across = cell_hash(cell + vec2(5.0, 91.0)) < 0.5 ? wp.y : wp.x;
	// A cut field (see Fields.crop_at) is stubble in rows.
	bool cut = cell_hash(cell + vec2(57.0, 13.0)) < harvested;
	vec3 crop;
	if (h < 0.45) {
		if (cut) {
			float rows = g_rows(across, ROW_M, 2, px);
			float passes = step(0.5, fract(across / (2.0 * COMBINE_M)));
			crop = stubble * (0.95 + 0.10 * rows) * (0.97 + 0.06 * passes * g_fade(COMBINE_M, px))
				* (1.0 + (g_noise(wp / 7.0) - 0.5) * 0.10);
			// Under snow, the cut stalks still stand up through it in their rows: thin tan
			// lines, broken, and more of them where the wind's scoured the snow thinner (a
			// beige cast to the field from afar).
			if (ground_snow > 0.0) {
				float stalks = g_rows(across, ROW_M, 2, px);
				float broken = mix(0.5, g_noise(vec2(along / 0.8, floor(across / ROW_M + 0.5) * 3.1)), g_fine(0.8, px));
				float scoured = smoothstep(0.2, 0.8, g_noise(wp / 31.0 + 3.7));
				crop = mix(crop, STALKS, min(ground_snow * stalks * mix(0.2, 0.95, scoured) * (0.4 + 0.6 * broken), 0.8));
			}
		} else {
			crop = corn * (1.0 + (g_noise(wp / 13.0) - 0.5) * 0.10) * (0.96 + 0.08 * g_rows(across, ROW_M, 1, px));
		}
	} else if (h < 0.85) {
		// Soybeans: the soil shows between the rows up close.
		float rows = g_rows(across, ROW_M, 2, px);
		crop = soybeans * (0.84 + 0.26 * rows) * (1.0 + (g_noise(wp / 11.0) - 0.5) * 0.12);
	} else if (h < 0.93) {
		// Hay, mown: lighter and darker swaths the mower laid down, there and back.
		float swaths = 0.5 + 0.5 * sin(across / SWATH_M * 3.14159);
		crop = hay * (0.94 + 0.12 * mix(0.5, swaths, g_fade(SWATH_M, px))) * (1.0 + (g_noise(wp / 9.0) - 0.5) * 0.10);
	} else {
		crop = g_grass(pasture, wp, px) * (1.0 + (g_noise(wp / 3.5) - 0.5) * 0.12 * g_fine(3.5, px));
	}
	// Each field its own tone, and warmer or cooler (planted earlier or later, a different
	// hybrid): in the shader, so the far fields differ as the near ones do.
	crop *= 0.9 + 0.2 * cell_hash(cell + vec2(17.0, 31.0));
	crop *= mix(vec3(0.96, 1.0, 1.06), vec3(1.07, 1.01, 0.9), cell_hash(cell + vec2(3.0, 77.0)));
	// The drift (vertex()) on the crop: under snow, or in the dusk's brown, a crop has no
	// color to drift, so only its tone does.
	float top = max(crop.r, max(crop.g, crop.b));
	float lush = smoothstep(0.1, 0.3, (top - min(crop.r, min(crop.g, crop.b))) / max(top, 0.01));
	crop *= 1.0 + (drift - 0.5) * 0.55;
	crop = mix(crop, crop * vec3(1.14, 1.05, 0.8), smoothstep(0.56, 0.78, drift) * lush);
	// The fence row between fields: rougher grass, a couple of meters either side.
	vec2 edge = min(fract(local), 1.0 - fract(local)) * field_size;
	float fence = 1.0 - smoothstep(FENCE_ROW_M - 0.8, FENCE_ROW_M + 0.8 + px, min(edge.x, edge.y));
	// (A lawn's greener than the verge and a fence row rougher; under snow they're as white
	// as it is: the tint goes with how colorful the verge is.)
	float verge_sat = (max(verge.r, max(verge.g, verge.b)) - min(verge.r, min(verge.g, verge.b)))
		/ max(max(verge.r, max(verge.g, verge.b)), 0.01);
	float tinted = smoothstep(0.1, 0.3, verge_sat);
	// Each of these is mixed in with a weight that's exactly 0 over most of the ground (a
	// field's middle, away from the road, the woods and the yards), so each is only worked out
	// where it can show: the same picture for a good share fewer noise lookups per pixel.
	// (`px` is taken above, outside every branch: it needs the screen's derivatives.)
	if (fence > 0.0) {
		crop = mix(crop, g_grass(verge * mix(vec3(1.0), vec3(0.92, 0.95, 0.88), tinted), wp, px), fence * 0.85);
	}
	// The woods' floor, under the trees (UV2.x: how much of the ground's under the crowns;
	// all of it by a third, where the corn stops: CornField.WOODS_EDGE): shaded, last year's
	// leaves and the odd patch of grass; under snow, snow a little shaded. (A yard's mown,
	// trees or not: it's drawn over.)
	if (woods > 0.16) {
		vec3 litter = verge * mix(vec3(0.86), vec3(0.62, 0.55, 0.42), tinted) * (0.88 + 0.24 * g_noise(wp / 2.7));
		vec3 understory = mix(litter, g_grass(verge * mix(vec3(0.86), vec3(0.7, 0.74, 0.6), tinted), wp, px),
			smoothstep(0.55, 0.8, g_noise(wp / 7.0 + 5.1)));
		crop = mix(crop, understory, smoothstep(0.16, 0.32, woods));
	}
	if (yard_dist < yard_width) {
		vec3 lawn = g_grass(verge * mix(vec3(1.0), vec3(0.92, 1.08, 0.86), tinted), wp, px);
		crop = mix(lawn, crop, smoothstep(yard_width - 8.0, yard_width, yard_dist));
	}
	// The airstrip: mown short, in a mower's passes up and back along it.
	if (airstrip_half > 0.0) {
		vec2 ab = airstrip.zw - airstrip.xy;
		vec2 rel = wp - airstrip.xy;
		float t = clamp(dot(rel, ab) / dot(ab, ab), 0.0, 1.0);
		float on = 1.0 - smoothstep(airstrip_half - 1.0, airstrip_half + 1.0, length(rel - ab * t));
		if (on > 0.0) {
			vec2 side = normalize(vec2(-ab.y, ab.x));
			float passes = step(0.5, fract(dot(rel, side) / 6.0));  // a 3 m mower, there and back
			vec3 mown = g_grass(verge * mix(vec3(1.0), vec3(0.95, 1.06, 0.88), tinted), wp, px);
			crop = mix(crop, mown * (0.95 + 0.1 * mix(0.5, passes, g_fade(3.0, px))), on);
		}
	}
	// The ditch, past the road's mown foreslope (RoadMesher.DITCH_EDGE, 10 m out) to the
	// field: taller grass, rougher and darker in tufts, its seed heads going tan; under
	// snow, the snow drifted a little.
	float into_crop = smoothstep(verge_width - 3.0, verge_width + 3.0, road_dist);
	if (into_crop < 1.0) {
		float tuft = g_noise(wp / 0.8 + 3.3) * 0.6 + g_noise(wp / 2.6 + 9.1) * 0.4;
		vec3 ditch = g_grass(verge * mix(vec3(1.0), vec3(0.86, 0.9, 0.8), tinted), wp, px)
			* (1.0 + (mix(0.5, tuft, g_fine(0.8, px)) - 0.6) * mix(0.12, 0.36, tinted));
		float heads = smoothstep(0.72, 0.86, g_noise(wp / 0.3 + 21.0)) * tinted * g_fine(0.3, px);
		ditch = mix(ditch, verge * vec3(1.3, 1.12, 0.86), heads * 0.3);
		crop = mix(ditch, crop, into_crop);
	}
	// A creek's banks (UV2.y): bare wet mud down to the water (it's drawn 0.3 m over the bed:
	// Bridges.WATER_ABOVE_BED), the grass damp and darker a few meters further up; under snow,
	// snow a little shaded.
	if (bank < BANK_GRASS) {
		vec3 mud = verge * mix(vec3(0.9), vec3(0.62, 0.46, 0.56), tinted) * (0.82 + 0.36 * g_noise(wp / 1.9 + 4.4));
		vec3 damp = g_grass(verge * mix(vec3(0.94), vec3(0.74, 0.84, 0.66), tinted), wp, px);
		float ragged = (g_noise(wp / 4.0 + 2.2) - 0.5) * 2.0;
		vec3 side = mix(mud, damp, smoothstep(BANK_MUD - 0.6, BANK_MUD + 0.6, bank + ragged * 0.6));
		crop = mix(side, crop, smoothstep(BANK_GRASS - 4.0, BANK_GRASS, bank + ragged));
	}
	ALBEDO = crop;
	// (The sky's reflection, as the sun's fix needs to know it: shaders/sun.gdshaderinc.)
	SPECULAR = 0.0;
	EMISSION = g_emission(ALBEDO, world_pos, 1.0);
}
