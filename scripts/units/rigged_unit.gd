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
var _gaits: Array = []        # its row of GAITS ([]: only the Tripo walk)
var _gait := "none"           # what the horse is doing: a clip that moves it, "" standing
var _natural_walk := 1.0
var _natural_run := 0.0
## Weapons kept upright in the world (bows, staves, lanterns): [node, attachment, info, kind, grip offset, size when
## attached, its place in the hand, string side].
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
	if horse:
		_mount()
	_alias_clips()
	for w in weapons:
		_attach_weapon(w[0], w[1])
	# blow timing from the clip (measured with tests/probes/motion_probe.gd)
	var alen := clip_length("Attack")
	if alen > 0.0:
		var cd0 := attack_cooldown
		hit_time = alen * (0.6 if attack_style != "slash" else 0.45)
		if beast:
			alen /= BEAST_RATE
			hit_time = BEAST_HIT
		elif lib_meta("hit") > 0.0:
			hit_time = lib_meta("hit")
		attack_cooldown = maxf(attack_cooldown, alen + 0.25)
		# UnitDefs set `damage` for the old cooldown: keep the damage per second the stats ask for
		if cd0 > 0.0 and not is_equal_approx(cd0, attack_cooldown):
			damage *= attack_cooldown / cd0
	if bar_height <= 2.2:
		bar_height = _model_height() + 0.3


# ------------------------------------------------------------------------------------------------------ clips

## The presets' blows: the slash window is furthest out 1.42 s in; the cast's arm is out at 1.10 to 1.15 s into its window
## and stays there (the spell left at 1.3, up to 0.2 s after the arm had stopped, until 23 Dec 2026).
const SLASH_HIT := 1.42
const CAST_HIT := 1.15
## A beast has no attack clip: it rears back and lunges (`play`), its one cycle running at this speed meanwhile.
const BEAST_RATE := 2.2
const BEAST_HIT := 0.55
## Ground speed (m/s) of the four-legged walk clips at 1x, measured at the hooves. Negative: the clip was made for
## the other end of the animal and plays backwards. (Two-legged rigs: from the drift of the hips.)
## (18 Dec 2026: Knights' horse and Huntmother re-measured on the foot in contact, tests/probes/feet_probe.gd.)
## (Paragons' horse: re-rigged, its trot ("walk") is built at 1.53, tools/blender/build_paragons_horse.py.)
const PACE := {"LancersHorse": 1.15, "KnightsHorse": 0.64, "DreadridersHorse": 1.1, "ParagonsHorse": 1.53, "StormridersMount": 1.21,
		"VerdantHuntmother": -0.29, "HollowStonegrub": -0.5, "BehemothAshmaw": -0.7}
## Gaits built for them (23 Dec 2026, tools/blender/build_gaits.py), m/s at 1x: [battle clip, pace, gallop, pace]. The Tripo
## walks above never planted a hoof: a front hoof of the Lancers' and the Stormriders' horse swept 40 cm under the ground.
## They stay for a body without these clips and, for the Huntmother, for her blow.
const GAITS := {"LancersHorse": ["trot", 2.05, "gallop", 4.45], "KnightsHorse": ["trot", 2.05, "gallop", 4.45],
		"DreadridersHorse": ["trot", 2.05, "gallop", 4.45], "ParagonsHorse": ["walk", 1.53, "gallop", 4.45],
		"StormridersMount": ["trot", 2.7, "gallop", 4.45], "VerdantHuntmother": ["stride", 1.0, "gallop", 4.455]}
const GALLOP_FROM := 3.3    # m/s for a body of size 1: slower than this they trot
## Two-legged rigs whose hips drift further than their feet step (tiny root feet): the clip they walk with and the
## speed of the foot on the ground at 1x (m/s, feet_probe). The Umbra and Aurum Saplings scuttle with their run.
const STRIDE := {"UmbraSapling": ["run", 1.25], "AurumSapling": ["run", 1.0], "TideSapling": ["walk", 0.39],
		"VerdantSapling": ["walk", 0.46], "Rootbreaker": ["walk", 1.59], "Dorran": ["walk", 0.97], "Toma": ["walk", 0.74],
		"BehemothRotroot": ["walk", 0.535], "HollowTidelord": ["walk", 0.7], "BehemothBoneBell": ["walk", 0.753],
		"BehemothDrownedChoir": ["walk", 0.528]}   # (tools/blender/sculpt_bosses.py)


static func _stride_of(scene: PackedScene) -> Array:
	for k in STRIDE:
		if scene != null and k.to_lower() in scene.resource_path.to_lower():
			return STRIDE[k]
	return []


static func _gaits_of(scene: PackedScene) -> Array:
	for k in GAITS:
		if scene != null and k in scene.resource_path:
			return GAITS[k]
	return []


static func _pace_of(scene: PackedScene) -> float:
	for k in PACE:
		if scene != null and k in scene.resource_path:
			return PACE[k]
	return 1.0


## Seconds into the Attack clip at which it lands (kept on the shared clip).
func lib_meta(k: String) -> float:
	return float(anim.get_animation("Attack").get_meta(k, 0.0)) if anim.has_animation("Attack") else 0.0


## Which baked attack this unit fights with: bow, crossbow, thrust or "" (a preset clip).
func _baked() -> String:
	for w in weapons:
		if w[1] in ["bow", "crossbow"] and attack_style == "shoot":
			return w[1]
		if attack_style != "cast" and (w[1] == "lance" or (w[1] == "pole" and (horse != null or "spear" in String(w[0]).to_lower()))):
			return "thrust"
	return ""


func _add(lib: AnimationLibrary, st: String, a: Animation, hit: float) -> void:
	a.set_meta("hit", hit)
	lib.add_animation(st, a)


func _alias_clips() -> void:
	var lib := anim.get_animation_library("")
	# Units of one model share its clips. A stand-in body (the download pack missing) is shared by units that fight
	# differently (Benedikt's cast on Kael's body, Radiant's on the Sunknight's): such a unit gets its own list of
	# the same clips, so its blow is its own and not that of whoever was built first.
	var how := "%s|%s|%s|%s" % [attack_style, _baked(), horse != null, beast]
	if lib.has_meta("how") and String(lib.get_meta("how")) != how:
		var own := AnimationLibrary.new()
		for n in lib.get_animation_list():
			if not n in ["Attack", "Skill", "Ready", "Walk", "Idle", "Hit", "Run", "Death", "Cheer", "Cast"]:
				own.add_animation(n, lib.get_animation(n))
		anim.remove_animation_library("")
		anim.add_animation_library("", own)
		lib = own
	lib.set_meta("how", how)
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
		if _open_ended(lib.get_animation(cyc)):   # a clip that is one slow turn, not a cycle
			lib.get_animation(cyc).set_meta("there_and_back", true)
		map.erase("Death")
		_gaits = _gaits_of(model_scene)
		if not _gaits.is_empty() and lib.has_animation(_gaits[0]):
			map["Walk"] = _gaits[0]
			map["Run"] = _gaits[2]
			map["Idle"] = "stand"
			_natural_run = _gaits[3]
		else:
			_gaits = []
	var stride := _stride_of(model_scene)
	if not stride.is_empty() and not horse and lib.has_animation(stride[0]):
		map["Walk"] = stride[0]
		_natural_walk = stride[1]
		if stride[0] == "run":
			_natural_run = stride[1]
	var bake := _baked()
	if bake != "" and lib.has_animation("idle") and not lib.has_animation("Attack"):
		var pb := PoseBake.new(skel, model, lib.get_animation("idle"))
		if pb.ok():
			_add(lib, "Attack", pb.clip(bake, horse != null), PoseBake.THRUST if bake == "thrust" else PoseBake.LOOSE)
			lib.add_animation("Ready", pb.ready_pose(bake, horse != null))
	if not beast and not lib.has_animation("Attack") and lib.has_animation(atk) and lib.get_animation(atk).length > 4.0:
		match atk:
			# the "slash" preset is 6.6 s: a wind-up, one swing, a long stillness. Played whole, melee troops struck
			# once every 6.8 s (balance probe, 14 Dec 2026). The Attack is the 2.2 s window round the swing.
			"slash": _add(lib, "Attack", _window(lib, "slash", 0.6, 2.8), SLASH_HIT)
			# the "cast" preset is 5.4 s; the throw is out at 2.55 s
			"cast": _add(lib, "Attack", _window(lib, "cast", 1.4, 3.8), CAST_HIT)
			"shoot": _add(lib, "Attack", _window(lib, "shoot", 7.4, 8.7), PoseBake.LOOSE)
	# a champion's call (heal, guard, rally): the caster's throw, or the weapon raised high
	if not lib.has_animation("Skill"):
		if lib.has_animation("cast"):
			_add(lib, "Skill", _window(lib, "cast", 1.4, 3.8), CAST_HIT)
		elif lib.has_animation("cheer"):
			_add(lib, "Skill", _window(lib, "cheer", 0.9, 2.2), 0.45)
	if lib.has_animation("cast"):
		_on_the_spot(lib.get_animation("cast"))
	for st in map:
		var clip: String = map[st]
		if lib.has_animation(clip) and not lib.has_animation(st):
			var a := lib.get_animation(clip)
			if beast and st in ["Attack", "Hit"]:   # a blow ends, the same cycle walked does not: a clip of its own
				a = a.duplicate()
			lib.add_animation(st, a)
	if beast:
		var pace := _pace_of(model_scene)
		clip_speed["Idle"] = 0.12 * signf(pace)
		clip_speed["Attack"] = BEAST_RATE * signf(pace)
		clip_speed["Walk"] = signf(pace) * clampf(move_speed / absf(pace), 0.4, 3.6)
		if not _gaits.is_empty():
			clip_speed["Idle"] = 1.0
			clip_speed["Walk"] = clampf(move_speed / float(_gaits[1]), 0.4, 2.7)
	elif not horse:
		clip_speed["Walk"] = clampf(move_speed / maxf(_natural_walk, 0.1), 0.25, 2.7)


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
			if n in ["walk", "run"]:   # kept on the shared clip: the second unit of a type finds the drift already gone
				if not a.has_meta("in_place"):
					a.set_meta("drift", drift.length() / maxf(a.length, 0.01))
				if n == "walk":
					_natural_walk = float(a.get_meta("drift", 0.0)) * sk_scale
				else:
					_natural_run = float(a.get_meta("drift", 0.0)) * sk_scale
			if a.has_meta("in_place"):
				continue
			var t0 := a.track_get_key_time(ti, 0)
			var t1 := a.track_get_key_time(ti, nk - 1)
			for k in nk:
				var u := (a.track_get_key_time(ti, k) - t0) / maxf(t1 - t0, 0.0001)
				var v: Vector3 = a.track_get_key_value(ti, k)
				a.track_set_key_value(ti, k, v - drift * u)
			if n == "run" and lib.has_animation("idle"):
				_centre(a, ti, lib.get_animation("idle"))
		a.set_meta("in_place", true)


## The run preset starts a stride out: every runner ran a metre ahead of his own shadow, on a march up to the back of
## whoever led (23 Dec 2026, tests/probes/centre_probe.gd). His hips now keep, on average, where they are when he stands.
static func _centre(a: Animation, ti: int, idle: Animation) -> void:
	var it := idle.find_track(a.track_get_path(ti), Animation.TYPE_POSITION_3D)
	var nk := a.track_get_key_count(ti)
	if it < 0 or idle.track_get_key_count(it) == 0 or nk == 0:
		return
	var off: Vector3 = idle.track_get_key_value(it, 0)
	for k in nk:
		off -= (a.track_get_key_value(ti, k) as Vector3) / nk
	for k in nk:
		a.track_set_key_value(ti, k, (a.track_get_key_value(ti, k) as Vector3) + Vector3(off.x, 0.0, off.z))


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
		var steps := int((t1 - t0) * 20.0)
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


## A model shown standing on the map (the Behemoth's lair, a story's boss): its idle, or for one with only a walk cycle
## that cycle so slow that it breathes instead of treading on the spot.
static func stand(ap: AnimationPlayer) -> void:
	if ap == null or ap.get_animation_list().is_empty():
		return
	var list := ap.get_animation_list()
	var clip := String(list[0])
	for n in ["walk", "stand", "idle"]:
		if list.has(n):
			clip = n
	var a := ap.get_animation(clip)
	a.loop_mode = Animation.LOOP_PINGPONG if _open_ended(a) else Animation.LOOP_LINEAR
	ap.play(clip, -1.0, {"idle": 0.6, "stand": 1.0}.get(clip, 0.15))


## True when a clip ends in another pose than it starts in: looped, it would snap back each time round.
static func _open_ended(a: Animation) -> bool:
	for ti in a.get_track_count():
		var n := a.track_get_key_count(ti)
		if a.track_get_type(ti) == Animation.TYPE_ROTATION_3D and n > 1 \
				and (a.track_get_key_value(ti, 0) as Quaternion).angle_to(a.track_get_key_value(ti, n - 1)) > 0.12:
			return true
	return false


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
		_gaits = _gaits_of(mount_scene)
		if _gaits.is_empty() or not horse_anim.has_animation(_gaits[2]):
			var walk: String = "walk" if horse_anim.has_animation("walk") else horse_anim.get_animation_list()[0]
			_gaits = [walk, absf(_pace_of(mount_scene)), walk, absf(_pace_of(mount_scene))]
		_step_horse()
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
	var want := 0.0 if state in ["Attack", "Ready"] else 1.0
	_carry = move_toward(_carry, want, delta * 6.0)
	for u in _upright:
		_keep_upright(u)
	if _nock:
		_hold_arrow()
	if horse == null:
		return
	if horse_anim:
		_step_horse()
	if _horse_spine >= 0 and alive:
		var g := _horse_skel.global_transform * _horse_skel.get_bone_global_pose(_horse_spine)
		var now := to_local(g.origin)
		model.position = Vector3(_spine_rest.x, _seat_y + (now.y - _spine_rest.y), _spine_rest.z)


## The horse trots or gallops at the pace of the ground and stands on its four feet otherwise (it used to freeze wherever
## the walk was). One that dies stops as it is and falls.
func _step_horse() -> void:
	if not alive:
		horse_anim.speed_scale = 0.0
		return
	var v := move_speed / maxf(scale.x, 0.1)
	var at := (2 if v > GALLOP_FROM else 0) if is_moving_state() else -1
	var clip: String = _gaits[at] if at >= 0 else ""
	if clip != _gait:
		var blend := 0.0 if _gait == "none" else 0.25
		_gait = clip
		if at >= 0:
			horse_anim.play(clip, blend)
		elif horse_anim.has_animation("stand"):
			horse_anim.play("stand", blend)
			horse_anim.seek(fmod(get_instance_id() * 0.37, 3.0))   # not all in step
		else:
			horse_anim.play(_gaits[0], blend, 0.0)
	horse_anim.speed_scale = clampf(v / float(_gaits[at + 1]), 0.6, 3.3) if at >= 0 else 1.0


## On the world map those on foot run: the presets' run covers 3.4 to 4.1 m/s, a march (6 m/s, bodies x1.35) needs 4.4.
func _travel_state() -> String:
	run_speed = _natural_run if horse == null and _natural_run > 0.1 else 0.0
	return super._travel_state()


func travel(ground: float) -> void:
	super.travel(ground)
	if horse:   # a horse's legs follow `move_speed` in _process
		move_speed = ground


## Between two blows archers and spears stay in their stance.
func _idle_state() -> String:
	return "Ready" if order == Order.ATTACK and has_state("Ready") else "Idle"


func play(s: String, blend: float = -1.0) -> void:
	super.play(s, blend)
	if beast and s == "Attack" and model:
		# one cycle for everything: the attack is the cycle sped up, the beast rears back and lunges (there at BEAST_HIT)
		if _lunge:
			_lunge.kill()
		var k := model_scale
		var rear := 0.16 * cos(model.rotation.y)
		_lunge = create_tween()
		_lunge.tween_property(model, "position", model_offset + Vector3(0, 0, 0.5 * k), 0.36).set_trans(Tween.TRANS_SINE)
		_lunge.parallel().tween_property(model, "rotation:x", rear, 0.36).set_trans(Tween.TRANS_SINE)
		_lunge.tween_property(model, "position", model_offset + Vector3(0, 0, -1.8 * k), BEAST_HIT - 0.36).set_ease(Tween.EASE_IN)   # forward is -Z
		_lunge.parallel().tween_property(model, "rotation:x", -rear * 0.5, BEAST_HIT - 0.36)
		_lunge.tween_interval(0.08)
		_lunge.tween_property(model, "position", model_offset, 0.45).set_trans(Tween.TRANS_SINE)
		_lunge.parallel().tween_property(model, "rotation:x", 0.0, 0.45)


## Cross-fades measured with tests/probes/blend_probe.gd (18 Dec 2026): at the old 0.15 s nearly every change but
## walk and idle moved some joint faster than the unit's own blow (casters' windows and cheers start far from idle).
## Into a blow: a third of the way to its hit, 0.15 to 0.45 s, so the pose at the hit is the blow's own; from the
## archers' and spears' stance (the blow's first pose) 0.15 s. Out of blows, hits, calls and cheers 0.5 s.
const BLEND_TO := {"Hit": 0.25, "Death": 0.35, "Cheer": 0.6, "Walk": 0.25, "Move": 0.25, "Run": 0.3, "Idle": 0.25, "Ready": 0.25}
const BLEND_FROM := {"Attack": 0.5, "Hit": 0.5, "Skill": 0.5, "Cheer": 0.5}


func blend_for(from: String, to: String) -> float:
	if to == "Attack" or to == "Skill":
		if from == "Ready":
			return blend_time
		var hit := hit_time if to == "Attack" else float(anim.get_animation(clip_prefix + to).get_meta("hit", 0.5))
		return clampf(hit * 0.35, 0.15 if to == "Attack" else 0.3, 0.45)   # a call raised from the cheer starts mid-raise
	if to in ["Hit", "Death", "Cheer"] or not BLEND_FROM.has(from):
		return BLEND_TO.get(to, blend_time)
	return BLEND_FROM[from]


## The arrow on the string (or the bolt in its groove) until it flies.
var _nock: MeshInstance3D


func _make_arrow() -> void:
	var c := CylinderMesh.new()
	c.top_radius = 0.014
	c.bottom_radius = 0.014
	c.height = 0.75 if projectile_kind == "arrow" else 0.45
	c.radial_segments = 4
	c.rings = 1
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.62, 0.5, 0.36)
	m.roughness = 1.0
	c.material = m
	_nock = MeshInstance3D.new()
	_nock.mesh = c
	_nock.rotation.x = -PI * 0.5
	_nock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_nock.visible = false
	add_child(_nock)


func _hold_arrow() -> void:
	var t := anim.current_animation_position if state == "Attack" and anim.is_playing() else 99.0
	_nock.visible = alive and t > 0.15 and t < hit_time
	if _nock.visible:
		_nock.position = to_local(_hand_at("RightHand")) + Vector3(0, 0, -0.36 if projectile_kind == "arrow" else -0.3)


func _hand_at(bone: String) -> Vector3:
	var b := skel.find_bone("mixamorig_" + bone)
	return skel.global_transform * skel.get_bone_global_pose(b).origin if b >= 0 else global_position + Vector3.UP * 1.2


## What a shooter sends leaves from its hand.
func _muzzle() -> Vector3:
	if skel == null:
		return super._muzzle()
	return _hand_at("RightHand") - global_basis.z.normalized() * 0.35


var _lunge: Tween


## Their death clip already ends where it should, partly in the earth: the Tidelord's wave goes under and he with it, the
## Drowned Choir's coils sag into the mud, the Bone Bell's cage breaks down on it.
const SINKS := ["Tidelord", "DrownedChoir", "BoneBell"]


## Lays the dead on the ground: the fall was made for an average body, so a floating wraith ended up in the air and the
## big stone and wood bodies half in the earth. Only clear misses are moved, over the length of the fall.
func _settle() -> void:
	if beast or horse != null or skel == null or not anim.has_animation("Death"):
		return
	for k in SINKS:
		if model_scene != null and k in model_scene.resource_path:
			return
	var a := anim.get_animation("Death")
	if not a.has_meta("low"):
		var now := anim.current_animation_position
		anim.seek(a.length * 0.999, true)
		var low := INF
		for i in skel.get_bone_count():
			low = minf(low, to_local(skel.global_transform * skel.get_bone_global_pose(i).origin).y)
		anim.seek(now, true)
		a.set_meta("low", low)
	var off: float = a.get_meta("low")
	var by := 0.08 - off if off > 0.18 else (-0.5 * off if off < -0.15 else 0.0)
	if by != 0.0:
		create_tween().tween_property(model, "position:y", model.position.y + by, a.length * 0.7)


## Beasts too wide to lie on their side go down where they stand (on its flank the Ashmaw stood on two feet):
## [tilt, how much of its height is left, how far it sinks (model metres)].
const SLUMP := {"Ashmaw": [0.16, 0.55, -0.1]}


## Height of the lowest joint under the model's origin when it is rolled by `z`.
func _lowest(z: float) -> float:
	var b: Basis = Basis.from_euler(Vector3(0, model.rotation.y, z)) * Basis.from_scale(model.scale)
	var low := INF
	for i in skel.get_bone_count():
		low = minf(low, (b * model.to_local(skel.global_transform * skel.get_bone_global_pose(i).origin)).y)
	return low


func _on_died() -> void:
	if _lunge:
		_lunge.kill()
	for l in _long:
		_drop(l[0], l[1], (_spine_rest.y + 1.75 * model_scale) if horse else NAN)
	_settle()
	if beast and model:
		var fall: Array = [PI * 0.45, 1.0, NAN]
		for k in SLUMP:
			if model_scene != null and k in model_scene.resource_path:
				fall = SLUMP[k]
		var y := model_offset.y + (radius * 0.5 if is_nan(fall[2]) else float(fall[2]) * model_scale)
		if model_scene != null and "Huntmother" in model_scene.resource_path:   # slim: her flank on the grass (an antler takes the lowest joint)
			y = model_offset.y - 0.14 - _lowest(fall[0])
		var tw := create_tween().set_parallel(true)
		tw.tween_property(model, "rotation:z", fall[0], 1.0).set_ease(Tween.EASE_IN)
		tw.tween_property(model, "rotation:x", 0.0, 0.3)
		tw.tween_property(model, "scale:y", model_scale * float(fall[1]), 1.0).set_ease(Tween.EASE_IN)
		tw.tween_property(model, "position", Vector3(model_offset.x, y, model_offset.z), 1.0)   # it lies on its flank, not in the ground
		if anim:
			anim.speed_scale = 0.0
		return
	if horse == null:
		return
	# the horse goes down on its side, its back toward +X (the rider's right); the rider goes with it, then is thrown
	var tw := create_tween().set_parallel(true)
	tw.tween_property(horse, "rotation:z", PI * 0.48, HORSE_FALL)
	tw.tween_property(horse, "position:y", 0.3, HORSE_FALL)
	_thrown_from = [model.position, model.basis]
	_land = Vector3(_spine_rest.y + 1.0 * model_scale, 0.0, _spine_rest.z - 0.25 * model_scale)
	tw.tween_method(_throw, 0.0, RIDER_LAND, RIDER_LAND)
	if seat:   # the legs leave the saddle shape while he flies
		tw.tween_property(seat, "influence", 0.0, RIDER_LAND - RIDE_DOWN).set_delay(RIDE_DOWN)
	if anim.current_animation == clip_prefix + "Death":
		anim.seek(DEATH_FROM, true)


## A rider's fall (18 Dec 2026). The horse rolls onto its side in HORSE_FALL s. The rider tips with it, seated, for
## RIDE_DOWN s, is thrown clear past its back and is on the ground at RIDER_LAND, beside the horse. His own death
## clip plays from DEATH_FROM, so its hips reach the ground (1.6 s into the Tripo death, tests/probes/rider_probe.gd)
## as he lands: 1.6 - 0.75 = 0.85 s.
const HORSE_FALL := 0.9
const RIDE_DOWN := 0.3
const RIDER_LAND := 0.85
const DEATH_FROM := 0.75
var _thrown_from: Array = []
var _land := Vector3.ZERO


func _throw(t: float) -> void:
	if not is_instance_valid(model):
		return
	var p0: Vector3 = _thrown_from[0]
	var b0: Basis = _thrown_from[1]
	var tip := func(at: float) -> Array:   # the rider as part of the falling horse
		var a := PI * 0.48 * at / HORSE_FALL
		var r := Basis(Vector3(0, 0, 1), -a)
		return [r * p0 + Vector3.UP * 0.3 * at / HORSE_FALL, a]
	if t <= RIDE_DOWN:
		var now: Array = tip.call(t)
		model.position = now[0]
		model.basis = Basis(Vector3(0, 0, 1), -float(now[1])) * b0
		return
	var off: Array = tip.call(RIDE_DOWN)
	var u := (t - RIDE_DOWN) / (RIDER_LAND - RIDE_DOWN)
	var s: Vector3 = off[0]
	var pos := s.lerp(_land, u)
	pos.y = s.y * (1.0 - u) * (1.0 - u) + 0.45 * model_scale * 4.0 * u * (1.0 - u)   # up off the saddle, then down
	model.position = pos
	model.basis = Basis(Vector3(0, 0, 1), -float(off[1]) * (1.0 - u * u)) * b0


# ------------------------------------------------------------------------------------------------------ weapons

## Long weapons [node, measure]: they fall flat beside the body (in the dead hand they stood up in the air).
var _long: Array = []


## at_x: where it lands across (a rider's weapon falls beyond him, past the horse).
func _drop(w: Node3D, info: Dictionary, at_x: float = NAN) -> void:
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
	var to := Vector3(side * (radius + 0.5) if is_nan(at_x) else at_x, 0.06, 0.0) - mid
	tw.tween_property(w, "position", to, 0.55).set_delay(0.25).set_ease(Tween.EASE_IN)


## How far spears are raised upright (1: standing and walking; 0: as the hand turns them, in a blow).
var _carry := 1.0


func _keep_upright(u: Array) -> void:
	var w: Node3D = u[0]
	var att: Node3D = u[1]
	var info: Dictionary = u[2]
	# the unit's size now: a god grows, a chief and a city god are scaled after they are built (their staves, scythes and
	# spears kept the size of a new unit: at Ascendant the 20 m city god carried a 2 m scythe)
	var want := global_basis.get_scale().x * model_scale
	if not is_instance_valid(w) or not alive:
		return
	var e: Vector3 = info["e"]
	var kind: String = u[3]
	var point: Vector3 = e if info["head_plus"] else -e
	if kind == "lance" and not info.get("head_set", false):
		point = e if float(info["guard_t"]) < 0.5 else -e
	var fwd := -global_basis.z.normalized()
	var up := Vector3.UP
	var side := global_basis.x
	match kind:
		"pole", "spear": up = (Vector3.UP - fwd * 0.12).normalized()   # a staff leans a little
		"lance": up = (Vector3.UP * 0.55 + fwd).normalized()           # a lance rides point up, ahead
		"bow": side *= u[7]                                             # the string towards the archer
	var b := WeaponFit._frame(point, info["thin"], up, side).scaled(Vector3.ONE * want)
	var free: Transform3D = u[6]
	if kind in ["spear", "lance"] and _carry < 1.0:
		var aim := WeaponFit._frame(point, info["thin"], (fwd - Vector3.UP * 0.04).normalized(), side) if _thrusts \
				else (att.global_transform * free).basis
		b = Basis(aim.get_rotation_quaternion().slerp(b.get_rotation_quaternion(), _carry)).scaled(Vector3.ONE * want)
	elif kind == "crossbow":   # in the hand at rest, level at the target when it shoots
		var level := WeaponFit._frame(point, info["thin"], fwd, Vector3.UP)
		var held := (att.global_transform * free).basis
		b = Basis(level.get_rotation_quaternion().slerp(held.get_rotation_quaternion(), _carry)).scaled(Vector3.ONE * want)
	var grip_local: Vector3 = free.affine_inverse() * (u[4] as Vector3)
	var hand: Vector3 = att.global_transform * u[4]
	w.global_transform = Transform3D(b, hand - b * grip_local)
	if kind == "bow":   # the hand closes on the grip, not on the middle between grip and string
		w.global_position -= fwd * (info["size"] as Vector3).dot(info["mid"]) * 0.32 * want


## Spears and lances stab (PoseBake); halberds and scythes swing freely in the hand.
var _thrusts := false
## Bows modelled with the string on the far side.
const STRING_FIRST := ["BowmenBow", "LongbowsLongbow", "StarshotBow", "SelaBow", "MorvaneBow"]


## Weapons whose head is not their widest end (WeaponFit.measure takes the wider end for the head).
const HEAD_AT_THIN_END := ["NerysStaff", "SilasStaff", "Mira"]


func _attach_weapon(path: String, kind: String) -> void:
	if not Packs.has(path):
		if not Packs.waiting():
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
	var hold := WeaponFit.grip_offset * k   # where it is held, in the bone's units
	if kind == "pole" and "staff" in path.to_lower() and not GripPose.NOT_FOR.any(func(n): return n in path):
		var grip := GripPose.new().measure(skel, path)
		if grip.hold != Vector3.INF:   # in the closed hand, not across the wrist
			w.position += grip.hold - hold
			hold = grip.hold
			skel.add_child(grip)
		else:
			grip.free()
	if kind in ["bow", "pole", "lance"]:
		_long.append([w, info])
	# bows, staves and lanterns stay upright whatever the wrist does (a bow held vertical, a staff planted); spears
	# and halberds are upright at rest (the head hung before the face) and level or free in a blow
	var as_kind := kind
	if kind == "pole" and not "staff" in path.to_lower():
		as_kind = "lance" if horse else "spear"
		info["head_set"] = horse != null   # its head is its wide end; a true lance has its guard there
	if as_kind in ["bow", "held", "pole", "spear", "lance", "crossbow"]:
		var flip := 1.0
		for n in STRING_FIRST:
			if n in path:
				flip = -1.0
		_upright.append([w, att, info, as_kind, hold, want, w.transform, flip])
	_thrusts = _thrusts or (_baked() == "thrust" and as_kind in ["spear", "lance"])
	if kind in ["bow", "crossbow"] and _nock == null and projectile_kind in ["arrow", "bolt"]:
		_make_arrow()
