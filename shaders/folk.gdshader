shader_type spatial;
render_mode skip_vertex_transform;
// People and beasts (tools/world/make_folk.py), any number of a kind in one draw, no skeleton and no script: UV2.x = bone,
// UV2.y = how much of it, colour alpha = which palette (see make_folk.py). INSTANCE_CUSTOM:
//   on a road     (row of `ways`, start 0..1, metres a second, metres beside the middle): to the end of it and back
//   in his place  (-1 - what he does, his own phase, 0, 0): the instance's transform says where
//                 0 stands, 1 talks, 2 works (hammer, fork), 3 grazes / pecks, 4 bows, 5 paws and tosses his head
uniform sampler2D ways : filter_linear, repeat_disable;
uniform float rows = 1.0;
uniform float cycle = 1.5;          // metres for two steps, at size 1
uniform float amp = 0.42;           // how far a thigh swings
uniform vec4 fore = vec4(1.36, 0.0, 1.12, 0.0);    // shoulder y, z, elbow y, z
uniform vec4 hind = vec4(0.95, 0.0, 0.50, 0.0);    // hip and knee
uniform vec2 neck = vec2(1.47, 0.0);
uniform vec2 tail = vec2(1.0, 0.0);
uniform bool beast = false;
uniform float graze = 1.0;          // how far the head goes down
uniform float ahead = 0.0;          // metres before its place on the road (the ox before his cart)
uniform float hide_from = 90.0;
uniform float hide_to = 110.0;
uniform float still = 0.0;          // 1 with "reduce motion"
uniform vec3 pal_a[6] : source_color;
uniform vec3 pal_b[6] : source_color;
uniform vec3 pal_hair[6] : source_color;
uniform vec3 pal_skin[4] : source_color;
uniform vec3 house : source_color = vec3(0.8543, 0.3959, 0.3318);
varying vec3 tint;
varying float glow;

void turn(inout vec3 p, inout vec3 n, vec2 piv, float a) {     // round a level axis through (y, z): + swings what hangs there forward
	float c = cos(a);
	float s = sin(a);
	vec2 d = p.yz - piv;
	p.yz = piv + vec2(d.x * c + d.y * s, d.y * c - d.x * s);
	n.yz = vec2(n.y * c + n.z * s, n.z * c - n.y * s);
}

void spin(inout vec3 p, inout vec3 n, float z0, float a) {      // about face
	float c = cos(a);
	float s = sin(a);
	p.z -= z0;
	p.xz = vec2(p.x * c + p.z * s, p.z * c - p.x * s);
	n.xz = vec2(n.x * c + n.z * s, n.z * c - n.x * s);
	p.z += z0;
}

void vertex() {
	int bone = int(UV2.x + 0.5);
	float w = UV2.y;
	float id = float(INSTANCE_ID);
	float size = length(MODEL_MATRIX[1].xyz);
	bool road = INSTANCE_CUSTOM.r > -0.5;
	float t = TIME * (1.0 - still);
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	vec3 at = vec3(0.0);
	vec2 d = vec2(0.0, 1.0);
	float ph = 0.0;
	int act = 0;
	float own = INSTANCE_CUSTOM.g * 6.283;
	if (road) {
		float v = (INSTANCE_CUSTOM.r + 0.5) / rows;
		float len = max(textureLod(ways, vec2(0.5 / 64.0, v), 0.0).a, 1.0);
		float lap = fract(INSTANCE_CUSTOM.g + t * INSTANCE_CUSTOM.b / len * 0.5) * 2.0;
		float back = step(1.0, lap);
		float u = mix(lap, 2.0 - lap, back);
		float e = 0.5 / 64.0;
		at = textureLod(ways, vec2(mix(e, 1.0 - e, u), v), 0.0).xyz;
		vec3 q0 = textureLod(ways, vec2(mix(e, 1.0 - e, clamp(u - 0.02, 0.0, 1.0)), v), 0.0).xyz;
		vec3 q1 = textureLod(ways, vec2(mix(e, 1.0 - e, clamp(u + 0.02, 0.0, 1.0)), v), 0.0).xyz;
		d = normalize(q1.xz - q0.xz + vec2(1e-5, 0.0)) * mix(1.0, -1.0, back);
		at.xz += vec2(-d.y, d.x) * INSTANCE_CUSTOM.a;
		ph = lap * len / (cycle * size) * 6.283 + own * 3.0;
	} else {
		act = int(-INSTANCE_CUSTOM.r - 0.5);
		own += t;
	}
	float hip = 0.0;
	if (beast) {
		float leg = bone < 2 || bone > 9 ? 0.0 : float((bone - 2) / 2);                   // 0, 1 fore; 2, 3 hind
		float lp = ph + (leg < 1.5 ? leg * 3.1416 : 1.2 + leg * 3.1416);                   // a walk in four beats
		if (road && bone >= 2 && bone <= 9) {
			bool front = bone < 6;
			vec4 j = front ? fore : hind;
			if (bone % 2 == 1) { turn(p, n, j.zw, (front ? -1.0 : 0.9) * max(cos(lp), 0.0) * amp * 1.5); }
			turn(p, n, j.xy, amp * sin(lp));
		} else if (bone == 1) {
			float down = 0.0;
			if (road) { down = 0.10 + 0.07 * sin(ph * 2.0); }
			else if (act == 3) { down = graze * smoothstep(-0.45, 0.0, sin(own * 0.23 + id)) + 0.05 * sin(own * 2.7) * smoothstep(0.0, 0.5, sin(own * 0.6)); }
			else if (act == 5) { down = 0.25 * pow(max(sin(own * 0.7), 0.0), 6.0) * sin(own * 9.0); }
			else { down = 0.05 * sin(own * 0.9); spin(p, n, neck.y, 0.30 * sin(own * 0.31 + id)); }
			turn(p, n, neck, -down);
		} else if (bone == 10) {
			p.x += max(tail.x - p.y, 0.0) * 0.30 * sin(own * 1.7 + ph) * (road ? 0.5 : 1.0);
		} else if (act == 5 && bone == 3) {
			turn(p, n, fore.zw, -0.9 * pow(max(sin(own * 0.5), 0.0), 8.0));
			turn(p, n, fore.xy, 0.5 * pow(max(sin(own * 0.5), 0.0), 8.0));
		}
	} else {
		float sg = bone == 4 || bone == 5 || bone == 6 || bone == 7 ? 0.0 : 3.1416;     // right arm goes with the left leg
		float lp = ph + sg;
		if (bone >= 6 && bone <= 9) {
			if (road) {
				if (bone == 7 || bone == 9) { turn(p, n, hind.zw, -(0.10 + 0.85 * max(cos(lp), 0.0))); }
				turn(p, n, hind.xy, amp * sin(lp) + 0.05);
			} else if (act == 2) {
				p.z += (bone < 8 ? 0.16 : -0.10) * clamp((0.95 - p.y) * 1.2, 0.0, 1.0);
			}
		} else {
			float up = 0.0;
			float el = 0.18;
			float lean = 0.0;
			if (road) { up = 0.72 * amp * sin(lp); el = 0.30 + 0.25 * sin(lp); lean = 0.04; }
			else if (act == 1) { float g = smoothstep(-0.2, 0.5, sin(own * 0.6 + float(bone / 4) * 1.4)); up = g * (0.35 + 0.15 * sin(own * 2.3)); el = 0.2 + g * (1.0 + 0.35 * sin(own * 3.1)); }
			else if (act == 2) { float s = sin(own * 3.4); s = s > 0.0 ? s : s * s * -1.0; up = 0.75 + 0.55 * s; el = 0.55 + 0.35 * s; lean = 0.30 - 0.14 * s; }
			else if (act == 4) { lean = 0.16 + 0.10 * sin(own * 0.7); up = 0.35; el = 1.1; }
			else { up = 0.03 * sin(own * 1.1); }
			if (bone >= 2 && bone <= 5) {
				if (bone == 3 || bone == 5) { turn(p, n, fore.zw, el); }
				turn(p, n, fore.xy, up);
			} else if (bone == 1) {
				spin(p, n, 0.0, road ? 0.18 * sin(own * 5.0 + t * 0.4) : 0.45 * sin(own * 0.37 + id) * smoothstep(-0.3, 0.5, sin(own * 0.21)));
				turn(p, n, neck, act == 1 ? 0.06 * sin(own * 2.9) : -lean * 0.4);
			}
			if (bone == 10) {      // the hem goes with the legs
				if (road) { p.z += w * 0.26 * amp / 0.42 * (sin(ph + (p.x > 0.0 ? 0.0 : 3.1416)) * 0.6 + sign(p.z) * abs(sin(ph)) * 0.45); }
				p.x += w * 0.02 * sin(own * 1.3 + p.y * 4.0);
			} else {
				turn(p, n, vec2(0.95, 0.0), -lean);
				p.y += 0.006 * sin(own * 1.6) * step(1.1, p.y);
				if (!road && act < 2) { p.x += 0.012 * sin(own * 0.5) * smoothstep(0.7, 1.4, p.y); }
			}
		}
		if (road) { hip = -hind.x * (1.0 - cos(amp * sin(ph))) * 0.8; }
	}
	p.y += hip;
	vec3 wp;
	vec3 wn;
	if (road) {
		vec2 s = vec2(-d.y, d.x);
		vec3 o = p * size;
		o.z += ahead * size;
		wp = at + vec3(s.x, 0.0, s.y) * -o.x + vec3(d.x, 0.0, d.y) * o.z + vec3(0.0, o.y, 0.0);
		wn = vec3(s.x, 0.0, s.y) * -n.x + vec3(d.x, 0.0, d.y) * n.z + vec3(0.0, n.y, 0.0);
	} else {
		at = MODEL_MATRIX[3].xyz;
		wp = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
		wn = mat3(MODEL_MATRIX) * n;
	}
	wp = mix(wp, at, smoothstep(hide_from, hide_to, distance(at, CAMERA_POSITION_WORLD)));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	// the paint: every one his own clothes
	float code = COLOR.a;
	float h = fract(sin(id * 12.9898 + 4.1) * 43758.5);
	vec3 c = vec3(1.0);
	if (code < 0.17) { c = vec3(1.0); }
	else if (code < 0.32) { c = house; }
	else if (code < 0.47) { c = pal_skin[int(h * 3.99)]; }
	else if (code < 0.62) { c = pal_hair[int(fract(h * 7.3) * 5.99)]; }
	else if (code < 0.77) { c = pal_b[int(fract(h * 13.7) * 5.99)]; }
	else if (code < 0.92) { c = pal_a[int(fract(h * 29.1) * 5.99)]; }
	tint = COLOR.rgb * c;
	glow = code < 0.17 ? 1.2 : 0.0;
}

void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
	EMISSION = tint * (0.05 + glow);     // light thrown back from the ground: no black sides
}
