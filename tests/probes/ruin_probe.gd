extends SceneTree
## Ruins and champions in play (not shipped): a march led by the champion clears the nearest ruins, brings home
## Sigils and Relics, the champion gains XP; screenshots of the ruin panel, the battle, the champion panel.
## SHOT_DIR=out xvfb-run -a godot --path . --resolution 1600x900 --fixed-fps 30 -s tests/probes/ruin_probe.gd
var out := OS.get_environment("SHOT_DIR")
var f := 0
var phase := "start"
var wait := 0
var game: Node
var ruin := {}
var sig0 := 0


func _find(n: Node, text: String) -> Button:
	if n is Button and Lang.en((n as Button).text) == text and (n as Button).is_visible_in_tree() and not (n as Button).disabled:
		return n
	for c in n.get_children():
		var r := _find(c, text)
		if r:
			return r
	return null


func _shot(tag: String) -> void:
	if out != "" and DisplayServer.get_name() != "headless":
		root.get_texture().get_image().save_png(out + "/ruin_%s.png" % tag)
	print("shot ", tag)


func _physics_process(_d: float) -> bool:
	f += 1
	if f == 1:
		game = root.get_node("Game")
		game._reset()
		game.playing = false
		game.faith_total = 25000
		game.buildings["sanctum"] = 10
		game.buildings["forge"] = 4
		for t in {"Militia": 20, "Spearmen": 12, "Slinger": 10, "Bowmen": 8, "Outrider": 4}.keys():
			game.army[t] = {"Militia": 20, "Spearmen": 12, "Slinger": 10, "Bowmen": 8, "Outrider": 4}[t]
		game.add({"sigils": 20})
		game.recruit("Dorran")
		game.set_second("Dorran")
		change_scene_to_file("res://scenes/world/WorldMap.tscn")
		phase = "open"
		wait = 60
		return false
	if f > 20000:
		print("TIMEOUT ", phase)
		return true
	if wait > 0:
		wait -= 1
		return false
	var sc := current_scene
	if sc == null:
		return false
	match phase:
		"open":
			var home: Vector2 = sc.gen.site("home")["pos"]
			var best := INF
			for s in sc.gen.sites:  # ruins lie in the Heartlands: open the Outer Passes
				if s["kind"] == "pass" and s["tier"] == 1:
					game.site_state(s["id"])["held"] = true
					sc.gen.set_pass_open(s["id"], true)
			for s in sc.gen.sites:
				if s["kind"] == "ruin" and (s["pos"] as Vector2).distance_to(home) < best:
					best = (s["pos"] as Vector2).distance_to(home)
					ruin = s
			print("ruin ", ruin.get("id"), " level ", ruin.get("level"), " at ", best)
			sc.cam.look_at_point(Vector3(ruin["pos"].x, 0, ruin["pos"].y + 6))
			sc._open_site(ruin)
			phase = "send"
			wait = 20
		"send":
			_shot("panel")
			sig0 = game.sigils
			var b := _find(root, "Attack")
			if b == null:
				print("RUIN FAIL no Attack button")
				return true
			b.pressed.emit()
			Engine.time_scale = 4.0
			phase = "battle"
		"battle":
			if sc.name == "Battlefield":
				if sc.get("_return_btn") and sc._return_btn.text == "Return to map":
					Engine.time_scale = 1.0
					_shot("battle")
					sc._return_btn.pressed.emit()
					Engine.time_scale = 4.0
					phase = "home"
		"home":
			if game.marches.is_empty() and sc.name == "WorldMap":
				Engine.time_scale = 1.0
				var c: Dictionary = game.champs[game.champion]
				print("sigils ", sig0, " -> ", game.sigils, "  relics ", game.relics, "  champion lv ", c["lv"], " xp ", c["xp"])
				var ok: bool = game.sigils > sig0 and (int(c["lv"]) > 1 or int(c["xp"]) > 0) and game.codex.has("tablet1")
				print("codex ", game.codex)
				print("second ", game.second, " xp ", game.champs["Dorran"]["xp"], " lv ", game.champs["Dorran"]["lv"])
				ok = ok and (int(game.champs["Dorran"]["xp"]) > 0 or int(game.champs["Dorran"]["lv"]) > 1) and game.second_home
				sc._champion_panel(game.champion)
				phase = "champ"
				wait = 10
				print("RUIN ", "PASS" if ok else "FAIL")
		"champ":
			_shot("champion")
			sc._heroes_panel()
			phase = "heroes"
			wait = 10
		"heroes":
			_shot("heroes")
			game.champs[game.champion]["lv"] = 16
			game.learn_talent(game.champion, "vanguard")
			game.learn_talent(game.champion, "forager")
			sc._champion_panel(game.champion, "talents")
			phase = "talents"
			wait = 10
		"talents":
			_shot("talents")
			sc._codex_panel("tablet1")
			phase = "codex"
			wait = 10
		"codex":
			_shot("codex")
			return true
	return false
