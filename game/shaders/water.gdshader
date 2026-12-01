// A creek or river under a bridge: muddy water with slow ripples drifting on it, the sky
// mirrored in it at a glancing look and the water's own color looking down (the
// renderer's reflections and Fresnel do that); frozen over in winter.
shader_type spatial;
render_mode cull_disabled;
global uniform float world_clock;  // seconds, as the built-in clock, but held still for pictures (Main: --still)

uniform vec3 water : source_color = vec3(0.27, 0.31, 0.26);  // muddy, like the English River
uniform vec3 ice : source_color = vec3(0.80, 0.84, 0.88);
uniform float frozen : hint_range(0.0, 1.0) = 0.0;

varying vec3 world_pos;

float w_hash(vec2 cell) {
	uvec2 c = uvec2(ivec2(floor(cell)) + ivec2(1 << 20));
	uint h = (c.x * 0x27d4eb2du) ^ (c.y * 0x165667b1u);
	h ^= h >> 15u;
	h *= 0x2c1b3c6du;
	h ^= h >> 12u;
	return float(h & 0xFFFFFFu) / 16777216.0;
}

float w_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(w_hash(i), w_hash(i + vec2(1.0, 0.0)), f.x), mix(w_hash(i + vec2(0.0, 1.0)), w_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Two layers of ripples, drifting their own ways.
float ripples(vec2 p, float t) {
	return w_noise(p * 0.9 + vec2(t, t * 0.6)) + 0.5 * w_noise(p * 2.3 - vec2(t * 0.7, -t));
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float t = world_clock * 0.3;
	float e = 0.2;
	float h = ripples(p, t);
	vec3 bump = normalize(vec3((h - ripples(p + vec2(e, 0.0), t)) / e * 0.12, 1.0, (h - ripples(p + vec2(0.0, e), t)) / e * 0.12));
	vec3 up = mix(bump, vec3(0.0, 1.0, 0.0), frozen);
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	ALBEDO = mix(water, ice, frozen);
	ROUGHNESS = mix(0.04, 0.35, frozen);
	SPECULAR = 0.5;
	METALLIC = 0.0;
}
