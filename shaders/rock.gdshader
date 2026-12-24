shader_type spatial;
// Crags, cliffs and boulders of the painted kit: flat cut facets, the island's own rock tile laid on from three sides,
// mesh colour = painted shade (dark foot, bright top), instance colour = the rock of the land it stands in,
// INSTANCE_CUSTOM.r = snow, .g = turf on whatever faces up.
uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile = 4.2;
uniform vec3 turf : source_color = vec3(0.42, 0.47, 0.20);
varying vec3 v_pos;
varying vec3 v_nrm;
varying vec2 v_top;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_top = INSTANCE_CUSTOM.rg;
}

void fragment() {
	vec3 b = abs(v_nrm);
	vec2 uv = b.y > max(b.x, b.z) ? v_pos.xz : (b.x > b.z ? v_pos.zy : v_pos.xy);
	vec4 a = texture(albedo_arr, vec3(uv / tile, 6.0));
	// strata: thin level bands, stronger on steep faces
	float band = 0.5 + 0.5 * sin(v_pos.y * 5.2 + sin(v_pos.x * 0.7) + sin(v_pos.z * 0.6));
	vec3 c = mix(vec3(dot(a.rgb, vec3(0.33))), a.rgb, 0.7) * COLOR.rgb * mix(1.0, 0.82 + 0.3 * band, 1.0 - b.y);
	c = mix(c, c * vec3(1.14, 1.03, 0.86), smoothstep(0.2, 0.9, v_nrm.y));
	float g = v_top.g * smoothstep(0.62, 0.86, v_nrm.y + (a.a - 0.5) * 0.35);
	c = mix(c, turf * (0.55 + a.a * 0.7), g);
	float s = v_top.r * smoothstep(0.30, 0.62, v_nrm.y + (a.a - 0.5) * 0.3);
	ALBEDO = mix(c, vec3(0.80, 0.86, 0.94), s);
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
}
