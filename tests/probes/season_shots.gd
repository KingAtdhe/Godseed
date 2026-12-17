extends SceneTree
## Season screens (not shipped): a rival lord's panel, a Gate in Ascension, the Season panel, then the Interregnum
## results and the next Age's god choice; and one battle against a rival lord.
## SHOT_DIR=out xvfb-run -a godot --path . --resolution 1600x900 --fixed-fps 30 -s tests/probes/season_shots.gd
var out := OS.get_environment("SHOT_DIR")
var f := 0
var phase := "start"
var wait := 0
var game: Node


func _shot(tag: String) -> void:
	root.get_texture().get_image().save_png(out + "/season_%s.png" % tag)
	print("shot ", tag)


func _find(n: Node, text: String) -> Button:
	if n is Button and Lang.en((n as Button).text) == text and (n as Button).is_visible_in_tree() and not (n as Button).disabled:
		return n
	for c in n.get_children():
		var r := _find(c, text)
		if r:
			return r
	return null


func _go(p: String, w: int) -> void:
	phase = p
	wait = w


func _physics_process(_d: float) -> bool:
	f += 1
	if f == 1:
		game = root.get_node("Game")
		game._reset()
		game.faith_total = 25000
		game.buildings["sanctum"] = 10
		for t in ["Militia", "Spearmen", "Slinger", "Bowmen", "Outrider", "Lancers"]:
			game.army[t] = 14
		game.day = 9
		change_scene_to_file("res://scenes/world/WorldMap.tscn")
		_go("lord", 60)
		return false
	if f > 30000:
		print("TIMEOUT ", phase)
		return true
	if wait > 0:
		wait -= 1
		return false
	var sc := current_scene
	if sc == null:
		return false
	if f % 300 == 0:
		print("  f=%d phase=%s scene=%s marches=%s" % [f, phase, sc.name, game.marches.map(func(m): return m["phase"])])
	match phase:
		"lord":
			var home: Vector2 = sc.gen.site("home")["pos"]
			var best := {}
			var bd := INF
			for s in sc.gen.sites:
				if s["kind"] == "city" and s["team"] == 1 and WorldGen.ring_of(s["pos"]) == "outer" and (s["pos"] as Vector2).distance_to(home) < bd:
					bd = (s["pos"] as Vector2).distance_to(home)
					best = s
			set_meta("lord", best["id"])
			sc.cam.look_at_point(Vector3(best["pos"].x, 0, best["pos"].y + 6))
			sc._open_site(best)
			_go("lord2", 15)
		"lord2":
			_shot("lord_panel")
			_find(root, "Attack").pressed.emit()
			print("  marches after Attack: ", game.marches.size(), " toast: ", sc._toast.text)
			Engine.time_scale = 4.0
			_go("battle", 10)
		"battle":
			if sc.name == "Battlefield" and sc._return_btn and sc._return_btn.text == "Return to map":
				Engine.time_scale = 1.0
				_shot("lord_battle")
				sc._return_btn.pressed.emit()
				Engine.time_scale = 4.0
				_go("back", 10)
		"back":
			if sc.name == "WorldMap" and game.marches.is_empty():
				Engine.time_scale = 1.0
				print("lord beaten: ", not game.site_state(get_meta("lord"))["alive"], "  resources ", game.resources)
				game.day = 45
				for k in 2:
					game.site_state("gate%d" % k)["held"] = true
				game.dominion = {"you": 900.0, "r0": 1300.0, "r1": 700.0, "r2": 400.0}
				sc.cam.look_at_point(Vector3(0, 0, 0))
				sc._open_site(sc.gen.site("gate3"))
				_go("gate", 20)
		"gate":
			_shot("gate_panel")
			sc._season_panel()
			_go("panel", 10)
		"panel":
			_shot("season_panel")
			game.dominion["you"] = 2000.0
			game.day = 55
			_go("results", 40)
		"results":
			_shot("results")
			sc._mail_panel(int(game.mail[0]["id"]))
			phase = "mail"
			wait = 10
		"mail":
			_shot("mail")
			_find(root, "Begin the next Age").pressed.emit()
			_go("cards", 60)
		"cards":
			_shot("next_age_cards")
			print("season ", game.season, " age ", game.age, " titles ", game.titles)
			return true
	return false
