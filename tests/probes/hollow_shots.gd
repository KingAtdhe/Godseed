extends SceneTree
## The Hollow (not shipped): the Behemoth lair on the world map and its panel, then camp battles against a
## Lv 10 lair and today's Behemoth, with screenshots and the outcome.
## SHOT_DIR=out xvfb-run godot --path . --resolution 1280x720 --fixed-fps 30 -s tests/probes/hollow_shots.gd
var f := 0
var game: Node
var out := OS.get_environment("SHOT_DIR")
var stage := 0
var t0 := 0


func _shot(n: String) -> void:
	root.get_texture().get_image().save_png(out + "/" + n + ".png")
	print("shot ", n)


func _battle(kind: String, level: int, army: Dictionary) -> void:
	game.pending_battle = {"march_id": -1, "camp": "probe", "level": level, "biome": "grass", "site_kind": kind,
			"name": kind, "tier": 1, "player": army, "hero": true, "enemy": game.garrison(level, kind),
			"champion": "Kael"}
	print(kind, " Lv ", level, " garrison ", game.pending_battle["enemy"])
	change_scene_to_file("res://scenes/game/Battlefield.tscn")


func _physics_process(_d: float) -> bool:
	f += 1
	if game == null:
		game = root.get_node_or_null("Game")
		change_scene_to_file("res://scenes/world/WorldMap.tscn")
		t0 = f
		return false
	var sc := current_scene
	if sc == null:
		return false
	var k := f - t0
	match stage:
		0:
			if sc.name != "WorldMap":
				return false
			var s: Dictionary = sc.gen.site("behemoth")
			var p: Vector2 = s["pos"]
			if k == 10:
				sc.cam.distance = 42.0
				sc.cam._zoom_target = 42.0
				sc.cam.look_at_point(Vector3(p.x, 0, p.y))
			elif k == 45:
				_shot("h_world_behemoth")
				sc._open_site(s)
			elif k == 55:
				_shot("h_world_behemoth_panel")
				if OS.get_environment("WORLD_ONLY") != "":
					return true
				_battle("lair", 10, {"Shieldwardens": 12, "Longbows": 8, "Knights": 6})
				stage = 1
				t0 = f
		1, 2:
			if sc.name != "Battlefield":
				return false
			Engine.time_scale = 2.0
			var tag := "lair" if stage == 1 else "behemoth"
			if k == 40:
				_shot("h_battle_%s_start" % tag)
			elif k == 400:
				_shot("h_battle_%s_fight" % tag)
			if sc.over:
				print("  %s: won=%s at %.1fs, ours left %d, foes left %d" % [tag, sc._won, sc.time,
						sc._units(0, true).size(), sc._units(1, true).size()])
				_shot("h_battle_%s_end" % tag)
				game.pending_battle = {}
				if stage == 2:
					return true
				_battle("behemoth", 12, {"Templars": 10, "Arbalests": 8, "DreadRiders": 6, "Shieldwardens": 10})
				stage = 2
				t0 = f
			elif k > 30 * 400:
				print("  %s: timeout" % tag)
				return true
	return false
