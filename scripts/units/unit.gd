class_name Unit
extends Node3D
## One GODSEED unit: instances the animated GLB from res://art and plays its clips by state name.
## Clips are named AN_<Unit>_<State> (e.g. AN_Militia_Walk). All clips are in place: the unit node itself moves at
## `move_speed` while the Walk/Move clip plays, so the feet stay planted on the ground.
##
## Gameplay (off until `setup_battle()` is called, so the showcase only plays clips):
##   order_move(point) / order_attack(unit) / stop(), take_damage(), auto-acquire of enemies within `aggro_range`,
##   retaliation when hit, attack timing taken from the clip (`hit_time` = the frame the blow lands), death + cleanup.

signal state_finished(state: String)
signal died(unit: Unit)
signal damaged(unit: Unit, amount: float)

enum Order { NONE, MOVE, ATTACK }

@export var model_scene: PackedScene
## Offset of the model inside the unit (the Ember Seed sits 0.528 m up, in its altar cup).
@export var model_offset: Vector3 = Vector3.ZERO
## Clip prefix, e.g. "AN_Militia_".
@export var clip_prefix: String = ""
## Ground speed (m/s) the Walk/Move cycle was authored for.
@export var move_speed: float = 1.0
## Ground speed (m/s) of the Run clip at 1x (0: this unit has none and hurries its walk).
@export var run_speed: float = 0.0
## States whose clips loop.
@export var looping_states: PackedStringArray = ["Idle", "Walk", "Move", "Run", "CombatIdle"]
@export var start_state: String = "Idle"
## Cross-fade between states (s).
@export var blend_time: float = 0.15

@export_group("Gameplay")
@export var display_name: String = ""
@export var max_hp: float = 100.0
## Damage per blow (0 = this unit never attacks, e.g. the Ember Seed).
@export var damage: float = 10.0
## Reach, measured edge to edge (distance between the two units minus both radii).
@export var attack_range: float = 1.5
## Minimum time between the starts of two attacks (s).
@export var attack_cooldown: float = 2.0
## Time into the Attack clip when the blow lands / the stone is released (s).
@export var hit_time: float = 0.7
## Idle units engage enemies that come this close.
@export var aggro_range: float = 7.0
## Footprint radius (separation and reach).
@export var radius: float = 0.5
## Health-bar height above the ground.
@export var bar_height: float = 2.2
## Buildings: never move, never attack, play Hit when damaged and stay on the field when destroyed.
@export var is_structure: bool = false
## Throws a projectile at the release instead of hitting directly.
@export var ranged: bool = false
## Damage multiplier against structures (the Ram).
@export var structure_multiplier: float = 1.0
## Auto-acquires only structures (the Ram ignores troops unless ordered).
@export var siege_only: bool = false
@export var turn_speed: float = 8.0
## GDD troop class: infantry, cavalry, archers, siege, hero (counters in UnitDefs.counter).
@export var unit_class: String = "infantry"
## Damage taken is scaled by 100 / (100 + defence) (GDD combat formula).
@export var defence: float = 0.0
## Elite trait: berserk (more damage as health falls), phalanx and veiled (take less), swift,
## regrow (mends itself).
@export var elite_trait: String = ""
## Siege units deal this share of their damage to troops (the Rootbreaker Treants fight at full strength).
@export var siege_vs_troops: float = 0.5
## Champion / god active skill (strike, volley, heal, guard, rally) and its name; fires on round 5, then every 10 s.
@export var skill: String = ""
@export var skill_name: String = ""
## Strength of the skill (a champion's rarity).
@export var skill_power: float = 1.0
## The elites' traits: share of damage taken, the Ashborn's rage at death's door, the Treants' mending a second.
const TRAIT_TAKEN := {"phalanx": 0.85, "veiled": 0.7}
const TRAIT_DEALT := {"swift": 1.2}
const BERSERK := 0.5
const REGROW := 0.01
## Dreamweavers: enemies within 6 m deal 10% less damage while they stay near.
@export var weaken_aura: bool = false
## Projectile for ranged units: stone, arrow, bolt, boulder, spark.
@export var projectile_kind: String = "stone"
## Uniform scale of the model inside the unit.
@export var model_scale: float = 1.0
## How a built unit attacks: slash (melee clip), shoot (bow clip), cast (spell clip).
@export var attack_style: String = "slash"

var anim: AnimationPlayer
var model: Node3D
var state: String = ""

var team: int = 0
var hp: float = 100.0
var alive: bool = true
var ai_enabled: bool = false
var selected: bool = false:
	set(v):
		selected = v
		_update_ring()

var order: Order = Order.NONE
var move_point: Vector3
var target: Unit

var _cooldown := 0.0
var _action := ""            # one-shot clip that locks the unit until it finishes (Attack, Draw, Cast...)
var _action_t := 0.0
var _action_len := 0.0
var _events: Array = []      # [[time, Callable], ...] fired while the action plays
var _ring: MeshInstance3D
static var _ring_mesh: PlaneMesh
var _stuck_t := 0.0
var _last_dist := INF
var _chase_t := 0.0
var _chase_best := INF
## Playback speed per state (rigged units match their walk cycle to their ground speed).
var clip_speed := {}
var _speed0 := 0.0   # ground speed the walk was matched to
## Timed buffs from champion skills: damage_mult / guard_mult and the time they run out.
var damage_mult := 1.0
var guard_mult := 1.0
var _buff_t := 0.0
var _skill_t := 5.0
var rest_overlay: Material = null  # an overlay a unit keeps between hit flashes (the Ascended look)
var skill_every := 10.0          # seconds between champion skills (a 5-star champion: 5)
var weak_t := 0.0            # > 0: this unit's blows are 10% weaker (a Dreamweaver is near)
var _aura_t := 0.0


func _ready() -> void:
	_speed0 = move_speed
	if model_scene:
		model = model_scene.instantiate()
		model.rotation.y = PI  # the assets face glTF +Z; Godot's forward is -Z
		model.position = model_offset
		model.scale = Vector3.ONE * model_scale
		add_child(model)
	if not is_structure:
		Look.blob_shadow(self, radius * 2.8)  # contact shadow (the Mobile renderer has no SSAO)
	anim = _find_anim(self)
	_prepare_model()
	# body, mount and weapons (in the hands by now) in the unit shader: steel, cloth, rim, contact shade
	Look.unit(self, UnitDefs.HOLLOW.has(String(get_meta("type", ""))))
	hp = max_hp
	if display_name == "":
		display_name = String(name)
	if anim == null:
		push_warning("%s: no AnimationPlayer found in the model" % name)
		return
	# two passes: a rigged unit's "Walk" and its preset "walk" are one clip under two names, and the second name used to
	# switch the loop off again (every rigged body froze after one cycle: 2.3 s of walking, 15 s of standing)
	for n in anim.get_animation_list():
		anim.get_animation(n).loop_mode = Animation.LOOP_NONE
	for s in looping_states:
		if has_state(s):
			var a := anim.get_animation(clip_prefix + s)
			a.loop_mode = Animation.LOOP_PINGPONG if a.get_meta("there_and_back", false) else Animation.LOOP_LINEAR
	anim.animation_finished.connect(_on_finished)
	play(start_state)


# --------------------------------------------------------------------------------------------------------- clips

## Names of the states this unit has (e.g. ["Idle", "Walk", "Attack", "Death"]).
func states() -> PackedStringArray:
	var out := PackedStringArray()
	if anim == null:
		return out
	for n in anim.get_animation_list():
		if n.begins_with(clip_prefix):
			out.append(_state_of(n))
	return out


func has_state(s: String) -> bool:
	return anim != null and anim.has_animation(clip_prefix + s)


func play(s: String, blend: float = -1.0) -> void:
	if not has_state(s):
		push_warning("%s: no clip %s%s" % [name, clip_prefix, s])
		return
	var state_was := state
	state = s
	var rate: float = clip_speed.get(s, 1.0)
	if is_moving_state() and _speed0 > 0.0:   # powers and Aspects change the pace after the clip was matched to it
		rate *= move_speed / _speed0
	if is_moving_state():   # a grown god (node scale 1.15 / 1.3) takes longer strides: fewer of them
		rate /= maxf(scale.x, 0.1)
	if blend < 0.0:
		blend = blend_for(state_was, s)
	anim.play(clip_prefix + s, blend, rate, rate < 0.0)   # a clip that runs backwards starts at its end


## Cross-fade (s) from one state to the next (RiggedUnit measures its own: tests/probes/blend_probe.gd).
func blend_for(from: String, to: String) -> float:
	if to == "Death":
		return 0.1 if from != "Run" else 0.2
	return maxf(blend_time, RUN_BLEND) if from == "Run" or to == "Run" else blend_time


const RUN_BLEND := 0.3   # into and out of a run (the bow of the body and the pumping arms are far from every other clip)


## Plays a looping state only if it is not already playing (no restart every frame).
func loop(s: String) -> void:
	if state != s and has_state(s):
		play(s)


## Crossing the world map, where a march covers `ground` m/s (time is compressed there: four times a battle walk and
## more). The steps keep up as far as TRAVEL_MAX times the clip's own pace; without this the squads skated.
const TRAVEL_MAX := 2.6
var _travel := -1.0
## What has wheels keeps up with any march: a wheel may turn as fast as it likes, legs may not (Ram.tscn: 5).
@export var travel_max := TRAVEL_MAX

func travel(ground: float) -> void:
	var s := _travel_state()
	if not has_state(s) or (state == s and absf(ground - _travel) < 0.05):
		return
	_travel = ground
	if s == "Run":   # as many steps as the ground asks for (a body x1.35 takes longer ones)
		clip_speed["Run"] = clampf(ground / maxf(scale.x, 0.1) / run_speed, 0.5, travel_max)
	var own := clip_speed.get(s, 1.0) as float   # what the clip plays at, at the unit's own speed
	if _speed0 > 0.0 and s == _move_state():
		move_speed = minf(ground, maxf(travel_max / maxf(absf(own), 0.01), 1.0) * _speed0 * scale.x)
	play(s)


## Those on foot run (RiggedUnit measures the pace of its own clip), the rest hurry their walk or roll faster.
func _travel_state() -> String:
	return "Run" if run_speed > 0.0 and has_state("Run") else _move_state()


func is_moving_state() -> bool:
	return state == "Walk" or state == "Move"


func clip_length(s: String) -> float:
	return anim.get_animation(clip_prefix + s).length if has_state(s) else 0.0


## Plays a one-shot clip that locks the unit (no moving, no new attack) until it ends.
## `events` = [[time_s, Callable], ...], fired at those times into the clip.
func play_action(s: String, events: Array = []) -> void:
	_action = s
	_action_t = 0.0
	_action_len = clip_length(s)
	_events = events.duplicate()
	if has_state(s):
		play(s)


func busy() -> bool:
	return _action != ""


func _state_of(clip: String) -> String:
	return clip.trim_prefix(clip_prefix)


func _on_finished(clip: StringName) -> void:
	var s := _state_of(String(clip))
	if s == _action:
		_finish_action()
	state_finished.emit(s)


func _finish_action() -> void:
	var s := _action
	for e in _events:  # anything not fired yet (very short clip, lag spike) still happens
		e[1].call()
	_events.clear()
	_action = ""
	_on_action_done(s)


# ------------------------------------------------------------------------------------- hooks for unit subclasses

## Called once the model is in and `anim` found, before clips are set up (rigged units alias their clips here).
func _prepare_model() -> void:
	pass


## Looping state while standing.
func _idle_state() -> String:
	return "Idle"


## Looping state while moving.
func _move_state() -> String:
	return "Walk" if has_state("Walk") else "Move"


## Return false (and start e.g. a Draw) when the unit must prepare before it can attack.
func _ready_to_attack() -> bool:
	return true


## Return false (and start e.g. a Sheathe) when the unit must prepare before it can walk.
func _ready_to_move() -> bool:
	return true


func _on_action_done(_s: String) -> void:
	pass


## Meshes of a one-piece model that are a long weapon (the Outrider's lance): at death a still copy falls flat beside
## the body, as the rigged troops' weapons do (in the baked death clip it stood upright in the ground).
@export var drop_meshes: PackedStringArray = []


func _on_died() -> void:
	for nm in drop_meshes:
		var mi := model.find_child(nm, true, false) as MeshInstance3D if model else null
		if mi == null:
			continue
		var copy := MeshInstance3D.new()
		copy.mesh = mi.mesh
		for i in mi.get_surface_override_material_count():
			copy.set_surface_override_material(i, mi.get_surface_override_material(i))
		var w := Node3D.new()   # WeaponFit measures the meshes under a node
		w.add_child(copy)
		add_child(w)
		# a skinned mesh is drawn in its rest pose: the copy starts where the lance is held at rest
		w.global_transform = mi.global_transform if mi.skin == null else model.global_transform * _rest_of(mi)
		mi.visible = false
		var info := WeaponFit.measure(w)
		if info.is_empty():
			continue
		var s := w.basis.get_scale()
		var flat := WeaponFit._frame(info["e"], info["thin"], Vector3(0.35, 0.0, -1.0), Vector3.UP)
		var mid: Vector3 = flat.scaled(s) * (info["centre"] as Vector3)
		var tw := create_tween().set_parallel(true)
		tw.tween_property(w, "quaternion", flat.get_rotation_quaternion(), 0.55).set_delay(0.2).set_ease(Tween.EASE_IN)
		tw.tween_property(w, "position", Vector3(radius + 0.5, 0.06, 0.0) - mid, 0.55).set_delay(0.2).set_ease(Tween.EASE_IN)


func _rest_of(n: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	while n != null and n != model:
		xf = n.transform * xf
		n = n.get_parent() as Node3D
	return xf


# ------------------------------------------------------------------------------------------------------ gameplay

## Turns on orders, combat and the team ring. team 0 = player, 1 = enemy.
func setup_battle(t: int) -> void:
	team = t
	ai_enabled = true
	hp = max_hp
	alive = true
	add_to_group("units")
	# the team mark and the contact shadow in one quad (unit_ring.gdshader), so a unit costs one draw less than before
	var blob := get_node_or_null("BlobShadow")
	if blob:
		blob.queue_free()
	if _ring_mesh == null:
		_ring_mesh = PlaneMesh.new()
		_ring_mesh.size = Vector2.ONE * 2.5
		var rm := ShaderMaterial.new()
		rm.shader = load("res://shaders/unit_ring.gdshader")
		_ring_mesh.material = rm
	_ring = MeshInstance3D.new()
	_ring.mesh = _ring_mesh
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.position.y = 0.03
	add_child(_ring)
	_update_ring()
	if UnitDefs.TROOPS.has(String(get_meta("type", ""))):
		Look.unit_set(self, "cloth", Look.cloth[clampi(t, 0, 1)])
		# men of one unit differ a little in tone and warmth (from where they stand: the shared random numbers are the rules')
		var h := hash(Vector2(position.x * 7.0 + t, position.z * 13.0))
		Look.unit_set(self, "vary", Vector4((h % 100) / 50.0 - 1.0, (h / 100 % 100) / 100.0, (h / 10000 % 100) / 50.0 - 1.0,
				(h / 1000000 % 100) / 100.0))


func team_color() -> Color:
	# art direction: fixed team markers, you blue (#3A8DFF) and every enemy red
	return Color(0.23, 0.55, 1.0) if team == 0 else Color(1.0, 0.22, 0.16)


## On a pale ground (snow) the rings are painted in deep, full colours. Battlefield sets it.
static var ring_deep := false


func _update_ring() -> void:
	if _ring == null:
		return
	var c := team_color()
	if ring_deep:
		c = Color.from_hsv(c.h, 1.0, 0.62)
	if selected:
		c = Color(0.62, 1.0, 0.72) if not ring_deep else Color(0.0, 0.42, 0.10)
	c.a = 0.0 if not alive else (1.0 if selected else (0.80 if ring_deep else 0.52))
	_ring.scale = Vector3(1.12, 1, 1.12) * radius
	_ring.set_instance_shader_parameter("colour", c)
	_ring.set_instance_shader_parameter("enemy", float(team))
	_ring.set_instance_shader_parameter("chosen", 1.0 if selected and alive else 0.0)


func can_move() -> bool:
	return alive and not is_structure and move_speed > 0.0


func can_attack() -> bool:
	return alive and not is_structure and damage > 0.0


func order_move(p: Vector3) -> void:
	if not can_move():
		return
	order = Order.MOVE
	if unit_class == "cavalry":
		SfxBus.play_at("hooves", global_position)
	move_point = Vector3(p.x, 0, p.z)
	target = null
	_stuck_t = 0.0
	_last_dist = INF


func order_attack(u: Unit) -> void:
	if not can_attack() or u == null or not u.alive or u.team == team:
		return
	if unit_class == "cavalry" and order != Order.ATTACK:
		SfxBus.play_at("hooves", global_position)
	if target != u:
		_chase_t = 0.0
		_chase_best = INF
	order = Order.ATTACK
	target = u


func stop() -> void:
	order = Order.NONE
	target = null


var _call_t := 0.0     # until this unit may call for help again
var _hidden_t := 0.0   # > 0: nothing harms this unit (the Wraithlord fades)


func hide_for(secs: float) -> void:
	_hidden_t = secs


func take_damage(amount: float, attacker: Unit = null) -> void:
	if not alive or _hidden_t > 0.0:
		return
	amount *= 100.0 / (100.0 + defence) * guard_mult * float(TRAIT_TAKEN.get(elite_trait, 1.0))
	hp = maxf(0.0, hp - amount)
	damaged.emit(self, amount)
	_flash()
	if hp <= 0.0:
		die()
		return
	if is_structure:
		if has_state("Hit") and not busy():
			play_action("Hit")
		return
	# under arrows the idle come to help, also when this one is already riding at the archers
	if ai_enabled and order == Order.ATTACK and attacker != null and is_instance_valid(attacker) and attacker.alive \
			and attacker.ranged and _call_t <= 0.0:
		_call_t = 1.0
		_rally(attacker)
	# retaliate when idle (never pulled off an order the player gave)
	if ai_enabled and order == Order.NONE and attacker != null and is_instance_valid(attacker) and attacker.alive \
			and can_attack() and not siege_only:
		order_attack(attacker)
		_rally(attacker)


## Idle allies within 9 m join a unit that is attacked (so a squad answers archers together, not one by one).
## Idle cavalry comes from 20 m when it is archers who shoot: a battle line has a wing of horsemen on either side,
## and they used to watch each pair ridden down in turn. Never pulls a unit off an order the player gave.
func _rally(attacker: Unit) -> void:
	for n in get_tree().get_nodes_in_group("units"):
		var u := n as Unit
		if u == null or u == self or u.team != team or not u.alive or not u.ai_enabled:
			continue
		if u.order != Order.NONE or not u.can_attack() or u.siege_only:
			continue
		var reach := 20.0 if attacker.ranged and u.unit_class == "cavalry" else 9.0
		if u.global_position.distance_squared_to(global_position) < reach * reach:
			u.order_attack(attacker)


## A short warm light from the rim inward when struck, so hits read at a glance on a phone (the unit shader's `flash`:
## no extra draw, where an overlay drew the whole body again in pale pink).
var _flash_tw: Tween
var _flash_on: Array = []


func _flash() -> void:
	if model == null or is_structure:
		return
	if _flash_on.is_empty():
		_flash_on = find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.material_override == null)
	if _flash_tw:
		_flash_tw.kill()
	_flash_tw = create_tween()
	_flash_tw.tween_method(_flash_at, 0.85, 0.0, 0.2)


func _flash_at(v: float) -> void:
	for mi in _flash_on:
		if is_instance_valid(mi):
			(mi as MeshInstance3D).set_instance_shader_parameter("flash", v)


func die() -> void:
	if not alive:
		return
	alive = false
	selected = false
	order = Order.NONE
	target = null
	_events.clear()
	_action = "Death"
	remove_from_group("units")
	_update_ring()   # the mark goes, the shadow stays under the fallen
	if has_state("Death"):
		play("Death")
	var t := String(get_meta("type", ""))
	SfxBus.play_at("collapse" if is_structure else ("god_fall" if UnitDefs.GODS.has(t) else \
			("hollow_death" if UnitDefs.HOLLOW.has(t) else "death")), global_position)
	_on_died()
	if not is_structure:      # the ground takes the body: dust round a man, cold light out of a Hollow, an earthquake under the great
		var great: bool = max_hp >= 1000.0 and radius >= 1.5 or UnitDefs.GODS.has(t)
		get_tree().create_timer(clampf(clip_length("Death") * 0.45, 0.35, 1.3)).timeout.connect(_fallen.bind(
				"great" if great else ("hollow" if UnitDefs.HOLLOW.has(t) else "fall")))
	died.emit(self)
	if not is_structure:
		# lie on the field a while, then sink into the ground and go
		var tw := create_tween()
		tw.tween_interval(maxf(clip_length("Death"), 1.0) + 4.0)
		tw.tween_property(self, "position:y", -maxf(1.2, bar_height * 0.6), 2.5)   # all of it: a Behemoth lies 2 m high
		tw.tween_callback(queue_free)


func _fallen(how: String) -> void:
	if is_inside_tree():
		ImpactFX.spawn(get_parent(), global_position + Vector3.UP * 0.15, how, clampf(radius / 0.6, 0.8, 2.0) if how != "great" else clampf(radius / 2.2, 0.6, 1.2))


## Edge-to-edge ground distance to another unit.
func edge_distance(u: Unit) -> float:
	var d := global_position - u.global_position
	d.y = 0.0
	return d.length() - radius - u.radius


func _physics_process(delta: float) -> void:
	if not ai_enabled or not alive:
		return
	_cooldown = maxf(0.0, _cooldown - delta)
	weak_t = maxf(0.0, weak_t - delta)
	_call_t = maxf(0.0, _call_t - delta)
	_hidden_t = maxf(0.0, _hidden_t - delta)
	if elite_trait == "regrow" and hp < max_hp:   # the Rootbreakers mend themselves
		hp = minf(max_hp, hp + max_hp * REGROW * delta)
	if weaken_aura:
		_aura_t -= delta
		if _aura_t <= 0.0:
			_aura_t = 1.0
			for n in get_tree().get_nodes_in_group("units"):
				var o := n as Unit
				if o and o.alive and o.team != team and edge_distance(o) < 6.0:
					o.weak_t = 1.5
	if _buff_t > 0.0:
		_buff_t -= delta
		if _buff_t <= 0.0:
			damage_mult = 1.0
			guard_mult = 1.0
	if skill != "":
		_skill_t -= delta
		if _skill_t <= 0.0 and order == Order.ATTACK and not busy() and target != null and is_instance_valid(target) and target.alive:
			_use_skill(target)
	if busy():
		_tick_action(delta)
		_face_target(delta)
		return
	if is_structure:
		loop(_idle_state())
		return
	match order:
		Order.MOVE:
			_tick_move(delta)
		Order.ATTACK:
			_tick_attack(delta)
		_:
			loop(_idle_state())
			var e := find_enemy(aggro_range)
			if e:
				order_attack(e)
	_separate(delta)


## A champion's or god's skill with its motion: blows and volleys are the attack itself (they need the target in
## reach), calls are the "Skill" clip. The effect comes when the blow lands or the arm is up.
func _use_skill(t: Unit) -> void:
	if skill in ["strike", "volley"]:
		if edge_distance(t) > attack_range or not _facing(t.global_position) or not _ready_to_attack():
			return
		_skill_t = skill_every
		_cooldown = attack_cooldown
		play_action("Attack", [[hit_time, func():
			_deliver_hit(t)
			if ranged and skill == "strike" and is_instance_valid(t):   # the blow falls where and when the arrow does
				var tw := create_tween()
				tw.tween_interval(_muzzle().distance_to(t.global_position) / float(Projectile.SPEED.get(projectile_kind, 16.0)))
				tw.tween_callback(func(): ChampionSkill.fire(self, t))
			else:
				ChampionSkill.fire(self, t)]])
		return
	if edge_distance(t) > maxf(attack_range, 6.0):
		return
	_skill_t = skill_every
	if has_state("Skill"):
		play_action("Skill", [[float(anim.get_animation(clip_prefix + "Skill").get_meta("hit", 0.5)), ChampionSkill.fire.bind(self, t)]])
	else:
		ChampionSkill.fire(self, t)


func _tick_action(delta: float) -> void:
	_action_t += delta
	while not _events.is_empty() and _action_t >= _events[0][0]:
		var e: Array = _events.pop_front()
		e[1].call()
	if _action_t > _action_len + 0.3:  # safety: missing clip or a lost finished signal
		_finish_action()


func _tick_move(delta: float) -> void:
	var to := move_point - global_position
	to.y = 0.0
	var dist := to.length()
	if dist < 0.15:
		stop()
		return
	# give up when pushed around near the spot (another unit stands on it)
	if dist > _last_dist - 0.2 * move_speed * delta:
		_stuck_t += delta
	else:
		_stuck_t = 0.0
	_last_dist = dist
	if _stuck_t > 1.0 and dist < 2.0:
		stop()
		return
	# the way is barred by a fight: join it (a god sent into the enemy line walked on the spot behind his own troops
	# for the whole battle and never struck)
	if _stuck_t > 1.5 and can_attack() and not siege_only:
		var e := find_enemy(aggro_range)
		if e:
			order_attack(e)
			return
	_step_towards(move_point, delta)


func _tick_attack(delta: float) -> void:
	if target == null or not is_instance_valid(target) or not target.alive:
		stop()
		var next := _next_foe()
		if next:
			order_attack(next)
		return
	var gap := edge_distance(target)
	if gap <= attack_range:
		_chase_t = 0.0
		_chase_best = INF
		_face(target.global_position, delta)
		if _cooldown <= 0.0 and _facing(target.global_position) and _ready_to_attack():
			if skill in ["strike", "volley"] and _skill_t <= 0.0:   # a ready blow comes first
				_use_skill(target)
			if not busy():
				_start_attack()
		elif not busy():
			loop(_idle_state())
		return
	# blocked (allies surround the target): after a while take a closer enemy instead of walking on the spot
	if gap < _chase_best - 0.05:
		_chase_best = gap
		_chase_t = 0.0
	else:
		_chase_t += delta
		if _chase_t > 1.5:
			_chase_t = 0.0
			_chase_best = INF
			var e := find_enemy(aggro_range)
			if e != null and e != target and edge_distance(e) < gap:
				target = e
	_step_towards(target.global_position, delta)


## The next one to fight when a foe has fallen: the nearest in aggro range, or the nearest within 14 m that is itself
## fighting. Without the second, cavalry that had ridden down one archer stood still under the arrows of the rest
## (archers shoot from 8.5 m, cavalry looks 7 m far) until each of them was hit again.
const PURSUE := 14.0

func _next_foe() -> Unit:
	var e := find_enemy(aggro_range)
	if e != null or siege_only or ranged:
		return e
	var best := PURSUE
	for n in get_tree().get_nodes_in_group("units"):
		var o := n as Unit
		if o and o.alive and o.team != team and o.order == Order.ATTACK and edge_distance(o) < best:
			best = edge_distance(o)
			e = o
	return e


## True when the unit faces p closely enough to strike (slow turners must finish turning first).
func _facing(p: Vector3) -> bool:
	var d := p - global_position
	d.y = 0.0
	if d.length() < 0.01:
		return true
	var fwd := -global_transform.basis.z
	fwd.y = 0.0
	return fwd.normalized().dot(d.normalized()) > 0.9


func _start_attack() -> void:
	_cooldown = attack_cooldown
	var t := target
	var snd := {"stone": "sling", "arrow": "bow", "bolt": "crossbow", "boulder": "catapult", "spark": "spell"}
	var ev := [_sound_event(snd.get(projectile_kind, "bow") if ranged else ("ram" if unit_class == "siege" else "swing"))]
	if UnitDefs.HOLLOW.has(get_meta("type", "")):
		ev.append(_sound_event("hollow_attack", -2.0))
		ev.sort_custom(func(a, b): return a[0] < b[0])
	ev.append([hit_time, _deliver_hit.bind(t)])
	play_action("Attack", ev)


## The sound of an attack as an event of its clip: started so that its loudest moment falls on hit_time (Sfx.MOMENT),
## not when the arm begins to rise (a sword lands 1.4 s in, its whoosh was over by then).
func _sound_event(n: String, vol_db: float = 0.0) -> Array:
	var at := hit_time - SfxBus.moment(n)
	return [maxf(at, 0.0), func(): SfxBus.play_at(n, global_position, vol_db, maxf(-at, 0.0))]


func _deliver_hit(t: Unit) -> void:
	if t == null or not is_instance_valid(t) or not t.alive:
		return
	var dmg := blow_damage(t)
	if ranged:
		Projectile.launch(get_parent(), _muzzle(), t, dmg, self, projectile_kind)
		return
	if edge_distance(t) > attack_range + 0.8:  # it got away during the swing
		return
	t.take_damage(dmg, self)
	var hit_at := t.global_position + Vector3.UP * minf(1.2, t.bar_height * 0.5)
	var away := global_position - t.global_position
	away.y = 0.0
	if away.length() > 0.01:
		hit_at += away.normalized() * t.radius * 0.6
	ImpactFX.spawn(get_parent(), hit_at, "dust" if t.is_structure else "hit")


## Where a missile leaves this unit.
func _muzzle() -> Vector3:
	return global_position + Vector3.UP * minf(1.75, bar_height * 0.75) - global_transform.basis.z * 0.3


## Damage of one blow on t: base damage, structure multiplier, class counters, siege rules, buffs and traits.
func blow_damage(t: Unit) -> float:
	var dmg := damage * (structure_multiplier if t.is_structure else 1.0)
	dmg *= UnitDefs.counter(unit_class, t.unit_class, t.is_structure)
	if unit_class == "siege" and not t.is_structure and siege_vs_troops > 0.5:
		dmg *= siege_vs_troops / 0.5
	if elite_trait == "berserk":
		dmg *= 1.0 + BERSERK * (1.0 - hp / max_hp)
	dmg *= float(TRAIT_DEALT.get(elite_trait, 1.0))
	if weak_t > 0.0:
		dmg *= 0.9
	return dmg * damage_mult


## A champion skill or a power: damage x mult / damage taken x guard for `secs` seconds.
func buff(mult: float, guard: float, secs: float) -> void:
	damage_mult = maxf(damage_mult, mult)
	guard_mult = minf(guard_mult, guard)
	_buff_t = maxf(_buff_t, secs)


func heal(amount: float) -> void:
	if alive:
		hp = minf(max_hp, hp + amount)
		damaged.emit(self, 0.0)


func _step_towards(p: Vector3, delta: float) -> void:
	if not _ready_to_move():
		return
	var to := p - global_position
	to.y = 0.0
	if to.length() < 0.01:
		return
	loop(_move_state())
	var dir := to.normalized()
	# steer around units standing in the way (allies crowding a target, a line to walk through)
	var steer := (dir + _avoidance(dir, to.length())).normalized()
	_face(global_position + steer, delta)
	# walk along the way he faces, so a sharp turn curves instead of sliding sideways
	var fwd := -global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var along: float = maxf(0.0, fwd.dot(steer))
	global_position += fwd.slerp(steer, 0.3).normalized() * move_speed * delta * (0.25 + 0.75 * along)


## Sideways push away from units ahead on the path (not the target itself).
func _avoidance(dir: Vector3, goal_dist: float) -> Vector3:
	var acc := Vector3.ZERO
	var right := dir.cross(Vector3.UP)
	for n in get_tree().get_nodes_in_group("units"):
		var o := n as Unit
		if o == null or o == self or o == target:
			continue
		var rel := o.global_position - global_position
		rel.y = 0.0
		var dist := rel.length()
		var clear := radius + o.radius + 0.5
		var look := clear + 1.5
		if dist > look or dist < 0.001:
			continue
		var ahead := rel.dot(dir)
		if ahead <= 0.0 or ahead > goal_dist:
			continue
		var lateral := rel - dir * ahead
		var lat_d := lateral.length()
		if lat_d > clear:
			continue
		# pass on the side it is not on; dead ahead: always keep right so two units don't mirror each other
		var side := -lateral / lat_d if lat_d > 0.05 else right
		acc += side * (1.0 - dist / look) * 2.0
	return acc


func _face(p: Vector3, delta: float) -> void:
	var d := p - global_position
	if Vector2(d.x, d.z).length() < 0.01:
		return
	rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), minf(1.0, turn_speed * delta))


func _face_target(delta: float) -> void:
	if _action == "Attack" and target != null and is_instance_valid(target) and target.alive:
		_face(target.global_position, delta)


## Keeps units from standing inside each other. Structures never move.
func _separate(delta: float) -> void:
	for n in get_tree().get_nodes_in_group("units"):
		var o := n as Unit
		if o == null or o == self:
			continue
		var d := global_position - o.global_position
		d.y = 0.0
		var min_d := radius + o.radius
		var l := d.length()
		if l >= min_d:
			continue
		if l < 0.001:
			d = Vector3(randf() - 0.5, 0, randf() - 0.5)
			l = d.length()
		var share := 1.0 if o.is_structure else 0.5
		global_position += d / l * minf(min_d - l, 3.0 * delta) * share


## Nearest living enemy within range (troops first, structures when no troop is near; the Ram: structures only).
func find_enemy(within: float) -> Unit:
	var best: Unit = null
	var best_score := INF
	for n in get_tree().get_nodes_in_group("units"):
		var o := n as Unit
		if o == null or o.team == team or not o.alive:
			continue
		if siege_only and not o.is_structure:
			continue
		var dist := edge_distance(o)
		if dist > within:
			continue
		var score := dist + (0.0 if o.is_structure == siege_only else 100.0)
		if score < best_score:
			best_score = score
			best = o
	return best


# --------------------------------------------------------------------------------------------------------- utils

static func _find_anim(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r := _find_anim(c)
		if r:
			return r
	return null


static func find_node_named(n: Node, node_name: String) -> Node:
	if n.name == node_name:
		return n
	for c in n.get_children():
		var r := find_node_named(c, node_name)
		if r:
			return r
	return null


static func find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var r := find_skeleton(c)
		if r:
			return r
	return null
