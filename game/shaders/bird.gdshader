// The blackbirds wheeling over the fields (Livestock.flying_bird): dark, their wingtips
// (COLOR.r 1) beating up and down, each bird to its own beat. By world_clock, so a still
// picture holds them.
shader_type spatial;
render_mode cull_disabled, specular_disabled;
global uniform float world_clock;

uniform vec3 color : source_color = vec3(0.06, 0.06, 0.07);

void vertex() {
	float beat = world_clock * 15.0 + float(INSTANCE_ID) * 2.3;
	VERTEX.y += COLOR.r * sin(beat) * 0.15;
}

void fragment() {
	ALBEDO = color;
	ROUGHNESS = 1.0;
}
