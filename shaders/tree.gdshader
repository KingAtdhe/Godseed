shader_type spatial;
// Trees, bushes and ground cover of the painted kit (tools/world/make_kit.py), drawn as MultiMeshes. One leaf atlas
// (T_Foliage). A leaf cloud is a card that turns to the camera: UV2 holds its corner in metres, (0, 0) = a fixed point
// (trunks, boughs, grass). Mesh colour = painted shade, instance colour = the leaves' tint, INSTANCE_CUSTOM.r = snow
// on the tops, .g = the tree's own beat in the wind.
render_mode cull_disabled, specular_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float sway = 0.05;
uniform float snow_line = 0.35;
uniform float up_light = 0.35;     // turns the normals toward the sky: soft, painted light

varying float snow;
varying vec3 tint;
varying float leafy;

void vertex() {
	vec3 wp = MODEL_MATRIX[3].xyz;
	vec3 n = NORMAL;
	leafy = 1.0;
	if (dot(UV2, UV2) > 1e-6) {
		mat3 mv = mat3(MODELVIEW_MATRIX);
		vec3 off = (UV2.x * vec3(mv[0].x, mv[1].x, mv[2].x) + UV2.y * vec3(mv[0].y, mv[1].y, mv[2].y)) / length(mv[1]);
		VERTEX += off;
		n = normalize(n + off * 0.55 / max(length(UV2), 0.1));
	}
	NORMAL = normalize(mix(n, vec3(0.0, 1.0, 0.0), up_light));
	float h = max(VERTEX.y - 0.5, 0.0);
	float t = TIME * 1.15 + wp.x * 0.19 + wp.z * 0.15 + INSTANCE_CUSTOM.g * 2.0;
	float gust = 0.6 + 0.4 * sin(TIME * 0.4 + wp.x * 0.05);
	VERTEX.x += (sin(t) * h * h * 0.10 + sin(t * 2.7 + VERTEX.z * 3.0) * h * 0.10) * sway * gust;
	VERTEX.z += cos(t * 0.8) * sway * h * h * 0.07;
	snow = INSTANCE_CUSTOM.r;
	tint = COLOR.rgb;
	if (UV.y > 0.75 && UV.x > 0.5) { leafy = 0.0; }   // bark
}

void fragment() {
	vec4 t = texture(albedo_tex, UV);
	// far mips lose their alpha: give it back, or the woods thin out with distance
	vec2 q = fwidth(UV) * 1024.0;
	float a = t.a * (1.0 + clamp(log2(max(q.x, q.y)), 0.0, 5.0) * 0.28);
	ALPHA = a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	vec3 c = t.rgb * tint * mix(1.0, 1.0, leafy);
	vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float lum = dot(t.rgb, vec3(0.3, 0.6, 0.1));
	float s = snow * smoothstep(snow_line, snow_line + 0.35, wn.y * 0.6 + lum * 0.9);
	ALBEDO = mix(c, vec3(0.80, 0.86, 0.94), s);
	ROUGHNESS = 0.9;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	// leaves let some sun through
	BACKLIGHT = c * 0.35 * leafy;
}
