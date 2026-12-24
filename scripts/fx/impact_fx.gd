class_name ImpactFX
extends GPUParticles3D
## One-shot particle bursts, built in code and freed when done:
##   "hit"   - weapon blow on a troop: hot sparks
##   "dust"  - blow on a structure, Ram impact, a body or a part hitting the ground: brown dust puffs
##   "stone" - sling stone landing: small dust puff with grit
##   "fire"  - Flameborn's Fire Burst: a ring of flame racing outward along the ground (size = radius)
## ImpactFX.spawn(parent, world_position, kind, size)

## The battlefield's land, which keeps the marks of the blows (BattleGround sets itself; no class name here: the Game
## autoload compiles this script).
static var ground: Node

var kind := "hit"
var size := 1.0


static func spawn(parent: Node, pos: Vector3, k: String, s: float = 1.0) -> ImpactFX:
	if parent == null:
		return null
	var fx := ImpactFX.new()
	fx.kind = k
	fx.size = s
	parent.add_child(fx)
	fx.global_position = pos
	if is_instance_valid(ground):
		ground.call("scar", pos, s, k)
	return fx


func _ready() -> void:
	one_shot = true
	explosiveness = 1.0
	local_coords = false
	var pm := ParticleProcessMaterial.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true  # ramp colours are authored in sRGB; without this they render washed out
	mat.albedo_texture = UiSkin.fx({"hit": "sparkle", "fire": "flame"}.get(kind, "smoke"))
	var quad := QuadMesh.new()
	var ramp := Gradient.new()
	var light_col := Color.BLACK

	match kind:
		"hit":
			amount = 14
			lifetime = 0.32
			transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY     # thin streaks that fly apart
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
			pm.emission_sphere_radius = 0.08
			pm.direction = Vector3(0, 1, 0)
			pm.spread = 120.0
			pm.initial_velocity_min = 2.5
			pm.initial_velocity_max = 6.0
			pm.gravity = Vector3(0, -11.0, 0)
			pm.scale_min = 0.5
			pm.scale_max = 1.0
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			mat.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			quad.size = Vector2(0.05, 0.34) * size
			ramp.set_color(0, Color(1.0, 0.96, 0.8, 1.0))
			ramp.set_color(1, Color(1.0, 0.36, 0.06, 0.0))
			light_col = Color(1.0, 0.6, 0.25)
		"dust", "stone":
			var small := kind == "stone"
			amount = 10 if small else 18
			lifetime = 0.9 if small else 1.4
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
			pm.emission_sphere_radius = (0.1 if small else 0.35) * size
			pm.direction = Vector3(0, 1, 0)
			pm.spread = 70.0
			pm.initial_velocity_min = 0.4 * size
			pm.initial_velocity_max = (1.0 if small else 1.6) * size
			pm.gravity = Vector3(0, -0.6, 0)
			pm.damping_min = 1.0
			pm.damping_max = 2.0
			pm.angle_min = -180.0
			pm.angle_max = 180.0
			pm.scale_min = 0.7
			pm.scale_max = 1.3
			_grow_curve(pm, 0.5, 1.6)
			quad.size = Vector2(0.5, 0.5) * size * (0.6 if small else 1.0)
			ramp.set_color(0, Color(0.4, 0.33, 0.24, 0.8))
			ramp.set_color(1, Color(0.36, 0.31, 0.24, 0.0))
		"fire":
			amount = 70
			lifetime = 0.8
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
			pm.emission_ring_axis = Vector3(0, 1, 0)
			# born on a ring already: seventy flames starting in one spot were a single yellow ball
			pm.emission_ring_radius = maxf(0.4, size * 0.4)
			pm.emission_ring_inner_radius = pm.emission_ring_radius * 0.35
			pm.emission_ring_height = 0.1
			pm.direction = Vector3(1, 0, 0)
			pm.spread = 180.0
			pm.flatness = 1.0  # stays on the ground plane
			pm.initial_velocity_min = size * 0.45 / lifetime
			pm.initial_velocity_max = size * 0.85 / lifetime
			pm.gravity = Vector3(0, 1.5, 0)
			pm.angle_min = -18.0   # tongues of flame stand up
			pm.angle_max = 18.0
			pm.scale_min = 0.7
			pm.scale_max = 1.2
			_grow_curve(pm, 0.6, 1.4)
			# normal blending: additive flames wash out to cream on the light steppe ground
			quad.size = Vector2(1.3, 1.5)
			quad.center_offset = Vector3(0, 0.62, 0)     # they stand on the ground (the earth cut their feet off in a straight line)
			ramp.set_color(0, Color(1.0, 0.9, 0.5, 0.95))
			ramp.set_color(1, Color(0.18, 0.16, 0.15, 0.0))   # ends as thin smoke
			ramp.add_point(0.25, Color(1.0, 0.5, 0.06, 0.9))
			ramp.add_point(0.55, Color(0.85, 0.18, 0.02, 0.7))
			ramp.add_point(0.8, Color(0.3, 0.12, 0.06, 0.35))
			light_col = Color(1.0, 0.45, 0.1)

	if kind in ["hit", "dust", "fire"]:
		_flash()
	if kind == "fire":
		mat.albedo_color = Color(1.6, 1.4, 1.2)   # hot enough to glow over bright ground
	var ramp_tex := GradientTexture1D.new()
	ramp_tex.gradient = ramp
	pm.color_ramp = ramp_tex
	process_material = pm
	quad.material = mat
	draw_pass_1 = quad
	var reach := maxf(size, 1.0) * 3.0
	visibility_aabb = AABB(Vector3(-reach, -1.0, -reach), Vector3(reach * 2.0, reach + 2.0, reach * 2.0))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	if light_col != Color.BLACK:
		var l := OmniLight3D.new()
		l.light_color = light_col
		l.light_energy = 3.0 if kind == "fire" else 1.2
		l.omni_range = size * 1.6 if kind == "fire" else 2.0
		l.position.y = 0.4
		add_child(l)
		create_tween().tween_property(l, "light_energy", 0.0, lifetime)

	emitting = true
	get_tree().create_timer(lifetime + 0.5).timeout.connect(queue_free)


## One painted picture at the heart of the blow: a star of sparks, a kick of earth, a scorched ring.
func _flash() -> void:
	if GameSettings.quality != "high":
		return
	if kind == "fire":
		var d := UiSkin.decal("ring_shock", Color(1.0, 0.5, 0.15, 0.9), true)
		d.position.y = 0.05
		d.scale = Vector3(0.5, 1, 0.5)
		add_child(d)
		var tf := create_tween().set_parallel(true)
		tf.tween_property(d, "scale", Vector3(size, 1, size) * 1.25, lifetime * 0.8).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tf.tween_property(d.material_override, "albedo_color:a", 0.0, lifetime)
		return
	var s := Sprite3D.new()
	s.texture = UiSkin.fx("sparks" if kind == "hit" else "dust")
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.shaded = false
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.pixel_size = (0.62 if kind == "hit" else 1.5) * size / maxf(1.0, s.texture.get_width())
	s.modulate = Color(1.0, 0.82, 0.5, 0.9) if kind == "hit" else Color(0.5, 0.42, 0.32, 0.75)
	if kind == "hit":
		s.rotation.z = randf() * TAU
	else:
		s.position.y = 0.35 * size
	add_child(s)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(s, "scale", Vector3.ONE * 1.6, lifetime * 0.5)
	tw.tween_property(s, "modulate:a", 0.0, lifetime * 0.5)


static func _grow_curve(pm: ParticleProcessMaterial, a: float, b: float) -> void:
	var c := Curve.new()
	c.max_value = maxf(a, b)
	c.add_point(Vector2(0.0, a))
	c.add_point(Vector2(1.0, b))
	var t := CurveTexture.new()
	t.curve = c
	pm.scale_curve = t
