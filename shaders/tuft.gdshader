shader_type spatial;
// Ground dressing on the world map (MapProps.dressing): tufts, reeds and flowers as plain blades (no texture, no alpha).
// COLOR = instance colour x blade shade; lit as if flat ground, so a tuft never turns black on its shady side.
render_mode cull_disabled, shadows_disabled;

uniform float sway = 0.06;

void vertex() {
	vec3 wp = MODEL_MATRIX[3].xyz;
	float t = TIME * 1.7 + wp.x * 0.4 + wp.z * 0.3;
	VERTEX.x += sin(t) * sway * VERTEX.y * VERTEX.y;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
}
