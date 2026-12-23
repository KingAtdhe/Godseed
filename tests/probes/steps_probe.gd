extends SceneTree
## Footsteps (not shipped, 23 Dec 2026), pass/fail, in real time (no --fixed-fps: the audio clock runs beside it):
## godot --headless --path . -s tests/probes/steps_probe.gd
## 1 each kind of walker over earth and rock: the right sound; steps heard against steps the clip takes
## 2 forty on the move near the camera: at most 3 steps at once, never more than 16 voices; blows, deaths and skills
##   started in the thick of it are all heard as they are without the steps
## 3 far away, muted, volume at 0, paused, standing, dead: nothing      4 a march on the world map, near and far
var g: Node
var sfx: Node
var fails := 0
var field: Node3D
var cam: Camera3D


func _ok(good: bool, what: String) -> void:
	print(("  ok    " if good else "  FAIL  ") + what)
	if not good:
		fails += 1


func _initialize() -> void:
	await process_frame
	g = root.get_node("Game")
	sfx = root.get_node("Sfx")
	field = Node3D.new()
	root.add_child(field)
	cam = Camera3D.new()
	field.add_child(cam)
	cam.position = Vector3(0, 12, 12)
	cam.current = true
	await _kinds()
	await _mass()
	await _quiet()
	field.queue_free()
	await _map()
	print("RESULT steps_probe: %d failed" % fails)
	quit()


func _wait(s: float) -> void:
	await create_timer(s).timeout


func _steps(t: int) -> Array:
	return sfx.starts.filter(func(e): return e[0] >= t and String(e[1]).begins_with("step_"))


func _feet(where: String) -> Footsteps:
	var f := Footsteps.new().setup(func(): return field.get_children().filter(func(c): return c is Unit), func(_p): return where)
	field.add_child(f)
	return f


func _put(id: String, at: Vector3, st: String) -> Unit:
	var u: Unit = UnitDefs.make(id)
	field.add_child(u)
	u.position = at
	u.set_physics_process(false)
	u.play(st)
	return u


func _clear() -> void:
	for c in field.get_children():
		if c != cam:
			c.free()
	for p in sfx._pool3d:
		p.stop()
	sfx._last_start.clear()


func _kinds() -> void:
	print("kinds:")
	for c in [["Militia", "Walk", "grass", "step_soft"], ["Militia", "Run", "ember", "step_hard"], ["Slinger", "Run", "snow", "step_soft"],
			["Bowmen", "Walk", "vault", "step_hard"], ["Templars", "Walk", "grass", "step_armour"], ["Flameborn", "Walk", "grass", "step_heavy"],
			["GildedTyrant", "Walk", "marsh", "step_heavy"], ["Ashmaw", "Walk", "grass", "step_heavy"], ["Lancers", "Walk", "grass", "step_soft"],
			["Knights", "gallop", "ember", "step_hard"], ["Huntmother", "Run", "grass", "step_heavy"],
			["Tempest", "Walk", "grass", ""], ["Catapult", "Walk", "grass", ""]]:
		var u := _put(c[0], Vector3.ZERO, "Walk" if c[1] == "gallop" else c[1])
		if c[1] == "gallop":
			u.move_speed = 4.45
		_feet(c[2])
		await _wait(0.5)
		var t := Time.get_ticks_msec()
		await _wait(4.0)
		var h := _steps(t)
		var want := 0.0
		if c[3] != "":
			var legs := Footsteps._legs(u)   # a rider's are his horse's
			var by: AnimationPlayer = legs[0]
			want = StepTimes.AT[c[0]][legs[1]].size() * 4.0 * absf(by.get_playing_speed()) / by.current_animation_length
		_ok(h.all(func(e): return String(e[1]).begins_with(c[3])) and absf(h.size() - want) <= maxf(1.5, want * 0.2) and (c[3] != "" or h.is_empty()),
				"%s %s on %s: %d of %.1f steps %s" % [c[0], c[1], c[2], h.size(), want, h[0][1] if not h.is_empty() else "-"])
		_clear()


func _busy() -> Array:
	var all := 0
	var st := 0
	for p in sfx._pool3d:
		if p.playing:
			all += 1
			if p.get_meta("fam", "") == "steps":
				st += 1
	return [all, st]


## The same shower of blows, deaths and skills with and without forty pairs of feet: what of it is heard?
func _shower(feet: bool) -> Array:
	_clear()
	for i in 40:
		_put(["Militia", "Slinger", "Spearmen", "Templars"][i % 4], Vector3(i % 10 * 1.4 - 6.0, 0, -int(i / 10.0) * 1.6), "Walk" if i % 3 else "Run").anim.seek(randf() * 0.6)
	if feet:
		_feet("grass")
	await _wait(1.0)
	var t := Time.get_ticks_msec()
	var most := 0
	var most_steps := 0
	var k := 0
	while Time.get_ticks_msec() - t < 8000:
		await process_frame
		while k * 50 < Time.get_ticks_msec() - t:   # twenty calls a second
			k += 1
			sfx.play_at(["swing", "hit", "bow", "arrow_hit"][k % 4], Vector3.ZERO)
			if k % 12 == 0:
				sfx.play_at("death", Vector3.ZERO)
			if k % 40 == 0:
				sfx.play_at("skill_strike", Vector3.ZERO)
		var b := _busy()
		most = maxi(most, b[0])
		most_steps = maxi(most_steps, b[1])
	var h: Array = sfx.starts.filter(func(e): return e[0] >= t)
	var n := func(pre: Array) -> int: return h.filter(func(e): return pre.any(func(x): return String(e[1]).begins_with(x))).size()
	return [n.call(["swing", "hit", "bow", "arrow_hit"]), n.call(["death"]), n.call(["skill_"]), n.call(["step_"]), most, most_steps]


func _mass() -> void:
	print("forty on the move, twenty blows a second (blows, deaths, skills, steps, most voices, most steps at once):")
	var without: Array = await _shower(false)
	var with: Array = await _shower(true)
	print("    without feet %s\n    with feet    %s" % [without, with])
	_ok(with[4] <= 16 and with[5] <= 3, "voices within the limits")
	_ok(with[0] >= without[0] * 0.9 and with[1] >= without[1] - 1 and with[2] >= without[2], "no blow, death or skill gives way to a step")
	_clear()
	for i in 40:
		_put("Militia", Vector3(i % 10 * 1.4 - 6.0, 0, -int(i / 10.0) * 1.6), "Walk").anim.seek(randf())
	var feet := _feet("grass")
	await _wait(0.6)
	var us := Time.get_ticks_usec()
	for k in 1800:
		feet._process(1.0 / 60.0)
	print("    listening to forty costs %.3f ms a frame" % ((Time.get_ticks_usec() - us) / 1800000.0))
	var t := Time.get_ticks_msec()
	await _wait(5.0)
	var r := _steps(t).size() / 5.0
	_ok(r > 3.0 and r <= 9.1, "forty walking, no fight: %.1f steps a second" % r)
	# every voice taken: a blow takes a step's
	for c in field.get_children():
		if c != cam:
			c.free()
	for p in sfx._pool3d:
		p.stop()
	sfx._last_start.clear()
	sfx.play_at("step_soft", Vector3.ZERO)
	for p in sfx._pool3d:
		if not p.playing:
			p.stream = sfx._stream(sfx.SFX_DIR, "hooves")
			p.set_meta("fam", "roar")
			p.play()
	sfx.play_at("swing", Vector3.ZERO)
	_ok(sfx._pool3d.any(func(p): return p.get_meta("fam", "") == "swings"), "sixteen voices busy, one a step: the blow takes its place")
	_clear()


func _count(what: String, none: bool) -> void:
	await _wait(0.5)
	var t := Time.get_ticks_msec()
	await _wait(1.5)
	_ok(_steps(t).is_empty() == none, "%s: %d steps" % [what, _steps(t).size()])


func _quiet() -> void:
	print("quiet:")
	var u := _put("Militia", Vector3.ZERO, "Run")
	_feet("grass")
	await _count("near", false)
	cam.position = Vector3(0, 60, 60)
	await _count("85 m away", true)
	cam.position = Vector3(0, 12, 12)
	sfx.set_muted(true)
	await _count("muted", true)
	sfx.set_muted(false)
	sfx.set_volumes(-8.0, -82.0)
	_ok(AudioServer.is_bus_mute(AudioServer.get_bus_index("Battle")), "sound slider at 0: their bus is mute")
	sfx.set_volumes(-8.0, -2.0)
	paused = true
	await _count("paused", true)
	paused = false
	u.play("Idle")
	await _count("standing", true)
	u.play("Run")
	sfx.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	await _count("app in the background", true)
	sfx.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await _count("back again", false)
	u.die()
	await _count("dead", true)
	_clear()


func _map() -> void:
	print("a march on the world map:")
	g._reset()
	g.tut = -1
	g.playing = true
	change_scene_to_file("res://scenes/world/WorldMap.tscn")
	await _wait(4.0)
	var w: Node = current_scene
	g.army["Militia"] = 5
	g.army["Slinger"] = 5
	var a: Vector2 = w.gen.site("home")["pos"]
	var best := {}
	for s in w.gen.sites:
		if s["kind"] == "lair" and (best.is_empty() or a.distance_to(s["pos"]) < a.distance_to(best["pos"])):
			best = s
	var m: Dictionary = g.send_march("attack", best["id"], {"Militia": 5, "Slinger": 5}, false, w.gen.find_path(a, best["pos"]))
	for far in [false, true]:
		var t := 0
		for k in 200:
			m["dist"] = minf(m["dist"], m["length"] * 0.4)
			w.cam.distance = 90.0 if far else 16.0
			w.cam._zoom_target = w.cam.distance
			var p: Vector2 = g.march_pos(m)
			w.cam.look_at_point(Vector3(p.x, 0, p.y))
			await _wait(0.02)
			if k == 50:
				t = Time.get_ticks_msec()
		var n := _steps(t).size()
		_ok(n == 0 if far else n >= 4, "%s: %d steps %s in %.1f s" % ["from 90 m" if far else "close up", n,
				_steps(t).slice(0, 3).map(func(e): return e[1]), (Time.get_ticks_msec() - t) / 1000.0])
