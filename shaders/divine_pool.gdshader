shader_type spatial;
// Divine light pooled on the ground round a Seed or shrine (Look.divine_pool): additive, soft-edged, slowly
// breathing. No texture reads, no lighting.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec3 colour : source_color = vec3(1.0, 0.7977, 0.5371);
uniform float strength = 0.55;

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float a = pow(1.0 - smoothstep(0.0, 1.0, d), 1.6);
	float breathe = 0.85 + 0.15 * sin(TIME * 1.3);
	ALBEDO = colour * a * strength * breathe;
}
