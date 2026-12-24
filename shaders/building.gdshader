shader_type spatial;
// City buildings close up. Their baked 1024 px maps give about 50 pixels a metre and go soft near the camera, so real
// detail is laid over them at run time from the kit's tiles (T_PropArray): roof tiles in rows that follow the slope,
// stone, planks. What a spot is made of is read from the baked colour and the way it faces; the tiles run along the
// face it sits on (its direction rounded to an eighth turn in the model's own space, so rows never swim).
// Also: the bake sharpened, colours brought into one palette, damp grime at the foot, a thin rim of sky.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap;
uniform sampler2D emission_tex : source_color, hint_default_black, filter_linear_mipmap;
uniform float emission_energy = 0.0;
uniform sampler2DArray detail : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool high_quality = true;
uniform float roof_mix = 0.85;
uniform float row = 1.9;            // metres of roof per tile of the texture (three courses)
uniform float metal_keep = 0.6;
varying vec3 o_pos;
varying vec3 o_nrm;
varying float foot;

void vertex() {
	float k = length(MODEL_MATRIX[0].xyz);
	o_pos = VERTEX * k;
	o_nrm = NORMAL;
	foot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

float luma(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	vec3 soft = texture(albedo_tex, UV, 2.0).rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	vec3 n = normalize(o_nrm);
	vec3 sharp = max(c + (c - soft) * 0.55, vec3(0.0));
	float dist = length(VERTEX);
	float close = 1.0 - smoothstep(60.0, 110.0, dist);
	float l = luma(soft);
	float mx = max(soft.r, max(soft.g, soft.b));
	float sat = (mx - min(soft.r, min(soft.g, soft.b))) / max(mx, 0.01);
	float gold = orm.b;
	// what is it made of?
	float slope = smoothstep(0.22, 0.40, n.y) * (1.0 - smoothstep(0.93, 0.98, n.y));
	float red = smoothstep(0.42, 0.62, sat) * smoothstep(1.7, 2.3, soft.r / max(soft.g, 0.01)) * (1.0 - gold);
	float roof = slope * red * smoothstep(0.05, 0.12, soft.r);
	float wood = (1.0 - roof) * smoothstep(0.30, 0.50, sat) * (1.0 - smoothstep(0.20, 0.34, l)) * (1.0 - gold);
	float stone = (1.0 - roof) * (1.0 - wood) * (1.0 - smoothstep(0.32, 0.5, sat)) * (1.0 - gold);
	vec3 alb = sharp;
	float bump = 0.0;
	if (high_quality) {
		// the face's own level direction, to an eighth of a turn
		float a = floor(atan(n.z, n.x) / 0.7853982 + 0.5) * 0.7853982;
		vec2 dir = vec2(cos(a), sin(a));
		float along = -o_pos.x * dir.y + o_pos.z * dir.x;
		float across = dot(o_pos.xz, dir);
		// down the face: height on a wall, the way down the slope on a roof, straight across on a floor
		float run = n.y > 0.93 ? across : -o_pos.y * mix(1.0, 1.4, step(0.3, n.y));
		vec2 uv = vec2(along, run);
		vec3 rt = texture(detail, vec3(uv / row, 4.0)).rgb;
		float rl = luma(rt) / 0.115;
		vec3 roof_col = mix(soft, vec3(l) * vec3(1.85, 0.72, 0.42), 0.45) * clamp(rl, 0.25, 1.9);
		alb = mix(alb, roof_col, roof * roof_mix * mix(0.55, 1.0, close));
		vec3 sw = texture(detail, vec3(uv / 1.3, stone > wood ? 11.0 : 0.0)).rgb;
		float sl = luma(sw) / (stone > wood ? 0.29 : 0.17);
		float k = (stone > wood ? stone * 0.34 : wood * 0.55) * close;
		alb *= mix(1.0, clamp(sl, 0.45, 1.6), k);
		bump = (roof * (rl - 1.0) + k * (sl - 1.0));
	}
	// one palette: the loudest reds and oranges come down
	alb = mix(alb, vec3(luma(alb)) * vec3(1.08, 1.0, 0.90), 0.10 + 0.06 * red);
	// damp at the foot, brighter toward the eaves
	alb *= mix(vec3(0.62, 0.62, 0.58), vec3(1.0), smoothstep(0.2, 2.4, foot));
	ALBEDO = alb;
	AO = mix(1.0, orm.r, 0.8);
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = clamp(orm.g, 0.35, 1.0);
	METALLIC = orm.b * metal_keep;
	SPECULAR = 0.35;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = high_quality ? 0.9 : 0.5;
	EMISSION = texture(emission_tex, UV).rgb * emission_energy;
	RIM = high_quality ? 0.25 : 0.0;
	RIM_TINT = 0.6;
}
