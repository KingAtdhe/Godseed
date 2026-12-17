extends Unit
## Flameborn: adds the fire crown on the FX_FireCrown socket (an empty on the head bone in the GLB, imported by Godot
## as a BoneAttachment3D child, so it follows every head movement) and flares it during the Cast.
## Sword flow: Idle/Walk (sword on back) -> Draw -> CombatIdle <-> Attack -> Sheathe -> Idle.
## In battle he draws before his first blow, sheathes before he walks again or after a few calm seconds, and
## `cast_fire()` is his ability: he throws a burst of fire that burns every enemy around him.

## Ability: Fire Burst.
@export var cast_damage: float = 70.0
@export var cast_radius: float = 4.5
@export var cast_cooldown: float = 12.0
## Time into the Cast clip when the fire leaves his fists (frame 21 of 52 at 30 fps).
@export var cast_hit_time: float = 0.7
## Sheathe after this long with no enemy within aggro range.
@export var calm_time: float = 4.0

## FX_FireCrown's translation under the head joint in Flameborn_anim.glb (bone space).
const CROWN_OFFSET := Vector3(0.0, 0.2303, -0.01)

var crown: FireCrown
var drawn := false
var cast_ready_in := 0.0
var _pending_cast := false
var _calm := 0.0
## Where the Fire Burst lands (aimed by dragging in the battle); null = around him.
var _aim: Variant = null
## The burst is thrown at most this far.
const CAST_REACH := 9.0
## The player has this long to aim a ready Fire Burst before he throws it himself.
const SELF_CAST := 4.0
var _wait_t := 0.0


func _ready() -> void:
	super._ready()
	# Godot 4.3's glTF import drops the FX_FireCrown empty (a non-joint child of the head joint), so the socket is
	# rebuilt here: a BoneAttachment3D on `head` plus the empty's offset from the GLB (23 cm up, 1 cm forward).
	var socket: Node = Unit.find_node_named(self, "FX_FireCrown")
	if socket == null:
		var skel := Unit.find_skeleton(self)
		if skel != null and skel.find_bone("head") >= 0:
			var att := BoneAttachment3D.new()
			att.bone_name = "head"
			skel.add_child(att)
			var s := Node3D.new()
			s.name = "FX_FireCrown"
			s.position = CROWN_OFFSET
			att.add_child(s)
			socket = s
		else:
			push_warning("Flameborn: no head bone, fire crown attached to the unit root")
			socket = self
	crown = FireCrown.new()
	crown.ring_radius = 0.12   # flames rise all round the top of the helm: a crown, not a torch
	crown.flame_size = 0.17
	crown.flame_count = 48
	crown.flame_life = 0.55
	crown.rise_speed = 0.75
	crown.intensity = 0.7
	socket.add_child(crown)


func play(s: String, blend: float = -1.0) -> void:
	super.play(s, blend)
	if crown:
		crown.flare(1.8 if s == "Cast" else 1.0)


## True while the greatsword is in his hands.
func sword_drawn() -> bool:
	return drawn


func _idle_state() -> String:
	return "CombatIdle" if drawn else "Idle"


func _ready_to_attack() -> bool:
	if drawn:
		return true
	play_action("Draw")
	return false


func _move_state() -> String:
	return "CombatIdle" if drawn else "Walk"


func _ready_to_move() -> bool:
	if not drawn:
		return true
	# a short step after a target that is just out of reach: keep the sword out instead of sheathe-walk-draw
	if order == Order.ATTACK and target != null and is_instance_valid(target) \
			and edge_distance(target) < attack_range + 2.5:
		return true
	play_action("Sheathe")
	return false


func _on_action_done(s: String) -> void:
	match s:
		"Draw":
			drawn = true
		"Sheathe":
			drawn = false
		"Cast":
			if crown:
				crown.flare(1.0)
	# a Fire Burst asked for mid-swing or with the sword out: throw it as soon as the hands are free
	if _pending_cast and s != "Cast" and alive:
		if drawn:
			play_action("Sheathe")
		else:
			_pending_cast = false
			_start_cast()


func _physics_process(delta: float) -> void:
	cast_ready_in = maxf(0.0, cast_ready_in - delta)
	super._physics_process(delta)
	if not ai_enabled or not alive or busy():
		return
	# left alone he throws the Fire Burst himself, a few seconds after it is ready, into the thick of them
	if can_cast():
		var near := 0
		var e := find_enemy(CAST_REACH)
		if e != null and not e.is_structure:
			for n in get_tree().get_nodes_in_group("units"):
				var o := n as Unit
				if o and o.alive and o.team != team and o.global_position.distance_to(e.global_position) <= cast_radius:
					near += 1
		_wait_t = _wait_t + delta if near >= 2 else 0.0
		if _wait_t >= SELF_CAST:
			_wait_t = 0.0
			cast_fire_at(e.global_position)
			return
	# put the sword away when the fight is over
	if drawn and order == Order.NONE and find_enemy(aggro_range) == null:
		_calm += delta
		if _calm > calm_time:
			_calm = 0.0
			play_action("Sheathe")
	else:
		_calm = 0.0


func can_cast() -> bool:
	return alive and ai_enabled and cast_ready_in <= 0.0 and not _pending_cast


## Fire Burst aimed at a point on the ground (clamped to CAST_REACH): he turns to it and throws the fire there.
func cast_fire_at(p: Vector3) -> bool:
	var d := p - global_position
	d.y = 0.0
	if d.length() > CAST_REACH:
		p = global_position + d.normalized() * CAST_REACH
	if not can_cast():
		return false
	_aim = Vector3(p.x, 0.0, p.z)
	if d.length() > 0.3:
		rotation.y = atan2(-d.x, -d.z)
	return cast_fire(true)


## Fire Burst. Returns false when it is cooling down or he is in the middle of something.
func cast_fire(aimed: bool = false) -> bool:
	if not aimed:
		_aim = null
	if not can_cast():
		return false
	cast_ready_in = cast_cooldown
	if busy() or drawn:
		_pending_cast = true  # the Cast is thrown with bare fists: finish the swing, sheathe, then cast
		if drawn and not busy():
			play_action("Sheathe")
	else:
		_start_cast()
	return true


func _on_died() -> void:
	_pending_cast = false
	if crown:
		crown.extinguish()


func _start_cast() -> void:
	play_action("Cast", [[cast_hit_time, _cast_burst]])


func _cast_burst() -> void:
	var c: Vector3 = _aim if _aim != null else global_position
	if _aim != null:
		# a streak of fire from his fists to the target, then the burst there
		ImpactFX.spawn(get_parent(), global_position.lerp(c, 0.5) + Vector3.UP * 0.4, "fire", 1.2)
	ImpactFX.spawn(get_parent(), c + Vector3.UP * 0.2, "fire", cast_radius)
	SfxBus.play_at("fire_burst", c)
	for n in get_tree().get_nodes_in_group("units"):
		var o := n as Unit
		if o == null or not o.alive or o.team == team:
			continue
		var dist := Vector2(o.global_position.x - c.x, o.global_position.z - c.z).length() - o.radius
		if dist <= cast_radius:
			o.take_damage(cast_damage * (0.5 if o.is_structure else 1.0), self)
	_aim = null
