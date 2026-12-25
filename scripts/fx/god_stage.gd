class_name GodStage
extends SkeletonModifier3D
## The god's place in his city (city_view._update_god): a ring of his own element in the paving, a shaft of light, what rises round him
## (embers, drops, leaves, night, motes), and a body that lives: the idle clips of the bodies were made for soldiers, so he stood like
## one. This node sits under his skeleton and, after the clip, opens his stance, lifts his chest and chin, lets him breathe, shift his
## weight and look over his city. Low quality: the ring and the breathing only.

const DOMAINS := ["ember", "tide", "verdant", "umbra", "aurum"]
const GLOW := {"ember": Color(1.0, 0.62, 0.30), "tide": Color(0.62, 0.92, 1.0), "verdant": Color(0.86, 1.0, 0.55), "umbra": Color(0.66, 0.48, 1.0), "aurum": Color(1.0, 0.86, 0.52)}
## Turns added to the bones, in degrees, in the god's own axes [lean forward (+) / back, turn, tilt], left side; the right mirrors.
const POSE := {"Spine1": [-2.5, 0, 0], "Spine2": [-4.0, 0, 0], "Neck": [2.0, 0, 0], "LeftArm": [0, 0, 11.0], "RightArm": [0, 0, -11.0], "LeftForeArm": [-9.0, 0, 0],
		"RightForeArm": [-9.0, 0, 0], "LeftUpLeg": [0, 9.0, 5.0], "RightUpLeg": [0, -9.0, -5.0]}

var _t := 0.0
var _ids := {}
var _to_sk := Basis.IDENTITY


static func build(holder: Node3D, domain: String, stage: int) -> void:
	var r: float = [2.6, 2.6, 2.9, 3.3, 4.0][clampi(stage, 0, 4)]
	var at := Vector3(0, 0.0, 1.5 if stage >= 2 else 0.0)
	_ring(holder, domain, at, r)
	if GameSettings.quality != "high":
		return
	if not GameSettings.mid:
		_shaft(holder, domain, at, r, [9.0, 12.0, 17.0, 24.0, 34.0][clampi(stage, 0, 4)])
	if not GameSettings.reduce_motion:
		_rise(holder, domain, at, r, stage)


static func live(u: Node3D) -> void:
	for s in u.find_children("*", "Skeleton3D", true, false):
		var sk := s as Skeleton3D
		if sk.find_bone("mixamorig_Hips") < 0 and sk.find_bone("mixamorig:Hips") < 0:
			continue
		var m := GodStage.new()
		m.name = "Living"
		m._to_sk = sk.global_basis.orthonormalized().inverse() * u.global_basis.orthonormalized()
		sk.add_child(m)
		return


static func _ring(p: Node3D, domain: String, at: Vector3, r: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var kerb := SurfaceTool.new()
	kerb.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 56
	var w := 0.62
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		for v in [[d0, 0.0, a0], [d1, 0.0, a1], [d1, 1.0, a1], [d0, 0.0, a0], [d1, 1.0, a1], [d0, 1.0, a0]]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(float(v[2]) * r, v[1]))
			st.add_vertex((v[0] as Vector3) * (r + w * float(v[1])) + Vector3(0, 0.05, 0))
		for q in [[r - 0.13, r + 0.02], [r + w - 0.02, r + w + 0.13]]:      # its two kerbs of gold
			for v in [[d0, 0], [d1, 0], [d1, 1], [d0, 0], [d1, 1], [d0, 1]]:
				kerb.set_normal((Vector3.UP + (v[0] as Vector3) * (-0.5 if v[1] == 0 else 0.5)).normalized())
				kerb.set_uv(Vector2(0, 0))
				kerb.add_vertex((v[0] as Vector3) * float(q[v[1]]) + Vector3(0, 0.085, 0))
	var mi := MeshInstance3D.new()
	mi.name = "Element"
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/god_ring.gdshader")
	m.set_shader_parameter("element", maxi(DOMAINS.find(domain), 0))
	m.set_shader_parameter("flow", 0.0 if GameSettings.reduce_motion else 1.0)
	m.set_shader_parameter("noise", load("res://art/textures/T_FieldMask.png"))
	mi.material_override = m
	var k := MeshInstance3D.new()
	k.mesh = kerb.commit()
	var g := MapProps.tmat("T_Gold", 2.0, Color(0.95, 0.80, 0.52)).duplicate() as StandardMaterial3D
	g.metallic = 0.55
	g.roughness = 0.35
	g.cull_mode = BaseMaterial3D.CULL_DISABLED
	k.material_override = g
	for x: MeshInstance3D in [mi, k]:
		x.position = at
		x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.add_child(x)


static func _shaft(p: Node3D, domain: String, at: Vector3, r: float, h: float) -> void:
	var c := CylinderMesh.new()
	c.top_radius = r * 0.62
	c.bottom_radius = r * 1.25
	c.height = h
	c.radial_segments = 24
	c.rings = 1
	c.cap_top = false
	c.cap_bottom = false
	var mi := MeshInstance3D.new()
	mi.name = "Shaft"
	mi.mesh = c
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/god_light.gdshader")
	m.set_shader_parameter("colour", GLOW.get(domain, Color.WHITE))
	m.set_shader_parameter("strength", 0.26)
	m.set_shader_parameter("drift", 0.0 if GameSettings.reduce_motion else 1.0)
	mi.material_override = m
	mi.position = at + Vector3(0, h * 0.5, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(mi)


## What is in the air round him: [sprite, how many, seconds, up m/s, circling, gravity, size, colours, glows].
const AIR := {
	"ember": ["ember", 34, 3.4, 1.5, 0.05, 0.25, 0.30, [Color(1.0, 0.75, 0.3, 0.0), Color(1.0, 0.55, 0.12, 1.0), Color(0.75, 0.10, 0.02, 0.0)], true],
	"tide": ["splash", 40, 1.7, 3.4, 0.0, -3.8, 0.22, [Color(0.85, 1.0, 1.0, 0.0), Color(0.70, 0.95, 1.0, 0.85), Color(0.6, 0.9, 1.0, 0.0)], false],
	"verdant": ["leaf", 26, 5.0, 0.55, 0.12, 0.10, 0.42, [Color(0.75, 0.9, 0.35, 0.0), Color(0.62, 0.80, 0.24, 1.0), Color(0.85, 0.66, 0.20, 0.0)], false],
	"umbra": ["smoke", 18, 5.0, 0.42, -0.07, 0.05, 1.5, [Color(0.30, 0.16, 0.50, 0.0), Color(0.20, 0.10, 0.36, 0.42), Color(0.08, 0.04, 0.16, 0.0)], false],
	"aurum": ["sparkle", 30, 4.2, 0.65, 0.08, 0.05, 0.32, [Color(1.0, 0.85, 0.4, 0.0), Color(1.0, 0.86, 0.45, 1.0), Color(1.0, 0.95, 0.8, 0.0)], true]}


static func _rise(holder: Node3D, domain: String, at: Vector3, r: float, stage: int) -> void:
	var a: Array = AIR.get(domain, AIR["ember"])
	var big := 1.0 + stage * 0.22
	var p := GPUParticles3D.new()
	p.name = "Air"
	p.amount = a[1]
	p.lifetime = a[2]
	p.preprocess = a[2]
	p.randomness = 0.5
	p.visibility_aabb = AABB(Vector3(-r * 2.0, -1, -r * 2.0), Vector3(r * 4.0, 16.0, r * 4.0))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	m.emission_ring_axis = Vector3.UP
	m.emission_ring_radius = r + 0.6
	m.emission_ring_inner_radius = r
	m.emission_ring_height = 0.1
	m.direction = Vector3.UP
	m.spread = 10.0 if domain != "verdant" else 35.0
	m.initial_velocity_min = float(a[3]) * big * 0.7
	m.initial_velocity_max = float(a[3]) * big * 1.2
	m.orbit_velocity_min = float(a[4])
	m.orbit_velocity_max = float(a[4]) * 1.4
	m.gravity = Vector3(0.25, float(a[5]), 0.0) if domain != "tide" else Vector3(0, float(a[5]), 0)
	m.angle_min = 0.0
	m.angle_max = 360.0 if domain in ["verdant", "umbra", "ember"] else 0.0
	m.angular_velocity_min = -60.0 if domain == "verdant" else 0.0
	m.angular_velocity_max = 90.0 if domain == "verdant" else 0.0
	m.scale_min = 0.6
	m.scale_max = 1.15
	m.color_ramp = Life._ramp(PackedColorArray(a[7]), PackedFloat32Array([0.0, 0.25, 1.0]))
	p.process_material = m
	var spr: String = a[0]
	if not ResourceLoader.exists("res://art/fx/sprites/%s.png" % spr):
		spr = "sparkle"
	p.draw_pass_1 = Life._particle_quad(float(a[6]) * big, a[8], spr)
	p.position = at + Vector3(0, 0.1, 0)
	holder.add_child(p)


# ------------------------------------------------------------------------------------------------- his body
func _bone(sk: Skeleton3D, n: String) -> int:
	if not _ids.has(n):
		var i := sk.find_bone("mixamorig_" + n)
		_ids[n] = i if i >= 0 else sk.find_bone("mixamorig:" + n)
	return _ids[n]


func _bend(sk: Skeleton3D, n: String, deg: Vector3) -> void:
	var i := _bone(sk, n)
	if i < 0:
		return
	var g := sk.get_bone_global_pose(i)
	var q := (_to_sk * Basis.from_euler(deg * (PI / 180.0)) * _to_sk.inverse())
	g.basis = q * g.basis
	sk.set_bone_global_pose(i, g)


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	_t += get_process_delta_time()
	var still := 0.0 if GameSettings.reduce_motion else 1.0
	var br := sin(_t * 1.15) * still            # a breath takes five and a half seconds
	var sway := sin(_t * 0.31) * still          # his weight goes from one leg to the other
	var see := (sin(_t * 0.17) + 0.6 * sin(_t * 0.071 + 1.0)) * still
	for n: String in POSE:
		var p: Array = POSE[n]
		_bend(sk, n, Vector3(p[0], p[1], p[2]))
	_bend(sk, "Spine", Vector3(0, sway * 2.2, sway * 1.4))
	_bend(sk, "Spine2", Vector3(-1.9 * br, 0, 0))
	_bend(sk, "LeftShoulder", Vector3(0, 0, 1.6 * br))
	_bend(sk, "RightShoulder", Vector3(0, 0, -1.6 * br))
	_bend(sk, "LeftArm", Vector3(1.2 * br, 0, 1.0 * br + 0.8 * sway))
	_bend(sk, "RightArm", Vector3(1.2 * br, 0, -1.0 * br + 0.8 * sway))
	_bend(sk, "Head", Vector3(1.0 + 1.4 * br * 0.5, 13.0 * see, -1.5 * see))
