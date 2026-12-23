class_name Footsteps
extends Node
## The sound of feet (23 Dec 2026). One node a scene (Battlefield, WorldMap): a few times a second it picks the walkers
## nearest to the camera, and only of those few it hears a step when their clip passes the moment a foot comes down
## (StepTimes, measured by tests/probes/step_times.gd). A mass is heard as its nearest few, never man by man; Sfx keeps the
## steps under every blow (Sfx.LOW). A horse is heard by its hooves (its trot and gallop have times of their own). Engines
## and those who float have none.

const NEAR := 5             # walkers listened to at once, the heavy ones apart
const NEAR_HEAVY := 2
const HEAR := 42.0          # m from the camera
const HEAR_HEAVY := 65.0
const PICK := 0.3           # s between two choices
const ARMOURED := ["Shieldwardens", "Templars", "Godguard", "Sunguard", "HollowKnight", "Aldric", "Tavian", "Seraphine"]
## Ground that rings under a boot (Sfx: step_hard); everything else is earth, grass, sand or snow.
const STONY := ["ember", "vault"]

var _walkers: Callable      # () -> Array of Unit: who could be heard
var _ground: Callable       # (Vector3) -> String: a biome, or "vault"
var _near: Array = []       # [unit, sound, dB, its StepTimes row, clip, where the clip was]
var _pick_t := 0.0


func setup(walkers: Callable, ground: Callable) -> Footsteps:
	_walkers = walkers
	_ground = ground
	return self


## [sound, dB] of a unit on `ground` ("" = it makes none).
static func sound_of(id: String, ground: String) -> Array:
	if not StepTimes.AT.has(id):
		return ["", 0.0]
	if UnitDefs.GODS.has(id) and id != "Wraithlord" or bool(UnitDefs.HOLLOW.get(id, {}).get("boss", false)):
		return ["step_heavy", 0.0 if UnitDefs.HOLLOW.has(id) else -2.0]
	if id == "Stonegrub":
		return ["step_heavy", -5.0]
	if String(UnitDefs.TROOPS.get(id, {}).get("cls", "")) == "cavalry":   # a hoof is harder than a boot
		return ["step_hard" if ground in STONY else "step_soft", 2.0]
	if id in ARMOURED:
		return ["step_armour", 0.0]
	return ["step_hard" if ground in STONY else "step_soft", -3.0 if UnitDefs.SAPLINGS.has(id) else 0.0]


## Whose feet these are: a stand-in walks with its own model's clip.
static func _model_of(u: Unit) -> String:
	return String(u.get_meta("stand_in", u.get_meta("type", "")))


## [what moves the feet, the clip's name in StepTimes]: the unit itself, or the horse under it.
static func _legs(u: Unit) -> Array:
	var r := u as RiggedUnit
	if r and r.horse_anim:
		return [r.horse_anim, String(r.horse_anim.current_animation)]
	return [u.anim, u.state]


func _process(delta: float) -> void:
	_pick_t -= delta
	if _pick_t <= 0.0:
		_pick_t = PICK
		_pick()
	for w in _near:
		if not is_instance_valid(w[0]):
			continue
		var u: Unit = w[0]
		if not u.alive or not (u.is_moving_state() or u.state == "Run"):
			w[4] = ""
			continue
		var legs := _legs(u)
		var by: AnimationPlayer = legs[0]
		var at := by.current_animation_position if by.current_animation != "" else 0.0
		if w[4] != legs[1]:   # it has only just set off: listen from here
			w[4] = legs[1]
		else:
			for t in w[3].get(legs[1], []):
				if _passed(w[5], at, float(t), by.get_playing_speed() < 0.0):
					SfxBus.play_at(w[1], u.global_position, w[2])
					break
		w[5] = at


## Did the clip go over `t` between two looks (once round its end too)?
static func _passed(a: float, b: float, t: float, back: bool) -> bool:
	if back:
		return _passed(b, a, t, false)
	return (a < t and t <= b) if a <= b else (t > a or t <= b)


func _pick() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		_near.clear()
		return
	var eye := cam.global_position
	var feet := []
	var heavy := []
	for u: Unit in _walkers.call():
		if not u.alive or not (u.is_moving_state() or u.state == "Run"):
			continue
		var d := u.global_position.distance_squared_to(eye)
		if d > HEAR_HEAVY * HEAR_HEAVY:
			continue
		var s := sound_of(_model_of(u), "")
		if s[0] == "step_heavy":
			heavy.append([d, u])
		elif s[0] != "" and d < HEAR * HEAR:
			feet.append([d, u])
	var by_d := func(a, b): return a[0] < b[0]
	feet.sort_custom(by_d)
	heavy.sort_custom(by_d)
	var old := {}
	for w in _near:
		if is_instance_valid(w[0]):
			old[w[0]] = w
	_near.clear()
	for e in feet.slice(0, NEAR) + heavy.slice(0, NEAR_HEAVY):
		var u: Unit = e[1]
		var s := sound_of(_model_of(u), _ground.call(u.global_position))
		var was: Array = old.get(u, [])
		_near.append([u, s[0], s[1], StepTimes.AT[_model_of(u)], was[4] if not was.is_empty() else "", was[5] if not was.is_empty() else 0.0])
