class_name QualityGuard
extends Node
## Watches how long the frames take while the player leaves the graphics to the game (GameSettings.auto), and takes one step down when
## they stay slow: first the resolution of the 3D (twice, nobody notices), then High -> Medium -> Low. Never up again in a session, and
## never anything the player picked himself. Sits under the root window like HoldCard (GameSettings adds it).
##   A window is WINDOW seconds; its measure is the frame two thirds of the way up (a hitch does not count, a slog does). SLOW windows in a
##   row that miss the mark are a verdict. Loading, a paused or covered game and the first seconds of a scene are left out.

const WINDOW := 5.0
const SETTLE := 4.0
const SLOW := 3
const GOOD_MS := 25.0        # 40 pictures a second; with the battery saver 30 is the aim

var bad := 0
var _ms := PackedFloat32Array()
var _t := 0.0
var _wait := SETTLE
var _scene: Node = null
var _last := 0


func _ready() -> void:
	name = "QualityGuard"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_d: float) -> void:
	if not GameSettings.auto or not OS.has_feature("mobile"):
		return
	var now := Time.get_ticks_usec()
	var ms := (now - _last) / 1000.0
	_last = now
	if get_tree().current_scene != _scene:
		_scene = get_tree().current_scene
		rest()
		return
	if get_tree().paused:
		return
	feed(ms)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN]:
		rest()


## Starts afresh: what comes next is loading.
func rest() -> void:
	_wait = SETTLE
	_ms.clear()
	_t = 0.0


## One frame of `ms`. True when it was the last straw and a step was taken.
func feed(ms: float) -> bool:
	if ms <= 0.0 or ms > 400.0:      # asleep, or a load
		return false
	if _wait > 0.0:
		_wait -= ms / 1000.0
		return false
	_ms.append(ms)
	_t += ms / 1000.0
	if _t < WINDOW:
		return false
	var s := _ms.duplicate()
	s.sort()
	var typical := s[s.size() * 2 / 3]
	_ms.clear()
	_t = 0.0
	bad = bad + 1 if typical > maxf(GOOD_MS, 1150.0 / maxf(Engine.max_fps, 1.0)) else 0
	if bad < SLOW:
		return false
	bad = 0
	return step_down()


func step_down() -> bool:
	var l := GameSettings.level()
	if GameSettings.trim < 2:
		GameSettings.trim += 1
	elif l > 0:
		GameSettings.set_level(l - 1)
		GameSettings.trim = 0
		if _scene != null and is_instance_valid(_scene) and _scene.has_method("_show_toast"):
			_scene.call("_show_toast", "Graphics set to Medium for a smoother game." if l == 2 else "Graphics set to Low for a smoother game.")
	else:
		return false      # nothing left to take
	GameSettings.apply()
	GameSettings.save()
	rest()
	return true
