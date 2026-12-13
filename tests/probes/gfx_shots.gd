extends SceneTree
## Graphics comparison set (not shipped): battles on every biome mid-fight, the city overview and a close-up,
## and two world map views. Full-resolution PNGs.
## SHOT_DIR=out xvfb-run -a godot --path . --resolution 1600x900 --fixed-fps 30 -s tests/probes/gfx_shots.gd
## ONLY=battle|city|world limits the set. QUALITY=low applies GameSettings Low first.
var f := 0
var out := OS.get_environment("SHOT_DIR")
var only := OS.get_environment("ONLY")
var game: Node
var biomes := ["grass", "steppe", "snow", "marsh", "ember"]
var i := 0
var t0 := 0
var phase := ""


func _shot(n: String) -> void:
	root.get_texture().get_image().save_png(out + "/" + n + ".png")
	print("shot ", n)


func _battle() -> void:
	game.pending_battle = {"march_id": -1, "camp": "probe", "level": 6, "biome": biomes[i], "site_kind": "lair",
			"name": biomes[i], "tier": 1, "player": {"Spearmen": 8, "Bowmen": 4}, "hero": true,
			"enemy": game.garrison(6, "lair"), "champion": ""}
	change_scene_to_file("res://scenes/game/Battlefield.tscn")
	t0 = f


func _next_phase() -> void:
	game.pending_battle = {}
	if phase == "battle" and (only == "" or only == "city"):
		phase = "city"
		game._reset()
		for id in ["farm", "lumbercamp", "temple", "barracks", "archeryrange", "warcamp", "walls"]:
			game.buildings[id] = 4
		for id in ["academy", "quarry", "stables", "storehouse", "watchtower", "rallyhall", "hospital"]:
			game.buildings[id] = 2
		change_scene_to_file("res://scenes/city/City.tscn")
	elif phase != "world" and (only == "" or only == "world"):
		phase = "world"
		change_scene_to_file("res://scenes/world/WorldMap.tscn")
	else:
		phase = "done"
	t0 = f


func _physics_process(_d: float) -> bool:
	f += 1
	if game == null:
		game = root.get_node_or_null("Game")
		if OS.get_environment("QUALITY") == "low":
			GameSettings.quality = "low"
		if only == "" or only == "battle":
			phase = "battle"
			_battle()
		else:
			phase = "battle"
			_next_phase()
		return false
	var sc := current_scene
	if sc == null:
		return false
	var k := f - t0
	match phase:
		"battle":
			if sc.name != "Battlefield":
				return false
			if k == 2:
				sc.enemy_attack_at = 0.0
			if k == 150:
				_shot("b_%s" % biomes[i])
				i += 1
				if i < biomes.size():
					_battle()
				else:
					_next_phase()
		"city":
			if sc.name != "City":
				return false
			if k == 30:
				_shot("c_overview")
				sc.cam.distance = 40.0
				sc.cam._zoom_target = 40.0
				sc.cam.look_at_point(Vector3(0, 0, 16))
			elif k == 60:
				_shot("c_closeup")
				sc.cam.distance = 22.0
				sc.cam._zoom_target = 22.0
				sc.cam.look_at_point(Vector3(10, 0, 18))
			elif k == 90:
				_shot("c_zoomed")
				_next_phase()
		"world":
			if sc.name != "WorldMap":
				return false
			if k == 10:
				var h: Vector2 = sc.gen.site("home")["pos"]
				sc.cam.distance = 80.0
				sc.cam._zoom_target = 80.0
				sc.cam.look_at_point(Vector3(h.x, 0, h.y - 14))
			elif k == 45:
				_shot("w_home")
				sc.cam.distance = 62.0
				sc.cam._zoom_target = 62.0
				sc.cam.look_at_point(Vector3.ZERO)
			elif k == 80:
				_shot("w_godwell")
				_next_phase()
		"done":
			return true
	return false
