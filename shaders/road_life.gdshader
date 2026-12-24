shader_type spatial;
render_mode skip_vertex_transform;
// Carts, herds and folk on the roads, any number in one draw and no script: `ways` holds each road as 64 even points (one row a
// road: x, height, z, length). INSTANCE_CUSTOM = (row, start 0..1, metres a second, metres beside the middle). They go to the end
// of the road and back. UV2.y of the mesh = legs and arms that swing (folk). Colour 1,1,1 takes the instance's cloth colour.
uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D ways : filter_linear, repeat_disable;
uniform float rows = 1.0;
uniform float stride = 2.2;      // steps a metre
uniform float hide_from = 90.0;
uniform float hide_to = 110.0;
varying flat float slice;
varying vec3 tint;

void vertex() {
	slice = floor(UV2.x + 0.5);
	float v = (INSTANCE_CUSTOM.r + 0.5) / rows;
	float len = max(textureLod(ways, vec2(0.5 / 64.0, v), 0.0).a, 1.0);
	float size = length(MODEL_MATRIX[0].xyz);
	float run = INSTANCE_CUSTOM.g * 2.0 + TIME * INSTANCE_CUSTOM.b / len;
	float lap = fract(run * 0.5) * 2.0;
	float back = step(1.0, lap);
	float u = mix(lap, 2.0 - lap, back);
	float e = 0.5 / 64.0;
	vec3 p = textureLod(ways, vec2(mix(e, 1.0 - e, u), v), 0.0).xyz;
	vec3 q0 = textureLod(ways, vec2(mix(e, 1.0 - e, clamp(u - 0.02, 0.0, 1.0)), v), 0.0).xyz;
	vec3 q1 = textureLod(ways, vec2(mix(e, 1.0 - e, clamp(u + 0.02, 0.0, 1.0)), v), 0.0).xyz;
	vec2 d = normalize(q1.xz - q0.xz + vec2(1e-5, 0.0)) * mix(1.0, -1.0, back);
	vec2 s = vec2(-d.y, d.x);
	vec3 o = VERTEX * size;
	float step_ph = u * len * stride * 3.14159;
	float swing = UV2.y * sin(step_ph);
	float pivot = UV2.y > 0.31 || UV2.y < -0.31 ? 0.92 : 1.32;    // hip or shoulder
	o.z += swing * (pivot * size - o.y);
	o.y += abs(sin(step_ph)) * 0.03 * size * step(0.1, stride);
	vec3 at = vec3(p.x, p.y, p.z) + vec3(s.x, 0.0, s.y) * INSTANCE_CUSTOM.a;
	vec3 w = at + vec3(s.x, 0.0, s.y) * -o.x + vec3(d.x, 0.0, d.y) * o.z + vec3(0.0, o.y, 0.0);
	float gone = smoothstep(hide_from, hide_to, distance(at, CAMERA_POSITION_WORLD));
	w = mix(w, at, gone);
	vec3 n = vec3(s.x, 0.0, s.y) * -NORMAL.x + vec3(d.x, 0.0, d.y) * NORMAL.z + vec3(0.0, NORMAL.y, 0.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	tint = COLOR.rgb;
}

void fragment() {
	ALBEDO = texture(albedo_arr, vec3(UV, slice)).rgb * tint;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
