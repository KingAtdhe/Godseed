class_name RiggedUnit
extends Unit
## A character on the Tripo Mixamo rig (troops T2-T5, elites, champions, god bodies, Saplings).
## Its SK_*.glb holds lowercase clips (idle, walk, run, slash, shoot, cast, hurt, death, cheer); they are aliased
## to the Unit states (Idle, Walk, Attack, Hit, Death, Cheer), and the walk/run clips are made in-place (the Tripo
## presets move the hips forward) with the walk played at the speed that matches the unit's ground speed.
## Weapons (separate GLBs) are put in the hands with BoneAttachment3Ds; a cavalry rider sits on its horse with the
## legs bent by a SeatPose modifier while the horse plays its walk cycle.

## [[glb path, kind], ...] - kinds in UnitDefs (blade, short, pole, lance, bow, crossbow, shield, held, quiver).
var weapons: Array = []
var mount_scene: PackedScene
## A four-legged god body with only a walk clip (the Huntmother).
var beast := false
## Extra turn of a model that was made facing backwards (the Huntmother fought rump first).
var turn := 0.0

var skel: Skeleton3D
var horse: Node3D
var horse_anim: AnimationPlayer
var seat: SeatPose
var _horse_spine := -1
var _horse_skel: Skeleton3D
var _spine_rest := Vector3.ZERO
var _seat_y := 0.0
var _natural_walk := 1.0
## Weapons kept upright in the world (bows, staves, lanterns): [node, attachment, info, kind, grip offset].
var _upright: Array = []


func _ready() -> void:
	if mount_scene:
		horse = mount_scene.instantiate()
		horse.rotation.y = PI
		horse.scale = Vector3.ONE * model_scale
		add_child(horse)
		radius = maxf(radius, 0.9)
		bar_height = maxf(bar_height, 2.9)
		turn_speed = 4.0
	super._ready()


func _prepare_model() -> void:
	anim = Unit._find_anim(model)
	skel = Unit.find_skeleton(model)
	if anim == null or skel == null:
		return
	model.rotation.y += turn
	_make_in_place()
	_alias_clips()
	if horse:
		_mount()
	for w in weapons:
		_attach_weapon(w[0], w[1])
	# blow timing from the clip: the swing lands a little before the middle, an arrow leaves at 60%
	var alen := clip_length("Attack")
	if alen > 0.0:
		var cd0 := attack_cooldown
		hit_time = alen * (0.6 if attack_style != "slash" else 0.45)
		if _slash_window:
			hit_time = SLASH_HIT  # the arm's fastest move in the windowed swing
		attack_cooldown = maxf(attack_cooldown, alen + 0.25)
		# UnitDefs set `damage` for the old cooldown: keep the damage per second the stats ask for
		if cd0 > 0.0 and not is_equal_approx(cd0, attack_cooldown):
			damage *= attack_cooldown / cd0
	if bar_height <= 2.2:
		bar_height = _model_height() + 0.3


# ------------------------------------------------------------------------------------------------------ clips

const SLASH_HIT := 1.5
var _slash_window := false


func _alias_clips() -> void:
	var lib := anim.get_animation_library("")
	var atk := "slash"
	if attack_style == "shoot" and lib.has_animation("shoot"):
		atk = "shoot"
	elif attack_style == "cast" and lib.has_animation("cast"):
		atk = "cast"
	var map := {"Idle": "idle", "Walk": "walk", "Run": "run", "Attack": atk, "Hit": "hurt", "Death": "death",
			"Cheer": "cheer", "Cast": "cast"}
	if horse:
		map["Walk"] = "idle"   # the rider sits; the horse walks
		for n in ["idle", "slash", "shoot", "cast", "hurt", "cheer"]:
			if lib.has_animation(n):
				_sit_still(lib.get_animation(n), lib.get_animation("idle") if lib.has_animation("idle") else null)
	if beast:
		# four-, six- and eight-legged rigs and serpents have one cycle (walk or march): it does for everything
		var cyc: String = "walk" if lib.has_animation("walk") else lib.get_animation_list()[0]
		for k in ["Idle", "Walk", "Attack", "Hit"]:
			map[k] = cyc
		map.erase("Death")
	# the Tripo "shoot" preset runs forward and drops to a kneeling aim held for 9 s: the archers' Attack is a
	# 1.3 s window of that kneeling aim, pinned in place
	if atk == "shoot" and not lib.has_animation("Attack") and lib.get_animation("shoot").length > 4.0:
		lib.add_animation("Attack", _window(lib, "shoot", 2.0, 3.3))
	# the Tripo "slash" preset is 6.6 s: a wind-up, one swing (about 1.0-2.4 s, fastest at 2.1 s), then a long
	# recovery and stillness. Played whole, melee troops struck once every 6.8 s, a third of their intended damage
	# per second (balance probe, 14 Dec 2026). Their Attack is the 2.2 s window round the swing.
	if atk == "slash" and not beast and lib.has_animation("slash") and lib.get_animation("slash").length > 4.0:
		_slash_window = true
		if not lib.has_animation("Attack"):
			lib.add_animation("Attack", _window(lib, "slash", 0.6, 2.8))
	if lib.has_animation("cast"):
		_on_the_spot(lib.get_animation("cast"))
	for st in map:
		var clip: String = map[st]
		if lib.has_animation(clip) and not lib.has_animation(st):
			lib.add_animation(st, lib.get_animation(clip))
	if beast:
		clip_speed["Idle"] = 0.12
		clip_speed["Attack"] = 2.2
	elif not horse:
		clip_speed["Walk"] = clampf(move_speed / maxf(_natural_walk, 0.1), 0.4, 2.5)


## The Tripo walk/run presets carry the hips forward; the unit moves itself, so remove that drift (shared
## Animation resources: done once per clip).
func _make_in_place() -> void:
	var lib := anim.get_animation_library("")
	var sk_scale := (skel.global_basis.get_scale().x / maxf(global_basis.get_scale().x, 0.0001))
	for n in lib.get_animation_list():
		var a: Animation = lib.get_animation(n)
		for ti in a.get_track_count():
			if a.track_get_type(ti) != Animation.TYPE_POSITION_3D:
				continue
			var path := String(a.track_get_path(ti))
			if not path.ends_with("Hips"):
				continue
			var nk := a.track_get_key_count(ti)
			if nk < 2:
				continue
			var p0: Vector3 = a.track_get_key_value(ti, 0)
			var p1: Vector3 = a.track_get_key_value(ti, nk - 1)
			var drift := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z)
			if n == "walk":
				_natural_walk = drift.length() * sk_scale / maxf(a.length, 0.01)
			if a.has_meta("in_place"):
				continue
			var t0 := a.track_get_key_time(ti, 0)
			var t1 := a.track_get_key_time(ti, nk - 1)
			for k in nk:
				var u := (a.track_get_key_time(ti, k) - t0) / maxf(t1 - t0, 0.0001)
				var v: Vector3 = a.track_get_key_value(ti, k)
				a.track_set_key_value(ti, k, v - drift * u)
		a.set_meta("in_place", true)


## A copy of clip `src` between t0 and t1 (shifted to start at 0), with the hips held over the idle spot.
func _window(lib: AnimationLibrary, src: String, t0: float, t1: float) -> Animation:
	var a: Animation = lib.get_animation(src)
	var idle: Animation = lib.get_animation("idle") if lib.has_animation("idle") else a
	var out := Animation.new()
	out.length = t1 - t0
	for ti in a.get_track_count():
		var ty := a.track_get_type(ti)
		if ty != Animation.TYPE_POSITION_3D and ty != Animation.TYPE_ROTATION_3D and ty != Animation.TYPE_SCALE_3D:
			continue
		var path := a.track_get_path(ti)
		var nt := out.add_track(ty)
		out.track_set_path(nt, path)
		var hips := String(path).ends_with("Hips") and ty == Animation.TYPE_POSITION_3D
		var rest := Vector3.ZERO
		if hips:
			var it := idle.find_track(path, ty)
			if it >= 0 and idle.track_get_key_count(it) > 0:
				rest = idle.track_get_key_value(it, 0)
		var steps := 20
		for k in steps + 1:
			var t := t0 + (t1 - t0) * k / steps
			var v: Variant
			match ty:
				Animation.TYPE_POSITION_3D:
					var pv := a.position_track_interpolate(ti, t)
					if hips:
						pv = Vector3(rest.x, pv.y, rest.z)
					v = pv
				Animation.TYPE_ROTATION_3D:
					v = a.rotation_track_interpolate(ti, t)
				_:
					v = a.scale_track_interpolate(ti, t)
			out.track_insert_key(nt, t - t0, v)
	return out


## The cast preset walks about a metre away and back: the caster left its own shadow. A quarter of that stays.
static func _on_the_spot(a: Animation) -> void:
	if a.has_meta("on_spot"):
		return
	a.set_meta("on_spot", true)
	for ti in a.get_track_count():
		if a.track_get_type(ti) != Animation.TYPE_POSITION_3D or not String(a.track_get_path(ti)).ends_with("Hips"):
			continue
		var p0: Vector3 = a.track_get_key_value(ti, 0)
		for k in a.track_get_key_count(ti):
			var v: Vector3 = a.track_get_key_value(ti, k)
			a.track_set_key_value(ti, k, Vector3(p0.x + (v.x - p0.x) * 0.25, v.y, p0.z + (v.z - p0.z) * 0.25))


## A rider's hips stay in the saddle, upright, in every clip but the fall (the clips were made for someone on foot:
## they shift the hips about and bend from the waist down). The back, arms and head keep their motion.
static func _sit_still(a: Animation, idle: Animation) -> void:
	if a.has_meta("seated"):
		return
	a.set_meta("seated", true)
	for ti in a.get_track_count():
		var ty := a.track_get_type(ti)
		if not String(a.track_get_path(ti)).ends_with("Hips") or ty not in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D]:
			continue
		var src := idle if idle != null else a
		var it := src.find_track(a.track_get_path(ti), ty)
		if it < 0 or src.track_get_key_count(it) == 0:
			continue
		var v: Variant = src.track_get_key_value(it, 0)
		for k in a.track_get_key_count(ti):
			a.track_set_key_value(ti, k, v)


func _model_height() -> float:
	var top := 0.0
	for i in skel.get_bone_count():
		var g := skel.global_transform * skel.get_bone_global_rest(i)
		top = maxf(top, g.origin.y - global_position.y)
	return top


# ------------------------------------------------------------------------------------------------------ mount

func _mount() -> void:
	horse_anim = Unit._find_anim(horse)
	_horse_skel = Unit.find_skeleton(horse)
	if horse_anim:
		for n in horse_anim.get_animation_list():
			horse_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		var walk := "walk" if horse_anim.has_animation("walk") else horse_anim.get_animation_list()[0]
		horse_anim.play(walk)
		horse_anim.speed_scale = 0.0
	if _horse_skel:
		for i in _horse_skel.get_bone_count():
			if _horse_skel.get_bone_name(i).ends_with("Spine_1"):
				_horse_spine = i
		if _horse_spine >= 0:
			var g := _horse_skel.global_transform * _horse_skel.get_bone_global_rest(_horse_spine)
			_spine_rest = to_local(g.origin)
	# hips of the rider at rest, in unit space
	var hips := -1
	for i in skel.get_bone_count():
		if skel.get_bone_name(i).ends_with("Hips"):
			hips = i
	var hip_y := 0.95
	if hips >= 0:
		hip_y = to_local(skel.global_transform * skel.get_bone_global_rest(hips).origin).y
	_seat_y = _spine_rest.y - hip_y + 0.12
	model.position = Vector3(_spine_rest.x, _seat_y, _spine_rest.z)
	seat = SeatPose.new()
	skel.add_child(seat)
	seat.model = model


func _process(delta: float) -> void:
	var want := 0.0 if state in ["Attack", "Cheer", "Cast", "Hit"] else 1.0
	_carry = move_toward(_carry, want, delta * 6.0)
	for u in _upright:
		_keep_upright(u)
	if horse == null:
		return
	if horse_anim:
		horse_anim.speed_scale = clampf(move_speed / 1.5, 0.6, 2.0) if alive and is_moving_state() else 0.0
	if _horse_spine >= 0 and alive:
		var g := _horse_skel.global_transform * _horse_skel.get_bone_global_pose(_horse_spine)
		var now := to_local(g.origin)
		model.position = Vector3(_spine_rest.x, _seat_y + (now.y - _spine_rest.y), _spine_rest.z)


func play(s: String, blend: float = -1.0) -> void:
	super.play(s, blend)
	if beast and s == "Attack" and model:
		# one cycle for everything: the attack is the cycle sped up plus a lunge at the target
		if _lunge:
			_lunge.kill()
		_lunge = create_tween()
		_lunge.tween_property(model, "position", model_offset + Vector3(0, 0, -0.9 * model_scale * 2.0), 0.18)   # forward is -Z
		_lunge.tween_property(model, "position", model_offset, 0.35)


var _lunge: Tween


func _on_died() -> void:
	if _lunge:
		_lunge.kill()
	for l in _long:
		_drop(l[0], l[1])
	if beast and model:
		var tw := create_tween().set_parallel(true)
		tw.tween_property(model, "rotation:z", PI * 0.45, 1.0).set_ease(Tween.EASE_IN)
		tw.tween_property(model, "position", model_offset + Vector3.UP * radius * 0.5, 1.0)   # it lies on its flank, not in the ground
		if anim:
			anim.speed_scale = 0.0
		return
	if horse == null:
		return
	# the horse goes down on its side, the rider falls off the other side
	if seat:
		seat.active = false
	var tw := create_tween().set_parallel(true)
	tw.tween_property(horse, "rotation:z", PI * 0.48, 0.9).set_ease(Tween.EASE_IN)
	tw.tween_property(horse, "position:y", 0.3, 0.9)
	tw.tween_property(model, "position", Vector3(-0.9, 0.0, 0.0), 0.7).set_ease(Tween.EASE_IN)


# ------------------------------------------------------------------------------------------------------ weapons

## Long weapons [node, measure]: they fall flat beside the body (in the dead hand they stood up in the air).
var _long: Array = []


func _drop(w: Node3D, info: Dictionary) -> void:
	if not is_instance_valid(w) or not is_inside_tree():
		return
	w.reparent(self, true)
	var s := w.scale
	var flat := WeaponFit._frame(info["e"], info["thin"], Vector3(0.35, 0.0, -1.0), Vector3.UP)
	var at := w.position
	var tw := create_tween().set_parallel(true)
	tw.tween_property(w, "quaternion", flat.get_rotation_quaternion(), 0.55).set_delay(0.25).set_ease(Tween.EASE_IN)
	var mid: Vector3 = flat.scaled(s) * (info["centre"] as Vector3)
	var side := 1.0 if at.x >= 0.0 else -1.0
	var to := Vector3(side * (radius + 0.5), 0.06, 0.0) - mid
	tw.tween_property(w, "position", to, 0.55).set_delay(0.25).set_ease(Tween.EASE_IN)


## How far spears are raised upright (1: standing and walking; 0: as the hand turns them, in a blow).
var _carry := 1.0


func _keep_upright(u: Array) -> void:
	var w: Node3D = u[0]
	var att: Node3D = u[1]
	var info: Dictionary = u[2]
	var want: float = u[5]
	if not is_instance_valid(w) or not alive:
		return
	var e: Vector3 = info["e"]
	var point: Vector3 = e if info["head_plus"] else -e
	var up := Vector3.UP
	if u[3] in ["pole", "spear"]:
		up = (Vector3.UP + global_basis.z * -0.12).normalized()   # a staff leans a little forward
	var b := WeaponFit._frame(point, info["thin"], up, global_basis.x).scaled(Vector3.ONE * want)
	if u[3] == "spear" and _carry < 1.0:
		var free: Basis = (att.global_transform * (u[6] as Transform3D)).basis
		b = Basis(free.get_rotation_quaternion().slerp(b.get_rotation_quaternion(), _carry)).scaled(Vector3.ONE * want)
	var grip_local := WeaponFit.grip_point(info, "pole" if u[3] == "spear" else u[3])
	var hand: Vector3 = att.global_transform * u[4]
	w.global_transform = Transform3D(b, hand - b * grip_local)


## Weapons whose head is not their widest end (WeaponFit.measure takes the wider end for the head).
const HEAD_AT_THIN_END := ["NerysStaff", "SilasStaff", "Mira"]


func _attach_weapon(path: String, kind: String) -> void:
	if not ResourceLoader.exists(path):
		push_warning("%s: missing weapon %s" % [display_name, path])
		return
	var w: Node3D = (load(path) as PackedScene).instantiate()
	var info := WeaponFit.measure(w)
	if info.is_empty():
		w.free()
		return
	for n in HEAD_AT_THIN_END:
		if n in path:
			info["head_plus"] = not info["head_plus"]
	var bone_suffix := "RightHand"
	match kind:
		"bow", "held":
			bone_suffix = "LeftHand"
		"shield":
			bone_suffix = "LeftForeArm"
		"quiver":
			bone_suffix = "Spine2"
	var bone := -1
	for i in skel.get_bone_count():
		if skel.get_bone_name(i).ends_with(bone_suffix):
			bone = i
			break
	if bone < 0:
		w.free()
		return
	var att := BoneAttachment3D.new()
	att.bone_name = skel.get_bone_name(bone)
	skel.add_child(att)
	att.add_child(w)
	var bone_g := skel.global_transform * skel.get_bone_global_pose(bone)
	var s_bone := bone_g.basis.get_scale().x
	var want := global_basis.get_scale().x * model_scale
	var k := want / maxf(s_bone, 0.000001)   # weapon size in metres, whatever the armature scale is
	w.transform = WeaponFit.grip_transform(info, kind, k, s_bone / maxf(want, 0.000001))
	if kind in ["bow", "pole", "lance"]:
		_long.append([w, info])
	# bows, staves and lanterns stay upright whatever the wrist does (a bow held vertical, a staff planted)
	if kind in ["bow", "held"] or (kind == "pole" and "staff" in path.to_lower()):
		_upright.append([w, att, info, kind, WeaponFit.grip_offset * k, want])
	elif kind == "pole":   # spears and halberds: upright at rest (the head hung before the face), free in a blow
		_upright.append([w, att, info, "spear", WeaponFit.grip_offset * k, want, w.transform])
