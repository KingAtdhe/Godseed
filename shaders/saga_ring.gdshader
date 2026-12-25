shader_type spatial;
// A ring painted on the ground for the Saga's map marks (SagaLook.ring): a soft band near the plane's rim with ten
// notches, a faint wash inside, a slow pulse. pit = true draws a vault's open way down instead: dark in the middle,
// light welling up from the far end.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 colour : source_color = vec3(1.0, 0.5838, 0.4845);
uniform float strength = 1.0;
uniform bool pit = false;

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	if (pit) {
		vec2 b = abs(q);
		float inside = step(max(b.x, b.y), 1.0);
		float rim = smoothstep(0.75, 1.0, max(b.x, b.y));
		float glow = (1.0 - UV.y) * (1.0 - b.x * b.x) * (0.75 + 0.25 * sin(TIME * 1.7));
		ALBEDO = mix(vec3(0.01, 0.015, 0.03), colour * 1.6, glow * 0.6);
		ALPHA = inside * (1.0 - rim * 0.6);
	} else {
		float r = length(q);
		float band = smoothstep(0.78, 0.86, r) * (1.0 - smoothstep(0.92, 1.0, r));
		float a = atan(q.y, q.x);
		float notch = 0.65 + 0.35 * step(0.0, sin(a * 10.0));
		float wash = (1.0 - smoothstep(0.0, 0.86, r)) * 0.0 + smoothstep(0.3, 0.86, r) * (1.0 - step(0.86, r)) * 0.18;
		float pulse = 0.8 + 0.2 * sin(TIME * 1.6);
		ALBEDO = colour * pow(COLOR.rgb, vec3(2.2)) * (0.9 + 0.3 * band);   // merged rings carry colour and strength / 2
		ALPHA = clamp((band * notch * 0.85 + wash) * strength * COLOR.a * pulse, 0.0, 1.0);
	}
}
