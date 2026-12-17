shader_type spatial;
// Stylized water for the sea and the marsh: translucent, gently moving highlights, lighter where it is shallow
// (the terrain colour shows through).
render_mode blend_mix, cull_disabled, depth_draw_opaque, specular_schlick_ggx;

uniform vec4 deep_color : source_color = vec4(0.10, 0.33, 0.50, 0.82);
uniform vec4 crest_color : source_color = vec4(0.55, 0.78, 0.86, 1.0);
uniform float wave_scale = 0.08;
uniform float speed = 0.35;
// the painted surface: two copies drifting against each other, mixed in by brightness; fades with distance
uniform sampler2D surface : source_color, filter_linear_mipmap, repeat_enable, hint_default_black;
uniform float surface_tile = 14.0;    // metres per repeat
uniform float surface_amount = 0.9;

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
	vec3 base = mix(deep_color.rgb, crest_color.rgb, crest * 0.5);
	vec2 drift = vec2(TIME * speed * 0.06, TIME * speed * 0.035);
	vec2 bend = vec2(n1, n2) * 0.12;
	vec3 s1 = texture(surface, w / surface_tile + drift + bend).rgb;
	vec3 s2 = texture(surface, w.yx / (surface_tile * 1.7) - drift * 0.8 + bend.yx).rgb;
	vec3 painted = (s1 + s2) * 0.5;
	float near = 1.0 - smoothstep(110.0, 420.0, length(VERTEX));   // far out the repeats would show
	float l = dot(painted, vec3(0.3, 0.5, 0.2));
	ALBEDO = mix(base, base * (0.55 + l) + painted * 0.3, surface_amount * (0.35 + 0.65 * near));
	ALPHA = deep_color.a;
	ROUGHNESS = 0.12;
	METALLIC = 0.0;
	SPECULAR = 0.6;
	NORMAL_MAP = normalize(vec3(n1 - 0.5, n2 - 0.5, 1.6)) * 0.5 + 0.5;
}
