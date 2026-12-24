shader_type spatial;
// The battlefield's ground at a man's scale (BattleGround, GroundMat.battle): blades are ankle high, stones fist sized.
//   A  the land's own cover, two copies at 4.6 m and 7.4 m (turned) that take turns, so no repeat shows
//   B  its second cover (dry grass, packed snow, moss) in ragged patches
//   C  bare earth: a trodden lane between the armies (lane), bald spots, all with borders the taller grass eats into; a
//      dark lip where the turf ends and a light crumbled rim outside it, so the soil lies lower than the grass
// The slow light and dark across the field (mask A) and a big soft copy of A keep it from being flat from far away.
// The scars of the fight (dust, scorch) are painted by BattleGround as marks above it.
// 9 texture reads on High, 4 on Low (LOW).
render_mode cull_back;

uniform sampler2D tex_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_b : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D nrm_c : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D mask : filter_linear_mipmap, repeat_enable;
uniform vec3 tint_a : source_color = vec3(1.0);
uniform vec3 tint_a2 : source_color = vec3(1.0);    // the same cover where it is drier / older
uniform vec3 tint_b : source_color = vec3(1.0);
uniform vec3 tint_c : source_color = vec3(1.0);
uniform float sat_a = 1.0;
uniform vec3 mean_a : source_color = vec3(0.3, 0.5, 0.15);     // the painting's own middle: `calm` pulls its lights and darks to it
uniform float calm = 0.4;             // so that the painted blades do not outshout the men standing on them
uniform float tile_a = 4.6;
uniform float tile_b = 5.2;
uniform float tile_c = 3.4;
uniform float amount_b = 0.3;
uniform float amount_c = 0.12;
uniform float lane = 0.5;            // how trodden the ground between the armies is
uniform float pools = 0.0;           // marsh: the deepest of the bare ground stands under water
uniform vec3 pool_sky : source_color = vec3(0.50, 0.60, 0.62);
uniform float track = 0.0;           // how worn the track down the field is
uniform float normal_strength = 1.0;
uniform float gloss = 0.0;           // wet mud, ice
uniform vec2 shift = vec2(0.0);      // each battle on another piece of the land
uniform float emit = 0.0;            // ember: cracks that glow, in a few hot places only
uniform vec3 emit_color : source_color = vec3(1.0, 0.32, 0.06);

varying vec3 v_pos;
const mat2 ROT = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float luma(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }

void fragment() {
	vec2 p = v_pos.xz;
	vec4 m = texture(mask, (p + shift) / 62.0);
	vec4 m2 = texture(mask, (p.yx - shift) / 9.5);
	vec2 ua = p / tile_a;
	vec3 a = texture(tex_a, ua).rgb;
#ifndef LOW
	vec2 ua2 = (ROT * p) / (tile_a * 1.61) + 0.37;
	float turn = smoothstep(0.35, 0.65, m2.a * 0.6 + m.b * 0.4);
	a = mix(a, texture(tex_a, ua2).rgb, turn);
#endif
	vec3 raw = a;
	float hot = smoothstep(0.58, 0.84, m.a * 0.5 + m.r * 0.5);
	if (emit > 0.0) {     // ember: outside the hot places the web of cracks is cold black
		a = mix(a, vec3(0.012, 0.011, 0.012), smoothstep(0.02, 0.16, a.r - a.b) * (1.0 - hot));
	}
	a = mix(a, mean_a, calm);
#ifndef LOW
	a *= 0.75 + 0.25 * luma(texture(tex_a, p / 27.0, 1.5).rgb) / luma(mean_a);     // the painting once more, huge and soft: broad brushwork
#endif
	a = mix(vec3(luma(a)), a, sat_a);
	a *= mix(tint_a, tint_a2, smoothstep(0.25, 0.85, m.a * 0.7 + m2.r * 0.3));

	vec3 b = texture(tex_b, p / tile_b).rgb;
	b = mix(vec3(luma(b)), b, sat_a) * tint_b;
	float wb = clamp((m.r + (m2.b - 0.5) * 0.16 - (1.0 - amount_b)) * 9.0 + (luma(b) - luma(a)) * 1.6, 0.0, 1.0);
	vec3 c = mix(a, b, wb * 0.85);

	// bare earth: the lane where the armies meet (an oval down the field), and bald spots
	vec2 q = vec2(p.x * 0.055, (p.y + 2.0) * 0.045);
	float trod = lane * (1.0 - smoothstep(0.25, 1.15, length(q)));
	float bare = m.g * 0.62 + m2.g * 0.38 + (m2.b - 0.5) * 0.18 + trod * 0.42 - (1.0 - amount_c);
	// the old track the armies came by: it winds down the field, two ruts with a grassy back between them
	float tx = p.x - 3.4 * sin(p.y * 0.085 + shift.x) - 1.3 * sin(p.y * 0.21 + shift.y);
	float rut = 1.0 - smoothstep(0.22, 0.95, abs(abs(tx) - 0.85));
	bare += track * (0.30 * rut + 0.16 * (1.0 - smoothstep(0.6, 2.6, abs(tx))));
	bare += (0.35 - luma(raw)) * 0.12;                      // tall bright blades hang over the border
	float wc = smoothstep(0.0, 0.055, bare);
	vec3 soil = texture(tex_c, p / tile_c).rgb * tint_c;
	soil *= mix(0.62, 1.06, smoothstep(0.0, 0.16, bare));   // the turf's lip shades it
	soil *= 0.86 + 0.28 * m2.r;
	c *= 1.0 + 0.10 * smoothstep(-0.10, -0.01, bare) * (1.0 - wc) - 0.22 * smoothstep(-0.02, 0.0, bare) * (1.0 - wc);
	c = mix(c, soil, wc);
	c *= 0.80 + 0.40 * m.a;
	float wet = 0.0;
	if (pools > 0.0) {
		float deep = m.g * 0.80 + m2.g * 0.20 - (1.0 - amount_c) + (m2.b - 0.5) * 0.03;     // in hollows of their own, never the track
		wet = smoothstep(0.02, 0.045, deep) * wc * pools;
		c *= 1.0 - 0.45 * smoothstep(-0.06, 0.03, deep) * wc * pools;      // the mud round it is soaked
		c = mix(c, vec3(0.020, 0.030, 0.026), wet * 0.88);
		float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
		float ripple = texture(mask, p / 5.0 + vec2(TIME * 0.012, TIME * 0.008)).b;
		EMISSION += pool_sky * wet * (0.03 + 0.42 * f) * smoothstep(0.2, 0.9, 0.5 * ripple + 0.5 * m2.a);
	}
	ALBEDO = c;
	ROUGHNESS = mix(0.95, 0.95 - gloss, clamp(wc + 0.3, 0.0, 1.0));
	SPECULAR = 0.25;
#ifndef LOW
	vec3 n1 = texture(nrm_a, mix(ua, ua2, step(0.5, turn))).rgb;
	if (turn >= 0.5) { n1.xy = (transpose(ROT) * (n1.xy * 2.0 - 1.0)) * 0.5 + 0.5; }
	NORMAL_MAP = mix(n1, texture(nrm_c, p / tile_c).rgb, wc);
	NORMAL_MAP_DEPTH = normal_strength * (1.0 - wet);
#endif
	if (emit > 0.0) {
		float crack = smoothstep(0.16, 0.42, raw.r - raw.b) * (1.0 - wb) * (1.0 - wc);
		EMISSION = emit_color * crack * emit * hot * 1.6;
	}
}
