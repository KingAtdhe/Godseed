extends SceneTree
## Ambient life screenshots (not shipped): battles with weather (BIOMES, default snow,ember,marsh) and the world map
## near home (cloud shadows, camp smoke). SHOT_DIR=out xvfb-run -a godot --path . --resolution 1600x900 -s tests/probes/life_shots.gd
var f := 0
var t0 := 0
var game: Node
var step := 0
var out := OS.get_environment("SHOT_DIR")
var biomes: Array = (OS.get_environment("BIOMES") if OS.get_environment("BIOMES") != "" else "snow,ember,marsh").split(",")


func _battle(b: String) -> void:
	game.pending_battle = {"march_id": -1, "camp": "probe", "level": 6, "biome": b, "site_kind": "lair",
			"name": b, "tier": 1, "player": {"Spearmen": 8, "Bowmen": 4, "Outrider": 3}, "hero": true,
			"enemy": game.garrison(6, "lair"), "champion": ""}
	change_scene_to_file("res://scenes/game/Battlefield.tscn")
	t0 = f


func _process(_d):
	f += 1
	if f == 2:
		game = root.get_node("Game")
		_battle(biomes[0])
	var sc := current_scene
	if sc == null:
		return false
	if step < biomes.size() and sc.name == "Battlefield":
		if f - t0 == 14:
			sc.cam.distance = 46.0; sc.cam._zoom_target = 46.0; sc.cam.look_at_point(Vector3(0, 0, 2))
		elif f - t0 == 17:
			root.get_texture().get_image().save_png(out + "/life_battle_%s_wide.png" % biomes[step])
		elif f - t0 == 18:
			sc.cam.distance = 16.0; sc.cam._zoom_target = 16.0; sc.cam.look_at_point(Vector3(0, 0, 3))
		elif f - t0 == 26:
			root.get_texture().get_image().save_png(out + "/life_battle_%s.png" % biomes[step]); print("shot ", biomes[step])
			step += 1
			if step < biomes.size():
				_battle(biomes[step])
			else:
				game.pending_battle = {}
				change_scene_to_file("res://scenes/world/WorldMap.tscn"); t0 = f
	elif step >= biomes.size() and sc.name == "WorldMap":
		if f - t0 == 8:
			var h: Vector2 = sc.gen.site("home")["pos"]
			sc.cam.distance = 110.0; sc.cam._zoom_target = 110.0; sc.cam.look_at_point(Vector3(h.x, 0, h.y - 30))
		elif f - t0 == 30:
			root.get_texture().get_image().save_png(out + "/life_world.png"); print("shot world")
			return true
	return false
