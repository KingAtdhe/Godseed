shader_type spatial;
// A circling flock (Life.birds). INSTANCE_CUSTOM = (phase, radius, height, angular speed); each bird is moved on its
// circle, turned along it and flapped here, so the flock costs one draw call and no script.
render_mode unshaded, cull_disabled, shadows_disabled;

void vertex() {
	float ph = INSTANCE_CUSTOM.r + TIME * INSTANCE_CUSTOM.a;
	float r = INSTANCE_CUSTOM.g;
	float h = INSTANCE_CUSTOM.b + sin(TIME * 0.7 + INSTANCE_CUSTOM.r * 3.0) * 0.8;
	vec3 v = VERTEX * 0.55;
	v.y += abs(v.x) * sin(TIME * 9.0 + INSTANCE_CUSTOM.r * 5.0) * 0.6;   // flap
	float dir = sign(INSTANCE_CUSTOM.a);
	float yaw = -ph - dir * 1.5708;                                       // face along the circle
	vec3 rv = vec3(v.x * cos(yaw) - v.z * sin(yaw), v.y, v.x * sin(yaw) + v.z * cos(yaw));
	VERTEX = rv + vec3(cos(ph) * r, h, sin(ph) * r);
}

void fragment() {
	ALBEDO = vec3(0.12, 0.1, 0.1);
}
