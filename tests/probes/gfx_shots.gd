extends SceneTree
## Graphics pass screenshots (not shipped): the city (overview, close-up), battles on every biome (wide and close)
## and the world map (home, Godwell). Full resolution PNG.
## SHOT_DIR=out xvfb-run -a godot --path . --resolution 1600x900 --fixed-fps 30 -s tests/probes/gfx_shots.gd
## PREFIX=before_ names the files; ONLY=city,battle,world picks parts; BIOMES=snow,ember; QUALITY=low shoots Low.
var f := 0
var out := OS.get_environment("SHOT_DIR")
var prefix := OS.get_environment("PREFIX")
var only := OS.get_environment("ONLY")
var game: Node
var biomes: Array = OS.get_environment("BIOMES").split(",") if OS.get_environment("BIOMES") != "" else ["grass", "steppe", "snow", "marsh", "ember"]
var part := ""
var i := 0
var t0 := 0
var parts: Array = []


func _shot(n: String) -> void:
	root.get_texture().get_image().save_png(out + "/" + prefix + n + ".png")
	print("shot ", prefix + n)


func _look(sc: Node, p: Vector3, dist: float) -> void:
	sc.cam.distance = dist
	sc.cam._zoom_target = dist
	sc.cam.look_at_point(p)


func _next_part() -> bool:
	if parts.is_empty():
		return true
	part = parts.pop_front()
	t0 = f
	i = 0
	match part:
		"city":
			game._reset()
			for id in ["farm", "lumbercamp", "temple", "barracks", "archeryrange", "warcamp", "walls"]:
				game.buildings[id] = 4
			for id in ["academy", "quarry", "stables", "hospital"]:
				game.buildings[id] = 2
			change_scene_to_file("res://scenes/city/City.tscn")
		"battle":
			_battle()
		"world":
			game.pending_battle = {}
			change_scene_to_file("res://scenes/world/WorldMap.tscn")
	return false


func _battle() -> void:
	game.pending_battle = {"march_id": -1, "camp": "probe", "level": 6, "biome": biomes[i], "site_kind": "lair",
			"name": biomes[i], "tier": 1, "player": {"Spearmen": 8, "Bowmen": 4, "Outrider": 3}, "hero": true,
			"enemy": game.garrison(6, "lair"), "champion": ""}
	change_scene_to_file("res://scenes/game/Battlefield.tscn")
	t0 = f


func _physics_process(_d: float) -> bool:
	f += 1
	if game == null:
		game = root.get_node_or_null("Game")
		if OS.get_environment("QUALITY") == "low":
			GameSettings.quality = "low"
			GameSettings.apply()
		for p in ["city", "battle", "world"]:
			if only == "" or only.contains(p):
				parts.append(p)
		return _next_part()
	var sc := current_scene
	if sc == null:
		return false
	var k := f - t0
	match part:
		"city":
			if sc.name != "City":
				return false
			if k == 40:
				_shot("city_overview")
				_look(sc, Vector3(14, 0, 10), 24.0)
			elif k == 70:
				_shot("city_closeup")
				return _next_part()
		"battle":
			if sc.name != "Battlefield":
				return false
			if k == 25:
				_shot("battle_%s" % biomes[i])
				_look(sc, Vector3(0, 0, 4.0), 13.0)
			elif k == 45:
				_shot("battle_%s_close" % biomes[i])
				i += 1
				if i < biomes.size():
					_battle()
				else:
					return _next_part()
		"world":
			if sc.name != "WorldMap":
				return false
			if k == 10:
				var h: Vector2 = sc.gen.site("home")["pos"]
				_look(sc, Vector3(h.x, 0, h.y - 14), 80.0)
			elif k == 45:
				_shot("world_home")
				_look(sc, Vector3.ZERO, 62.0)
			elif k == 80:
				_shot("world_godwell")
				return _next_part()
	return false
