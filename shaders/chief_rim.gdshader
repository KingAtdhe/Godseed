shader_type spatial;
// A named Hollow chief (ChiefLook): an overlay over its kind's own model, a violet wash and a bright rim that
// breathes slowly, so the chief reads among its kind at the battle's distance. One extra pass per surface.
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform vec3 colour : source_color = vec3(0.865, 0.6012, 1.0);
uniform float wash = 0.22;
uniform float rim_strength = 0.9;

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float breath = 0.8 + 0.2 * sin(TIME * 2.2);
	ALBEDO = colour * (0.55 + 1.1 * rim);
	ALPHA = clamp(wash + rim * rim_strength * breath, 0.0, 0.95);
}
