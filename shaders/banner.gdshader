shader_type spatial;
// A banner cloth (Life.banner): a vertical plane hung from its left edge at the pole; ripples grow toward the
// free (right) edge and the bottom. Painted with a darker hem and a gold lozenge emblem.
render_mode cull_disabled, shadows_disabled;

uniform vec3 colour : source_color = vec3(0.8597, 0.5657, 0.4614);
uniform float width = 1.3;
uniform int cut = -1;        // 0 gonfalon (two tails), 1 swallow-tailed flag, 2 pennant; -1 a plain cloth
uniform int sign_of = -1;    // the domain: 0 ember, 1 tide, 2 verdant, 3 umbra, 4 aurum; -1 the old lozenge
uniform float wind = 1.0;
uniform sampler2D weave : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;

varying float v_free;
varying float v_fold;

void vertex() {
	float free = clamp((VERTEX.x + width * 0.5) / width, 0.0, 1.0);
	v_free = free;
	float t = TIME * 2.4 + NODE_POSITION_WORLD.x * 0.7 + NODE_POSITION_WORLD.z * 0.4;
	float q = t - free * 4.6 + VERTEX.y * 1.3;
	float wave = 0.16 + width * 0.05;
	VERTEX.z += (sin(q) * wave + sin(q * 1.9 + 1.0) * wave * 0.35) * free * wind;
	v_fold = (cos(q) + 0.6 * cos(q * 1.9 + 1.0)) * free * wind;       // light and shade of the folds: they run out along the cloth
	VERTEX.x -= (1.0 - cos(sin(t * 0.6) * 0.3)) * free * 0.3 * wind;
}

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 d = b - a;
	return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0));
}

// the five signs, drawn as distances in a square of -1..1
float sign_mask(vec2 p) {
	float w = 0.13;
	if (sign_of == 0) {   // a flame
		p.y += 0.12;
		float r = length(vec2(p.x * (1.0 + 0.55 * smoothstep(0.35, -0.9, p.y)), p.y + 0.0)) ;
		float body = smoothstep(0.03, -0.03, r - 0.60 + 0.12 * p.y + 0.9 * smoothstep(-0.25, -1.1, p.y) * abs(p.x));
		float heart = smoothstep(0.03, -0.03, length(vec2(p.x, (p.y - 0.18) * 0.8)) - 0.24);
		return body * (1.0 - heart);
	} else if (sign_of == 1) {   // three waves
		float y = p.y + 0.14 * sin(p.x * 5.0);
		return smoothstep(0.03, -0.03, abs(abs(abs(y) - 0.24) - 0.0) - 0.085) * step(abs(p.x), 0.72) + smoothstep(0.03, -0.03, abs(abs(y) - 0.62) - 0.07) * step(abs(p.x), 0.5);
	} else if (sign_of == 2) {   // a tree
		float d = min(seg(p, vec2(0.0, 0.8), vec2(0.0, -0.7)), min(min(seg(p, vec2(0.0, 0.3), vec2(0.5, -0.25)), seg(p, vec2(0.0, 0.3), vec2(-0.5, -0.25))), min(seg(p, vec2(0.0, -0.15), vec2(0.36, -0.6)), seg(p, vec2(0.0, -0.15), vec2(-0.36, -0.6)))));
		return smoothstep(0.03, -0.03, d - w * 0.7);
	} else if (sign_of == 3) {   // a crescent
		return smoothstep(0.03, -0.03, length(p) - 0.70) * smoothstep(-0.03, 0.03, length(p - vec2(0.26, -0.12)) - 0.56);
	}
	float a = atan(p.y, p.x);   // a sun
	float r = length(p);
	return smoothstep(0.03, -0.03, r - 0.36) + smoothstep(0.03, -0.03, abs(r - 0.66) - 0.16) * smoothstep(0.2, 0.5, cos(a * 10.0));
}

void fragment() {
	vec3 c = colour;
	float hem = smoothstep(0.88, 0.94, UV.y) + smoothstep(0.1, 0.04, UV.y);
	c = mix(c, c * 0.55, clamp(hem, 0.0, 1.0));
	if (cut == 0 && UV.y > 0.80 + 0.20 * abs(UV.x - 0.5) * 2.0) { discard; }
	if (cut == 1 && UV.x > 0.72 + 0.28 * abs(UV.y - 0.5) * 2.0) { discard; }
	if (cut == 2 && abs(UV.y - 0.5) > 0.5 * (1.0 - UV.x * 0.82)) { discard; }
	// the emblem: a gold lozenge round a seed, and a thin gold line inside the hem (a plain bar read as "no entry")
	vec2 q = abs(UV - vec2(0.5, 0.46)) * vec2(1.0, 1.45);
	float m = q.x + q.y;
	float gold = 0.0;
	if (sign_of >= 0) {
		vec2 at = cut == 0 ? vec2(0.5, 0.38) : (cut == 1 ? vec2(0.36, 0.5) : vec2(0.20, 0.5));
		vec2 k = cut == 0 ? vec2(2.7, 5.4) : (cut == 1 ? vec2(4.4, 3.0) : vec2(9.6, 3.2));
		gold = sign_mask((UV - at) * k);
		if (cut == 0) { gold += smoothstep(0.012, 0.008, abs(UV.y - 0.085)) + smoothstep(0.03, 0.02, abs(abs(UV.x - 0.5) - 0.42)) * 0.8; }
	} else {
		gold = smoothstep(0.31, 0.285, m) * smoothstep(0.21, 0.235, m) + smoothstep(0.125, 0.1, m);
	}
	vec2 e = abs(UV - 0.5);
	gold += sign_of >= 0 ? 0.0 : smoothstep(0.375, 0.39, e.y) * smoothstep(0.42, 0.405, e.y) * 0.8;
	c = mix(c, vec3(1.0, 0.78, 0.38), clamp(gold, 0.0, 1.0) * 0.85);
	c *= 0.45 + 0.8 * texture(weave, UV * vec2(2.0, 3.0)).g;
	ALBEDO = c * (0.92 + 0.30 * v_fold * (0.4 + 0.6 * v_free));
	ROUGHNESS = 0.9;
	BACKLIGHT = vec3(0.35);
}
