shader_type spatial;
// Hollow crystal growths (MapProps._crystals): vertex colour r = 0 at the root .. 1 at the tip, UV.x = across the facet (0 and 1
// are its edges). Dark smoky glass with a light burning inside: a core that shifts against the surface as the camera moves,
// flaws that hang in the glass, worn bright edges, sky on the facets that face it. No texture reads.
uniform vec3 tint : source_color = vec3(0.24, 0.66, 0.86);
uniform vec3 deep : source_color = vec3(0.035, 0.085, 0.17);
uniform float inner_light = 1.0;
varying vec3 opos;
varying vec3 view_o;
varying float seed;

void vertex() {
	opos = VERTEX;
	view_o = VERTEX - (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	seed = fract(MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.73);
}

void fragment() {
	float up = COLOR.r;
	vec3 v = normalize(view_o);
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 3.0);
	float across = abs(UV.x * 2.0 - 1.0);
	// two depths of the glass, seen past the surface
	vec3 q1 = opos + v * 0.07;
	vec3 q2 = opos + v * 0.17;
	float flaw = sin(dot(q1, vec3(31.0, 9.0, 23.0)) + seed * 6.0) * sin(dot(q1, vec3(-17.0, 21.0, 29.0)) + 1.7);
	float veil = sin(dot(q2, vec3(13.0, 7.0, -19.0)) + seed * 9.0 + sin(q2.y * 17.0) * 1.3);
	flaw = smoothstep(0.55, 0.95, flaw);
	veil = smoothstep(0.15, 1.0, veil);
	float core = (1.0 - across * 0.75) * ndv * smoothstep(-0.05, 0.35, up) * (1.0 - 0.45 * smoothstep(0.55, 1.0, up));
	float breath = 0.86 + 0.14 * sin(TIME * 1.1 + seed * 20.0);
	float edge = smoothstep(1.0 - 0.10 - fwidth(UV.x) * 1.5, 1.0, across);
	vec3 glass = mix(deep, tint * 0.42, smoothstep(0.1, 1.0, up) * 0.8);
	ALBEDO = mix(glass, vec3(0.70, 0.88, 0.95), edge * (0.25 + 0.55 * up));
	ROUGHNESS = 0.16;
	SPECULAR = 0.8;
	vec3 e = tint * (core * core * 1.25 + veil * 0.32 * ndv + flaw * 0.55) * (0.25 + 0.9 * up);
	e += mix(tint, vec3(0.8, 0.95, 1.0), 0.45) * (edge * 0.30 * up + fres * 0.40);
	EMISSION = e * inner_light * breath * smoothstep(-0.02, 0.22, up);
}
