shader_type spatial;
// The channel round the god's place on his plaza (GodStage): his own element runs in it. UV.x = round, in metres; UV.y = across, 0..1.
// 0 ember: molten metal, 1 tide: running water, 2 verdant: moss in flower, 3 umbra: a night with stars in it, 4 aurum: poured light.
render_mode shadows_disabled;
uniform int element = 0;
uniform float flow = 1.0;       // 0 with "reduce motion"
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;     // T_GroundNoise

void fragment() {
	float t = TIME * flow;
	vec2 uv = vec2(UV.x, (UV.y - 0.15) / 0.70);      // its two kerbs of gold lie in the outer sevenths
	float kerb = max(-uv.y, uv.y - 1.0);
	vec2 p = uv * vec2(1.0, 0.9);
	float a = smoothstep(0.32, 0.68, texture(noise, p * vec2(0.29, 0.40) + vec2(t * 0.030, 0.0)).g);
	float b = smoothstep(0.32, 0.68, texture(noise, p * vec2(0.47, 0.62) - vec2(t * 0.047, 0.2)).r);
	float bank = smoothstep(0.0, 0.16, uv.y) * smoothstep(1.0, 0.84, uv.y);
	vec3 c = vec3(0.02);
	vec3 e = vec3(0.0);
	float r = 0.6;
	if (element == 0) {
		float h = smoothstep(0.40, 0.72, a * 0.6 + b * 0.55) * (0.35 + 0.65 * bank);
		e = mix(vec3(0.16, 0.015, 0.0), vec3(1.9, 0.42, 0.04), h) + vec3(0.7, 0.6, 0.25) * smoothstep(0.72, 0.95, h);
	} else if (element == 1) {
		float w = a + b;
		c = mix(vec3(0.02, 0.16, 0.20), vec3(0.05, 0.42, 0.46), bank * 0.7 + w * 0.2);
		e = vec3(0.45, 0.75, 0.78) * (smoothstep(1.12, 1.35, w) * 0.7 + (1.0 - bank) * 0.22) + vec3(0.02, 0.10, 0.12);
		r = 0.15;
	} else if (element == 2) {
		float f = texture(noise, p * 0.9).b;
		c = mix(vec3(0.07, 0.16, 0.03), vec3(0.20, 0.34, 0.07), a) * (0.55 + 0.75 * f);
		float bloom = smoothstep(0.76, 0.84, texture(noise, p * 1.7 + 0.4).r);
		c = mix(c, mix(vec3(0.95, 0.85, 0.45), vec3(0.9, 0.45, 0.6), step(0.5, b)), bloom);
		r = 0.95;
	} else if (element == 3) {
		c = vec3(0.015, 0.01, 0.03);
		float star = smoothstep(0.80, 0.86, texture(noise, uv * 2.3).g);
		e = vec3(0.26, 0.09, 0.50) * smoothstep(0.40, 0.85, a) * bank + vec3(0.75, 0.65, 1.0) * star * (0.5 + 0.5 * sin(t * 2.0 + uv.x * 9.0)) + vec3(0.30, 0.14, 0.55) * (1.0 - bank) * 0.6;
	} else {
		e = vec3(1.0, 0.70, 0.22) * (0.35 + 0.75 * smoothstep(0.35, 0.80, a * 0.5 + b * 0.5)) * (0.5 + 0.5 * bank) + vec3(1.0, 0.95, 0.75) * smoothstep(1.2, 1.42, a + b);
	}
	if (kerb > 0.0) {
		float h = 1.0 - abs(kerb / 0.21 - 0.5) * 2.0;
		c = vec3(0.86, 0.60, 0.24) * (0.45 + 0.75 * smoothstep(0.0, 0.7, h));
		e = vec3(0.10, 0.06, 0.02);
		r = 0.35;
	}
	ALBEDO = c;
	EMISSION = e;
	ROUGHNESS = r;
	SPECULAR = 0.5;
}
