shader_type spatial;
// Hollow crystal growths (MapProps._crystals): flat facets, vertex colour dark at the root and pale at the tip, a cold
// inner light that grows toward the tip and the rim. No texture reads.
uniform vec3 tint : source_color = vec3(0.3, 0.7, 0.84);
uniform float inner_light = 0.42;

void fragment() {
	float lit = COLOR.r;                         // 0 root .. 1 tip
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = mix(vec3(0.07, 0.11, 0.16), tint, lit * 0.8);
	ROUGHNESS = 0.22;
	SPECULAR = 0.7;
	EMISSION = tint * inner_light * (lit * lit * 0.6 + rim * 0.5 * (0.3 + lit));
}
