shader_type spatial;
// Grass, reeds, ferns and flowers on the battlefield (BattleGround): blades of three triangles, no texture, no alpha.
// COLOR.rgb = the instance's colour x the blade's own (dark root, pale tip); lit as the ground is, with the sun shining
// through the tips, so a clump belongs to the field it stands in.
// (No shadows on it: cheaper on a phone, and blades that take shadows crash the software Vulkan here beside an OmniLight3D.)
render_mode cull_disabled, specular_disabled, shadows_disabled;

uniform float sway = 0.35;

varying float tip;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = sin(TIME * 1.5 + wp.x * 0.35 + wp.z * 0.22) + 0.5 * sin(TIME * 3.1 + wp.x * 1.3);
	tip = UV.y;
	VERTEX.xz += vec2(0.07, 0.03) * w * sway * tip * tip;
	NORMAL = normalize(vec3(NORMAL.x * 0.35, 1.0, NORMAL.z * 0.35));
}

void fragment() {
	ALBEDO = COLOR.rgb * mix(0.34, 0.82, tip);
	ROUGHNESS = 1.0;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
}

void light() {
	float nl = clamp(dot(NORMAL, LIGHT) * 0.75 + 0.25, 0.0, 1.0);
	float through = pow(clamp(dot(-VIEW, LIGHT), 0.0, 1.0), 3.0) * tip;
	DIFFUSE_LIGHT += (nl + through * 0.8) * ATTENUATION * LIGHT_COLOR / PI;
}
