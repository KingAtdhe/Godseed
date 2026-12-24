class_name FxLayer
extends RefCounted
## The building blocks of the battle's effects (24 Dec 2026), each one draw and freed by itself:
##   puff(...)    particles with a painted sprite that is eaten away instead of fading (fx_puff.gdshader): smoke, dust, flames, foam
##   sparks(...)  thin streaks that fly apart and fall: hits, embers
##   shock(...)   a wave over the ground that leaves it glowing (fx_shock.gdshader)
##   lamp(...)    a short light; only a few at once (phones light a surface by eight at most)
##   shake(...)   a nudge of the camera for the great blows
## No shared random numbers here: they are the rules'.

static var _lamps := 0
static var _mats := {}
static var _flat: PlaneMesh


static func _ramp(cols: Array, offs: Array) -> GradientTexture1D:
	var key := "%s%s" % [cols, offs]
	if not _mats.has(key):
		var g := Gradient.new()
		g.colors = PackedColorArray(cols)
		g.offsets = PackedFloat32Array(offs)
		var t := GradientTexture1D.new()
		t.gradient = g
		t.width = 64
		_mats[key] = t
	return _mats[key]


static func _curve(pts: Array) -> CurveTexture:
	var key := "c%s" % [pts]
	if not _mats.has(key):
		var c := Curve.new()
		c.max_value = 4.0
		for p in pts:
			c.add_point(p)
		var t := CurveTexture.new()
		t.curve = c
		t.width = 32
		_mats[key] = t
	return _mats[key]


static func puff_mat(sprite: String, add: bool, lit: float, erode: float, boost: float, heat: Color = Color.BLACK) -> ShaderMaterial:
	var key := "p%s%s%.1f%.1f%.1f%s" % [sprite, add, lit, erode, boost, heat.to_html()]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/fx_puff.gdshader")
		if add:
			if not _mats.has("add"):
				var s := Shader.new()
				s.code = (m.shader as Shader).code.replace("blend_mix", "blend_add")
				_mats["add"] = s
			m.shader = _mats["add"]
		m.set_shader_parameter("tex", UiSkin.fx(sprite))
		m.set_shader_parameter("mask", GroundMat.tex("T_FieldMask"))
		m.set_shader_parameter("lit", lit)
		m.set_shader_parameter("erode", erode)
		m.set_shader_parameter("boost", boost)
		m.set_shader_parameter("heat", heat)
		_mats[key] = m
	return _mats[key]


## d: sprite, n, life, size (m), and what is not usual: r (radius it starts from), ring (true: from a ring of that radius), out (speed
## outward), up (speed), fall (gravity), drag, spin, grow [from, to], cols, offs, add, lit, erode, boost, heat, once (false: goes on).
static func puff(parent: Node, at: Vector3, d: Dictionary) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = maxi(1, int(float(d["n"]) * (1.0 if GameSettings.quality == "high" else 0.5)))
	p.lifetime = d["life"]
	p.one_shot = d.get("once", true)
	p.preprocess = 0.0 if p.one_shot else p.lifetime
	p.explosiveness = d.get("burst", 0.92)
	p.randomness = 0.3
	var pm := ParticleProcessMaterial.new()
	var r: float = d.get("r", 0.2)
	if d.get("ring", false):
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		pm.emission_ring_axis = Vector3.UP
		pm.emission_ring_radius = r
		pm.emission_ring_inner_radius = r * float(d.get("inner", 0.55))
		pm.emission_ring_height = 0.1
	else:
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pm.emission_sphere_radius = r
	var up: float = d.get("up", 1.0)
	pm.direction = Vector3.UP
	pm.spread = d.get("spread", 25.0)
	pm.initial_velocity_min = up * 0.55
	pm.initial_velocity_max = up
	if d.has("out"):
		pm.radial_velocity_min = float(d["out"]) * 0.5
		pm.radial_velocity_max = float(d["out"])
	pm.gravity = Vector3(d.get("wind", 0.0), -float(d.get("fall", 0.0)), 0)
	pm.damping_min = float(d.get("drag", 0.0)) * 0.7
	pm.damping_max = float(d.get("drag", 0.0))
	var turn: float = d.get("turn", 180.0)
	pm.angle_min = -turn
	pm.angle_max = turn
	pm.angular_velocity_min = -float(d.get("spin", 0.0))
	pm.angular_velocity_max = float(d.get("spin", 0.0))
	pm.scale_min = 0.65
	pm.scale_max = 1.25
	var g: Array = d.get("grow", [0.6, 1.5])
	pm.scale_curve = _curve([Vector2(0, g[0]), Vector2(0.3, lerpf(g[0], g[1], 0.6)), Vector2(1, g[1])])
	pm.color_ramp = _ramp(d["cols"], d.get("offs", [0.0, 1.0]))
	if d.get("swirl", 0.0) > 0.0 and GameSettings.quality == "high":
		pm.turbulence_enabled = true
		pm.turbulence_noise_strength = d["swirl"]
		pm.turbulence_noise_scale = 2.0
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2.ONE * float(d["size"]) * (Vector2(1.0, 1.25) if d.get("tall", false) else Vector2.ONE)
	if d.get("tall", false):
		q.center_offset.y = q.size.y * 0.42      # it stands on the ground
	q.material = puff_mat(d["sprite"], d.get("add", false), d.get("lit", 0.0), d.get("erode", 1.0), d.get("boost", 1.0), d.get("heat", Color.BLACK))
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var reach: float = r + float(d["size"]) * 2.0 + float(d["life"]) * maxf(up, float(d.get("out", 0.0)))
	p.visibility_aabb = AABB(Vector3(-reach, -1.0, -reach), Vector3(reach * 2.0, reach + 2.0, reach * 2.0))
	parent.add_child(p)
	p.position = (parent as Node3D).to_local(at) if parent is Node3D and parent.is_inside_tree() else at
	p.emitting = true
	if p.one_shot and p.is_inside_tree():
		p.get_tree().create_timer(float(d["life"]) * 1.4 + 0.3).timeout.connect(p.queue_free)
	return p


## Streaks: n of them, `len` m long, thrown at `speed` within `spread` degrees of `dir`.
static func sparks(parent: Node, at: Vector3, col: Color, n: int, speed: float, long: float = 0.34, life: float = 0.45, spread: float = 100.0,
		r: float = 0.08, fall: float = 11.0) -> void:
	var p := GPUParticles3D.new()
	p.amount = maxi(4, n if GameSettings.quality == "high" else n / 2)
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 1.0
	p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	var key := "s%s%.1f%.1f%.1f%.1f" % [col.to_html(), speed, spread, r, fall]
	if not _mats.has(key):
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pm.emission_sphere_radius = r
		pm.direction = Vector3.UP
		pm.spread = spread
		pm.initial_velocity_min = speed * 0.35
		pm.initial_velocity_max = speed
		pm.gravity = Vector3(0, -fall, 0)
		pm.damping_min = 0.5
		pm.damping_max = 2.0
		pm.scale_min = 0.45
		pm.scale_max = 1.1
		pm.scale_curve = _curve([Vector2(0, 1.0), Vector2(0.6, 0.8), Vector2(1, 0.1)])
		pm.color_ramp = _ramp([Color(1.0, 0.97, 0.86), col, Color(col.r * 0.7, col.g * 0.4, col.b * 0.4, 0.0)], [0.0, 0.35, 1.0])
		_mats[key] = pm
	p.process_material = _mats[key]
	var q := QuadMesh.new()
	q.size = Vector2(maxf(0.035, long * 0.13), long)
	if not _mats.has("spark"):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.albedo_texture = UiSkin.fx("ember")
		m.albedo_color = Color(2.2, 2.0, 1.8)
		_mats["spark"] = m
	q.material = _mats["spark"]
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-4, -2, -4) * maxf(1.0, speed * 0.2), Vector3(8, 7, 8) * maxf(1.0, speed * 0.2))
	parent.add_child(p)
	p.position = (parent as Node3D).to_local(at) if parent is Node3D and parent.is_inside_tree() else at
	p.emitting = true
	p.get_tree().create_timer(life + 0.4).timeout.connect(p.queue_free)


## A wave over the ground to radius r, `secs` until it has cooled.
static func shock(parent: Node, at: Vector3, col: Color, r: float, secs: float = 1.1, cracks: float = 1.0) -> void:
	var mi := MeshInstance3D.new()
	if _flat == null:
		_flat = PlaneMesh.new()
		_flat.size = Vector2(2, 2)
	mi.mesh = _flat
	var key := "w%.1f" % cracks
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/fx_shock.gdshader")
		m.set_shader_parameter("mask", GroundMat.tex("T_FieldMask"))
		m.set_shader_parameter("cracks", cracks)
		_mats[key] = m
	mi.material_override = _mats[key]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = Vector3(at.x, at.y if at.y > 1.0 else 0.045, at.z)
	mi.scale = Vector3(r, 1, r)
	mi.set_instance_shader_parameter("colour", col)
	var tw := mi.create_tween()
	tw.tween_method(func(v: float) -> void: mi.set_instance_shader_parameter("age", v), 0.0, 1.0, secs)
	tw.tween_callback(mi.queue_free)


static func lamp(parent: Node, at: Vector3, col: Color, energy: float, reach: float, secs: float) -> void:
	if _lamps >= 4 or GameSettings.quality != "high":
		return
	_lamps += 1
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = reach
	l.shadow_enabled = false
	parent.add_child(l)
	l.global_position = at
	l.tree_exited.connect(func() -> void: FxLayer._lamps = maxi(0, FxLayer._lamps - 1), CONNECT_ONE_SHOT)
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, secs).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(l.queue_free)


## The camera jumps a few centimetres and settles: only for a god's blow or a Behemoth's fall.
static func shake(n: Node, strength: float = 0.25) -> void:
	if GameSettings.reduce_motion or not n.is_inside_tree():
		return
	var cam := n.get_viewport().get_camera_3d()
	if cam == null:
		return
	var tw := cam.create_tween()
	for i in 5:
		var k := strength * (1.0 - i / 5.0)
		tw.tween_property(cam, "v_offset", k * (0.6 if i % 2 == 0 else -0.6), 0.045)
		tw.parallel().tween_property(cam, "h_offset", k * (0.4 if i % 3 == 0 else -0.35), 0.045)
	tw.tween_property(cam, "v_offset", 0.0, 0.05)
	tw.parallel().tween_property(cam, "h_offset", 0.0, 0.05)


# ------------------------------------------------------------------------------------------------ whole moments

const SMOKE := [Color(0.20, 0.17, 0.155, 0.0), Color(0.19, 0.165, 0.155, 0.75), Color(0.30, 0.28, 0.27, 0.55), Color(0.40, 0.385, 0.38, 0.0)]


## Fire that falls on the ground, r metres wide: the wave, a ring of tongues, embers that climb, smoke that is lit from below.
static func fire(parent: Node, at: Vector3, r: float) -> void:
	var k := clampf(r / 4.0, 0.4, 1.4)
	shock(parent, at, Color(1.0, 0.36, 0.07), r * 1.35, 1.7)
	puff(parent, at, {"sprite": "flame", "n": int(34 + 34 * k), "life": 1.0, "size": 1.0 + 0.55 * k, "r": r * 0.78, "ring": true, "inner": 0.15, "up": 0.6, "out": r * 0.35, "drag": 1.5,
			"turn": 12.0, "tall": true, "add": true, "erode": 0.9, "boost": 1.35, "burst": 0.75, "grow": [0.55, 1.1],
			"cols": [Color(1.0, 0.80, 0.34, 0.0), Color(1.0, 0.62, 0.16, 0.95), Color(1.0, 0.24, 0.03, 0.8), Color(0.5, 0.05, 0.0, 0.0)], "offs": [0.0, 0.10, 0.55, 1.0]})
	puff(parent, at + Vector3.UP * 0.5, {"sprite": "smoke", "n": int(10 + 8 * k), "life": 2.3, "size": 1.5 + 0.7 * k, "r": r * 0.55, "ring": true, "up": 1.5, "drag": 0.35, "wind": 0.35, "spin": 25.0,
			"lit": 1.0, "burst": 0.6, "heat": Color(0.95, 0.30, 0.05), "grow": [0.5, 1.7], "cols": SMOKE, "offs": [0.0, 0.18, 0.55, 1.0]})
	puff(parent, at, {"sprite": "ember", "n": int(26 * k) + 8, "life": 1.7, "size": 0.20, "r": r * 0.7, "ring": true, "up": 3.4, "fall": -0.4, "drag": 1.0, "swirl": 2.2, "add": true, "erode": 0.2,
			"boost": 2.4, "burst": 0.5, "grow": [1.0, 0.3], "cols": [Color(1.0, 0.75, 0.3), Color(1.0, 0.35, 0.06), Color(0.8, 0.1, 0.0, 0.0)], "offs": [0.0, 0.6, 1.0]})
	lamp(parent, at + Vector3.UP * 1.4, Color(1.0, 0.45, 0.12), 6.0 * k, r * 2.6, 1.3)


## What a god's or champion's power looks like, by its domain: [sprite, colour, second colour].
const DOMAINS := {"ember": ["flame", Color(1.0, 0.42, 0.08), Color(1.0, 0.80, 0.35)], "tide": ["splash", Color(0.24, 0.74, 0.90), Color(0.85, 0.98, 1.0)],
		"verdant": ["leaf", Color(0.45, 0.85, 0.18), Color(0.85, 1.0, 0.45)], "umbra": ["smoke2", Color(0.48, 0.22, 0.92), Color(0.82, 0.62, 1.0)],
		"aurum": ["sparkle", Color(1.0, 0.74, 0.22), Color(1.0, 0.95, 0.72)]}


## A power that breaks out at `at`: wave, a rising crown in its domain's matter, motes, a light. strike: a blow that lands there.
static func power(parent: Node, at: Vector3, domain: String, r: float, strike: bool) -> void:
	var d: Array = DOMAINS.get(domain, DOMAINS["aurum"])
	var c: Color = d[1]
	var pale: Color = d[2]
	at = Vector3(at.x, 0.05, at.z)
	shock(parent, at, c, r * (1.15 if strike else 1.0), 1.2 if strike else 1.5, 1.0 if strike else 0.35)
	var dark: bool = domain == "umbra"
	puff(parent, at, {"sprite": d[0], "n": 16 if strike else 22, "life": 1.0 if strike else 1.5, "size": 1.0 if d[0] != "splash" else 1.5, "r": r * (0.35 if strike else 0.75), "ring": true, "inner": 0.7,
			"up": 2.4 if strike else 1.3, "out": r * (0.9 if strike else 0.15), "fall": 1.8 if d[0] in ["splash", "leaf"] else -0.2, "drag": 0.8, "turn": 14.0 if d[0] in ["flame", "splash"] else 180.0,
			"tall": d[0] in ["flame", "splash"], "spin": 120.0 if d[0] == "leaf" else 0.0, "add": not dark and d[0] != "leaf", "erode": 0.9 if d[0] != "sparkle" else 0.3, "boost": 1.2,
			"lit": 0.6 if dark else 0.0, "cols": [Color(pale, 0.0), Color(pale if not dark else c.darkened(0.45), 0.95), Color(c if not dark else c.darkened(0.7), 0.7), Color(c, 0.0)], "offs": [0.0, 0.12, 0.6, 1.0]})
	puff(parent, at, {"sprite": "ember", "n": 22, "life": 1.5, "size": 0.17, "r": r * 0.8, "up": 2.6, "fall": -0.5, "drag": 0.8, "swirl": 1.4, "add": true, "erode": 0.2, "boost": 2.2, "burst": 0.5, "grow": [1.0, 0.3],
			"cols": [pale, c, Color(c, 0.0)], "offs": [0.0, 0.6, 1.0]})
	if strike:
		sparks(parent, at + Vector3.UP * 0.8, c, 26, 9.0, 0.5, 0.6)
		puff(parent, at + Vector3.UP * 0.2, {"sprite": "smoke", "n": 9, "life": 1.3, "size": 1.0, "r": 0.4, "up": 0.7, "out": r * 0.8, "drag": 2.0, "lit": 0.9, "grow": [0.6, 1.8],
				"cols": [Color(0.42, 0.36, 0.29, 0.7), Color(0.46, 0.41, 0.35, 0.0)]})
	lamp(parent, at + Vector3.UP * 1.2, c, 4.0, r * 2.2, 0.8)
