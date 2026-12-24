shader_type spatial;
// Ground cover (grass, reeds, ferns, flowers, crops, lilies): cards of the leaf atlas, lit as if flat ground, so a tuft
// is never black on its shady side. Instance colour = the ground's own colour under it (tools/world/paint_world.py),
// INSTANCE_CUSTOM.r = the shade it stands in, .b = its cell of the atlas (0 = the mesh has its own UVs). The foot melts into the ground, the tips catch the light and the wind.
render_mode cull_disabled, shadows_disabled, specular_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float sway = 0.09;
uniform float fade_from = 60.0;
uniform float fade_to = 78.0;
varying vec3 tint;

void vertex() {
	vec3 wp = MODEL_MATRIX[3].xyz;
	float t = TIME * 1.6 + wp.x * 0.33 + wp.z * 0.25;
	float gust = 0.35 + 0.65 * smoothstep(-0.2, 1.0, sin(TIME * 0.55 + wp.x * 0.07 + wp.z * 0.045));
	
	VERTEX.x += (0.35 + sin(t)) * sway * max(VERTEX.y, 0.0) * gust;
	// sinks into the ground with distance instead of popping
	float d = distance(wp, CAMERA_POSITION_WORLD);
	float cell = floor(INSTANCE_CUSTOM.b + 0.5);
	float far_k = cell > 0.0 ? 1.0 : 2.1;   // crops stand on much farther out than grass; past them the field is painted
	VERTEX *= 1.0 - smoothstep(fade_from * far_k, fade_to * far_k, d);
	if (cell > 0.0) {
		// the card faces the camera, leaning back a little: painted clumps from every side
		vec3 rt = normalize((INV_VIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
		vec3 up = normalize(mix(vec3(0.0, 1.0, 0.0), (INV_VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.75));
		vec3 o = rt * UV2.x * length(MODEL_MATRIX[0].xyz) + up * UV2.y * length(MODEL_MATRIX[1].xyz);
		mat3 mm = mat3(MODEL_MATRIX);
		VERTEX += vec3(dot(mm[0], o) / dot(mm[0], mm[0]), dot(mm[1], o) / dot(mm[1], mm[1]), dot(mm[2], o) / dot(mm[2], mm[2]));
		UV = (vec2(mod(cell, 4.0), floor(cell * 0.25)) + 0.01 + UV * 0.98) * 0.25;
	}
	NORMAL = vec3(0.0, 1.0, 0.0);
	tint = COLOR.rgb * mix(0.72, 1.0, INSTANCE_CUSTOM.r > 0.0 ? INSTANCE_CUSTOM.r : 1.0);
}

void fragment() {
	vec4 t = texture(albedo_tex, UV);
	vec2 q = fwidth(UV) * 1024.0;
	ALPHA = t.a * (1.0 + clamp(log2(max(q.x, q.y)), 0.0, 5.0) * 0.30);
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ALBEDO = t.rgb * tint;
	ROUGHNESS = 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
