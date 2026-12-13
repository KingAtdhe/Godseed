shader_type spatial;
// World map terrain: ten hand-painted tiling ground textures (one Texture2DArray slice each) blended by
// per-vertex weights from WorldGen.build_mesh():
//   CUSTOM0 = grass, forest, marsh, steppe   CUSTOM1 = snow, sand, rock, basalt
//   COLOR   = (road, paving, sea-floor depth, lava glow)
// Rock is projected from three sides (triplanar) so cliffs don't smear. A large soft noise breaks up tiling.
render_mode cull_back;

uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_arr : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_noise : filter_linear, repeat_enable;
// metres per texture repeat, per layer
const float tile[10] = {6.0, 7.0, 7.0, 6.5, 8.0, 6.0, 9.0, 7.0, 4.5, 3.5};
uniform float normal_strength = 0.7;
uniform float macro_scale = 70.0;
uniform float macro_amount = 0.22;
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

void fragment() {
	float w[10] = {v_w0.x, v_w0.y, v_w0.z, v_w0.w, v_w1.x, v_w1.y, v_w1.z, v_w1.w, v_c.r, v_c.g};
	// sharpen soft vertex blends a little so layers meet in painted-looking edges instead of mush
	float sum = 0.0;
	for (int i = 0; i < 10; i++) { w[i] = pow(max(w[i], 0.0), 1.6); sum += w[i]; }
	vec3 alb = vec3(0.0);
	vec3 nm = vec3(0.0);
	float emit = 0.0;
	vec3 tri = pow(abs(v_nrm), vec3(4.0));
	tri /= (tri.x + tri.y + tri.z);
	for (int i = 0; i < 10; i++) {
		float wi = w[i] / max(sum, 1e-4);
		if (wi < 0.004) continue;
		vec4 a;
		vec3 n;
		if (i == 6) {
			float s = 1.0 / tile[6];
			a = texture(albedo_arr, vec3(v_pos.xz * s, 6.0)) * tri.y
				+ texture(albedo_arr, vec3(v_pos.zy * s, 6.0)) * tri.x
				+ texture(albedo_arr, vec3(v_pos.xy * s, 6.0)) * tri.z;
			n = texture(normal_arr, vec3(v_pos.xz * s, 6.0)).rgb;
		} else {
			vec2 uv = v_pos.xz / tile[i];
			a = texture(albedo_arr, vec3(uv, float(i)));
			n = texture(normal_arr, vec3(uv, float(i))).rgb;
		}
		alb += a.rgb * wi;
		nm += n * wi;
		if (i == 7) {
			// the basalt's painted lava seams glow
			float hot = smoothstep(0.35, 0.75, a.r - a.b);
			emit += hot * wi;
		}
	}
	float mn = texture(macro_noise, v_pos.xz / macro_scale).r;
	float mn2 = texture(macro_noise, v_pos.xz / (macro_scale * 0.31) + vec2(0.37, 0.11)).r;
	alb *= 1.0 + (mn - 0.5) * macro_amount * 2.0 + (mn2 - 0.5) * macro_amount * 0.8;
	alb = mix(alb, deep_color * (0.6 + 0.4 * alb), v_c.b);
	float cl = texture(macro_noise, (v_pos.xz + TIME * cloud_wind) / cloud_scale + vec2(0.61, 0.27)).r;
	alb *= 1.0 - cloud_shadow * smoothstep(0.52, 0.72, cl);
	ALBEDO = alb;
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = normal_strength;
	ROUGHNESS = 0.92;
	float flick = 0.85 + 0.15 * sin(TIME * 2.3 + v_pos.x * 0.7);
	EMISSION = glow_color * glow_energy * v_c.a * v_c.a * flick + alb * emit * seam_glow * flick;
}
