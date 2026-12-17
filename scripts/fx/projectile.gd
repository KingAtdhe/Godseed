class_name Projectile
extends Node3D
## Missiles: sling stones (Slinger), arrows (archers), crossbow bolts, siege boulders and spell sparks.
## Each flies on an arc from the release point to the target, follows it if it moves and deals the damage on
## arrival. Boulders fly high and also hit everything within 1.8 m of the impact; sparks glow (casters).

const SPEED := {"stone": 16.0, "arrow": 24.0, "bolt": 30.0, "boulder": 11.0, "spark": 14.0}
const ARC := {"stone": 0.12, "arrow": 0.1, "bolt": 0.04, "boulder": 0.35, "spark": 0.06}  # peak height per metre

var target: Unit
var damage := 0.0
var attacker: Unit
var kind := "stone"
var _from: Vector3
var _to: Vector3
var _t := 0.0
var _dur := 0.5
var _prev: Vector3


static func launch(parent: Node, from: Vector3, t: Unit, dmg: float, by: Unit, k: String = "stone") -> Projectile:
	var p := Projectile.new()
	p.target = t
	p.damage = dmg
	p.attacker = by
	p.kind = k if SPEED.has(k) else "stone"
	parent.add_child(p)
	p.global_position = from
	p._from = from
	p._prev = from
	p._to = p._aim_point()
	p._dur = maxf(0.15, Vector2(p._to.x - from.x, p._to.z - from.z).length() / SPEED[p.kind])
	return p


func _ready() -> void:
	var m := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.roughness = 1.0
	match kind:
		"arrow", "bolt":
			var c := CylinderMesh.new()
			c.top_radius = 0.012
			c.bottom_radius = 0.012
			c.height = 0.75 if kind == "arrow" else 0.45
			c.radial_segments = 5
			c.rings = 1
			mat.albedo_texture = load("res://art/textures/T_Bark.png")
			mat.albedo_color = Color(1.1, 1.0, 0.85)
			c.material = mat
			m.mesh = c
			m.rotation.x = PI * 0.5  # along -Z, the way it flies (look_at below)
		"boulder":
			var s := SphereMesh.new()
			s.radius = 0.32
			s.height = 0.56
			s.radial_segments = 8
			s.rings = 5
			mat.albedo_texture = load("res://art/textures/T_Rock.png")
			mat.albedo_color = Color(0.9, 0.87, 0.82)
			s.material = mat
			m.mesh = s
		"spark":
			var s := SphereMesh.new()
			s.radius = 0.14
			s.height = 0.28
			s.radial_segments = 10
			s.rings = 5
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_color = Color(0.65, 0.9, 1.0)
			mat.emission_enabled = true
			mat.emission = Color(0.55, 0.85, 1.0)
			mat.emission_energy_multiplier = 3.0
			s.material = mat
			m.mesh = s
			var star := Sprite3D.new()   # a painted sparkle round the bright core
			star.texture = UiSkin.fx("sparkle")
			star.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			star.modulate = Color(0.65, 0.9, 1.0)
			star.pixel_size = 1.3 / maxf(1.0, star.texture.get_width())
			add_child(star)
		_:
			var s := SphereMesh.new()
			s.radius = 0.05
			s.height = 0.09
			s.radial_segments = 8
			s.rings = 4
			mat.albedo_texture = load("res://art/textures/T_Rock.png")
			mat.albedo_color = Color(0.85, 0.82, 0.76)
			s.material = mat
			m.mesh = s
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)


func _aim_point() -> Vector3:
	if target != null and is_instance_valid(target):
		return target.global_position + Vector3.UP * minf(1.1, target.bar_height * 0.5)
	return _to


func _process(delta: float) -> void:
	_t += delta
	var u := clampf(_t / _dur, 0.0, 1.0)
	if target != null and is_instance_valid(target) and target.alive:
		_to = _aim_point()
	var p := _from.lerp(_to, u)
	var dist := Vector2(_to.x - _from.x, _to.z - _from.z).length()
	p.y += 4.0 * ARC[kind] * dist * u * (1.0 - u)
	global_position = p
	if (kind == "arrow" or kind == "bolt") and p.distance_to(_prev) > 0.001:
		look_at(p + (p - _prev), Vector3.UP)
	_prev = p
	if u >= 1.0:
		_arrive()


func _arrive() -> void:
	var by: Unit = attacker if is_instance_valid(attacker) else null
	if kind == "boulder":
		# splash: everything of the other side within 1.8 m, the target in full and the rest at half
		for n in get_tree().get_nodes_in_group("units"):
			var o := n as Unit
			if o == null or not o.alive or (by != null and o.team == by.team):
				continue
			var d := Vector2(o.global_position.x - global_position.x, o.global_position.z - global_position.z).length()
			if o == target or d < 1.8 + o.radius:
				o.take_damage(damage if o == target else damage * 0.5, by)
		ImpactFX.spawn(get_parent(), Vector3(global_position.x, 0.2, global_position.z), "dust", 1.6)
		SfxBus.play_at("boulder", global_position)
	else:
		# the sound of the missile first: the plain blow of the damage behind it is then dropped (Sfx limits)
		SfxBus.play_at("arrow_hit" if kind in ["arrow", "bolt"] else "hit_light", global_position)
		if target != null and is_instance_valid(target) and target.alive:
			target.take_damage(damage, by)
		ImpactFX.spawn(get_parent(), global_position, "stone" if kind != "spark" else "hit")
	queue_free()
