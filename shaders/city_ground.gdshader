shader_type spatial;
// The city's ground: lawn, cobbles, trodden earth and garden soil laid where tools/world/paint_city.py painted them
// (city_map: red cobbles, green earth, blue shade at the foot of things, alpha soil; 11 cm a pixel), their edges broken
// by the stones and tufts of the tiles themselves (height blend). city_tint = slow colour drift of the lawns.
// high_quality = false: no normal maps, one size of repeat, no cloud shadows.
render_mode cull_back;

uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap_anisotropic, repeat_enable;   // T_GroundArray
uniform sampler2DArray normal_arr : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D cobble : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cobble_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D city_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D city_tint : filter_linear_mipmap, repeat_disable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float map_half = 110.0;
uniform bool high_quality = true;
varying vec3 v_pos;
const mat2 ROT = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));

void vertex() { v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = v_pos.xz;
	vec2 muv = p / (map_half * 2.0) + 0.5;
	float in_map = 1.0 - smoothstep(map_half - 12.0, map_half - 1.0, max(abs(p.x), abs(p.y)));
	vec4 m = mix(vec4(0.0, 0.0, 0.87, 0.0), texture(city_map, clamp(muv, 0.0, 1.0)), in_map);
	vec3 tint = mix(vec3(0.5), texture(city_tint, clamp(muv, 0.0, 1.0)).rgb, in_map) * 2.0;
	float dist = length(VERTEX);
	vec4 g = texture(albedo_arr, vec3(p / 7.0, 0.0));
	if (high_quality) {
		// a turned, larger copy against the repeat
		float k = smoothstep(0.35, 0.65, texture(noise, p / 31.0).g);
		g = mix(g, texture(albedo_arr, vec3(ROT * p / 11.3, 0.0)), k);
	}
	vec4 e = texture(albedo_arr, vec3(p / 4.6, 8.0));
	vec3 co = texture(cobble, p / 4.2).rgb;
	float ch = dot(co, vec3(0.35, 0.5, 0.15)) * 2.2;
	// earth over grass, cobbles over earth, soil over all: each lets the taller detail of the one below through
	float we = smoothstep(-0.10, 0.14, m.g - 0.5 + (e.a - g.a) * 0.42);
	float wc = smoothstep(-0.10, 0.12, m.r - 0.5 + (ch - 0.5) * 0.45);
	float ws = smoothstep(0.35, 0.65, m.a + (e.a - 0.5) * 0.3);
	vec3 alb = g.rgb * tint * vec3(0.92, 0.94, 0.90);
	alb = mix(alb, e.rgb * mix(vec3(1.0), tint, 0.35) * vec3(0.90, 0.88, 0.86), we);
	alb = mix(alb, co * mix(vec3(1.0), tint, 0.5) * vec3(1.06, 0.98, 0.88), wc);
	alb = mix(alb, e.rgb * vec3(0.62, 0.52, 0.46) * mix(vec3(1.0), tint, step(68.0, length(p))), ws);
	float ao = m.b / 0.87;
	float sun = 1.0;
	if (high_quality) {
		// one relief a pixel, that of what lies on top (three were read and mixed), none where it would not be seen
		float keep = 1.0 - smoothstep(60.0, 105.0, dist);
		if (keep > 0.0) {
			float turf = 1.0 - step(0.5, max(we, ws));
			vec2 dx = dFdx(p);
			vec2 dy = dFdy(p);
			float one = mix(1.0 / 4.6, 1.0 / 7.0, turf);
			vec3 n = wc > 0.5 ? textureGrad(cobble_n, p / 4.2, dx / 4.2, dy / 4.2).rgb : textureGrad(normal_arr, vec3(p * one, 8.0 * (1.0 - turf)), dx * one, dy * one).rgb;
			vec2 s = (n.xy * 2.0 - 1.0) * keep;
			NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(s.x, 1.0, -s.y)), 0.0)).xyz);
		}
		float cl = textureLod(noise, (p + TIME * vec2(2.2, 0.9)) / 230.0 + vec2(0.61, 0.27), 1.0).r;
		sun = 1.0 - 0.22 * smoothstep(0.50, 0.66, cl);
	}
	ALBEDO = alb * mix(0.40, 1.0, clamp(ao, 0.0, 1.0)) * mix(vec3(0.62, 0.68, 0.80), vec3(1.0), sun);
	AO = clamp(ao, 0.0, 1.0);
	AO_LIGHT_AFFECT = 0.2;
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
}
