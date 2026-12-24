shader_type spatial;
// The ground under a blow of power (FxLayer.shock): one quad, one draw. A wave races outward with a torn hot front, behind it the
// ground glows and cools from the rim in, cracked by the field mask. age 0..1 is an instance uniform.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;

uniform sampler2D mask : filter_linear_mipmap, repeat_enable;
uniform float cracks = 1.0;
instance uniform vec4 colour : source_color = vec4(1.0, 0.4, 0.1, 1.0);
instance uniform float age = 0.0;
varying vec2 wp;

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	vec4 m = texture(mask, wp / 5.5);
	float front = 1.0 - pow(1.0 - min(age * 2.2, 1.0), 3.0);
	float e = r - front * 0.92 + (m.g - 0.5) * 0.10;
	float wave = smoothstep(0.045, 0.0, e) * smoothstep(-0.20, -0.02, e) * (1.0 - smoothstep(0.25, 0.75, age));
	float inside = smoothstep(0.02, -0.25, e);
	float vein = 1.0 - smoothstep(0.0, 0.035 + 0.05 * (1.0 - age), abs(m.r - 0.5));
	float bed = inside * (1.0 - r) * (0.30 * pow(1.0 - age, 2.0) + cracks * vein * 1.7 * pow(1.0 - age, 1.2));
	vec3 hot = mix(colour.rgb, vec3(1.0, 0.95, 0.8), 0.55 * wave);
	ALBEDO = hot * (wave * 1.9 + bed);
	ALPHA = clamp((wave + bed) * colour.a * smoothstep(1.0, 0.9, r), 0.0, 1.0);
}
