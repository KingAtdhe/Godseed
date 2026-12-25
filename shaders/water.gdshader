shader_type spatial;
// Painted water. shore_map (T_IslandShore, tools/world/paint_world.py) says how far the waterline is (red) and how deep
// the marsh pools stand (green): sand shining through at the edge, turquoise shallows, deep blue outside, lines of surf
// rolling in, a lace of old foam. Two sets of moving ripples give the light on it: sky at a flat angle, sun glints.
// pool = true: the marsh, still and green, no surf.
render_mode blend_mix, cull_disabled, depth_draw_opaque, unshaded;

uniform sampler2D ripple : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D shore_map : filter_linear, repeat_disable, hint_default_black;
uniform float map_half = 190.0;
uniform bool pool = false;
uniform bool high_quality = true;
uniform vec3 clear_col : source_color = vec3(0.7354, 0.9063, 0.8543);
uniform vec3 shallow_col : source_color = vec3(0.3959, 0.8095, 0.821);
uniform vec3 mid_col : source_color = vec3(0.2478, 0.65, 0.7484);
uniform vec3 deep_col : source_color = vec3(0.1897, 0.4845, 0.6343);
uniform vec3 sky_col : source_color = vec3(0.8095, 0.8962, 0.9547);
uniform vec3 sun_col : source_color = vec3(1.0, 0.964, 0.8756);
uniform vec3 sun_dir = vec3(-0.71, 0.64, 0.29);
uniform float war = 0.0;

void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 w = wp.xz;
	vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
	float dist = length(VERTEX);
	vec2 uv = w / (map_half * 2.0) + 0.5;
	vec2 aw = abs(w);
	vec3 sm = texture(shore_map, clamp(uv, 0.002, 0.998)).rgb;
	float off = max((0.5 - sm.r) * 32.0, 0.0);            // metres from the shore
	off = max(off, smoothstep(map_half - 14.0, map_half + 6.0, max(aw.x, aw.y)) * 20.0);
	float t = TIME;
	vec3 r1 = texture(ripple, w / 7.5 + vec2(t * 0.021, t * 0.013)).rgb;
	vec3 r2 = texture(ripple, w.yx / 19.0 + vec2(-t * 0.009, t * 0.012)).rgb;
	vec2 n = (r1.xy + r2.xy - 1.0);
	vec2 fine = texture(ripple, w / 3.1 + vec2(-t * 0.03, t * 0.022)).rg - 0.5;
	float far = smoothstep(60.0, 240.0, dist);
	float slow = (texture(noise, w / 170.0 + vec2(t * 0.0012, 0.0)).r + texture(noise, w.yx / 95.0 - vec2(0.0, t * 0.0016)).g - 1.0) * 1.2;
	vec3 c;
	float a;
	float foam = 0.0;
	if (pool) {
		float d = (sm.g - 0.5);
		float k = smoothstep(0.0, 0.16, d);
		c = mix(vec3(0.075, 0.075, 0.035), vec3(0.030, 0.085, 0.060), k);
		a = smoothstep(-0.005, 0.025, d) * mix(0.80, 0.96, k);
		n *= 0.35;
		// what stands round the pool darkens it from its rim, a broken band of sky lies in its middle
		float sky = smoothstep(0.05, 0.24, d + slow * 0.10 + n.y * 0.05);
		c = mix(c * 0.75, c + vec3(0.10, 0.155, 0.17), sky * 0.8);
	} else {
		float river = clamp(sm.b * 2.0, 0.0, 1.0);
		float d = off + slow * 1.6 * smoothstep(1.0, 5.0, off);
		c = mix(clear_col * 0.62, shallow_col * 0.62, smoothstep(0.0, 2.2, d));
		c = mix(c, mid_col * 0.70, smoothstep(1.8, 7.0, d));
		c = mix(c, deep_col, smoothstep(6.0, 14.5, d));
		c = mix(c, vec3(0.035, 0.20, 0.22), river * 0.75 * smoothstep(0.0, 1.4, off));
		c *= 1.0 + slow * 0.30;
		c = mix(c, c * (0.86 + 0.36 * (r1.r * 0.5 + r2.g * 0.5)), 0.8);
		a = mix(0.45, 0.97, smoothstep(0.2, 4.0, d));
		// surf: bands that walk to the shore, breaking up in patches, and a bright lip on the sand
		float lace = max(r1.b * 1.05, r2.b * 0.8);
		float patchy = smoothstep(-0.35, 0.25, slow + 0.1);
		float ph = fract(off / 3.6 + t * 0.09 + slow * 0.5);
		float band = smoothstep(0.72, 0.95, ph) * (1.0 - smoothstep(0.95, 1.0, ph));
		foam = band * (1.0 - smoothstep(1.5, 7.5, off)) * patchy * (0.35 + 0.9 * lace) * (1.0 - river);
		foam = max(foam, (1.0 - smoothstep(0.15, 0.75 + slow * 0.35, off)) * (0.55 + lace * 0.6) * (1.0 - 0.75 * river));
		foam = max(foam, lace * 0.26 * (1.0 - smoothstep(0.8, 4.0, off)) * mix(1.0, 0.4, river));
		a *= smoothstep(0.0, 0.3, off);
	}
	vec3 nrm = normalize(vec3(n.x * 0.5, 1.0, n.y * 0.5));
	float fres = pow(1.0 - clamp(dot(v, nrm), 0.0, 1.0), 4.0);
	c = mix(c, sky_col * (pool ? 0.55 : 0.8), clamp(fres * 0.75 + 0.0 + n.x * 0.05, 0.0, 0.7));
	if (high_quality) {
		vec3 hv = normalize(v + normalize(sun_dir));
		vec3 gl = normalize(vec3((n.x + fine.x) * 0.95, 1.0, (n.y + fine.y) * 0.95));
		float s = pow(max(dot(gl, hv), 0.0), 220.0);
		c += sun_col * s * (pool ? 0.25 : 1.1) * smoothstep(-0.2, 0.3, slow) * (1.0 - far * 0.6);
	}
	c = mix(c, vec3(0.86, 0.94, 0.95), clamp(foam, 0.0, 1.0) * 0.9);
	c = mix(c, vec3(dot(c, vec3(0.3, 0.5, 0.2))) * vec3(0.92, 0.96, 1.0), war * 0.45);
	ALBEDO = c;
	ALPHA = clamp(max(a, foam * 0.95), 0.0, 1.0);
}
