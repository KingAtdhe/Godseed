shader_type spatial;
// Stylized water. The sea knows its depth from a height map of the island (depth_map, has_depth): clear turquoise over
// the shallows and the river beds, deep blue outside, foam lapping at every shore, opaque far out so the sea floor's
// edge never shows. The marsh pools use the same shader with their own level and no foam.
render_mode blend_mix, cull_disabled, depth_draw_opaque, specular_schlick_ggx;

uniform vec4 deep_color : source_color = vec4(0.035, 0.17, 0.29, 0.97);
uniform vec4 shallow_color : source_color = vec4(0.07, 0.4, 0.45, 0.66);
uniform vec4 crest_color : source_color = vec4(0.4, 0.72, 0.78, 1.0);
uniform float wave_scale = 0.08;
uniform float speed = 0.35;
// the painted surface: two copies drifting against each other, mixed in by brightness; fades with distance
uniform sampler2D surface : source_color, filter_linear_mipmap, repeat_enable, hint_default_black;
uniform float surface_tile = 14.0;    // metres per repeat
uniform float surface_amount = 0.9;
uniform bool has_depth = false;
uniform sampler2D depth_map : filter_linear, repeat_disable, hint_default_black;   // terrain height, metres
uniform float map_half = 190.0;
uniform float level = 0.0;             // this water's height
uniform vec2 deep_at = vec2(0.5, 3.0);  // depths where it starts to darken and is fully deep
uniform float foam_amount = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec2 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xz;
	float n1 = noise(w * wave_scale + vec2(TIME * speed, TIME * speed * 0.6));
	float n2 = noise(w * wave_scale * 2.3 - vec2(TIME * speed * 0.8, -TIME * speed * 0.3));
	float n = n1 * 0.6 + n2 * 0.4;
	float crest = smoothstep(0.72, 0.9, n);
	float deep = 1.0;
	float foam = 0.0;
	float shore = 1.0;
	if (has_depth) {
		float d = max(level - texture(depth_map, w / (map_half * 2.0) + 0.5).r, 0.0);
		vec2 aw = abs(w);
		d = max(d, smoothstep(map_half - 16.0, map_half - 4.0, max(aw.x, aw.y)) * 7.0 * step(level, 0.1));
		deep = smoothstep(deep_at.x, deep_at.y, d + (n1 - 0.5) * 0.3 * deep_at.y * foam_amount);
		shore = smoothstep(0.0, 0.1, d);
		// a thin line of foam at the water's edge, and on the open coast a second one rolling in
		foam = (1.0 - smoothstep(0.05, 0.2, d + (n2 - 0.5) * 0.16)) * 0.75;
		float roll = fract(TIME * 0.07 + n2 * 0.35);
		float line = 1.0 - smoothstep(0.0, 0.1, abs(d - mix(1.5, 0.3, roll)));
		foam = max(foam, line * sin(roll * 3.1416) * smoothstep(0.4, 0.65, n1) * 0.55 * smoothstep(150.0, 160.0, length(w)));
		foam *= foam_amount;
	}
	vec4 body = mix(shallow_color, deep_color, deep);
	vec3 base = mix(body.rgb, crest_color.rgb, crest * 0.28);
	vec2 drift = vec2(TIME * speed * 0.06, TIME * speed * 0.035);
	vec2 bend = vec2(n1, n2) * 0.12;
	vec3 s1 = texture(surface, w / surface_tile + drift + bend).rgb;
	vec3 s2 = texture(surface, w.yx / (surface_tile * 1.7) - drift * 0.8 + bend.yx).rgb;
	vec3 painted = (s1 + s2) * 0.5;
	float dist = length(VERTEX);
	float near = 1.0 - smoothstep(60.0, 260.0, dist);   // far out the repeats would show
	float l = dot(painted, vec3(0.3, 0.5, 0.2));
	vec3 col = mix(base, base * (0.5 + l * 1.6) + painted * 0.16, surface_amount * near);
	// slow broad swells keep the open sea from being one flat colour
	float swell = noise(w * 0.011 + vec2(TIME * 0.01, 0.0));
	col *= 0.82 + 0.36 * swell;
	col = mix(col, vec3(0.86, 0.95, 0.95), foam * 0.85);
	ALBEDO = col;
	ALPHA = max(body.a, foam * 0.9) * shore;
	ROUGHNESS = 0.38;
	METALLIC = 0.0;
	SPECULAR = 0.35;
	NORMAL_MAP = normalize(vec3(n1 - 0.5, n2 - 0.5, 2.2)) * 0.5 + 0.5;
}
