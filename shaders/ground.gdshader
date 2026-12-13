shader_type spatial;
// Flat ground for battles, the city and its plots: three art/textures tiles blended by a large seamless noise
// mask, so the ground no longer reads as one repeating wallpaper.
//   layer A = the main ground, B and C = patches (dry grass, worn dirt, packed snow, rock poking through...)
// Each layer has its own repeat and turn, so their grids never line up; A also gets a second, wide (~26 m),
// turned sample that only changes its brightness, which hides A's own repeat. Large soft colour variation on top.
// Edges between layers follow the textures' own light and dark (height blend), so they look painted, not smeared.
// Cost: 4 albedo + 3 normal + 1 noise sample, no loops. Low quality (`#define LOW`, see Look.ground_material)
// drops the normal maps and the wide sample: 4 samples.
render_mode cull_back;
//LOW_FLAG

uniform sampler2D tex_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_b : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
#ifndef LOW
uniform sampler2D nrm_a : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_b : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_c : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
#endif
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;   // T_GroundNoise: R mask B, G mask C, B/A macro

uniform vec3 tint_a : source_color = vec3(1.0);
uniform vec3 tint_b : source_color = vec3(1.0);
uniform vec3 tint_c : source_color = vec3(1.0);
uniform vec3 tile = vec3(10.0, 23.0, 16.0);        // metres per repeat of A, B, C
uniform float wide_tile = 26.0;                     // A's brightness-only second sample
uniform float wide_amount = 0.35;
uniform float mask_tile = 110.0;                    // metres per repeat of the noise mask
uniform vec2 cover = vec2(0.32, 0.22);             // how much of the ground B and C take (0..1)
uniform float edge = 0.08;                          // softness of the layer edges
uniform float macro_amount = 0.16;                  // large light/dark patches
uniform vec3 macro_tint : source_color = vec3(1.0, 0.95, 0.85);  // the colour the warm patches lean to
uniform float macro_hue = 0.35;
uniform float normal_depth = 0.9;
uniform float roughness = 0.93;
uniform float hot_cool = 0.0;      // > 0: cools painted lava cracks in A and B (ember), C keeps them hot
uniform float hot_emit = 0.0;      // glow of C's cracks
uniform vec2 origin = vec2(0.0);   // shifts the pattern (e.g. per plot)

varying vec3 v_pos;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);  // Godot's own plane frame: image up = -Z
}

vec2 rot(vec2 p, float a) {
	float c = cos(a), s = sin(a);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

float lum(vec3 c) { return dot(c, vec3(0.3, 0.59, 0.11)); }

float hot(vec3 c) { return smoothstep(0.07, 0.36, c.r - c.b); }

void fragment() {
	vec2 p = v_pos.xz + origin;
	// three turns, so the three grids never align
	const float RA = 0.0;
	const float RB = 0.9;
	const float RC = 2.1;
	vec2 ua = p / tile.x;
	vec2 ub = rot(p, RB) / tile.y;
	vec2 uc = rot(p, RC) / tile.z;
	vec3 a = texture(tex_a, ua).rgb;
	vec3 b = texture(tex_b, ub).rgb;
	vec3 c = texture(tex_c, uc).rgb;
	vec4 nz = texture(noise, p / mask_tile);
#ifndef LOW
	// A's own repeat: brightness from a wide, turned sample of itself
	vec3 aw = texture(tex_a, rot(p, 0.6) / wide_tile).rgb;
	a *= mix(1.0, clamp(lum(aw) / max(lum(a) * 0.5 + 0.25, 0.05), 0.6, 1.5), wide_amount);
#endif
	if (hot_cool > 0.0) {
		// cooled cracks: dark cinder instead of glowing orange
		a = mix(a, vec3(0.11, 0.085, 0.08), hot(a) * hot_cool);
		b = mix(b, vec3(0.13, 0.11, 0.1), hot(b) * hot_cool);
	}
	float hc = hot(c);
	a *= tint_a;
	b *= tint_b;
	c *= tint_c;
	// height blend: the brighter (higher) parts of a patch layer win first at its edges
	float wb = smoothstep(1.0 - cover.x - edge, 1.0 - cover.x + edge, nz.r + (lum(b) - 0.45) * 0.35);
	float wc = smoothstep(1.0 - cover.y - edge, 1.0 - cover.y + edge, nz.g + (lum(c) - 0.45) * 0.35);
	vec3 alb = mix(mix(a, b, wb), c, wc);
	// macro: large light/dark patches and a slight warm/cool lean
	alb *= 1.0 + (nz.b - 0.5) * 2.0 * macro_amount;
	alb = mix(alb, alb * macro_tint, (nz.a - 0.3) * macro_hue);
	ALBEDO = alb;
	ROUGHNESS = roughness;
#ifndef LOW
	// normals: each layer's xy turned back into world space before mixing
	vec3 na = texture(nrm_a, ua).rgb * 2.0 - 1.0;
	vec3 nb = texture(nrm_b, ub).rgb * 2.0 - 1.0;
	vec3 nc = texture(nrm_c, uc).rgb * 2.0 - 1.0;
	nb.xy = rot(nb.xy, RB);  // the image frame flips Z, so the turn back is +angle
	nc.xy = rot(nc.xy, RC);
	vec3 n = mix(mix(na, nb, wb), nc, wc);
	NORMAL_MAP = n * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = normal_depth;
#endif
	if (hot_emit > 0.0) {
		float flick = 0.85 + 0.15 * sin(TIME * 2.1 + p.x * 0.6 + p.y * 0.3);
		EMISSION = c * hc * wc * hot_emit * flick;
	}
}
