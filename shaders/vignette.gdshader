shader_type canvas_item;
// Soft screen-edge darkening (Look.vignette). One cheap full-screen pass, High quality only.
uniform float strength = 0.35;
uniform float inner = 0.45;
uniform float outer = 1.05;

void fragment() {
	vec2 d = (UV - 0.5) * vec2(1.25, 1.0);
	float v = smoothstep(inner, outer, length(d) * 1.4142);
	COLOR = vec4(0.02, 0.015, 0.03, v * strength);
}
