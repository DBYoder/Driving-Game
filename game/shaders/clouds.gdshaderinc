// The shadows of the clouds drifting over (fair-weather cumulus): patches a few hundred
// meters across, moving with the wind by the world clock. Main sets cloud_shadows per
// condition (Condition.cloud_shadows): x the share of the ground under one (the sky's
// cloud cover), y how much of the sun's light one keeps off (0: none, as overcast or at
// night). sun.gdshaderinc takes it off the sun's light; the corn (unshaded) dims by it.

global uniform vec2 cloud_shadows;
global uniform float world_clock;  // seconds, as the built-in clock, but held still for pictures (Main: --still)

const vec2 CLOUD_WIND = vec2(5.0, 2.2);  // m/s the shadows drift
const float CLOUD_SIZE = 380.0;  // m

float cloud_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float cloud_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(cloud_hash(i), cloud_hash(i + vec2(1.0, 0.0)), u.x),
		mix(cloud_hash(i + vec2(0.0, 1.0)), cloud_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// 0..1: how much of the sun's light the clouds keep off the ground at world (x, z).
float clouds_at(vec2 xz) {
	if (cloud_shadows.y <= 0.0) {
		return 0.0;
	}
	vec2 p = (xz - CLOUD_WIND * world_clock) / CLOUD_SIZE;
	float n = cloud_noise(p) * 0.65 + cloud_noise(p * 2.7 + vec2(5.3, 1.7)) * 0.35;
	float edge = 1.0 - cloud_shadows.x;  // (the noise's spread is narrow: cover maps onto its middle)
	return smoothstep(0.3 + 0.4 * edge - 0.05, 0.3 + 0.4 * edge + 0.07, n) * cloud_shadows.y;
}
