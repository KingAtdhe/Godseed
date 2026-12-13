extends SceneTree
## Game shell probe (not shipped): title screen, new realm + welcome, save, time away (the save is backdated 2 h
## with troops in training and a gathering march out), Continue + the welcome-back panel, the in-game menu and
## settings. Screenshots go to SHOT_DIR. Deletes user://save.dat before and after.
## SHOT_DIR=out xvfb-run godot --path . --resolution 1600x900 --fixed-fps 30 -s tests/probes/shell_probe.gd
var f := 0
var out := OS.get_environment("SHOT_DIR")
var game: Node
var stage := 0
var t0 := 0


func _shot(n: String) -> void:
	root.get_texture().get_image().save_png(out + "/" + n + ".png")
	print("shot ", n)


func _physics_process(_d: float) -> bool:
	f += 1
	if game == null:
		game = root.get_node_or_null("Game")
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save.dat"))
		change_scene_to_file("res://scenes/ui/Title.tscn")
		t0 = f
		return false
	var sc := current_scene
	if sc == null:
		return false
	var k := f - t0
	match stage:
		0:  # title, no save
			if k == 20:
				_shot("s1_title_new")
				sc._ask_new()
				stage = 1
				t0 = f
		1:  # world map, welcome
			if sc.name != "WorldMap":
				return false
			if k == 30:
				_shot("s2_welcome")
				print("playing=", game.playing, " has_save=", game.has_save())
				# queue training and send gatherers, then save and backdate the save by 2 h
				game.resources["grain"] += 5000
				game.resources["timber"] += 5000
				print("train: ", game.train("Militia", 8))
				var home: Vector2 = sc.gen.site("home")["pos"]
				var best := {}
				for s in sc.gen.sites:
					if s["kind"] == "node" and (best.is_empty() or s["pos"].distance_to(home) < best["pos"].distance_to(home)):
						best = s
				game.init_site(best["id"], best["size"])
				var m: Dictionary = game.send_march("gather", best["id"], {"Militia": 4}, false,
						PackedVector2Array([home, best["pos"]]), {"res": best["res"]})
				print("march: ", not m.is_empty(), " army=", game.army_size(), " res=", game.resources)
				game.save_game()
				var d: Dictionary = str_to_var(FileAccess.get_file_as_string("user://save.dat"))
				d["time"] = float(d["time"]) - 7200.0
				var fa := FileAccess.open("user://save.dat", FileAccess.WRITE)
				fa.store_string(var_to_str(d))
				fa.close()
				game.playing = false
				change_scene_to_file("res://scenes/ui/Title.tscn")
				stage = 2
				t0 = f
		2:  # title with Continue
			if sc.name != "Title":
				return false
			if k == 20:
				_shot("s3_title_continue")
				sc._continue()
				stage = 3
				t0 = f
		3:
			if sc.name != "WorldMap":
				return false
			if k == 30:
				print("away_report shown; day=", game.day, " army=", game.army_size(), " res=", game.resources,
						" marches=", game.marches.size())
				_shot("s4_welcome_back")
				for c in sc._blockers.duplicate():
					if is_instance_valid(c) and c is ColorRect:
						c.queue_free()
			elif k == 40:
				sc._open_menu()
			elif k == 55:
				_shot("s5_menu")
				for c in sc._blockers.duplicate():
					if is_instance_valid(c) and c is ColorRect:
						c.queue_free()
				var box: Control = UiKit.settings_modal(sc._modal_parent)
				sc._blockers.append(box.get_meta("backdrop"))
			elif k == 70:
				_shot("s6_settings")
				DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save.dat"))
				return true
	return false
