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

var crown: FireCrown
var drawn := false
var cast_ready_in := 0.0
var _pending_cast := false
var _calm := 0.0


func _ready() -> void:
	super._ready()
	var socket := Unit.find_node_named(self, "FX_FireCrown")
	if socket == null:
		push_warning("Flameborn: FX_FireCrown socket not found, fire crown attached to the unit root")
		socket = self
	elif socket is BoneAttachment3D:
		# the importer wraps the socket empty in a BoneAttachment3D of the same name: use the inner node,
		# which carries the 23 cm offset above the head bone
		for c in socket.get_children():
			if c.name == "FX_FireCrown":
				socket = c
	crown = FireCrown.new()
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


## Fire Burst. Returns false when it is cooling down or he is in the middle of something.
func cast_fire() -> bool:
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
	ImpactFX.spawn(get_parent(), global_position + Vector3.UP * 0.2, "fire", cast_radius)
	for n in get_tree().get_nodes_in_group("units"):
		var o := n as Unit
		if o and o.alive and o.team != team and edge_distance(o) <= cast_radius:
			o.take_damage(cast_damage * (0.5 if o.is_structure else 1.0), self)
