class_name SkillFX
extends Node3D
## Short effects for skills, captures and level-ups: an expanding glowing ground ring, a rising column of motes and
## floating text. All are cheap (one mesh or one particle system each) and free themselves.

var _life := 0.0
var _dur := 0.8
var _mesh: MeshInstance3D
var _mat: StandardMaterial3D
var _r := 3.0


## A ring of light that grows from the unit to radius r and fades.
static func ring(parent: Node, pos: Vector3, col: Color, r: float = 3.0, dur: float = 0.8) -> void:
	var f := SkillFX.new()
	f._r = r
	f._dur = dur
	parent.add_child(f)
	f.global_position = Vector3(pos.x, 0.06, pos.z)
	var t := TorusMesh.new()
	t.inner_radius = 0.82
	t.outer_radius = 1.0
	t.rings = 32
	t.ring_segments = 4
	f._mat = StandardMaterial3D.new()
	f._mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	f._mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	f._mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	f._mat.albedo_color = col
	t.material = f._mat
	f._mesh = MeshInstance3D.new()
	f._mesh.mesh = t
	f._mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.add_child(f._mesh)


## Glowing motes that rise from a point (captures, level-ups, a Seed growing).
static func burst(parent: Node, pos: Vector3, col: Color, size: float = 1.0) -> void:
	var p := GPUParticles3D.new()
	p.amount = 48
	p.lifetime = 1.4
	p.one_shot = true
	p.explosiveness = 0.85
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 1.2 * size
	pm.direction = Vector3.UP
	pm.spread = 25.0
	pm.initial_velocity_min = 2.0 * size
	pm.initial_velocity_max = 5.0 * size
	pm.gravity = Vector3(0, -1.0, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	var g := Gradient.new()
	g.set_color(0, Color(col.r, col.g, col.b, 1.0))
	g.set_color(1, Color(col.r, col.g, col.b, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.35, 0.35) * size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = FireCrown._soft_dot()
	q.material = m
	p.draw_pass_1 = q
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.get_tree().create_timer(2.0).timeout.connect(p.queue_free)
	ring(parent, pos, col, 4.0 * size, 1.0)


## Floating name over a unit (skill names, "+120 Faith").
static func label(parent: Node, u: Node3D, text: String, col: Color, height: float = -1.0) -> void:
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 72
	l.outline_size = 14
	l.pixel_size = 0.008
	l.modulate = col
	parent.add_child(l)
	var bh: Variant = u.get("bar_height")
	var h: float = height if height > 0.0 else (float(bh) if bh != null else 2.0) + 0.6
	l.global_position = u.global_position + Vector3.UP * h
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "global_position:y", l.global_position.y + 1.4, 1.3)
	tw.tween_property(l, "modulate:a", 0.0, 1.3).set_delay(0.5)
	tw.chain().tween_callback(l.queue_free)


func _process(delta: float) -> void:
	_life += delta
	var u := clampf(_life / _dur, 0.0, 1.0)
	var r := lerpf(0.4, _r, 1.0 - pow(1.0 - u, 2.0))
	scale = Vector3(r, 0.06, r)
	_mat.albedo_color.a = 1.0 - u
	if u >= 1.0:
		queue_free()
