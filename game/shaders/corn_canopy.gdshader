// The corn canopy (CornCanopy): the top of a corn field seen from a distance, and its
// walls of stalks where it meets the grass strip along the road or another crop. Trimmed
// per pixel to the real field and verge edges, and to a circle around the car, where the
// real clumps stand instead (they reach a little past it, so its cut edge is hidden
// behind them). Nothing here moves: sinking it vertex by vertex on its coarse grid
// tilted whole triangles through the clumps. Looks like corn.gdshader's clumps from the side.
shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://shaders/clouds.gdshaderinc"
const float CORN_SUN = 0.6;  // of the corn's light that's the sun's (as corn.gdshader)

uniform vec3 leaf : source_color = vec3(0.20, 0.40, 0.12);
uniform vec3 tassel : source_color = vec3(0.62, 0.58, 0.36);
uniform vec3 light = vec3(1.0);  // unshaded, so the condition says how lit it is (Condition.corn_light)
uniform vec2 field_offset = vec2(0.0);
uniform float field_size = 402.336;
uniform float verge = 26.0;
uniform float height = 2.5;
uniform vec3 clear_center;  // the car
uniform float clear_radius = 84.0;

varying vec3 world_pos;
varying vec2 wall_normal;
varying float road_dist;
varying float along;
varying float kind;
varying float height01;

// Must match Fields.cell_hash() (and terrain.gdshader): corn is a hash under 0.45, unless
// the field's been cut (a second hash under `harvested`).
float cell_hash(vec2 cell) {
	uvec2 c = uvec2(ivec2(cell));
	uint h = (c.x * 73856093u) ^ (c.y * 19349663u);
	h = (h ^ (h >> 13u)) * 0x5bd1e995u;
	h ^= h >> 15u;
	return float(h & 0xFFFFFFu) / 16777216.0;
}

uniform float harvested = 0.0;

const float ROW_M = 0.76;  // 30-inch rows (terrain.gdshader's)

// An integer hash of a lattice cell to [0, 1), and smooth noise from it (no sin(): the
// fields run 12 km out, where a sin() hash goes coarse).
float c_hash(vec2 p) {
	uvec2 c = uvec2(ivec2(floor(p)) + ivec2(1 << 20));
	uint h = (c.x * 0x27d4eb2du) ^ (c.y * 0x165667b1u);
	h ^= h >> 15u;
	h *= 0x2c1b3c6du;
	h ^= h >> 12u;
	return float(h & 0xFFFFFFu) / 16777216.0;
}

float c_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(c_hash(i), c_hash(i + vec2(1.0, 0.0)), f.x), mix(c_hash(i + vec2(0.0, 1.0)), c_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

bool corn_at(vec2 xz) {
	vec2 cell = floor((xz - field_offset) / field_size);
	return cell_hash(cell) < 0.45 && cell_hash(cell + vec2(57.0, 13.0)) >= harvested;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wall_normal = NORMAL.xz;
	road_dist = UV.x;
	along = UV.y;
	kind = UV2.x;
	height01 = UV2.y / height;
}

void fragment() {
	vec2 xz = world_pos.xz;
	if (distance(xz, clear_center.xz) < clear_radius) {
		discard;  // the clumps are here
	}
	if (kind < 0.5) {
		// The top: the rows (each field's its own way, as the terrain has them), the leaves
		// over them and the tassels poking up, evening out to their average color as they
		// get too small to see, so it doesn't shimmer in the distance.
		if (road_dist < verge || !corn_at(xz)) {
			discard;
		}
		float px = length(fwidth(xz));  // meters a pixel
		vec2 field = floor((xz - field_offset) / field_size);
		float across = cell_hash(field + vec2(5.0, 91.0)) < 0.5 ? xz.y : xz.x;
		float row = mix(0.5 + 0.5 * cos(TAU * across / ROW_M), 0.5, smoothstep(0.12, 0.35, px));
		float leaves = mix(c_noise(xz * 2.6) * 0.6 + c_noise(xz * 0.8 + 7.0) * 0.4, 0.5, smoothstep(0.2, 0.6, px));
		float tassels = smoothstep(0.66, 0.8, c_noise(xz * 4.5 + 3.0)) * (0.4 + 0.6 * row);
		vec3 near_col = mix(leaf * (0.78 + 0.22 * row + 0.3 * leaves), tassel, tassels * 0.9);
		vec3 far_col = mix(leaf * 1.05, tassel, 0.12);
		float far = smoothstep(0.25, 0.9, px);
		// Patches some meters across keep it looking like a crop, not paint, further out.
		float patch = c_noise(xz / 7.0 + 11.0);
		ALBEDO = mix(near_col, far_col, far) * (1.0 + (patch - 0.5) * 0.16) * light * (1.0 - CORN_SUN * clouds_at(world_pos.xz));
	} else {
		vec2 n = normalize(wall_normal);
		bool show = kind < 1.5 ? corn_at(xz + n * 0.8)
			: corn_at(xz + n * 0.8) != corn_at(xz - n * 0.8) && road_dist >= verge;
		// Stalks, like the clumps: a ragged leafy outline that thins out at the top. Far
		// away they blur into a solid wall instead of shimmering.
		float x = along * 3.75;
		float blur = clamp(fwidth(x) * 1.5 - 0.3, 0.0, 1.0);
		float stalk = abs(fract(x) - 0.5);
		float leafy = 0.18 + 0.22 * sin(height01 * 23.0 + floor(x) * 2.7) * (1.0 - height01 * 0.6);
		float top = 0.9 + 0.08 * sin(floor(x) * 4.1);
		if (!show || stalk > leafy + 0.2 + blur || height01 > top + blur * 0.08) {
			discard;
		}
		vec3 col = height01 > top - 0.035 ? tassel : leaf * (0.95 + 0.15 * sin(floor(x) * 1.9));
		ALBEDO = col * mix(0.5, 1.05, clamp(height01, 0.0, 1.0)) * light * (1.0 - CORN_SUN * clouds_at(world_pos.xz));
	}
}
