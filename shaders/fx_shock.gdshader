shader_type spatial;
// The ground under a blow of power (FxLayer.shock): one quad, one draw. A wave races outward with a torn hot front, behind it the
// ground glows and cools from the rim in, cracked by the field mask. age 0..1 is an instance uniform.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;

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
	vec4 m2 = texture(mask, wp / 2.1 + 0.3);
	float front = 1.0 - pow(1.0 - min(age * 2.0, 1.0), 2.6);
	float e = r - front * 0.90 + (m.g - 0.5) * 0.05 + (m2.b - 0.5) * 0.03;
	float cool = 1.0 - smoothstep(0.18, 0.62, age);
	float line = smoothstep(0.015, 0.0, e) * smoothstep(-0.040, -0.004, e) * cool;                    // the front, thin and hot
	float trail = smoothstep(0.0, -0.02, e) * smoothstep(-0.34, -0.03, e) * (0.35 + 0.8 * m2.r) * cool;     // streaming off it inward
	float ahead = smoothstep(0.12, 0.0, e) * step(0.0, e) * cool * 0.35;                               // the light it throws before it
	float inside = smoothstep(0.02, -0.20, e) * smoothstep(1.0, 0.55, r);
	float vein = 1.0 - smoothstep(0.0, 0.030 + 0.045 * (1.0 - age), abs(m.r - 0.5) + abs(m2.g - 0.5) * 0.10);
	float glow = inside * (0.30 * pow(1.0 - age, 2.0) + cracks * vein * pow(1.0 - age, 1.1));
	float white = clamp(line * 0.34 * (1.0 - smoothstep(0.0, 0.3, age)) + cracks * vein * inside * pow(1.0 - age, 3.0) * 0.6, 0.0, 1.0);
	ALBEDO = mix(colour.rgb * 1.5, vec3(1.7, 1.55, 1.25), white);
	ALPHA = clamp(line + trail * 0.55 + ahead + glow, 0.0, 1.0) * colour.a * smoothstep(1.0, 0.93, r);
}
