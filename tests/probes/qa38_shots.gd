extends SceneTree
## Tidings on screen (not shipped, QA 21 Dec 2026): day 47 at war, a busy mailbox (12 letters after the day's tiding),
## the Mail list (a letter waiting for an answer comes first), a tiding letter with its two buttons and their costs,
## the answer's toast, the letter afterwards, a march chip to a siege. Use BIG=1 and a 20:9 window; GODSEED_LANG=de.
## Prints SHOTS PASS or SHOTS FAIL.
## SHOT_DIR=out BIG=1 xvfb-run -a godot --path . --resolution 2400x1080 --fixed-fps 30 -s tests/probes/qa38_shots.gd
var out := OS.get_environment("SHOT_DIR")
var f := 0
var game: Node
var fails := 0
var tid: Dictionary
var tag := ""


func _shot(n: String) -> void:
	if out != "":
		root.get_texture().get_image().save_png(out + "/qa38_%s_%s%s.png" % [Lang.code, n, tag])
	print("shot ", n)


func _ok(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += 0 if ok else 1


func _find(n: Node, text: String) -> Button:
	if n is Button and Lang.en((n as Button).text).begins_with(text) and (n as Button).is_visible_in_tree():
		return n
	for c in n.get_children():
		var r := _find(c, text)
		if r:
			return r
	return null


func _find_has(n: Node, text: String) -> Button:
	if n is Button and (n as Button).text.contains(text) and (n as Button).is_visible_in_tree():
		return n
	for c in n.get_children():
		var r := _find_has(c, text)
		if r:
			return r
	return null


## Every visible button and label inside the window? Returns the names of those that stick out.
func _outside(n: Node, acc: Array) -> void:
	if n is Control and (n as Control).is_visible_in_tree() and (n is Button or n is Label) and n.get_parent() is Control:
		var r: Rect2 = (n as Control).get_global_rect()
		var vp := root.get_visible_rect()
		if r.size.x > 4 and (r.position.x < -2 or r.end.x > vp.size.x + 2):
			acc.append("%s '%s' %s" % [n.get_class(), String(n.get("text")).left(30), r])
	for c in n.get_children():
		_outside(c, acc)


func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		1:
			game = root.get_node("Game")
			game._reset()
			GameSettings.big_text = OS.get_environment("BIG") != ""
			GameSettings.apply()
			tag = ("_big" if GameSettings.big_text else "") + "_%dx%d" % [root.get_visible_rect().size.x, root.get_visible_rect().size.y]
			game.tut = -1
			game.faith_total = 900000
			game.playing = true
			game.day = 47
			game.clock = 47 * 86400.0
			game.buildings["sanctum"] = 20
			game.resources = {"grain": 900000, "timber": 900000, "stone": 500000, "ore": 90000, "faith": 50000}
			for t in ["Godguard", "Paragons", "Starshot", "Templars"]:
				game.army[t] = 60
			for ph in ["awakening", "shrinewars", "tide", "ascension"]:
				game.story_seen.append("1:" + ph)
			change_scene_to_file("res://scenes/world/WorldMap.tscn")
		40:
			game.site_state("gate0")["held"] = true
			for k in 6:   # the way in: every Pass held and open
				for pid in ["pass1_%d" % k, "pass2_%d" % k]:
					game.site_state(pid)["held"] = true
					current_scene.gen.set_pass_open(pid, true)
			Saga.tick(game, Saga.TICK)
			game.saga["siege"] = {"site": "gate0", "r": 0, "ends": int(game.clock) + 5 * 3600, "last": false}
			tid = Tidings.send(game, "tournament")
			for i in 12:
				game.send_mail("A letter %d" % i, "Filler.")
			current_scene._mail_panel()
		60:
			_shot("mail_list")
			var b := _find_has(root, Lang.t("A champions' tournament"))
			_ok(b != null, "the waiting tiding is on the Mail list under 12 newer letters")
			current_scene._mail_panel(int(tid["id"]))
		70:
			_shot("tiding")
			var b := _find(root, "Host the tournament")
			_ok(b != null and not b.disabled, "the tiding's first button is there")
			var acc: Array = []
			_outside(current_scene, acc)
			_ok(acc.is_empty(), "nothing sticks out of the window %s" % [acc])
			if b:
				b.pressed.emit()
		74:
			_shot("answered_toast")
		90:
			_shot("answered")
			_ok(int(tid["tiding"]["answer"]) == 0 and _find(root, "Host the tournament") == null, "answered: the buttons are gone")
			current_scene._close_panel()
			current_scene._open_site(current_scene.gen.site("gate0"))
		100:
			_shot("relief_odds")
			current_scene._send("attack", current_scene.gen.site("gate0"))
		120:
			_shot("chip_siege")
			_ok(game.marches.size() == 1, "a march goes to break the siege (%d)" % game.marches.size())
			var acc2: Array = []
			_outside(current_scene, acc2)
			_ok(acc2.is_empty(), "with a march out, nothing sticks out of the window %s" % [acc2])
			print("SHOTS PASS" if fails == 0 else "SHOTS FAIL (%d)" % fails)
			quit(1 if fails else 0)
			return true
	return false
