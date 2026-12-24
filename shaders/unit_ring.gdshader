shader_type spatial;
// Under every unit in battle (Unit): its soft contact shadow and its team mark in one quad, one draw.
// The mark is a hairline, wider away from the light side, that stays under the characters in importance: yours an unbroken
// line, an enemy's four arcs with a notch at the front (read without the colours too), a selected unit's a brighter line
// with a glow inside. Its width follows the screen, so it is as fine from 45 m as from 8.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, fog_disabled;

instance uniform vec4 colour : source_color = vec4(0.3, 0.6, 1.0, 0.0);
instance uniform float enemy = 0.0;
instance uniform float chosen = 0.0;
uniform float shadow = 0.42;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float d = length(p) * 1.25;          // the ring lies at 1, the quad reaches a little further
	float px = fwidth(d);
	float half_w = max(mix(0.012, 0.026, chosen), px * mix(0.62, 1.1, chosen));
	float line = 1.0 - smoothstep(half_w, half_w + px * 1.3, abs(d - 1.0));
	float a = atan(p.x, -p.y);           // 0 ahead
	float gap = smoothstep(0.12, 0.17, abs(sin(a * 2.0 + 0.7854 * 2.0)) );
	line *= mix(1.0, gap, enemy);
	float back = 0.62 + 0.38 * smoothstep(0.6, -0.8, p.y);     // brightest ahead
	float glow = (1.0 - smoothstep(0.0, 0.42, abs(d - 1.0))) * step(d, 1.0) * 0.30 * chosen;
	float mark = clamp(line * mix(back, 1.0, chosen) + glow, 0.0, 1.0) * colour.a;
	float edge = (1.0 - smoothstep(half_w, half_w + px * 2.0 + 0.03, abs(d - 1.0))) * 0.28 * colour.a;   // a dark seat, so it reads on any ground
	float s = pow(1.0 - smoothstep(0.0, 1.02, d), 0.8) * shadow;
	float dark = max(s, edge);
	ALPHA = mark + dark * (1.0 - mark);
	ALBEDO = mix(vec3(0.02, 0.025, 0.02), colour.rgb, mark / max(ALPHA, 0.001));
}
