shader_type spatial;
// Houses, halls, walls, fences, carts, stalls... of the painted kit (tools/world/make_kit.py, make_buildings.py), any number
// merged into one mesh: UV2.x = slice of T_PropArray (planks, stone, roof tiles, marble, gold...), colour = paint x baked
// light. Colour alpha is a code: 1 plain, .75 cloth in the owner's colour, .62 loose cloth, .5 warm glow, .3 cold glow, 0 lava.
uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_arr : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool high_quality = true;
uniform float window_glow = 1.7;
uniform vec3 house : source_color = vec3(0.8543, 0.3959, 0.3318);
uniform float spin = 0.0;   // turns round the local Z (a windmill's sails), radians a second
uniform float bob = 0.0;    // rocks on the water (boats)
uniform sampler2D land_shade : filter_linear_mipmap, repeat_disable, hint_default_white;   // T_IslandForm: the painted sun shadows (alpha)
uniform float shade_k = 0.0;        // 1 on the world map: they reach the buildings where the live shadows end
uniform float wind = 1.0;   // cloth; 0 with "reduce motion"
varying flat float slice;
varying flat float code;
varying float shade;

void vertex() {
	shade = 1.0;
	slice = floor(UV2.x + 0.5);
	code = COLOR.a;
	if (spin > 0.0) {
		float a = TIME * spin;
		mat2 r = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
		VERTEX.xy = r * VERTEX.xy;
		NORMAL.xy = r * NORMAL.xy;
	}
	if (bob > 0.0) {
		float b = TIME * 0.9 + MODEL_MATRIX[3].x;
		VERTEX.y += sin(b) * 0.07 + VERTEX.x * sin(b * 0.8) * 0.07 + VERTEX.z * cos(b * 0.7) * 0.03;
	}
	if (shade_k > 0.0) {
		vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float far_k = smoothstep(85.0, 125.0, distance(wp, CAMERA_POSITION_WORLD));
		shade = mix(1.0, textureLod(land_shade, wp.xz / 380.0 + 0.5, 1.0).a, far_k * 0.8 * (1.0 - smoothstep(2.6, 5.0, wp.y - NODE_POSITION_WORLD.y)));
	}
	if (code > 0.56 && code < 0.85) {
		float q = TIME * 2.6 + VERTEX.x * 2.1 + VERTEX.z * 1.7 - VERTEX.y * 1.3;
		VERTEX += NORMAL * sin(q) * 0.055 * wind;
	}
}

void fragment() {
	vec4 t = texture(albedo_arr, vec3(UV, slice));
	vec3 c = t.rgb * COLOR.rgb;
	float gold = max(step(17.5, slice) * step(slice, 18.5), step(26.5, slice) * smoothstep(0.35, 0.55, t.g));
	float iron = step(19.5, slice) * step(slice, 20.5);
	if (code > 0.70 && code < 0.85) { c = house * (0.35 + 1.05 * t.g) * dot(COLOR.rgb, vec3(0.34)); }
	ROUGHNESS = 0.88 - gold * 0.48 - iron * 0.35;
	METALLIC = gold * 0.45;
	SPECULAR = 0.25;
	if (high_quality) {
		vec3 n = normalize(NORMAL);
		// the tile's own relief; the frame comes from how the picture lies on the face. Past 90 m nobody sees it, and it is a third of what
		// this shader costs: left out there (hence textureGrad: a fetch behind a branch must bring its own slopes)
		vec3 dx = dFdx(VERTEX);
		vec3 dy = dFdy(VERTEX);
		vec2 ux = dFdx(UV);
		vec2 uy = dFdy(UV);
		float near = 1.0 - smoothstep(45.0, 90.0, -VERTEX.z);
		if (near > 0.0) {
			vec3 a = cross(dy, n);
			vec3 b = cross(n, dx);
			vec3 tg = a * ux.x + b * uy.x;
			vec3 bt = a * ux.y + b * uy.y;
			float k = inversesqrt(max(max(dot(tg, tg), dot(bt, bt)), 1e-12));
			vec2 m = (textureGrad(normal_arr, vec3(UV, slice), ux, uy).xy * 2.0 - 1.0) * near;
			n = normalize(n + (tg * m.x - bt * m.y) * k * 0.95);
			NORMAL = n;
		}
		// gold and iron mirror a bright sky and a dark ground
		vec3 r = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, n);
		float sky = smoothstep(-0.25, 0.85, r.y);
		c *= mix(1.0, mix(0.55, 1.65, sky), gold + iron * 0.7);
	}
	c *= mix(vec3(0.46, 0.52, 0.66), vec3(1.0), shade);
	ALBEDO = c;
	if (code < 0.15) {   // lava
		ALBEDO = vec3(0.0);
		EMISSION = vec3(0.95, 0.17, 0.015) * (0.45 + 1.3 * t.g) * (0.9 + 0.2 * sin(TIME * 1.7));
	} else if (code < 0.40) {   // cold light
		// glass with a light in it: a bright core facing you, flaws that slide under the surface, a pale rim
		vec2 q = UV * 2.6 + VIEW.xy * 0.45;
		float core = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		float flaw = smoothstep(0.35, 1.0, sin(q.x * 9.0 + sin(q.y * 7.0) * 1.6) * sin(q.y * 6.0 - q.x * 4.0));
		ALBEDO = c * 0.24;
		EMISSION = c * c * (0.10 + 0.36 * core * core + 0.62 * flaw + 0.10 * sin(TIME * 1.3 + UV.x) * wind) + (c * 0.5 + 0.25) * pow(1.0 - core, 3.0) * 0.55;
	} else if (code < 0.56) {   // fire, lamps, molten channels
		float hot = smoothstep(0.10, 0.45, t.r - t.b);
		EMISSION = c * c * hot * (2.1 + 0.35 * sin(TIME * 6.0 + UV.x * 3.0) * wind);
		ALBEDO = c * 0.5;
	} else if (slice > 11.5 && slice < 12.5 || slice > 23.5 && slice < 24.5) {   // lit panes
		EMISSION = t.rgb * smoothstep(0.12, 0.4, t.r - t.b) * window_glow;
	}
}
