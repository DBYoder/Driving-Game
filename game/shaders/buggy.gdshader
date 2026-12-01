// An Amish buggy (TrafficModels._buggy): the horse's legs swing at a trot and the wheels turn
// by how far it's gone (travel, from Traffic), so out on the shoulder it's plainly on the move,
// not parked. One standing still (the one waiting at the start's 4-way stop) stands still.
// UV.x marks what moves: +1 and -1 the legs (a trot's diagonal pairs, swinging opposite ways),
// 2 a wheel; UV.y is the z of what it turns about. Lit as MeshKit's own material: vertex colors, rough.
shader_type spatial;

uniform float travel = 0.0;  // meters it's gone
const float STRIDE = 2.6;  // m a horse goes in one stride at a trot
const float SWING = 0.35;  // radians a leg swings each way
const float HIP = 1.0;  // the legs swing from this high (TrafficModels.BUGGY_HIP)
const float WHEEL = 0.6;  // the wheels' radius and their axles' height (TrafficModels.BUGGY_WHEEL)

// A turn about the x axis (the buggy's side to side): +a tips +y toward +z.
mat3 pitch(float a) {
	float c = cos(a);
	float s = sin(a);
	return mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, c, s), vec3(0.0, -s, c));
}

void vertex() {
	if (abs(UV.x) > 0.5) {
		bool wheel = UV.x > 1.5;
		// A wheel rolls forward (-z): its top toward -z. A leg swings with its pair.
		float a = wheel ? -travel / WHEEL : sign(UV.x) * SWING * sin(TAU * travel / STRIDE);
		vec3 pivot = vec3(VERTEX.x, wheel ? WHEEL : HIP, UV.y);
		mat3 turn = pitch(a);
		VERTEX = pivot + turn * (VERTEX - pivot);
		NORMAL = turn * NORMAL;
	}
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.9;
}
