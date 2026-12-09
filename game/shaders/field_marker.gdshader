// The crop duster's work order on the ground (FieldMarker): the field to spray, draped over its
// crop, a faint yellow where it's still dry and a dark, wet sheen where it's been sprayed (the
// `wet` texture, a texel to each of WorkOrder's 4 m squares), with a bright orange line round its
// edge so it shows from the air. UV 0..1 over the field.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D wet : filter_linear, hint_default_black;
uniform vec2 size = vec2(100.0, 100.0);  // the field, m
uniform vec3 dry_tint : source_color = vec3(1.0, 0.93, 0.40);
uniform vec3 wet_tint : source_color = vec3(0.08, 0.22, 0.26);
uniform vec3 edge_tint : source_color = vec3(1.0, 0.50, 0.05);
uniform float edge = 2.5;  // m, the line round it

void fragment() {
	vec2 m = UV * size;
	float d = min(min(m.x, size.x - m.x), min(m.y, size.y - m.y));
	float rim = 1.0 - smoothstep(edge * 0.6, edge, d);
	float w = texture(wet, UV).r;
	ALBEDO = mix(mix(dry_tint, wet_tint, w), edge_tint, rim);
	ALPHA = max(mix(0.10, 0.45, w), rim * 0.9);
}
