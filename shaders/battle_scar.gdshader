shader_type spatial;
// What the fight leaves on the ground (BattleGround.scar): trampled, churned earth under the blows, scorched rings where fire
// fell. One MultiMesh for the whole field. COLOR.rgb = the earth's colour, COLOR.a = strength; UV2-less: ragged by the mask.
render_mode blend_mix, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;

uniform sampler2D mask : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
varying float grow;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	vec4 m = texture(mask, wp.xz / 7.0);
	float edge = d + (m.g - 0.5) * 0.9 + (m.b - 0.5) * 0.25;
	float a = (1.0 - smoothstep(0.35, 0.85, edge)) * (1.0 - smoothstep(0.75, 1.0, d)) * COLOR.a;
	a *= 0.65 + 0.5 * m.b;
	ALBEDO = COLOR.rgb * (0.7 + 0.6 * m.r);
	ALPHA = clamp(a, 0.0, 1.0);
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
