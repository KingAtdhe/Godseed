class_name SkillFX
extends Node3D
## Short effects for skills, captures and level-ups: an expanding glowing ground ring, a rising column of motes and
## floating text. All are cheap (one mesh or one particle system each) and free themselves.

var _life := 0.0
var _dur := 0.8
var _mesh: MeshInstance3D
var _mat: StandardMaterial3D
var _r := 3.0
var _turn := 0.0


## The ground circle of a god's domain.
static func circle_of(dm: String) -> String:
	return "circle_" + dm if dm in ["ember", "tide", "verdant", "umbra", "aurum"] else "ring_shock"


## A ring of light that grows from the unit to radius r and fades. paint: drawn over the ground instead of added to
## it (added light all but vanishes on snow and sunlit grass; champions' skills paint theirs).
static func ring(parent: Node, pos: Vector3, col: Color, r: float = 3.0, dur: float = 0.8, sprite: String = "ring_shock",
		paint := false) -> SkillFX:
	var f := SkillFX.new()
	f._r = r
	f._dur = dur
	f._turn = 0.9 if sprite.begins_with("circle") else 0.0
	parent.add_child(f)
	f.global_position = Vector3(pos.x, 0.06, pos.z)   # over the ground, the caravan road (0.02) and the vault floor
	# a god's circle is painted, not added: added light all but vanished over sunlit grass
	var painted := sprite.begins_with("circle") or paint
	f._mesh = UiSkin.decal(sprite, Color(col.r, col.g, col.b) * 1.25 if painted else col, not painted)
	f._mat = f._mesh.material_override
	f.add_child(f._mesh)
	return f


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
	q.size = Vector2(0.6, 0.6) * size   # the sparkle's core is small inside its picture
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = UiSkin.fx("sparkle")
	q.material = m
	p.draw_pass_1 = q
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.get_tree().create_timer(2.0).timeout.connect(p.queue_free)
	ring(parent, pos, col, 4.0 * size, 1.0)


## Floating name over a unit (skill names, "+120 Faith"). Its size is set for the battle's usual view (30 m or more
## away) and shrinks for a camera zoomed in closer (down to 55% at 16 m and nearer), so a close look is not one big word.
static func label(parent: Node, u: Node3D, text: String, col: Color, height: float = -1.0) -> void:
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 72
	l.outline_size = 14
	l.modulate = col
	parent.add_child(l)
	var bh: Variant = u.get("bar_height")
	var h: float = height if height > 0.0 else (float(bh) if bh != null else 2.0) + 0.6
	l.global_position = u.global_position + Vector3.UP * h
	var cam := l.get_viewport().get_camera_3d()
	var k := 1.0 if cam == null else clampf(cam.global_position.distance_to(l.global_position) / 30.0, 0.55, 1.0)
	l.pixel_size = 0.008 * k
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "global_position:y", l.global_position.y + 1.4 * k, 1.3)
	tw.tween_property(l, "modulate:a", 0.0, 1.3).set_delay(0.5)
	tw.chain().tween_callback(l.queue_free)


func _process(delta: float) -> void:
	_life += delta
	var u := clampf(_life / _dur, 0.0, 1.0)
	# a god's circle opens fast, stands and turns, then fades; the plain ring keeps racing outward
	var grow := 1.0 - pow(1.0 - minf(u * 2.8, 1.0), 3.0) if _turn != 0.0 else 1.0 - pow(1.0 - u, 2.0)
	var r := lerpf(0.4, _r, grow)
	scale = Vector3(r, 1, r) * 1.2
	if _turn != 0.0:
		_mesh.rotation.y += _turn * delta
	_mat.albedo_color.a = 1.0 - (u * u * u if _turn != 0.0 else u)
	if u >= 1.0:
		queue_free()
