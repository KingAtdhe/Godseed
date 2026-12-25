shader_type spatial;
// Lava in the Ember channels: bright flowing cracks over a dark crust, emissive.
render_mode unshaded, cull_disabled;

uniform vec3 hot : source_color = vec3(1.0, 0.8095, 0.3811);
uniform vec3 warm : source_color = vec3(0.9777, 0.5064, 0.1517);
uniform vec3 crust : source_color = vec3(0.5371, 0.2478, 0.1517);
uniform float energy = 1.15;  // was 1.5: with glow on it clipped to flat orange

uniform sampler2D surface : source_color, filter_linear_mipmap, repeat_enable, hint_default_black;
uniform float surface_tile = 9.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec2 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xz;
	float t = TIME * 0.12;
	float n = noise(w * 0.35 + vec2(t, t * 0.7)) * 0.6 + noise(w * 0.9 - vec2(t * 1.3, -t)) * 0.4;
	float cracks = smoothstep(0.42, 0.8, n);
	vec3 c = mix(crust, warm, cracks);
	c = mix(c, hot, smoothstep(0.7, 0.95, n));
	// painted crust plates drifting on the flow; the cracks between them pulse
	vec3 p = texture(surface, w / surface_tile + vec2(t * 0.25, t * 0.15) + vec2(n) * 0.08).rgb;
	float heat = smoothstep(0.25, 0.8, p.r);
	c = mix(p * mix(0.8, 1.35, n), c, 0.25) + hot * heat * (0.15 + 0.2 * n);
	ALBEDO = c * energy;
}
