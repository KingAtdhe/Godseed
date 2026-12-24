shader_type spatial;
// Smoke, dust, flames and foam as particles (FxLayer): a painted sprite that does not just fade but is eaten away from its thin
// parts inward (erosion against the field mask), so a puff ends in wisps. INSTANCE_CUSTOM = angle, age 0..1 (ParticleProcessMaterial).
// lit: smoke has a light upper left and a dark lower right side, and glows from below where it is young (heat).
// GroundMat's trick again: FxLayer writes ADD in for the variant that adds its light.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never;

uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D mask : filter_linear_mipmap, repeat_enable;
uniform float lit = 0.0;
uniform float erode = 1.0;
uniform float boost = 1.0;
uniform vec3 heat : source_color = vec3(0.0);
varying flat vec2 seedy;
varying flat float age;

void vertex() {
	float c = cos(INSTANCE_CUSTOM.x), s = sin(INSTANCE_CUSTOM.x);
	mat4 w = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	w = w * mat4(vec4(c, -s, 0.0, 0.0), vec4(s, c, 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	float k = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * w * mat4(vec4(k, 0.0, 0.0, 0.0), vec4(0.0, k, 0.0, 0.0), vec4(0.0, 0.0, k, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	age = INSTANCE_CUSTOM.y;
	seedy = vec2(float(INSTANCE_ID) * 0.137, float(INSTANCE_ID) * 0.311);
}

void fragment() {
	vec2 uv = UV;
	if (fract(seedy.x * 3.65) > 0.5) { uv.x = 1.0 - uv.x; }      // no two alike: mirrored, and drawn out of shape as they rise
	uv.x += (texture(mask, vec2(UV.x * 0.25, UV.y * 0.45 + age * 0.55) + seedy).a - 0.5) * 0.34 * (1.0 - UV.y);
	vec4 t = texture(tex, clamp(uv, 0.0, 1.0));
	float n = texture(mask, UV * 0.33 + seedy + vec2(0.0, age * 0.10)).g * 0.6 + texture(mask, UV * 0.8 - seedy).b * 0.4;
	float d = t.a * (0.55 + 0.9 * n);
	float cut = erode * age * 0.92;
	float a = smoothstep(cut, cut + 0.20 + 0.25 * (1.0 - age), d);
	vec3 c = pow(COLOR.rgb, vec3(2.2));      // (the ramps are written in display colours)
	float shape = dot(t.rgb, vec3(0.333)) * 0.7 + n * 0.5;
	c *= mix(1.0, (0.45 + 0.75 * shape) * (1.12 - 0.42 * (UV.x * 0.45 + UV.y * 0.55)), lit);
	c += heat * lit * (1.0 - smoothstep(0.0, 0.30, age)) * 0.45 * shape * smoothstep(0.35, 1.0, UV.y);
	ALBEDO = c * boost;
	ALPHA = a * COLOR.a;
}
