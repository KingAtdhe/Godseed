class_name Projectile
extends Node3D
## Sling stone: flies on a shallow arc from the Slinger's release point to the target, follows it if it moves,
## deals the damage on arrival and kicks up a small puff. Released at the frame the stone leaves the sling in
## AN_Slinger_Attack (the clip's own stone vanishes a few frames later, so the hand-over is seamless).

const SPEED := 16.0  # m/s along the ground
const ARC := 0.12    # peak height per metre of distance

var target: Unit
var damage := 0.0
var attacker: Unit
var _from: Vector3
var _to: Vector3
var _t := 0.0
var _dur := 0.5


static func launch(parent: Node, from: Vector3, t: Unit, dmg: float, by: Unit) -> Projectile:
	var p := Projectile.new()
	p.target = t
	p.damage = dmg
	p.attacker = by
	parent.add_child(p)
	p.global_position = from
	p._from = from
	p._to = p._aim_point()
	p._dur = maxf(0.15, Vector2(p._to.x - from.x, p._to.z - from.z).length() / SPEED)
	return p


func _ready() -> void:
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.05
	s.height = 0.09
	s.radial_segments = 8
	s.rings = 4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.42, 0.4, 0.36)
	mat.roughness = 1.0
	s.material = mat
	m.mesh = s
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
	p.y += 4.0 * ARC * dist * u * (1.0 - u)
	global_position = p
	if u >= 1.0:
		_arrive()


func _arrive() -> void:
	if target != null and is_instance_valid(target) and target.alive:
		target.take_damage(damage, attacker if is_instance_valid(attacker) else null)
	ImpactFX.spawn(get_parent(), global_position, "stone")
	queue_free()
