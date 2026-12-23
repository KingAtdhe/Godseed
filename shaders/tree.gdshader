shader_type spatial;
// World-map trees (MultiMesh). Instance colour tints the leaves per biome, INSTANCE_CUSTOM.r adds snow on
// up-facing surfaces, and the crowns sway a little in the wind.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap;
uniform float sway = 0.05;
uniform float normal_depth = 0.5;   // the low tree meshes are far from the generator mesh: keep the baked normals soft
uniform float calm = 0.0;   // the oak's painted leaves are a neon yellow-green: takes them down to a summer green

uniform float top_y = 1000.0;   // the mesh's height: its tip's normals point sideways, so snow left it bare green

varying float snow;
varying float tip;

void vertex() {
	float h = max(VERTEX.y - 0.9, 0.0);
	vec3 wp = MODEL_MATRIX[3].xyz;
	float t = TIME * 1.2 + wp.x * 0.21 + wp.z * 0.17;
	VERTEX.x += sin(t) * sway * h * h * 0.12;
	VERTEX.z += cos(t * 0.8) * sway * h * h * 0.08;
	snow = INSTANCE_CUSTOM.r;
	tip = smoothstep(0.78, 0.9, VERTEX.y / top_y);
}

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	float leaf = calm * smoothstep(0.02, 0.2, c.g - c.b);
	c = mix(c, mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, 0.72) * vec3(0.74, 0.84, 0.62), leaf) * COLOR.rgb;
	vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float s = snow * max(smoothstep(0.15, 0.7, wn.y), tip);
	ALBEDO = mix(c, vec3(0.88, 0.92, 0.95), s);
	vec3 orm = texture(orm_tex, UV).rgb;
	AO = mix(1.0, orm.r, 0.6);
	AO_LIGHT_AFFECT = 0.3;
	ROUGHNESS = mix(orm.g, 0.75, s);
	METALLIC = 0.0;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
}
