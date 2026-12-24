shader_type spatial;
// Houses, fences, carts, stalls... of the painted kit (tools/world/make_kit.py), any number merged into one mesh:
// UV2.x = slice of T_PropArray (planks, stone, roof tiles, thatch, plaster...), colour = paint x shade.
uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float window_glow = 0.55;
varying flat float slice;

uniform float spin = 0.0;   // turns round the local Z (a windmill's sails), radians a second
uniform float bob = 0.0;    // rocks on the water (boats)

void vertex() {
	slice = floor(UV2.x + 0.5);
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
}

void fragment() {
	vec4 t = texture(albedo_arr, vec3(UV, slice));
	ALBEDO = t.rgb * COLOR.rgb;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	if (COLOR.a < 0.5) { ALBEDO = vec3(0.0); EMISSION = vec3(1.0, 0.24, 0.03) * (0.7 + 2.2 * t.g * t.g) * (0.9 + 0.2 * sin(TIME * 1.7)); }   // lava
	// lit panes
	if (slice > 11.5 && slice < 12.5) { EMISSION = t.rgb * smoothstep(0.12, 0.4, t.r - t.b) * window_glow; }
}
