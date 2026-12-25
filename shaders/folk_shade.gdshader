shader_type spatial;
// The shadows of the crowd (MapProps.folk), all kinds in one draw instead of one more for each: a soft smear on the ground from the feet
// away from the sun. It follows the same roads as folk.gdshader. Quad: x across -0.5..0.5, z along 0..1; the instance's scale is
// [half as wide again as the body, 1, how long], custom data as in folk.gdshader.
render_mode skip_vertex_transform, unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled;
uniform sampler2D ways : filter_linear, repeat_disable;
uniform float rows = 1.0;
uniform vec2 away = vec2(0.8, 0.5);      // where shadows fall
uniform float still = 0.0;
uniform float hide_to = 110.0;
varying float fade;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	if (INSTANCE_CUSTOM.r > -0.5) {
		float v = (INSTANCE_CUSTOM.r + 0.5) / rows;
		float len = max(textureLod(ways, vec2(0.5 / 64.0, v), 0.0).a, 1.0);
		float lap = fract(INSTANCE_CUSTOM.g + TIME * (1.0 - still) * INSTANCE_CUSTOM.b / len * 0.5) * 2.0;
		float back = step(1.0, lap);
		float u = mix(lap, 2.0 - lap, back);
		float e = 0.5 / 64.0;
		at = textureLod(ways, vec2(mix(e, 1.0 - e, u), v), 0.0).xyz;
		vec3 q0 = textureLod(ways, vec2(mix(e, 1.0 - e, clamp(u - 0.02, 0.0, 1.0)), v), 0.0).xyz;
		vec3 q1 = textureLod(ways, vec2(mix(e, 1.0 - e, clamp(u + 0.02, 0.0, 1.0)), v), 0.0).xyz;
		vec2 d = normalize(q1.xz - q0.xz + vec2(1e-5, 0.0)) * mix(1.0, -1.0, back);
		at.xz += vec2(-d.y, d.x) * INSTANCE_CUSTOM.a;
	}
	float dist = distance(at, CAMERA_POSITION_WORLD);
	fade = 1.0 - smoothstep(hide_to * 0.7, hide_to * 0.9, dist);
	vec2 q = VERTEX.xz * vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[2].xyz)) * step(0.001, fade);
	vec3 w = at + vec3(away.x * q.y - away.y * q.x, 0.03 + dist * 0.0006, away.y * q.y + away.x * q.x);
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, UV.y);
	float body = 1.0 - smoothstep(0.35, 1.0, length(vec2(p.x, (p.y - 0.42) * 1.9)));
	float feet = 1.0 - smoothstep(0.1, 1.0, length(vec2(p.x * 0.9, (p.y - 0.14) * 5.5)));
	ALBEDO = vec3(0.02, 0.03, 0.06);
	ALPHA = clamp(body * 0.42 + feet * 0.34, 0.0, 0.62) * fade;
}
