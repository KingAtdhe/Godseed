extends SceneTree
## Plays the whole first session through the real buttons (not shipped): the fall, the domain cards, planting,
## Farm, Barracks, training, the champion, the first hunt and battle, the first Faith, gathering. Screenshots at
## every step show the Guide's line and pointer.
## SHOT_DIR=out DOMAIN=ember xvfb-run -a godot --path . --resolution 1600x900 --fixed-fps 30 \
##     -s tests/probes/tutorial_probe.gd
var out := OS.get_environment("SHOT_DIR")
var dm := OS.get_environment("DOMAIN") if OS.get_environment("DOMAIN") != "" else "ember"
var f := 0
var phase := "start"
var wait := 0
var shots := 0
var game: Node
var fails := PackedStringArray()


func _shot(tag: String) -> void:
	shots += 1
	if DisplayServer.get_name() != "headless" and out != "":
		root.get_texture().get_image().save_png(out + "/tut_%02d_%s.png" % [shots, tag])
	print("shot ", tag, "  tut=", game.tut)


func _press(text: String) -> bool:
	var b := _find(root, text)
	if b == null:
		fails.append("no button '%s' in %s (tut %d)" % [text, phase, game.tut])
		print("MISSING button ", text)
		return false
	b.pressed.emit()
	return true


func _find(n: Node, text: String) -> Button:
	if n is Button and Lang.en((n as Button).text) == text and (n as Button).is_visible_in_tree() and not (n as Button).disabled:
		return n
	for c in n.get_children():
		var r := _find(c, text)
		if r:
			return r
	return null


func _go(p: String, w: int = 30) -> void:
	phase = p
	wait = w


func _physics_process(_d: float) -> bool:
	f += 1
	if f == 1:
		game = root.get_node("Game")
		DirAccess.remove_absolute("user://save.dat")
		game.new_game()
		change_scene_to_file("res://scenes/ui/Intro.tscn")
		_go("fall", 90)
		return false
	if f > 30000:
		print("TIMEOUT in ", phase)
		return true
	if wait > 0:
		wait -= 1
		return false
	var sc := current_scene
	if sc == null:
		return false
	match phase:
		"fall":
			_shot("fall")
			_press("Skip")
			_go("cards", 20)
		"cards":
			sc._select(dm, false)
			_shot("cards")
			_press("Plant the %s seed" % UnitDefs.DOMAINS[dm]["name"])
			_go("plant", 60)
		"plant":
			if sc.name != "City":
				return false
			_shot("plant")
			sc._plant()
			_go("planted", 90)
		"planted":
			_shot("risen")
			sc._open("farm")
			_go("farm", 10)
		"farm":
			_shot("farm")
			_press("Build")
			_go("barracks", 40)
		"barracks":
			if game.level("farm") < 1:
				fails.append("farm not built instantly")
			sc._close()
			_go("barracks2", 15)
		"barracks2":
			_shot("barracks_pointer")
			sc._open("barracks")
			_press("Build")
			_go("train", 40)
		"train":
			if game.level("barracks") < 1:
				fails.append("barracks not built instantly")
			sc._open("barracks")
			_go("train2", 10)
		"train2":
			_shot("train_city")
			_press("Train")
			_go("train3", 90)
		"train3":
			if sc.name != "WorldMap":
				return false
			_shot("train_world")
			_press("Train 5")
			_go("champion", 60)
		"champion":
			if game.tut < Tutorial.CHAMPION:
				return false
			_go("champion2", 10)
		"champion2":
			_shot("champion")
			_press("Welcome")
			sc._close_panel()
			_go("hunt", 20)
		"hunt":
			_shot("hunt_pointer")
			var lair := Tutorial.nearest_site(sc.gen, "lair", game.sites)
			print("lair ", lair.get("id"), " level ", lair.get("level"))
			sc._open_site(lair)
			_go("hunt2", 10)
		"hunt2":
			_shot("hunt_panel")
			_press("Attack")
			Engine.time_scale = 4.0
			_go("battle", 30)
		"battle":
			if sc.name == "Battlefield" and sc.get("_return_btn") and sc._return_btn.text == "Return to map":
				Engine.time_scale = 1.0
				_shot("battle_end")
				sc._return_btn.pressed.emit()
				Engine.time_scale = 4.0
				_go("faith", 30)
		"faith":
			if game.tut == Tutorial.FAITH or game.tut == Tutorial.HUNT:
				Engine.time_scale = 1.0
				_go("faith2", 20)
		"faith2":
			_shot("faith")
			if game.tut == Tutorial.HUNT:
				fails.append("first hunt lost")
				return true
			_press("Onward")
			_go("gather", 20)
		"gather":
			_shot("gather_pointer")
			sc._open_site(Tutorial.nearest_site(sc.gen, "node", game.sites))
			_go("gather2", 10)
		"gather2":
			_press("Gather")
			_go("done", 20)
		"done":
			_shot("done")
			_press("See the Daily Rites")
			_go("rites", 15)
		"rites":
			_shot("rites")
			_go("end", 2)
		"end":
			if game.tut != -1:
				fails.append("tutorial did not end (tut=%d)" % game.tut)
			print("TUTORIAL ", "PASS" if fails.is_empty() else "FAIL " + ", ".join(fails))
			print("domain ", game.domain, " champion ", game.champion, " faith ", game.faith_total)
			return true
	return false
