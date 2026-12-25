shader_type canvas_item;
// A god's picture in an alternate look (Skins): the same turn of hue as on his model.
// An alternate look (Skins): the domain's own hue turned to another; skin and leather and stone keep theirs.
uniform vec4 skin_hue = vec4(0.0);     // from, half its width, to, how much of the spread stays
uniform vec4 skin_tone = vec4(1.0, 1.0, 1.0, 0.0);    // saturation, value, the least saturation that counts, on
vec3 skin_shift(vec3 c) {
	float mx = max(c.r, max(c.g, c.b));
	float d = mx - min(c.r, min(c.g, c.b));
	float e = 0.000001;
	float h = mx == c.r ? mod((c.g - c.b) / (d + e), 6.0) : (mx == c.g ? (c.b - c.r) / (d + e) + 2.0 : (c.r - c.g) / (d + e) + 4.0);
	h /= 6.0;
	float s = d / (mx + e);
	float off = fract(h - skin_hue.x + 0.5) - 0.5;
	float m = (1.0 - smoothstep(skin_hue.y, skin_hue.y + 0.035, abs(off))) * smoothstep(skin_tone.z, skin_tone.z + 0.18, s);
	vec3 k = clamp(abs(fract(vec3(skin_hue.z + off * skin_hue.w) + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
	return mix(c, mx * skin_tone.y * mix(vec3(1.0), k, min(1.0, s * skin_tone.x)), m);
}

void fragment() {
	vec4 t = texture(TEXTURE, UV);
	t.rgb = skin_shift(t.rgb);
	COLOR *= t;
}
