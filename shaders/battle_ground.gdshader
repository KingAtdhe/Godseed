shader_type spatial;
// The battlefield's ground at a man's scale (BattleGround, GroundMat.battle). A drawn plan per land (T_Field_<land>, made by
// tools/battle/paint_fields.py) says where the road, the bare places and the water run: distances to their borders, so an edge
// is a clean curve at every zoom, and the slope of the land's relief (lips, ruts, drifts, dunes, banks). On it lie
//   A  the land's own cover, two copies (one turned) that take turns, so no repeat shows
//   B  its second cover (dry grass, packed snow, moss, basalt) in broad patches
//   C  trodden earth, lower than the cover: the cover's blades hang over its border, its lip throws a shade
//   and what stands in the hollows, one of: WATER (marsh, brook, a cave's pool), ICE, LAVA (GroundMat.battle writes the #define)
// The scars of the fight (dust, scorch) are painted by BattleGround as marks above it.
render_mode cull_back;

uniform sampler2D tex_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_b : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_l : source_color, filter_linear_mipmap, repeat_enable;     // lava
uniform sampler2D nrm_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D nrm_c : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D mask : filter_linear_mipmap, repeat_enable;
uniform sampler2D field : filter_linear, repeat_enable;
uniform vec3 tint_a : source_color = vec3(1.0);
uniform vec3 tint_a2 : source_color = vec3(1.0);    // the same cover where it is drier / older
uniform vec3 tint_b : source_color = vec3(1.0);
uniform vec3 tint_c : source_color = vec3(1.0);
uniform float sat_a = 1.0;
uniform vec3 mean_a : source_color = vec3(0.5838, 0.7354, 0.4236);     // the painting's own middle: `calm` pulls its lights and darks to it
uniform float calm = 0.4;             // so that the painted blades do not outshout the men standing on them
uniform float tile_a = 4.6;
uniform float tile_b = 5.2;
uniform float tile_c = 3.4;
uniform float amount_b = 0.3;
uniform float keep = 0.0;             // how much of the cover stays on the trodden ground (snow)
uniform float normal_strength = 1.0;
uniform float relief = 1.0;
uniform float gloss = 0.0;           // wet mud, ice
uniform vec2 shift = vec2(0.0);      // each battle on another piece of the land: its fine masks,
uniform vec3 plan = vec3(1.0, 0.0, 0.0);     // and its plan: x mirrored (-1), moved by y, z metres
uniform vec3 deep_col : source_color = vec3(0.1897, 0.3318, 0.3133);
uniform vec3 shore_col : source_color = vec3(0.4366, 0.4492, 0.3133);
uniform vec3 sky_col : source_color = vec3(0.7977, 0.865, 0.8543);
uniform vec3 glow_col : source_color = vec3(1.0, 0.6012, 0.2717);
uniform float glow = 0.0;            // lava and what it lights; the light in a cave's pool
uniform vec4 mist : source_color = vec4(0.0);      // low over the wet ground (a = how thick)

varying vec3 v_pos;
const mat2 ROT = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float luma(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }

void fragment() {
	vec2 p = v_pos.xz;
	vec4 f = texture(field, vec2(p.x * plan.x + plan.y, p.y + plan.z) / 128.0 + 0.5);
	float bare = (f.r - 0.5) * 4.0;       // metres inside the trodden ground
	float pool = (f.a - 0.5) * 8.0;       // metres from the shore, in the water
	vec2 slope = (f.gb * 2.0 - 1.0) * vec2(plan.x, 1.0) * relief;
	vec4 m = texture(mask, (p + shift) / 62.0);
#ifndef LOW
	vec4 m2 = texture(mask, (p.yx - shift) / 9.5);
#else
	vec4 m2 = m.gbra;
#endif
	vec2 ua = p / tile_a;
	vec3 a = texture(tex_a, ua).rgb;
	float turn = 0.0;
	vec2 ua2 = ua;
#if !defined(LOW) && !defined(MID)      // Medium does without the second, turned copy of the cover: a fetch in eight
	ua2 = (ROT * p) / (tile_a * 1.61) + 0.37;
	turn = smoothstep(0.35, 0.65, m2.a * 0.6 + m.b * 0.4);
	a = mix(a, texture(tex_a, ua2).rgb, turn);
#endif
	float la = luma(a) - luma(mean_a);
	a = mix(a, mean_a, calm);
	a = mix(vec3(luma(a)), a, sat_a);
	a *= mix(tint_a, tint_a2, smoothstep(0.25, 0.85, m.a * 0.7 + m2.r * 0.3));

	vec3 b = texture(tex_b, p / tile_b).rgb;
#ifdef LAVA
	float hot = smoothstep(-3.6, -0.3, pool + (m2.g - 0.5) * 1.6);          // basalt with glowing seams beside the rivers
	vec3 seam = max(b - b.bbb * 1.6, vec3(0.0));
	b = mix(vec3(luma(min(b, b.bbb * 1.25))), min(b, b.bbb * 1.25), 0.6) * tint_b;
	float wb = clamp(max((m.r + (m2.b - 0.5) * 0.10 - (1.0 - amount_b)) * 7.0, hot * 1.6 - 0.35) + (luma(b) * 1.6 - 0.18), 0.0, 1.0);
#else
	b = mix(vec3(luma(b)), b, sat_a) * tint_b;
	float wb = clamp((m.r + (m2.b - 0.5) * 0.10 - (1.0 - amount_b)) * 6.0 + (luma(b) - luma(a)) * 1.6, 0.0, 1.0);
#endif
	vec3 c = mix(a, b, wb * 0.88);

	// trodden earth: tall bright blades hang over its border, its lip shades it, a paler crumbled rim outside
	// (24 Dec, round 50: the patches had one clean line all round and read as stickers. Now the cover thins out over two metres: worn,
	// yellowed turf first, then earth between clumps, their borders fretted at the scale of a stride)
	float fret = (m2.r - 0.5) * 1.5 + (m2.g - 0.5) * 0.9;
	float worn = smoothstep(-1.5, 0.35, bare + fret * 0.9) * (1.0 - keep);
	c = mix(c, mix(vec3(luma(c)), c, 0.62) * vec3(1.16, 1.0, 0.76), worn * 0.62);
	float edge = bare - la * 0.75 + fret * mix(0.55, 0.20, smoothstep(0.6, 1.6, bare)) - (m2.b - 0.5) * 0.10;
	float wc = smoothstep(0.0, 0.16, edge) * mix(1.0, 0.72 + 0.28 * smoothstep(-0.25, 0.20, edge * 0.5 + fret - la * 0.8), 1.0 - keep);
	vec3 soil = mix(textureLod(tex_c, p / tile_c, 7.0).rgb, texture(tex_c, p / tile_c).rgb, 0.66) * tint_c;     // (its straw and stones no louder than the men)
	soil = mix(soil, a * 0.80, keep * (0.45 + 0.55 * m2.r));
	soil *= 0.88 + 0.24 * m2.r;
	soil *= mix(0.70, 1.0, smoothstep(0.02, 0.42, edge)) + 0.10 * smoothstep(0.6, 1.5, bare);
	c *= 1.0 + 0.06 * smoothstep(-0.45, -0.04, edge) * (1.0 - smoothstep(-0.05, 0.0, edge)) * (1.0 - keep);
	c = mix(c, soil, wc);
	c *= 0.82 + 0.36 * m.a;

	float wet = 0.0;
	float rough = mix(0.95, 0.95 - gloss, clamp(wc + 0.3, 0.0, 1.0));
	vec3 e = vec3(0.0);
	vec2 rip = vec2(0.0);
#ifdef WATER
	float shore = pool + (luma(soil) - 0.12) * 0.7 + (m2.b - 0.5) * 0.12;
	c *= 1.0 - 0.48 * smoothstep(-1.1, -0.05, shore);                      // soaked rim
	wet = smoothstep(-0.02, 0.10, shore);
	rough = mix(rough, 0.35, smoothstep(-0.8, 0.0, shore));
	rip = texture(mask, p / 6.3 + vec2(TIME * 0.011, TIME * 0.007)).rg + texture(mask, p.yx / 4.1 - vec2(TIME * 0.009, 0.0)).gr - 1.0;
	vec3 w = mix(shore_col, deep_col, smoothstep(0.0, 1.5, shore));
	w = mix(c * 0.55 + w * 0.5, w, smoothstep(0.0, 0.7, shore));           // the bed shows in the shallows
	vec3 n = normalize(vec3(rip.x * 0.22, 1.0, rip.y * 0.22));
	vec3 v = normalize(v_pos - CAMERA_POSITION_WORLD);
	vec3 r = reflect(v, n);
	float fr = 0.10 + 0.90 * pow(1.0 - clamp(dot(-v, n), 0.0, 1.0), 3.0);
	// what the water mirrors: the sky, darker where the woods behind stand in it
	vec3 sky = sky_col * mix(0.45, 1.25, smoothstep(0.35, 0.85, r.y + rip.x * 0.25));
	c = mix(c, w, wet);
	e += sky * fr * wet * 0.62;
	e += sky_col * wet * smoothstep(0.17, 0.05, abs(shore - 0.10 - rip.x * 0.05)) * 0.30;      // a bright hem at the shore
	e += sky_col * wet * smoothstep(0.62, 0.95, rip.x + rip.y) * 0.55;
	e += glow_col * glow * wet * (0.5 + 1.6 * smoothstep(0.9, 0.0, shore) + 0.8 * smoothstep(0.55, 0.85, rip.x + rip.y + 0.3)) * (0.8 + 0.4 * m2.r);
	e += c * glow_col * glow * 5.0 * smoothstep(-3.6, 0.0, pool) * (1.0 - wet);                 // the light it throws on its banks
#endif
#ifdef ICE
	float shore = pool + (m2.b - 0.5) * 0.5 + la * 0.5;
	wet = smoothstep(-0.05, 0.12, shore);
	float vein = 1.0 - smoothstep(0.0, 0.055, abs(m2.g - 0.5)) ;
	float vein2 = 1.0 - smoothstep(0.0, 0.03, abs(texture(mask, p / 17.0 + 0.3).g - 0.5));
	vec3 w = mix(shore_col, deep_col, smoothstep(0.0, 2.6, shore + (m.g - 0.5) * 2.0));
	w = mix(w, sky_col, clamp(vein * 0.28 + vein2 * 0.55, 0.0, 1.0));
	w = mix(w, a, smoothstep(0.62, 0.80, m2.r) * 0.75);                    // blown snow lies on it
	c *= 1.0 - 0.22 * smoothstep(-0.7, 0.0, shore) * (1.0 - wet);
	c = mix(c, w, wet);
	rough = mix(rough, 0.16, wet);
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	e += sky_col * wet * (0.05 + 0.5 * fr);
#endif
#ifdef LAVA
	float shore = pool + (m2.b - 0.5) * 0.45 + (luma(b) - 0.1) * 1.2;
	wet = smoothstep(-0.05, 0.10, shore);
	vec2 flow = vec2(0.0, TIME * 0.018);
	vec3 l1 = texture(tex_l, p / 5.2 + flow + (m2.rg - 0.5) * 0.16).rgb;
	vec3 l2 = texture(tex_l, (ROT * p) / 8.3 + flow * 1.7).rgb;
	float heat = max(l1.r, l2.r) * 0.75 + l1.g * 0.5;
	heat = mix(heat * 0.62, heat * 1.05 + 0.10, smoothstep(0.0, 1.5, shore));
	vec3 lava = mix(vec3(0.05, 0.010, 0.006), vec3(1.5, 0.13, 0.012), smoothstep(0.20, 0.55, heat));
	lava = mix(lava, vec3(2.6, 0.95, 0.16), smoothstep(0.55, 1.05, heat));
	float warm = smoothstep(-4.0, 0.0, pool);
	e += (c + 0.03) * vec3(1.0, 0.20, 0.03) * glow * (3.2 * warm * warm * warm + 0.05) * (1.0 - wet);              // the banks lit from below
	e += seam * glow_col * glow * hot * wb * (1.0 - wet) * 3.0;
	c *= 1.0 - 0.75 * smoothstep(-0.55, -0.02, shore);                                // the crust it leaves
	c = mix(c, vec3(0.02), wet);
	e = mix(e, lava, wet);
#endif
#ifdef MIST
	float drift = texture(mask, p / 47.0 + vec2(TIME * 0.0035, TIME * 0.0015)).a * 0.6 + texture(mask, p / 23.0 - vec2(TIME * 0.0045, 0.0)).a * 0.4;
	float low = mist.a * smoothstep(0.38, 0.78, drift) * smoothstep(-4.0, 0.8, pool + 1.4);
	c *= 1.0 - low;
	e = mix(e, mist.rgb, low);
	rough = mix(rough, 1.0, low);
#endif
	ALBEDO = c;
	EMISSION = e;
	ROUGHNESS = rough;
	SPECULAR = mix(0.25, 0.5, wet);
	vec3 up = vec3(0.0, 1.0, 0.0);
	vec3 gn = normalize(vec3(-slope.x, 1.0, -slope.y));
#ifndef LOW
	vec3 n1 = texture(nrm_a, mix(ua, ua2, step(0.5, turn))).rgb;
	if (turn >= 0.5) { n1.xy = (transpose(ROT) * (n1.xy * 2.0 - 1.0)) * 0.5 + 0.5; }
	vec2 fine = mix(n1, texture(nrm_c, p / tile_c).rgb, wc).xy * 2.0 - 1.0;
	gn = normalize(gn + vec3(fine.x, 0.0, -fine.y) * normal_strength * 0.75);
#endif
	gn = normalize(mix(gn, up + vec3(rip.x, 0.0, rip.y) * 0.10, wet));
	// (the land's own banks: the mesh's normal carries them, this turns the drawn relief onto it)
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(gn - up, 0.0)).xyz);
}
