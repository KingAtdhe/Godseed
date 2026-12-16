extends SceneTree
## Game shell probe (not shipped): title screen, New realm (the fall and the domain cards; the tutorial has its own
## probe and is skipped here), save, time away (the save is backdated 2 h with troops in training and a gathering
## march out), Continue + the welcome-back panel, the app sleeping in the background, the in-game menu and settings.
## Prints SHELL PASS or SHELL FAIL; gives up with the stage it is stuck in after STAGE_LIMIT frames.
## Screenshots go to SHOT_DIR (skipped when it is not set or when headless). Deletes user://save.dat before and after.
## SHOT_DIR=out xvfb-run -a godot --path . --resolution 1600x900 --fixed-fps 30 -s tests/probes/shell_probe.gd
const STAGE_LIMIT := 1800
var out := OS.get_environment("SHOT_DIR")
var game: Node
var stage := -1
var k := 0
var fails := PackedStringArray()
var army0 := 0
var timber0 := 0


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		fails.append(what)


func _shot(n: String) -> void:
	if out == "" or DisplayServer.get_name() == "headless":
		return
	root.get_texture().get_image().save_png(out + "/" + n + ".png")
	print("shot ", n)


func _to(s: int) -> void:
	stage = s
	k = 0


func _end() -> bool:
	DirAccess.remove_absolute("user://save.dat")
	print("SHELL ", "PASS" if fails.is_empty() else "FAIL " + ", ".join(fails))
	return true


func _close_cards(sc: Node) -> void:
	for c in sc._blockers.duplicate():
		if is_instance_valid(c) and c is ColorRect:
			c.queue_free()


func _has_text(n: Node, t: String) -> bool:
	if n is Label and (n as Label).is_visible_in_tree() and (n as Label).text.contains(t):
		return true
	for c in n.get_children():
		if _has_text(c, t):
			return true
	return false


func _physics_process(_d: float) -> bool:
	k += 1
	var sc := current_scene
	if k > STAGE_LIMIT:
		_check(false, "stuck in stage %d, scene %s" % [stage, sc.name if sc else "none"])
		return _end()
	if stage == -1:
		game = root.get_node("Game")
		DirAccess.remove_absolute("user://save.dat")
		change_scene_to_file("res://scenes/ui/Title.tscn")
		_to(0)
		return false
	if sc == null:
		return false
	match stage:
		0:  # title, no save
			if sc.name == "Title" and k >= 20:
				_shot("s1_title_new")
				_check(not _has_text(sc, "troops at home"), "no Continue without a save")
				sc._ask_new()
				_to(1)
		1:  # the fall, then the domain cards
			if sc.name == "Intro" and k >= 30:
				_check(game.playing and game.has_save() and game.tut == 0, "New realm: saved, in the tutorial")
				sc._to_cards()
				sc._select("tide", false)
				_shot("s2_cards")
				sc._plant_seed()
				_to(2)
		2:  # past the tutorial, onto the world map
			if sc.name == "City" and k >= 30:
				_check(game.domain == "tide", "the chosen god was planted")
				game.tut = -1
				change_scene_to_file("res://scenes/world/WorldMap.tscn")
				_to(3)
		3:  # troops in training, gatherers out, then 2 h away
			if sc.name == "WorldMap" and k >= 30:
				_shot("s3_world")
				game.resources["grain"] += 5000
				game.resources["timber"] += 5000
				game.buildings["barracks"] = 1
				army0 = game.army_size()
				_check(game.train("Militia", 8) > 0, "8 Militia in training")
				var home: Vector2 = sc.gen.site("home")["pos"]
				var best := Tutorial.nearest_site(sc.gen, "node", game.sites)
				game.init_site(best["id"], best["size"])
				var m: Dictionary = game.send_march("gather", best["id"], {"Militia": 4}, false,
						PackedVector2Array([home, best["pos"]]), {"res": "timber"})
				_check(not m.is_empty(), "gatherers sent out")
				timber0 = int(game.resources["timber"])
				game.save_game()
				var d: Dictionary = bytes_to_var(FileAccess.get_file_as_bytes("user://save.dat"))
				d["time"] = float(d["time"]) - 7200.0
				var fa := FileAccess.open("user://save.dat", FileAccess.WRITE)
				fa.store_buffer(var_to_bytes(d))
				fa.close()
				game.playing = false
				change_scene_to_file("res://scenes/ui/Title.tscn")
				_to(4)
		4:  # title with Continue
			if sc.name == "Title" and k >= 20:
				_shot("s4_title_continue")
				_check(_has_text(sc, "troops at home"), "Continue shows the saved realm")
				sc._continue()
				_to(5)
		5:
			if sc.name != "WorldMap":
				return false
			if k == 30 or (k > 30 and not has_meta("back")):
				set_meta("back", true)
				k = 30
				_shot("s5_welcome_back")
				_check(_has_text(sc, "You were away 2 h"), "Welcome back card")
				_check(game.army_size() == army0 + 8 and game.marches.is_empty() and game.training.is_empty(),
						"training done, gatherers home (%d -> %d)" % [army0, game.army_size()])
				_check(int(game.resources["timber"]) > timber0, "timber came in")
				_close_cards(sc)
			elif k == 40:
				_check(game.start_build("farm") == "", "a Farm is being built")
				# Android: the app goes to the background for an hour and comes back without being closed
				game._notification(MainLoop.NOTIFICATION_APPLICATION_PAUSED)
				game._paused_at -= 3600.0
				game._notification(MainLoop.NOTIFICATION_APPLICATION_RESUMED)
				_to(6)
		6:
			if sc.name != "WorldMap" or k < 30:
				return false
			if k == 30 or not has_meta("woke"):
				set_meta("woke", true)
				k = 30
				_shot("s6_back_from_background")
				_check(_has_text(sc, "You were away 1 h"), "Welcome back after the background")
				_check(game.build_queue.is_empty() and game.level("farm") > 0, "the Farm was finished meanwhile")
				_close_cards(sc)
			elif k == 40:
				sc._open_menu()
			elif k == 55:
				_shot("s7_menu")
				_close_cards(sc)
				sc._blockers.append(UiKit.settings_modal(sc._modal_parent).get_meta("backdrop"))
			elif k == 70:
				_shot("s8_settings")
				_check(_has_text(sc, "Notifications"), "settings open")
				return _end()
	return false
