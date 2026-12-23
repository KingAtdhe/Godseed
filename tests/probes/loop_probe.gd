extends SceneTree
## Motion that must not stop, and blows that must not come early (not shipped). Every unit stands 40 s and walks 12 s:
## the clip still plays and the pose still changes (until 23 Dec 2026 every rigged body froze after one cycle). The
## step over the loop's seam is compared with the clip's own steps. Then each unit that fights strikes a dummy: the hit (or the missile) comes
## `hit_time` after the blow starts, and the unit is free again when its clip is over.
## IDS=Militia,Kael godot --headless --path . --fixed-fps 30 -s tests/probes/loop_probe.gd
const DT := 1.0 / 60.0   # a physics tick
var ids: Array = []
var bad := 0
var i := -1
var f := 0
var u: Unit
var foe: Unit
var began := -1
var hit := -1
var phase := "next"


func _initialize() -> void:
	ids = UnitDefs.TROOPS.keys() + UnitDefs.CHAMPIONS.keys() + UnitDefs.GODS.keys() + UnitDefs.SAPLINGS.keys() + UnitDefs.HOLLOW.keys()
	if OS.get_environment("IDS") != "":
		ids = Array(OS.get_environment("IDS").split(","))


func _fail(what: String) -> void:
	bad += 1
	print("FAIL %s: %s" % [ids[i], what])


## The unit's clip after `secs` more of play: does it still play, and does it still move?
func _keeps(st: String, secs: float) -> void:
	u.loop(st)
	u.anim.advance(secs)
	if not u.anim.is_playing():
		return _fail("%s stops within %.0f s" % [st, secs])
	var p0 := _pose()
	var moved := 0.0
	for k in 20:
		u.anim.advance(0.1)
		moved = maxf(moved, _step(p0, _pose()))
	if moved < 0.0005 and st != "Ready":
		_fail("%s does not move (%.4f m in 2 s)" % [st, moved])


func _pose() -> PackedVector3Array:
	var out := PackedVector3Array()
	var sk := Unit.find_skeleton(u.model)
	if sk == null:
		for c in [Vector3.ZERO, Vector3.UP, Vector3.RIGHT]:
			out.append(u.model.transform * c)
		return out
	for b in sk.get_bone_count():
		out.append(u.to_local(sk.global_transform * sk.get_bone_global_pose(b).origin))
	return out


func _step(a: PackedVector3Array, b: PackedVector3Array) -> float:
	var m := 0.0
	for k in a.size():
		m = maxf(m, a[k].distance_to(b[k]))
	return m


## The jump from the clip's last pose to its first against its largest step in a frame.
func _seam(st: String) -> void:
	var a := u.anim.get_animation(u.clip_prefix + st)
	if a.loop_mode == Animation.LOOP_PINGPONG:   # goes back the way it came: no seam
		return
	u.anim.play(u.clip_prefix + st, 0.0, 1.0)
	var top := 0.0
	var first := PackedVector3Array()
	var last := PackedVector3Array()
	var n := int(a.length * 30.0)
	for k in n + 1:
		u.anim.seek(a.length * k / n * 0.9999, true)
		var p := _pose()
		if k == 0:
			first = p
		else:
			top = maxf(top, _step(last, p))
		last = p
	var s := _step(last, first)
	if s > maxf(top * 1.6, 0.03 * u.model_scale):
		print("  seam %-14s %s: %.3f m, its largest step %.3f" % [ids[i], st, s, top])


func _physics_process(_d: float) -> bool:
	f += 1
	if phase == "next":
		if u:
			u.free()
			foe.free()
		i += 1
		if i >= ids.size():
			print("loops and blows: %d units, %d failed" % [ids.size(), bad])
			quit(1 if bad else 0)
			return true
		u = UnitDefs.make(ids[i])
		root.add_child(u)
		if u.unit_class != "siege" or u is RiggedUnit:   # an engine at rest stands still
			_keeps("Idle", 40.0)
		if u.move_speed > 0.0:
			_keeps(u._move_state(), 12.0)
			_seam(u._move_state())
		_seam("Idle")
		u.state = ""
		foe = UnitDefs.make("Militia")
		root.add_child(foe)
		u.setup_battle(0)
		foe.setup_battle(1)
		foe.ai_enabled = false
		foe.max_hp = 1e9
		foe.hp = 1e9
		u.siege_only = false
		foe.position = Vector3(0, 0, -(u.radius + foe.radius + minf(u.attack_range * 0.8, 3.0)))
		u.order_attack(foe)
		began = -1
		hit = -1
		foe.damaged.connect(func(_w, _a): hit = f if hit < 0 else hit)
		phase = "fight"
		f = 0
		return false
	if began < 0 and u.busy() and u._action == "Attack":
		began = f
	if u.ranged and hit < 0 and began >= 0 and f > began:
		for c in root.get_children():
			if c is Projectile:
				hit = f
	if began >= 0 and hit >= 0 and not u.busy():
		var t := (hit - began) * DT
		var free := (f - began) * DT
		var clip := u.clip_length("Attack") / absf(float(u.clip_speed.get("Attack", 1.0)))
		if absf(t - u.hit_time) > 0.07:
			_fail("struck at %.2f s, the blow lands at %.2f" % [t, u.hit_time])
		if absf(free - clip) > 0.15:
			_fail("free after %.2f s, the clip lasts %.2f" % [free, clip])
		for c in root.get_children():
			if c is Projectile:
				c.free()
		phase = "next"
	elif f > 800:
		_fail("no blow within 13 s (began %d, hit %d)" % [began, hit])
		phase = "next"
	return false
