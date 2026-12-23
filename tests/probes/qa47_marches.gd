extends SceneTree
## Every body on a march (not shipped, qa 23 Dec 2026): troops, champions and gods out, called back, at work,
## waiting for their battle, faster and slower; their clip fits what they do, plays and moves, at most TRAVEL_MAX times its
## pace. Those with a run run, nobody runs on the spot. GODSEED_NO_PACK=1: the same with the stand-ins.
## godot --headless --path . --fixed-fps 30 -s tests/probes/qa47_marches.gd      Prints MARCHES PASS / FAIL.
var game: Node
var fails := 0
var checks := 0


func _ok(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		print("FAIL  ", what)
		fails += 1


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _wait(2)
	game = root.get_node("Game")
	game._reset()
	game.tut = -1
	game.story_seen.append("1:awakening")
	change_scene_to_file("res://scenes/world/WorldMap.tscn")
	await _wait(30)
	var stood := {}
	var runs := 0
	for id in UnitDefs.TROOPS.keys() + UnitDefs.CHAMPIONS.keys() + UnitDefs.GODS.keys():
		game.marches.clear()
		await _wait(2)
		game.hero_home = true
		game.champion_home = true
		game.champion = ""
		var units := {"Militia": 1}
		game.army["Militia"] = 5
		var god := UnitDefs.GODS.has(id)
		if UnitDefs.TROOPS.has(id):
			game.army[id] = 5
			units = {id: 1}
		elif god:
			game.god_body = id
		else:
			game.champion = id
		var home: Vector2 = current_scene.gen.site("home")["pos"]
		var path := PackedVector2Array([home, home + Vector2(0, -60)])
		var m: Dictionary = game.send_march("attack", "outer_lair0", units, god, path, {"site_kind": "lair", "level": 1})
		if m.is_empty():
			_ok(false, "%s: no march" % id)
			continue
		m["dist"] = 25.0
		current_scene.cam.look_at_point(Vector3(home.x, 0, home.y - 25))
		await _wait(12)
		var v: Node3D = current_scene.march_views[m["id"]]
		var u: Unit = v.squad[0]
		_ok(u.get_meta("type", "") == id, "%s leads (%s)" % [id, u.get_meta("type", "")])
		if u.has_meta("stand_in"):
			stood[id] = u.get_meta("stand_in")
		await _moves(u, id + " out")
		runs += 1 if u.state == "Run" else 0
		_ok(u.state == "Run" or u.run_speed <= 0.0, "%s has a run and uses it (%s)" % [id, u.state])
		var yaw := u.rotation.y
		var was := u.state
		# a faster march (scouts 2.5x), then the usual pace again
		m["kind"] = "scout"
		await _wait(6)
		_ok(absf(u.anim.get_playing_speed()) <= Unit.TRAVEL_MAX * 2.7, "%s at 2.5x: rate %.2f" % [id, u.anim.get_playing_speed()])
		m["kind"] = "attack"
		await _moves(u, id + " slower again")
		game.recall(m)
		await _wait(6)
		_ok(u.state == was and absf(angle_difference(yaw, u.rotation.y)) > 3.0, "%s called back: turns round, %s (%s)" % [id, was, u.state])
		await _moves(u, id + " back")
		m["phase"] = "battle"
		await _wait(20)
		_ok(u.state == "Idle", "%s waits for its battle: %s" % [id, u.state])
		m["phase"] = "work"
		m["work"] = 99.0
		m["work_total"] = 99.0
		await _wait(6)
		_ok(u.state in ["Attack", "Idle"], "%s at work: %s" % [id, u.state])
		m["phase"] = "back"
		m["dist"] = 20.0
		await _wait(10)
		await _moves(u, id + " home from work")
	print("info  %d of them run; stand-ins: %s" % [runs, stood])
	print("MARCHES %s (%d checks, %d failed)" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit()


## Its clip is one for going, plays, and goes on.
func _moves(u: Unit, what: String) -> void:
	_ok(u.state in ["Run", "Walk", "Move"], "%s: %s" % [what, u.state])
	var a := u.anim.current_animation_position
	var p := u.global_position
	await _wait(3)
	_ok(u.anim.is_playing() and not is_equal_approx(a, u.anim.current_animation_position) and p.distance_to(u.global_position) > 0.1,
			"%s: plays and moves on (%.2f -> %.2f)" % [what, a, u.anim.current_animation_position])
	if u.state == "Run":
		var r := u.anim.get_playing_speed()
		_ok(r >= 0.5 and r <= Unit.TRAVEL_MAX + 0.01, "%s: runs at %.2f x" % [what, r])
