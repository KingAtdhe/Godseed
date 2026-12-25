shader_type spatial;
// Stones of the battlefield (BattleGround): cut facets with the land's rock painted on from two sides, what lies on
// their tops (moss, snow, ash, dust) and a dark, earth-stained foot. COLOR = the stone's own tone.
render_mode cull_back;

uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 cover : source_color = vec3(0.5271, 0.618, 0.3811);
uniform float cover_amount = 0.5;
uniform float tile = 2.6;
uniform vec4 glow : source_color = vec4(0.0);      // light from the lava at its foot (a = how high, metres)
uniform vec3 soil : source_color = vec3(0.4366, 0.3811, 0.3133);

varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(wn);
	vec3 side = texture(tex, (abs(n.x) > abs(n.z) ? wp.zy : wp.xy) / tile).rgb;
	vec3 top = texture(tex, wp.xz / tile).rgb;
	vec3 c = mix(side, top, smoothstep(0.45, 0.75, abs(n.y))) * tint * COLOR.rgb;
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	float cov = smoothstep(0.55, 0.85, n.y + (l - 0.3) * 0.5) * cover_amount;
	c = mix(c, cover * (0.7 + l), cov);
	float foot = smoothstep(0.0, 0.45, wp.y);
	c *= mix(vec3(0.5) + soil, vec3(1.0), foot);
	ALBEDO = c * (0.85 + 0.3 * n.y);
	EMISSION = c * glow.rgb * smoothstep(glow.a, 0.0, wp.y) * (1.0 - 0.6 * n.y) * step(0.01, glow.a);
	ROUGHNESS = 0.92;
	SPECULAR = 0.3;
}
