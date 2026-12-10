shader_type spatial;
// World map terrain: vertex colour is the ground colour, vertex alpha is the lava glow (emitted, flickering).
render_mode cull_back;

uniform vec3 glow_color : source_color = vec3(1.0, 0.32, 0.05);
uniform float glow_energy = 1.2;

varying float v_glow;

void vertex() {
	v_glow = COLOR.a;
}

vec3 srgb_to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void fragment() {
	ALBEDO = srgb_to_linear(COLOR.rgb);  // ground colours are authored in sRGB
	ROUGHNESS = 0.92;
	float flick = 0.85 + 0.15 * sin(TIME * 2.3 + VERTEX.x * 0.7);
	EMISSION = glow_color * glow_energy * v_glow * v_glow * flick;
}
