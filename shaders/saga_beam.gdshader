shader_type spatial;
// A soft column of light for the Saga's map marks (SagaLook.beam): additive, brightest at its foot and in its middle,
// fading up and toward its edges, a slow shimmer climbing it. Open cylinder, both faces drawn.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 colour : source_color = vec3(1.0, 0.8808, 0.5838);
uniform float strength = 1.0;

void fragment() {
	float up = clamp(UV.y, 0.0, 1.0);          // 0 at the top, 1 at the foot
	float edge = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float shimmer = 0.75 + 0.25 * sin(UV.y * 18.0 + TIME * 2.2 + UV.x * 6.2832);
	float a = pow(up, 1.6) * pow(edge, 2.0) * shimmer;
	ALBEDO = colour * pow(COLOR.rgb, vec3(2.2)) * a * strength * COLOR.a * 0.9;   // merged beams carry colour and strength / 2
}
