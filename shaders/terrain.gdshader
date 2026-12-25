shader_type spatial;
// World map terrain: ten hand-painted tiling ground textures (one Texture2DArray slice each, height in the alpha)
// blended by per-vertex weights from WorldGen.build_chunks():
//   CUSTOM0 = grass, forest, marsh, steppe   CUSTOM1 = snow, sand, rock, basalt
//   COLOR   = (road, paving, sea-floor depth, lava glow)
// Layers meet by height: the taller detail (a tuft, a stone) comes through the lower one.
// Over that lie the maps painted for the whole island (tools/world/paint_world.py, 19 cm a pixel): tint_map = the
// ground's colour drift, verges, ploughland and (alpha) how trodden it is: roads, ruts and yards; form_map = slope of
// the fine relief (gullies, drifts, furrows), shade at the foot of things (blue), the sun's long shadows (alpha, taking
// over where the live shadow map ends).
// high_quality = false (Low): no relief, one size of repeat, no clouds.
render_mode cull_back;

uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_arr : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D tint_map : filter_linear_mipmap, repeat_disable, hint_default_white;
uniform sampler2D form_map : filter_linear_mipmap, repeat_disable, hint_default_white;
uniform sampler2D macro_noise : filter_linear_mipmap, repeat_enable;
uniform float map_half = 190.0;
// metres per texture repeat, per layer
const float tile[10] = {5.2, 6.0, 6.4, 5.6, 7.5, 5.0, 8.5, 7.0, 4.0, 3.5};
const mat2 ROT = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
uniform float far_scale = 3.7;      // how much larger the repeats are far out
uniform bool high_quality = true;
uniform float relief = 0.95;
uniform vec3 deep_color : source_color = vec3(0.4366, 0.618, 0.65);
uniform vec3 glow_color : source_color = vec3(1.0, 0.6012, 0.2478);
uniform float glow_energy = 1.5;
uniform float seam_glow = 2.6;
uniform float cloud_shadow = 0.34;
uniform float cap_from = 10.0;       // metres: the mountains' snow begins here, in patches
uniform vec2 cloud_wind = vec2(2.2, 0.9);   // metres a second
uniform float cloud_scale = 230.0;
uniform vec2 baked_from = vec2(85.0, 125.0);  // metres from the camera where the painted sun shadows take over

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
}

float luma(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }

void fragment() {
	vec2 p = v_pos.xz;
	vec2 muv = p / (map_half * 2.0) + 0.5;
	vec4 tm = texture(tint_map, muv);
	vec4 form = texture(form_map, muv);
	float w[10] = {v_w0.x, v_w0.y, v_w0.z, v_w0.w, v_w1.x, v_w1.y, v_w1.z, v_w1.w, 0.0, v_c.g};
	// the painted map says where the ground is trodden, not the vertices; the pads round the sites add to it
	float trod = max(tm.a, v_c.r * 0.0);
	float dist = length(VERTEX);
	float far_k = smoothstep(55.0, 150.0, dist);
	vec3 slope = vec3(0.0);
	float n_up = clamp(v_nrm.y, 0.0, 1.0);

	// snow on the high rock, where it is not too steep, blown into the lee
	float cap = w[6] * smoothstep(0.0, 4.6, v_pos.y - cap_from + (texture(macro_noise, p / 23.0).g - 0.5) * 7.0 + (form.b - 0.8) * -3.0) * smoothstep(0.36, 0.60, n_up);
	w[4] += cap;
	w[6] -= cap;

	// pass one: each layer's colour and height
	float best = 0.0;
	vec3 alb = vec3(0.0);
	float sum = 0.0;
	float hot = 0.0;
	vec2 ts = vec2(0.0);
	float road_h = 0.0;
	for (int i = 0; i < 10; i++) {
		float wi = i == 8 ? trod : w[i] * (1.0 - trod);
		if (wi < mix(0.02, 0.09, far_k)) continue;      // (from far off a trace of a layer is only its price)
		vec4 a;
		vec2 uv = p / tile[i];
		if (i == 6) {
			// rock: from above and from the side it faces, so cliffs do not smear
			vec3 t3 = pow(abs(v_nrm), vec3(3.0));
			vec2 su = (t3.x > t3.z ? v_pos.zy : v_pos.xy) / tile[6];
			float sk = smoothstep(0.35, 0.65, max(t3.x, t3.z) / (max(t3.x, t3.z) + t3.y));
			a = mix(texture(albedo_arr, vec3(uv, 6.0)), texture(albedo_arr, vec3(su, 6.0)), sk);
			float band = sin(v_pos.y * 3.1 + sin(p.x * 0.31) * 1.3 + sin(p.y * 0.27) * 1.3);   // beds of stone, level round the hill
			a.rgb *= 1.0 + 0.16 * band * (1.0 - smoothstep(0.55, 0.9, n_up));
		} else {
			a = texture(albedo_arr, vec3(uv, float(i)));
			if (high_quality && i != 9 && i != 8 && far_k > 0.01) {
				a = mix(a, texture(albedo_arr, vec3(ROT * uv / far_scale, float(i))), far_k * 0.8);
			}
		}
		// height blend: weight sharpened by how high this texel stands
		float hw = wi * (0.25 + a.a * 1.5);
		hw *= hw;
		hw *= hw * 4.0 + 0.02;
		alb += a.rgb * hw;
		sum += hw;
		if (high_quality && dist < 95.0) {
			vec3 n = texture(normal_arr, vec3(uv, float(i))).rgb;
			ts += (n.xy * 2.0 - 1.0) * hw * vec2(-1.0, 1.0);
		}
		if (i == 7) { hot = smoothstep(0.35, 0.75, a.r - a.b) * hw; }
	}
	sum = max(sum, 1e-5);
	alb /= sum;
	hot /= sum;
	ts /= sum;
	alb *= tm.rgb * 2.0;
	alb = mix(alb, deep_color * (0.6 + 0.4 * alb), v_c.b);

	float ao = form.b;
	float sun = mix(1.0, form.a, smoothstep(baked_from.x, baked_from.y, dist));
	vec3 nrm = v_nrm / max(n_up, 0.2);
	if (high_quality) {
		vec2 fs = (form.rg - 0.5) * 3.2 * relief;
		float keep = 1.0 - smoothstep(60.0, 95.0, dist);
		nrm.xz -= fs + ts * 0.75 * keep;
		float cl = textureLod(macro_noise, (p + TIME * cloud_wind) / cloud_scale + vec2(0.61, 0.27), 1.0).r;
		sun *= 1.0 - cloud_shadow * smoothstep(0.50, 0.66, cl);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(nrm), 0.0)).xyz);
	// what the sun does not reach keeps the sky's cool light
	alb *= mix(vec3(0.50, 0.58, 0.74), vec3(1.0), sun);
	ALBEDO = alb * mix(0.42, 1.0, ao);
	AO = ao;
	AO_LIGHT_AFFECT = 0.25;
	ROUGHNESS = 0.94;
	SPECULAR = 0.2;
	float flick = 0.85 + 0.15 * sin(TIME * 2.3 + v_pos.x * 0.7);
	float lum = luma(alb);
	EMISSION = glow_color * glow_energy * v_c.a * v_c.a * flick * (0.06 + 2.0 * lum) + alb * hot * seam_glow * flick;
}
