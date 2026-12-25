shader_type spatial;
// Battle and city ground: up to three art/textures tiles blended by a large-scale noise mask, so the ground
// stops reading as wallpaper.
//   A  main tile, at a large repeat (tile_a, ~20 m) plus a rotated copy at 0.61x that a noise mask fades in,
//      which hides the repeat without blurring the detail
//   B  patches (dry grass, packed snow...), mask = noise R + a height blend for painted-looking edges
//   C  worn ground (mud, rock), mask = noise G
// Macro colour drift (noise B at macro_scale) and a saturation control on top. World-space XZ mapping.
// Phones: 10 texture reads on High; high_quality = false drops the rotated copy, C and the normal maps (3 reads).
render_mode cull_back;

uniform sampler2D tex_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_b : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_a : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_b : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_c : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 tint_a : source_color = vec3(1.0);
uniform vec3 tint_b : source_color = vec3(1.0);
uniform vec3 tint_c : source_color = vec3(1.0);
uniform float tile_a = 20.0;
uniform float tile_b = 16.0;
uniform float tile_c = 12.0;
uniform float amount_b = 0.4;     // share of the ground covered by B
uniform float amount_c = 0.2;     // share covered by C
uniform float mask_scale = 55.0;  // metres per noise repeat for the patch masks
uniform float macro_scale = 150.0;
uniform float macro_amount = 0.14;
uniform vec3 macro_tint : source_color = vec3(1.0, 0.964, 0.8962);
uniform float saturation = 1.0;
uniform float normal_strength = 0.9;
uniform float rough = 0.92;
uniform float emit_a = 0.0;       // ember ash: its orange cracks glow
uniform float crack_cool = 0.0;   // ember: cools the cracks to cinder outside a few hot patches (troops must read)
uniform vec3 emit_color : source_color = vec3(1.0, 0.6012, 0.2717);
uniform bool high_quality = true;

varying vec3 v_pos;

const mat2 ROT = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float luma(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }

// weight for a patch layer: noise threshold sharpened by the two layers' brightness (taller detail wins)
float patch(float n, float amount, float lum_top, float lum_base) {
	if (amount <= 0.0) return 0.0;
	return clamp((n - (1.0 - amount)) * 5.0 + (lum_top - lum_base) * 1.2, 0.0, 1.0);
}

void fragment() {
	vec2 p = v_pos.xz;
	vec3 m1 = texture(noise, p / mask_scale).rgb;
	vec3 m2 = texture(noise, p / macro_scale + vec2(0.37, 0.71)).rgb;

	vec2 ua = p / tile_a;
	vec3 a = texture(tex_a, ua).rgb;
	vec3 na = vec3(0.5, 0.5, 1.0);
	float rot_w = 0.0;
	if (high_quality) {
		vec2 ua2 = (ROT * p) / (tile_a * 0.61);
		rot_w = smoothstep(0.3, 0.7, m1.b);
		a = mix(a, texture(tex_a, ua2).rgb, rot_w);
		vec3 n1 = texture(nrm_a, ua).rgb;
		vec3 n2 = texture(nrm_a, ua2).rgb;
		// rotate the copy's slope back into ground space
		n2.xy = (transpose(ROT) * (n2.xy * 2.0 - 1.0)) * 0.5 + 0.5;
		na = mix(n1, n2, rot_w);
	}
	vec3 emit_src = a;
	float hot_zone = 1.0;
	if (crack_cool > 0.0) {
		hot_zone = smoothstep(0.58, 0.78, m2.g);
		float cr = smoothstep(0.1, 0.4, a.r - a.b);
		a = mix(a, vec3(0.11, 0.09, 0.085), cr * crack_cool * (1.0 - hot_zone));
	}
	a *= tint_a;

	vec2 ub = p / tile_b;
	vec3 b = texture(tex_b, ub).rgb * tint_b;
	float wb = patch(m1.r, amount_b, luma(b), luma(a));
	vec3 alb = mix(a, b, wb);
	vec3 nm = na;
	if (high_quality) {
		nm = mix(na, texture(nrm_b, ub).rgb, wb);
		vec2 uc = p / tile_c;
		vec3 c = texture(tex_c, uc).rgb * tint_c;
		float wc = patch(m1.g, amount_c, luma(c), luma(alb));
		alb = mix(alb, c, wc);
		nm = mix(nm, texture(nrm_c, uc).rgb, wc);
		emit_src *= (1.0 - wb) * (1.0 - wc);
	} else {
		emit_src *= (1.0 - wb);
	}

	// macro: slow light / dark and warm drift across the field
	alb *= 1.0 + (m2.b - 0.5) * macro_amount * 2.2;
	alb = mix(alb, alb * macro_tint, smoothstep(0.35, 0.8, m2.r) * macro_amount * 3.0);
	alb = mix(vec3(luma(alb)), alb, saturation);

	ALBEDO = alb;
	ROUGHNESS = rough;
	if (high_quality) {
		NORMAL_MAP = nm;
		NORMAL_MAP_DEPTH = normal_strength;
	}
	if (emit_a > 0.0) {
		float crack = smoothstep(0.18, 0.45, emit_src.r - emit_src.b);
		EMISSION = emit_color * crack * emit_a * mix(1.0, hot_zone * 1.6, crack_cool);
	}
}
