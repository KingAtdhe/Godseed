shader_type spatial;
// Crags, cliffs and boulders of the painted kit: flat cut facets, the island's own rock tile laid on from three sides,
// mesh colour = painted shade (dark foot, bright top), instance colour = the rock of the land it stands in,
// mesh alpha = height within the rock, INSTANCE_CUSTOM = snow (how far down it comes), turf on whatever faces up, and that turf's kind (.b steppe, .a forest).
uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool high_quality = true;
uniform float tile = 6.0;
uniform vec3 turf : source_color = vec3(0.6343, 0.68, 0.4366);
uniform vec3 turf_dry : source_color = vec3(0.8095, 0.7484, 0.5657);
uniform vec3 turf_dark : source_color = vec3(0.5657, 0.6097, 0.4366);
varying vec3 v_pos;
varying vec3 v_nrm;
varying vec4 v_top;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_top = INSTANCE_CUSTOM;
}

void fragment() {
	vec3 b = abs(v_nrm);
	vec2 uv = b.y > max(b.x, b.z) ? v_pos.xz : (b.x > b.z ? v_pos.zy : v_pos.xy) * vec2(1.1, 0.88);   // cliffs: cracks run down them
	vec4 a = texture(albedo_arr, vec3(uv / tile, 6.0));
	if (high_quality) {   // a finer grain up close
		vec4 f = texture(albedo_arr, vec3(uv.yx / (tile * 0.29), 6.0));
		a.rgb *= mix(1.0, 0.55 + f.a * 0.95, 0.6 * (1.0 - smoothstep(30.0, 75.0, length(VERTEX))));
	}
	// strata: thin level bands, stronger on steep faces
	float band = 0.5 + 0.5 * sin(v_pos.y * 5.2 + sin(v_pos.x * 0.7) + sin(v_pos.z * 0.6));
	vec3 c = mix(vec3(dot(a.rgb, vec3(0.33))), a.rgb, 0.7) * COLOR.rgb * mix(1.0, 0.82 + 0.3 * band, 1.0 - b.y);
	c = mix(c, c * vec3(1.14, 1.03, 0.86), smoothstep(0.2, 0.9, v_nrm.y));
	// turf laid over the top, its edge broken by the stones
	vec4 gr = texture(albedo_arr, vec3(v_pos.xz / 5.2, 0.0));
	float g = v_top.g * smoothstep(0.74, 0.88, v_nrm.y - (a.a - 0.5) * 0.5 + (gr.a - 0.5) * 0.3);
	vec3 tu = mix(mix(turf, turf_dry, v_top.b), turf_dark, v_top.a);
	c = mix(c, tu * (0.35 + gr.a * 0.70), g);
	// snow: from the top down to where the land is cold enough, thin on what is steep
	float s = smoothstep(0.0, 0.25, COLOR.a + v_top.r * 1.35 - 1.10 + (a.a - 0.5) * 0.3) * smoothstep(0.34, 0.60, v_nrm.y + (a.a - 0.5) * 0.45) * step(0.01, v_top.r);
	ALBEDO = mix(c, vec3(0.66, 0.72, 0.82) * (0.80 + 0.35 * a.a), s);
	// snow lies soft over the cuts
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, s * 0.45));
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
}
