shader_type spatial;
// What stands round a battlefield (BattleGround.props): tents, stakes, wagons, engines, ruins of tools/battle/make_battle_kit.py and
// the world kit's houses, any number in one mesh. UV2.x = slice of T_PropArray, colour = paint x shade, colour alpha 0 = cloth in
// the side's colour. Earth and snow gather at their feet and on what looks up, so they belong to the land they stand on.
uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 cloth : source_color = vec3(0.7977, 0.3492, 0.2934);
uniform vec3 land : source_color = vec3(0.5271, 0.4845, 0.3959);     // the ground's colour: its dust and splashes at the foot
uniform vec4 cover : source_color = vec4(0.9063, 0.9357, 0.9777, 0.0);     // what lies on top (snow, ash): a = how much
varying flat float slice;
varying flat float dye;
varying vec3 wp;
varying vec3 wn;

void vertex() {
	slice = floor(UV2.x + 0.5);
	dye = 1.0 - step(0.5, COLOR.a);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec4 t = texture(albedo_arr, vec3(UV, slice));
	vec3 c = t.rgb * COLOR.rgb;
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, cloth * (0.25 + 1.9 * l) + 0.10 * smoothstep(0.55, 0.9, l), dye);
	c = mix(c, land * (0.5 + 0.8 * l), 0.62 * (1.0 - smoothstep(-0.05, 0.75, wp.y + (l - 0.3) * 0.5)));
	float on = cover.a * smoothstep(0.35, 0.75, wn.y + (l - 0.3) * 0.5);
	ALBEDO = mix(c, cover.rgb * (0.85 + 0.3 * l), on);
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	BACKLIGHT = c * dye * 0.25;
}
