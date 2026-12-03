// The spray a vehicle throws up off a wet road (TrafficModels.spray): soft slices of mist
// behind it, thickest low down by the wheels and thinning out up and back, drawn over
// with a noise that stays put in the world, so the vehicle drives on out of it.
// UV.x 0..1 across a slice, UV.y 0 at the road to 1 at the top; COLOR.r how far back
// (0 at the tires, 1 at the plume's end).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
global uniform float world_clock;

uniform vec3 tint : source_color = vec3(0.70, 0.73, 0.76);
uniform float strength = 0.55;  // the alpha at its thickest

varying vec3 world;

float spray_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float spray_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(spray_hash(i), spray_hash(i + vec2(1.0, 0.0)), u.x),
		mix(spray_hash(i + vec2(0.0, 1.0)), spray_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float back = COLOR.r;
	vec2 p = vec2(world.x + world.z, world.y * 1.7 - world_clock * 0.6) * 1.3;
	float n = spray_noise(p) * 0.6 + spray_noise(p * 2.3 + 4.1) * 0.4;
	float height = pow(1.0 - UV.y, 1.6) * (1.0 - smoothstep(0.55, 1.0, UV.y));
	float sides = sin(UV.x * PI);
	ALBEDO = tint;
	ALPHA = strength * height * sides * (1.0 - back) * (0.45 + 0.75 * n);
}
