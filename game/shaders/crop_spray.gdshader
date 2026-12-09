// The crop duster's spray (CropDuster, while it's spraying): a mist off the boom, drifting back
// and down behind the wing and thinning out, with a noise that stays put in the world so the
// plane flies on out of it. UV.x 0..1 across the boom, UV.y 0 at the boom to 1 at the plume's
// end.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
global uniform float world_clock;

uniform vec3 tint : source_color = vec3(0.93, 0.95, 0.92);
uniform float strength = 0.5;

varying vec3 world;

float mist_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float mist_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(mist_hash(i), mist_hash(i + vec2(1.0, 0.0)), u.x),
		mix(mist_hash(i + vec2(0.0, 1.0)), mist_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = vec2(world.x + world.z, world.y * 1.5 + world_clock * 0.8) * 0.9;
	float n = mist_noise(p) * 0.6 + mist_noise(p * 2.7 + 3.3) * 0.4;
	float along = (1.0 - UV.y) * smoothstep(0.0, 0.08, UV.y);
	float across = smoothstep(0.0, 0.12, UV.x) * smoothstep(1.0, 0.88, UV.x);
	ALBEDO = tint;
	ALPHA = strength * along * across * (0.4 + 0.8 * n);
}
