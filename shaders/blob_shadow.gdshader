shader_type spatial;
// Soft contact shadow under a unit (Look.blob_shadow): a dark disc that fades to nothing at its rim.
// The Mobile renderer has no SSAO, so this is what plants units on the ground. No texture reads.
// Keep the default depth_draw: with depth_draw_never the disc did not draw at all in the battle scene.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled;

uniform float strength = 0.95;

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	ALBEDO = vec3(0.04, 0.035, 0.03);
	ALPHA = (1.0 - smoothstep(0.2, 1.0, d)) * strength;
}
