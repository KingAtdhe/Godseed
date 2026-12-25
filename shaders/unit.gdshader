shader_type spatial;
// Every fighting body: troops, champions, gods, the Hollow, engines and their weapons (Look.unit makes the materials).
// One lit pass with what the Mobile renderer does not give a StandardMaterial3D:
//   steel     mirrors a painted sky, horizon and earth (no reflection probe: three colours by the mirrored direction),
//             so plates flash and roll as they turn; leather and cloth stay matt, cloth with a soft sheen at its edge
//   light     a wrapped key light with a clear terminator, so a man 90 pixels tall has a light and a dark side
//   contact   the lowest half metre sinks into shade: feet stand on the ground
//   cloth     the red cloth of the painted troops takes the colour of its side (instance uniform `cloth`)
//   men       every man of a unit a little different in tone (`vary`), a hit brightens him from the rim (`flash`)
// Low quality (LOW): no normal map, no mirror, no rim. Look.unit makes both variants and the two-sided one from this text.
render_mode cull_back;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D emission_tex : source_color, hint_default_black, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo_col : source_color = vec4(1.0);
uniform vec3 emission_col : source_color = vec3(1.0);
uniform float emission_energy = 0.0;
uniform float metal_scale = 1.0;      // some Tripo maps call leather metal
uniform float rough_add = 0.0;
uniform float pulse = 0.0;            // the Hollow's light breathes
uniform float rim_amount = 1.0;
uniform vec3 rim_col : source_color = vec3(1.0, 0.9547, 0.8756);

uniform float fill = 0.12;            // light that comes from where you look: the sun stands behind the enemy, faces would drown in shade
uniform vec3 fill_col : source_color = vec3(1.0, 0.9686, 0.9261);

// the painted world steel mirrors (Look.unit_air sets them for a cave or a night)
uniform vec3 gs_sky : source_color = vec3(0.68, 0.7736, 0.9063);
uniform vec3 gs_horizon : source_color = vec3(1.0, 0.9777, 0.9261);
uniform vec3 gs_earth : source_color = vec3(0.4366, 0.3959, 0.3492);

instance uniform vec4 cloth : source_color = vec4(0.7, 0.1, 0.08, 0.0);   // a = how much of it
instance uniform vec4 vary = vec4(0.0);     // tone, warmth, saturation, phase
instance uniform float flash = 0.0;
instance uniform float foot = 0.0;          // world height of the ground it stands on (a wall, a map's hill)

varying vec3 wpos;
varying float metal;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

#ifdef SKIN
// An alternate look (Skins): the domain's own hue turned to another; skin and leather and stone keep theirs.
uniform vec4 skin_hue = vec4(0.0);     // from, half its width, to, how much of the spread stays
uniform vec4 skin_tone = vec4(1.0, 1.0, 1.0, 0.0);    // saturation, value, the least saturation that counts, on
vec3 skin_shift(vec3 c) {
	float mx = max(c.r, max(c.g, c.b));
	float d = mx - min(c.r, min(c.g, c.b));
	float e = 0.000001;
	float h = mx == c.r ? mod((c.g - c.b) / (d + e), 6.0) : (mx == c.g ? (c.b - c.r) / (d + e) + 2.0 : (c.r - c.g) / (d + e) + 4.0);
	h /= 6.0;
	float s = d / (mx + e);
	float off = fract(h - skin_hue.x + 0.5) - 0.5;
	float m = (1.0 - smoothstep(skin_hue.y, skin_hue.y + 0.035, abs(off))) * smoothstep(skin_tone.z, skin_tone.z + 0.18, s);
	vec3 k = clamp(abs(fract(vec3(skin_hue.z + off * skin_hue.w) + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
	return mix(c, mx * skin_tone.y * mix(vec3(1.0), k, min(1.0, s * skin_tone.x)), m);
}
vec3 skin_linear(vec3 c) { return pow(skin_shift(pow(max(c, vec3(0.0)), vec3(0.4545))), vec3(2.2)); }
#endif

float luma(vec3 c) { return dot(c, vec3(0.3, 0.59, 0.11)); }

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb * albedo_col.rgb;
#ifdef SKIN
	c = skin_linear(c);
#endif
	vec3 orm = texture(orm_tex, UV).rgb;
	float ao = orm.r;
	metal = clamp(orm.b * metal_scale, 0.0, 1.0);
	float rough = clamp(orm.g + rough_add, 0.12, 1.0);

	// cloth: what is clearly red in the painting (skin, leather and a bay horse are orange, brass is yellow)
	float mx = max(c.g, c.b);
	float red = smoothstep(0.66, 0.84, (c.r - mx) / max(c.r, 0.02)) * smoothstep(0.02, 0.06, c.r);
	float fold = c.r;
	vec3 dyed = cloth.rgb * (0.18 + 1.9 * fold) + vec3(0.12) * smoothstep(0.45, 0.9, fold);
	c = mix(c, c * vec3(0.80, 0.52, 0.50), red);       // the painted red shouts, its lights are pink: down to a deep crimson
	c = mix(c, dyed, red * cloth.a);
	// each man his own tone
	c *= 1.0 + vary.x * 0.13;
	c *= mix(vec3(1.0), vec3(1.03, 1.0, 0.96), vary.y);
	c = mix(vec3(luma(c)), c, 0.94 + vary.z * 0.06);

	float ground = smoothstep(-0.05, 0.75, wpos.y - foot);
	float shade = mix(0.42, 1.0, ground);
	AO = ao * shade;
	AO_LIGHT_AFFECT = 0.45;
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	METALLIC = 0.0;     // steel is mixed by hand below: with no reflections a metallic surface is just black

#ifndef DARK
	vec3 e = texture(emission_tex, UV).rgb * emission_col;
#ifdef SKIN
	e = skin_linear(min(e, vec3(1.0)));
#endif
	e *= emission_energy;
#else      // nothing on him glows: one picture less to read, four troops in five
	vec3 e = vec3(0.0);
#endif
	vec3 fill_dir = normalize(VIEW + vec3(-0.30, 0.42, 0.0));
#ifndef DARK
	e *= 1.0 + pulse * 0.35 * sin(TIME * 1.9 + vary.w * 6.28);
#endif
#ifndef LOW
	vec3 nm = texture(normal_tex, UV).rgb;
	NORMAL_MAP = nm;
	nm = nm * 2.0 - 1.0;
	nm.z = sqrt(max(0.0, 1.0 - dot(nm.xy, nm.xy)));
	vec3 n = normalize(TANGENT * nm.x + BINORMAL * nm.y + NORMAL * nm.z);
	float ndv = clamp(dot(n, VIEW), 0.0, 1.0);
	vec3 wn = (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz;
	// steel: sky above, a bright band at the horizon, dark earth below
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, n), 0.0)).xyz;
	float soft = 0.08 + rough * 0.5;
	vec3 env = mix(gs_earth, gs_horizon, smoothstep(-soft - 0.05, soft * 0.5, r.y));
	env = mix(env, gs_sky, smoothstep(0.1, 0.35 + soft, r.y));
	float fl = clamp(dot(n, fill_dir) * 0.75 + 0.25, 0.0, 1.0);
	e += c * fill_col * (fill * fl * fl * (1.0 - 0.6 * metal) * mix(0.55, 1.0, ao) * mix(0.35, 1.0, ground));
	float fres = pow(1.0 - ndv, 4.0);
	vec3 tone = c * (1.45 - 0.55 * smoothstep(0.25, 0.8, luma(c))) + 0.055;     // black steel still shows its form, a worn white edge does not shout
	vec3 steel = env * mix(tone, vec3(1.0), fres * 0.6);
	e += steel * metal * ao * shade * mix(1.0, 0.45, rough);
	// rim: strongest where the surface looks up or away, never at the feet
	float rim = pow(1.0 - ndv, 3.0) * smoothstep(-0.35, 0.6, wn.y) * ground * ao;
	e += rim_col * rim * rim_amount * (0.05 + 0.55 * mix(c, vec3(luma(c)), 0.35)) ;
	e += vec3(1.0, 0.86, 0.66) * flash * 0.6 * pow(1.0 - ndv, 4.0) + c * flash * 0.7;     // his own colours light up, his rim burns
#else
	e += c * (flash * 1.1 + metal * 0.35 + fill * 0.8 * clamp(dot(NORMAL, fill_dir), 0.0, 1.0) * ground);
#endif
	ALBEDO = c * (1.0 - 0.72 * metal);
	EMISSION = e;
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	float lit = smoothstep(-0.12, 0.62, nl);
	vec3 col = ATTENUATION * LIGHT_COLOR / PI;
	DIFFUSE_LIGHT += lit * col;
#ifndef LOW
	vec3 h = normalize(LIGHT + VIEW);
	float gloss = 1.0 - ROUGHNESS;
	float s = pow(clamp(dot(NORMAL, h), 0.0, 1.0), exp2(1.5 + gloss * 7.0)) * (0.04 + gloss * gloss * 1.5);
	SPECULAR_LIGHT += s * smoothstep(0.0, 0.2, nl) * col * mix(vec3(0.5), vec3(2.2), metal);
#endif
}
