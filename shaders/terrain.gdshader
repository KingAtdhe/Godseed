shader_type spatial;
// World map terrain: ten hand-painted tiling ground textures (one Texture2DArray slice each) blended by
// per-vertex weights from WorldGen.build_chunks():
//   CUSTOM0 = grass, forest, marsh, steppe   CUSTOM1 = snow, sand, rock, basalt
//   COLOR   = (road, paving, sea-floor depth, lava glow)
// Rock is projected from three sides (triplanar) so cliffs don't smear. A large soft noise breaks up tiling, and the
// same noise eats into the edges of roads, pads and beaches. Zoomed out, every layer is read at a larger repeat, so the
// tiles never show as a grid. Roads take their detail from T_Soil: the road slice's wheel ruts all ran north-south and
// striped every road that did not.
// high_quality = false: no normal maps, no fine edge noise.
render_mode cull_back;

uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_arr : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D soil : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
// metres per texture repeat, per layer
const float tile[10] = {6.0, 7.0, 7.0, 6.5, 8.0, 6.0, 9.0, 7.0, 5.0, 3.5};
const mat2 ROT = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
uniform float far_scale = 4.3;      // how much larger the repeats are far out
uniform bool high_quality = true;
uniform float normal_strength = 0.7;
uniform float macro_scale = 70.0;
uniform float macro_amount = 0.3;
uniform vec3 road_color : source_color = vec3(0.6, 0.43, 0.27);
uniform vec3 deep_color : source_color = vec3(0.2, 0.32, 0.36);
uniform vec3 glow_color : source_color = vec3(1.0, 0.32, 0.05);
uniform float glow_energy = 1.2;
uniform float seam_glow = 2.2;
// cloud shadows: soft dark patches drifting with the wind (one extra sample of macro_noise)
uniform float cloud_shadow = 0.3;
uniform vec2 cloud_wind = vec2(2.2, 0.9);   // metres a second
uniform float cloud_scale = 260.0;

varying vec4 v_w0;
varying vec4 v_w1;
varying vec4 v_c;
varying vec3 v_pos;
varying vec3 v_nrm;

void vertex() {
	v_w0 = CUSTOM0;
	v_w1 = CUSTOM1;
	v_c = COLOR;
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	TANGENT = normalize(vec3(1.0, 0.0, 0.0) - NORMAL * NORMAL.x);
	BINORMAL = normalize(cross(TANGENT, NORMAL));
}

float luma(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }

void fragment() {
	float w[10] = {v_w0.x, v_w0.y, v_w0.z, v_w0.w, v_w1.x, v_w1.y, v_w1.z, v_w1.w, v_c.r, v_c.g};
	vec2 p = v_pos.xz;
	float mn = texture(macro_noise, p / macro_scale).r;
	float mn2 = texture(macro_noise, p / (macro_scale * 0.31) + vec2(0.37, 0.11)).r;
	vec3 sl = texture(soil, ROT * p / tile[8]).rgb;
	float sll = luma(sl) / 0.053;      // 1 = the tile's mean
	float edge = mn2;
	if (high_quality) {
		edge = mix(mn2, texture(macro_noise, p / 8.5).r, 0.65) + (sll - 1.0) * 0.06;
	}
	float jag = (edge - 0.5) * 0.75;
	// roads, pads and beaches lie over the rest: a noisy threshold turns their soft vertex fade into a worn edge
	float over_old = min(w[8] + w[9] + w[5], 1.0);
	float r8 = w[8] <= 0.0 ? 0.0 : smoothstep(0.34, 0.62, w[8] + jag);
	float r9 = w[9] <= 0.0 ? 0.0 : smoothstep(0.34, 0.62, w[9] + jag);
	float r5 = w[5] <= 0.0 ? 0.0 : smoothstep(0.3, 0.7, w[5] + jag * 0.7);
	if (over_old > 0.97) {             // nothing of the other layers is left under here
		float k = max(r8 + r9 + r5, 1e-3);
		r8 /= k; r9 /= k; r5 /= k;
	}
	float over_new = min(r8 + r9 + r5, 1.0);
	float rest = (1.0 - over_new) / max(1.0 - over_old, 0.03);
	// sharpen soft vertex blends a little so layers meet in painted-looking edges instead of mush
	float sum = 0.0;
	for (int i = 0; i < 10; i++) {
		w[i] = pow(max(w[i] * rest, 0.0), 1.6);
		if (i == 5) { w[i] = r5; }
		if (i == 8) { w[i] = r8; }
		if (i == 9) { w[i] = r9; }
		sum += w[i];
	}
	vec3 alb = vec3(0.0);
	vec3 nm = vec3(0.0);
	float emit = 0.0;
	vec3 tri = pow(abs(v_nrm), vec3(4.0));
	tri /= (tri.x + tri.y + tri.z);
	// near repeat, far repeat, and how far along we are between them
	float dist = length(VERTEX);
	float far_k = smoothstep(75.0, 190.0, dist) * 0.85;
	for (int i = 0; i < 10; i++) {
		float wi = w[i] / max(sum, 1e-4);
		if (wi < 0.004) continue;
		vec4 a;
		vec3 n = vec3(0.5, 0.5, 1.0);
		if (i == 8) {
			// trodden earth: soil detail on the road's own colour, a second size of it against the repeat
			float d2 = luma(texture(soil, p / (tile[8] * 2.7)).rgb) / 0.053;
			a.rgb = road_color * mix(1.0, min(sll, 1.9), 0.4) * mix(1.0, min(d2, 1.9), 0.25) * mix(vec3(1.0), vec3(0.9, 0.96, 1.06), mn2);
		} else if (i == 6) {
			float s = 1.0 / tile[6];
			a = texture(albedo_arr, vec3(p * s, 6.0)) * tri.y
				+ texture(albedo_arr, vec3(v_pos.zy * s, 6.0)) * tri.x
				+ texture(albedo_arr, vec3(v_pos.xy * s, 6.0)) * tri.z;
			if (high_quality) { n = texture(normal_arr, vec3(p * s, 6.0)).rgb; }
			a.rgb *= mix(0.82, 1.12, smoothstep(2.0, 13.0, v_pos.y));   // dark feet, sunlit ridges
		} else {
			vec2 uv = p / tile[i];
			a = texture(albedo_arr, vec3(uv, float(i)));
			if (i != 9) {
				vec4 b = texture(albedo_arr, vec3(ROT * uv / far_scale, float(i)));
				a = mix(a, b, far_k);
			}
			if (high_quality) { n = texture(normal_arr, vec3(uv, float(i))).rgb; }
		}
		alb += a.rgb * wi;
		nm += n * wi;
		if (i == 7) {
			// the basalt's painted lava seams glow
			float hot = smoothstep(0.35, 0.75, a.r - a.b);
			emit += hot * wi;
		}
	}
	float green = 1.0 - clamp(w[8] + w[9] + w[7], 0.0, 1.0);
	alb *= 1.0 + (mn - 0.5) * macro_amount * 2.0 + (mn2 - 0.5) * macro_amount * 0.9;
	// meadows: sun-bleached and lush stretches, not one even green
	alb = mix(alb, alb * vec3(1.16, 1.02, 0.72), smoothstep(0.5, 0.75, mn) * 0.55 * green);
	alb = mix(alb, deep_color * (0.6 + 0.4 * alb), v_c.b);
	float cl = texture(macro_noise, (p + TIME * cloud_wind) / cloud_scale + vec2(0.61, 0.27)).r;
	alb *= 1.0 - cloud_shadow * smoothstep(0.52, 0.72, cl);
	ALBEDO = alb;
	if (high_quality) {
		NORMAL_MAP = nm;
		NORMAL_MAP_DEPTH = normal_strength * (1.0 - far_k);
	}
	ROUGHNESS = 0.92;
	SPECULAR = 0.3;
	float flick = 0.85 + 0.15 * sin(TIME * 2.3 + v_pos.x * 0.7);
	// glow from the channels lights the rock's own pattern (a plain tint read as a pale orange smear)
	float lum = luma(alb);
	EMISSION = glow_color * glow_energy * v_c.a * v_c.a * flick * (0.12 + 2.2 * lum) + alb * emit * seam_glow * flick;
}
