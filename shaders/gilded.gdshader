shader_type canvas_item;
// Gold-leaf lettering (UiSkin.gild): text whose colour is gold takes the crumpled light and dark of real leaf; its dark
// outline, white pictures and plates drawn by the same control stay as they are. The pattern sits on the text.
uniform sampler2D leaf : source_color, filter_linear_mipmap, repeat_enable;
uniform float tile = 190.0;      // canvas units per repeat
uniform float strength = 0.75;

varying vec2 at;
varying float goldness;

void vertex() {
	at = VERTEX;
	goldness = smoothstep(0.22, 0.4, COLOR.r - COLOR.b) * step(0.6, COLOR.g) * step(COLOR.r, 1.01);   // (a brightened plate is no gold text)
}

void fragment() {
	vec3 l = textureLod(leaf, at / tile, 1.5).rgb;
	float v = dot(l, vec3(0.35, 0.5, 0.15));
	vec3 g = mix(COLOR.rgb * vec3(0.78, 0.68, 0.5), vec3(1.0, 0.97, 0.8), smoothstep(0.3, 0.95, v));
	COLOR.rgb = mix(COLOR.rgb, g, goldness * strength);
}
