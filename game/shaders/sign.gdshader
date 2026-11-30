// A road sign's face: reflective sheeting, like the paint on the road (shaders/sun.gdshaderinc:
// it shines back in your headlights at night), otherwise flat and matte.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
#define RETROREFLECTIVE
#include "res://shaders/sun.gdshaderinc"

uniform vec3 color : source_color = vec3(1.0);

void fragment() {
	sun_dist = length(VERTEX);
	ALBEDO = color;
	retro = 1.0;
	SPECULAR = 0.0;
	EMISSION = sun_sheen();
}
