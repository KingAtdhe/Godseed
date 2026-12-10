class_name Unit
extends Node3D
## One GODSEED unit: instances the animated GLB from res://art and plays its clips by state name.
## Clips are named AN_<Unit>_<State> (e.g. AN_Militia_Walk). All clips are in place: move the unit node itself at
## `move_speed` while the Walk/Move clip plays and the feet stay planted on the ground.

signal state_finished(state: String)

@export var model_scene: PackedScene
## Clip prefix, e.g. "AN_Militia_".
@export var clip_prefix: String = ""
## Ground speed (m/s) the Walk/Move cycle was authored for.
@export var move_speed: float = 1.0
## States whose clips loop.
@export var looping_states: PackedStringArray = ["Idle", "Walk", "Move", "CombatIdle"]
@export var start_state: String = "Idle"
## Cross-fade between states (s).
@export var blend_time: float = 0.15

var anim: AnimationPlayer
var model: Node3D
var state: String = ""


func _ready() -> void:
	if model_scene:
		model = model_scene.instantiate()
		model.rotation.y = PI  # the assets face glTF +Z; Godot's forward is -Z
		add_child(model)
	anim = _find_anim(self)
	if anim == null:
		push_warning("%s: no AnimationPlayer found in the model" % name)
		return
	for n in anim.get_animation_list():
		var a := anim.get_animation(n)
		a.loop_mode = Animation.LOOP_LINEAR if _state_of(n) in looping_states else Animation.LOOP_NONE
	anim.animation_finished.connect(_on_finished)
	play(start_state)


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
	state = s
	anim.play(clip_prefix + s, blend_time if blend < 0.0 else blend)


func is_moving_state() -> bool:
	return state == "Walk" or state == "Move"


func _state_of(clip: String) -> String:
	return clip.trim_prefix(clip_prefix)


func _on_finished(clip: StringName) -> void:
	state_finished.emit(_state_of(String(clip)))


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
