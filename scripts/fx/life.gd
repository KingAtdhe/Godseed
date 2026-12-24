class_name Life
extends RefCounted
## Ambient motion (art direction step 4: "every screen keeps at least three small things moving"). All cheap on
## phones: GPU particles and vertex shaders, no physics, no per-frame scripts.
##   smoke(parent, at)                    chimney / camp smoke
##   banner(parent, at, colour, h)        a pole with a cloth that waves in the wind (vertex shader)
##   birds(parent, centre, r, h, n)       a flock circling (one MultiMesh, positions in the vertex shader)
##   weather(parent, biome, centre, size) biome particles over a battle: pollen, dust, snow, mist, embers
## Low quality: no birds, no weather, half the smoke.

const BANNER := preload("res://shaders/banner.gdshader")
const BIRDS := preload("res://shaders/birds.gdshader")

static var _smoke_draw: QuadMesh

static func high() -> bool:
	return GameSettings.quality == "high" and not GameSettings.reduce_motion


static func _particle_quad(size: float, emissive: bool = false, sprite: String = "smoke") -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if emissive else BaseMaterial3D.BLEND_MODE_MIX
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = UiSkin.fx(sprite)
	m.disable_receive_shadows = true
	q.material = m
	return q


static func _ramp(cols: PackedColorArray, offs: PackedFloat32Array) -> GradientTexture1D:
	var g := Gradient.new()
	g.colors = cols
	g.offsets = offs
	var t := GradientTexture1D.new()
	t.gradient = g
	return t


static func _grow(a: float, b: float) -> CurveTexture:
	var c := Curve.new()
	c.add_point(Vector2(0, a))
	c.add_point(Vector2(1, b))
	var t := CurveTexture.new()
	t.curve = c
	return t


## Slow grey smoke rising and drifting with the wind.
static func smoke(parent: Node3D, at: Vector3, scale: float = 1.0) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "Smoke"
	p.amount = 12 if high() else 6
	p.lifetime = 4.5
	p.preprocess = 4.5
	p.randomness = 0.4
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.15, 1, 0)
	pm.spread = 10.0
	pm.initial_velocity_min = 0.5 * scale
	pm.initial_velocity_max = 0.8 * scale
	pm.gravity = Vector3(0.3, 0.08, 0.1) * scale
	pm.scale_min = 0.8 * scale
	pm.scale_max = 1.3 * scale
	pm.scale_curve = _grow(0.5, 2.4)
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.color_ramp = _ramp(PackedColorArray([Color(0.7, 0.67, 0.64, 0.0), Color(0.72, 0.69, 0.66, 0.42),
			Color(0.8, 0.78, 0.76, 0.0)]), PackedFloat32Array([0.0, 0.18, 1.0]))
	p.process_material = pm
	if _smoke_draw == null:
		_smoke_draw = _particle_quad(1.5)
	p.draw_pass_1 = _smoke_draw
	p.visibility_aabb = AABB(Vector3(-4, -1, -4) * scale, Vector3(8, 14, 8) * scale)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = at
	parent.add_child(p)
	return p


## A wooden pole with a cloth in `colour` that waves (vertex shader; the cloth's free edge moves most).
static func banner(parent: Node3D, at: Vector3, colour: Color, h: float = 4.0, yaw: float = 0.0) -> Node3D:
	var root := Node3D.new()
	root.name = "Banner"
	root.position = at
	root.rotation.y = yaw
	parent.add_child(root)
	var pole := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.05
	cm.bottom_radius = 0.07
	cm.height = h
	cm.radial_segments = 6
	pole.mesh = cm
	pole.material_override = MapProps.tmat("T_WoodPlanks", 1.0)
	pole.position.y = h * 0.5
	root.add_child(pole)
	var cloth := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(h * 0.32, h * 0.5)
	pm.subdivide_width = 6
	pm.subdivide_depth = 6
	pm.orientation = PlaneMesh.FACE_Z
	cloth.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = BANNER
	m.set_shader_parameter("colour", colour)
	m.set_shader_parameter("width", h * 0.32)
	m.set_shader_parameter("weave", load("res://art/textures/T_Cloth.png"))
	cloth.material_override = m
	cloth.position = Vector3(h * 0.16 + 0.06, h - h * 0.27, 0)
	cloth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(cloth)
	return root


## A flock circling over `centre`: n small birds, each on its own circle, height and speed (INSTANCE_CUSTOM),
## moved and flapped entirely in the vertex shader.
static func birds(parent: Node3D, centre: Vector3, radius: float, height: float, n: int = 7) -> MultiMeshInstance3D:
	if not high():
		return null
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# a flat V: body at the origin, wings along +-X (flapped by |x| in the shader), facing -Z
	var pts := [Vector3(0, 0, -0.25), Vector3(-0.9, 0, 0.15), Vector3(0, 0, 0.1),
			Vector3(0, 0, -0.25), Vector3(0, 0, 0.1), Vector3(0.9, 0, 0.15)]
	for v in pts:
		st.set_normal(Vector3.UP)
		st.add_vertex(v)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = st.commit()
	mm.instance_count = n
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in n:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(rng.randf() * TAU, radius * rng.randf_range(0.6, 1.1),
				height + rng.randf_range(-2.0, 3.0), rng.randf_range(0.18, 0.3) * (1.0 if rng.randf() < 0.8 else -1.0)))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Birds"
	mmi.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = BIRDS
	mmi.material_override = m
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.position = centre
	mmi.custom_aabb = AABB(Vector3(-radius * 1.3, 0, -radius * 1.3), Vector3(radius * 2.6, height + 6.0, radius * 2.6))
	parent.add_child(mmi)
	return mmi


## Biome particles drifting over a battle (`size` metres square round `centre`).
static func weather(parent: Node3D, biome: String, centre: Vector3, size: float = 60.0) -> GPUParticles3D:
	if not high():
		return null
	var p := GPUParticles3D.new()
	p.name = "Weather"
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(size * 0.5, 0.5, size * 0.5)
	var emissive := false
	var sprite := "ember"
	var quad := 0.12
	match biome:
		"snow":
			p.amount = 420
			p.lifetime = 7.0
			pm.emission_box_extents.y = 6.0
			pm.direction = Vector3(0.2, -1, 0.1)
			pm.initial_velocity_min = 0.8
			pm.initial_velocity_max = 1.4
			pm.gravity = Vector3(0.15, -0.3, 0)
			pm.turbulence_enabled = true
			pm.turbulence_noise_strength = 0.6
			pm.color = Color(1, 1, 1, 0.95)
			pm.emission_box_extents = Vector3(size * 0.32, 6.0, size * 0.32)
			quad = 0.11      # (soft flakes the size of a thumb; the painted six-armed stars were as big as heads)
			pm.scale_min = 0.5
			pm.scale_max = 1.5
			p.position = centre + Vector3(0, 9, 0)
		"ember":
			p.amount = 160
			p.lifetime = 5.0
			pm.direction = Vector3(0, 1, 0)
			pm.spread = 25.0
			pm.initial_velocity_min = 0.4
			pm.initial_velocity_max = 1.1
			pm.gravity = Vector3(0.1, 0.25, 0)
			pm.turbulence_enabled = true
			pm.turbulence_noise_strength = 1.2
			pm.color_ramp = _ramp(PackedColorArray([Color(1.0, 0.5, 0.1, 0.0), Color(1.0, 0.55, 0.15, 1.0),
					Color(1.0, 0.3, 0.05, 0.0)]), PackedFloat32Array([0.0, 0.15, 1.0]))
			emissive = true
			quad = 0.34
			p.position = centre + Vector3(0, 0.3, 0)
		"marsh":
			# gnats and glow-worms over the wet ground (its mist lies on the land itself: battle_ground.gdshader)
			p.amount = 90
			p.lifetime = 6.0
			pm.emission_box_extents.y = 0.9
			pm.direction = Vector3(1, 0.3, 0.4)
			pm.spread = 80.0
			pm.initial_velocity_min = 0.1
			pm.initial_velocity_max = 0.45
			pm.gravity = Vector3.ZERO
			pm.turbulence_enabled = true
			pm.turbulence_noise_strength = 0.9
			pm.scale_min = 0.5
			pm.scale_max = 1.3
			pm.color_ramp = _ramp(PackedColorArray([Color(0.86, 0.95, 0.40, 0.0), Color(0.92, 1.0, 0.50, 0.95), Color(0.5, 0.6, 0.2, 0.15),
					Color(0.92, 1.0, 0.50, 0.9), Color(0.8, 0.9, 0.4, 0.0)]), PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0]))
			emissive = true
			quad = 0.16
			p.position = centre + Vector3(0, 1.0, 0)
		_:  # grass and steppe: pollen / dust motes in the light
			p.amount = 70
			p.lifetime = 8.0
			pm.emission_box_extents.y = 2.0
			pm.direction = Vector3(1, 0.2, 0.4)
			pm.spread = 40.0
			pm.initial_velocity_min = 0.2
			pm.initial_velocity_max = 0.5
			pm.gravity = Vector3(0, 0.02, 0)
			pm.turbulence_enabled = true
			pm.turbulence_noise_strength = 0.5
			var c := Color(1.0, 0.95, 0.75) if biome == "grass" else Color(0.95, 0.85, 0.65)
			pm.color_ramp = _ramp(PackedColorArray([Color(c, 0.0), Color(c, 0.75), Color(c, 0.0)]),
					PackedFloat32Array([0.0, 0.5, 1.0]))
			quad = 0.17
			p.position = centre + Vector3(0, 1.5, 0)
	p.preprocess = p.lifetime
	p.process_material = pm
	p.draw_pass_1 = _particle_quad(quad, emissive, sprite)
	p.visibility_aabb = AABB(Vector3(-size * 0.6, -12, -size * 0.6), Vector3(size * 1.2, 26, size * 1.2))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	return p
