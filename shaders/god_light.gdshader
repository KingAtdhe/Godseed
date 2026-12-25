shader_type spatial;
// The shaft of light over the god in his city (GodStage): one open cone, its far half only: he stands before the light, and every pixel is covered once. Added light,
// strongest under the clouds, with slow bars in it; gone before it reaches his feet, so that he is not washed out.
render_mode unshaded, blend_add, cull_front, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 colour : source_color = vec3(1.0, 0.8808, 0.6652);
uniform float strength = 0.30;
uniform float drift = 1.0;

void fragment() {
	float edge = clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0);
	float bars = 0.62 + 0.24 * sin(UV.x * 44.0 + TIME * 0.23 * drift) + 0.20 * sin(UV.x * 97.0 - TIME * 0.31 * drift);
	float a = pow(edge, 1.7) * bars * smoothstep(1.0, 0.30, UV.y) * smoothstep(0.0, 0.10, UV.y);
	ALBEDO = colour * a * strength;
}
