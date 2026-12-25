shader_type canvas_item;
// A cut-out portrait on a round field in its domain's colour: lit from above, dark at the foot, a clean round edge.
uniform vec4 back : source_color = vec4(0.5, 0.35, 0.2, 1.0);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	vec4 t = texture(TEXTURE, UV) * COLOR;
	vec3 field = mix(back.rgb * 0.75 + 0.05, back.rgb * 0.16, smoothstep(0.0, 1.15, length(p - vec2(0.0, -0.35))));
	field *= mix(vec3(1.0), COLOR.rgb, 0.8);
	vec3 c = mix(field, t.rgb, t.a);
	c *= 1.0 - 0.45 * smoothstep(0.35, 1.0, p.y);
	COLOR = vec4(c, 1.0 - smoothstep(1.0 - fwidth(r) * 1.5, 1.0, r));
}
