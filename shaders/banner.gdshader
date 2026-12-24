shader_type spatial;
// A banner cloth (Life.banner): a vertical plane hung from its left edge at the pole; ripples grow toward the
// free (right) edge and the bottom. Painted with a darker hem and a gold lozenge emblem.
render_mode cull_disabled, shadows_disabled;

uniform vec3 colour : source_color = vec3(0.71, 0.28, 0.18);
uniform float width = 1.3;
uniform sampler2D weave : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;

varying float v_free;

void vertex() {
	float free = clamp((VERTEX.x + width * 0.5) / width, 0.0, 1.0);
	v_free = free;
	float t = TIME * 2.4 + NODE_POSITION_WORLD.x * 0.7 + NODE_POSITION_WORLD.z * 0.4;
	VERTEX.z += sin(t + free * 4.0 + VERTEX.y * 1.5) * 0.14 * free;
	VERTEX.x -= (1.0 - cos(sin(t * 0.6) * 0.3)) * free * 0.3;
}

void fragment() {
	vec3 c = colour;
	float hem = smoothstep(0.88, 0.94, UV.y) + smoothstep(0.1, 0.04, UV.y);
	c = mix(c, c * 0.55, clamp(hem, 0.0, 1.0));
	// the emblem: a gold lozenge round a seed, and a thin gold line inside the hem (a plain bar read as "no entry")
	vec2 q = abs(UV - vec2(0.5, 0.46)) * vec2(1.0, 1.45);
	float m = q.x + q.y;
	float gold = smoothstep(0.31, 0.285, m) * smoothstep(0.21, 0.235, m) + smoothstep(0.125, 0.1, m);
	vec2 e = abs(UV - 0.5);
	gold += smoothstep(0.375, 0.39, e.y) * smoothstep(0.42, 0.405, e.y) * 0.8;
	c = mix(c, vec3(1.0, 0.78, 0.38), clamp(gold, 0.0, 1.0) * 0.85);
	c *= 0.45 + 0.8 * texture(weave, UV * vec2(2.0, 3.0)).g;
	ALBEDO = c * (0.85 + 0.15 * v_free);
	ROUGHNESS = 0.9;
	BACKLIGHT = vec3(0.35);
}
