shader_type spatial;
// A banner cloth. hang 0 (Life.banner, the map): a vertical plane hung from its left edge at the pole; ripples grow toward the
// free (right) edge. hang 1 (the battlefield): hung from a crosspiece, swallow-tailed, it billows toward its foot.
// Painted with a darker hem, a gold line and the sign of whose it is (emblem): 0 a lozenge, the gods 1 flame, 2 wave, 3 leaf, 4 crescent,
// 5 sun, the alliances 6 hammer (Iron Covenant), 7 moon over water (Drowned Moon), 8 thorn ring (Thornbound), 9 a stranger's chevrons.
render_mode cull_disabled, shadows_disabled;

uniform vec3 colour : source_color = vec3(0.71, 0.28, 0.18);
uniform vec3 trim : source_color = vec3(1.0, 0.78, 0.38);
uniform float width = 1.3;
uniform float hang = 0.0;
uniform int emblem = 0;
uniform sampler2D weave : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;

varying float v_free;

void vertex() {
	float side = clamp((VERTEX.x + width * 0.5) / width, 0.0, 1.0);
	float free = mix(side, UV.y, hang);
	v_free = free;
	float t = TIME * 2.4 + NODE_POSITION_WORLD.x * 0.7 + NODE_POSITION_WORLD.z * 0.4;
	if (hang < 0.5) {
		VERTEX.z += sin(t + free * 4.0 + VERTEX.y * 1.5) * 0.14 * free;
		VERTEX.x -= (1.0 - cos(sin(t * 0.6) * 0.3)) * free * 0.3;
	} else {
		VERTEX.y += (1.0 - abs(side * 2.0 - 1.0)) * 0.42 * smoothstep(0.70, 1.0, UV.y);
		VERTEX.z += (0.16 + 0.13 * sin(t * 0.7) + 0.07 * sin(t * 1.3 + side * 3.0 - UV.y * 4.0)) * free * free + 0.05 * sin(side * 9.0 + t * 0.3) * free;
		NORMAL = normalize(NORMAL + vec3(0.45 * cos(side * 9.0 + t * 0.3) * free, 0.25 * free, 0.0));
	}
}

float box(vec2 p, vec2 b) { vec2 d = abs(p) - b; return max(d.x, d.y); }

// distance-like: below 0 inside; p: x right, y down, about -1..1
float sign_of(vec2 p) {
	float r = length(p);
	float a = atan(p.x, -p.y);
	if (emblem == 1) {        // flame
		float t = clamp((p.y + 0.95) / 1.8, 0.0, 1.0);
		float f = abs(p.x + 0.16 * sin(p.y * 4.0 + 0.4) * (1.0 - t)) - 1.45 * t * sqrt(1.0 - t);
		float u = clamp((p.y + 0.10) / 0.82, 0.0, 1.0);
		float k = abs(p.x - 0.05 * sin(p.y * 7.0)) - 0.62 * u * sqrt(1.0 - u);
		return max(f, -k);
	} else if (emblem == 2) { // three waves
		float y = p.y + 0.17 * sin(p.x * 5.5);
		return max(abs(mod(y + 0.27, 0.54) - 0.27) - 0.11, max(abs(p.y) - 0.76, abs(p.x) - 0.78));
	} else if (emblem == 3) { // leaf
		float w = 0.48 * sin(clamp((p.y + 0.9) / 1.5, 0.0, 1.0) * 3.1416);
		float leaf = max(abs(p.x) - w, -(abs(p.x) - 0.045));
		return min(leaf, box(p - vec2(0.0, 0.72), vec2(0.05, 0.22)));
	} else if (emblem == 4) { // crescent
		return max(r - 0.78, -(length(p - vec2(0.30, -0.10)) - 0.62));
	} else if (emblem == 5) { // sun
		float ray = r - (0.62 + 0.26 * step(0.0, cos(a * 8.0)));
		return min(r - 0.40, max(ray, 0.50 - r));
	} else if (emblem == 6) { // hammer
		return min(box(p - vec2(0.0, 0.22), vec2(0.11, 0.62)), max(box(p + vec2(0.0, 0.48), vec2(0.60, 0.25)), -(abs(p.x) - 0.52) * step(abs(p.y + 0.48), 0.06) - 0.001));
	} else if (emblem == 7) { // moon over water
		float moon = max(length(p + vec2(0.0, 0.28)) - 0.52, -(length(p - vec2(0.20, -0.36)) - 0.42));
		return min(moon, max(abs(mod(p.y - 0.42 + 0.07 * sin(p.x * 8.0) + 0.14, 0.28) - 0.14) - 0.06, max(abs(p.x) - 0.7, abs(p.y - 0.62) - 0.24)));
	} else if (emblem == 8) { // thorns
		float ring = abs(r - 0.52) - 0.09;
		float th = max(r - 0.92, abs(sin(a * 3.5)) * r - (0.94 - r) * 0.42);
		return min(ring, max(th, 0.5 - r));
	} else if (emblem == 9) { // chevrons
		return max(abs(mod(p.y - abs(p.x) * 0.8 + 0.3, 0.6) - 0.3) - 0.13, max(abs(p.x) - 0.7, abs(p.y) - 0.8));
	}
	float m = abs(p.x) * 0.5 + abs(p.y) * 0.62;
	return min(max(m - 0.30, 0.22 - m), m - 0.11);
}

void fragment() {
	vec3 c = colour;
	float hem = hang > 0.5 ? smoothstep(0.42, 0.47, abs(UV.x - 0.5)) + smoothstep(0.045, 0.02, UV.y)
			: smoothstep(0.88, 0.94, UV.y) + smoothstep(0.1, 0.04, UV.y);
	c = mix(c, c * 0.5, clamp(hem, 0.0, 1.0));
	vec2 q = (UV - vec2(0.5, hang > 0.5 ? 0.42 : 0.46)) * (hang > 0.5 ? vec2(2.7, 4.6) : vec2(2.0, 2.9));
	float d = sign_of(q);
	float gold = 1.0 - smoothstep(-0.02, max(fwidth(q.y), 0.02), d);
	vec2 e = abs(UV - 0.5);
	float line = hang > 0.5 ? smoothstep(0.375, 0.385, e.x) * smoothstep(0.415, 0.405, e.x) : smoothstep(0.375, 0.39, e.y) * smoothstep(0.42, 0.405, e.y);
	c = mix(c, trim, clamp(gold + line * 0.8, 0.0, 1.0) * 0.9);
	c *= 0.45 + 0.8 * texture(weave, UV * vec2(2.0, 3.0)).g;
	ALBEDO = c * (0.85 + 0.15 * v_free);
	ROUGHNESS = 0.9;
	BACKLIGHT = c * 0.5;
}
