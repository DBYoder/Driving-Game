// Rain on the windshield, seen from the driver's seat (Cockpit): drops beading on the
// glass, and the two wipers sweeping them off together, the drops coming back where
// they've been. Drawn on the windshield's own glass, just inside it, only in the rain.
// UV is meters on the glass: x across the car (+ to the right), y up the glass from its
// bottom edge.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform float rain : hint_range(0.0, 1.0) = 1.0;
uniform float wiper_time = 0.0;  // seconds the wipers have been running (Cockpit keeps it)
uniform float wiper_period = 1.5;  // one sweep up and back
uniform vec2 pivots = vec2(-0.45, 0.15);  // the wipers' pivots: x of each, at the glass's bottom edge
uniform float arm = 0.5;  // a blade's reach from its pivot
uniform float sky = 0.62;  // how bright the sky the drops show is

// The blades park along the bottom edge pointing to the right, and sweep up and over
// toward the driver's side (angles up from pointing right).
const float PARKED = 0.06;
const float SWEEP = 1.95;  // (about 112 degrees)
const float CELL = 0.028;  // a drop to a cell at most
const float REGROW = 3.0;  // seconds for a wiped spot to bead over again, all of it

float r_hash(vec2 cell, float salt) {
	uvec2 c = uvec2(ivec2(floor(cell)) + ivec2(1 << 12)) + uvec2(uint(salt) * 977u);
	uint h = (c.x * 0x27d4eb2du) ^ (c.y * 0x165667b1u);
	h ^= h >> 15u;
	h *= 0x2c1b3c6du;
	h ^= h >> 12u;
	return float(h & 0xFFFFFFu) / 16777216.0;
}

// The wipers' angle (up from the bottom edge) at time t: up and back, easing at the ends.
float wiper_angle(float t) {
	return PARKED + (SWEEP - PARKED) * (0.5 - 0.5 * cos(TAU * t / wiper_period));
}

// Seconds since a wiper last passed over the spot at angle `a` from its pivot.
float since_wiped(float a) {
	float s = clamp((a - PARKED) / (SWEEP - PARKED), 0.0, 1.0);
	float up = wiper_period * acos(1.0 - 2.0 * s) / TAU;  // passing it going up...
	float down = wiper_period - up;  // ...and coming back
	float t = mod(wiper_time, wiper_period);
	float last = t >= down ? down : (t >= up ? up : down - wiper_period);
	return t - last;
}

void fragment() {
	vec2 p = UV;
	// How long since a wiper was by (whichever was last, where their sweeps overlap).
	float since = 99.0;
	for (int i = 0; i < 2; i++) {
		vec2 from = p - vec2(i == 0 ? pivots.x : pivots.y, 0.0);
		float a = atan(from.y, from.x);
		if (length(from) < arm && from.y > 0.0 && a > PARKED && a < SWEEP) {
			since = min(since, since_wiped(a));
		}
	}

	// A drop in this cell (or not), somewhere in it, its own size; it beads up this long
	// after the wiper's been by.
	vec2 cell = floor(p / CELL);
	vec2 at = (cell + 0.2 + 0.6 * vec2(r_hash(cell, 1.0), r_hash(cell, 2.0))) * CELL;
	float r = mix(0.0018, 0.0052, r_hash(cell, 3.0));
	float there = step(r_hash(cell, 4.0), 0.75 * rain) * step(r_hash(cell, 5.0) * REGROW, since);
	vec2 d = (p - at) / r;
	float drop = (1.0 - smoothstep(0.75, 1.0, length(d))) * there;
	// A drop is a little lens: the sky upside down in it, bright at the bottom, the dark
	// ground at the top, and a rim.
	vec3 lens = mix(vec3(sky * 1.08), vec3(sky * 0.28), smoothstep(-0.8, 0.8, d.y));
	lens = mix(lens, vec3(sky * 0.2), smoothstep(0.55, 0.95, length(d)));

	// The blades (a dark strip from near the pivot out to the arm's reach) on top.
	float blade = 0.0;
	for (int i = 0; i < 2; i++) {
		vec2 q = p - vec2(i == 0 ? pivots.x : pivots.y, 0.0);
		float ang = wiper_angle(wiper_time);
		vec2 dir = vec2(cos(ang), sin(ang));
		float along = dot(q, dir);
		float off = abs(q.x * dir.y - q.y * dir.x);
		blade = max(blade, step(0.04, along) * step(along, arm) * (1.0 - smoothstep(0.006, 0.009, off)));
	}
	ALBEDO = mix(lens, vec3(0.03), blade);
	ALPHA = max(drop * 0.7, blade);
}
