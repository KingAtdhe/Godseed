extends SceneTree
## Battle grounds per biome and a few world-map close-ups of textured props (not shipped).
## SHOT_DIR=out xvfb-run godot --path . --resolution 1280x720 --fixed-fps 30 -s tests/probes/ground_shots.gd
var f := 0
var out := OS.get_environment("SHOT_DIR")
var game: Node
var biomes := ["grass", "steppe", "snow", "marsh", "ember"]
var i := 0
var t0 := 0
var world := false


func _shot(n: String) -> void:
	root.get_texture().get_image().save_png(out + "/" + n + ".png")
	print("shot ", n)


func _battle() -> void:
	game.pending_battle = {"march_id": -1, "camp": "probe", "level": 6, "biome": biomes[i], "site_kind": "lair",
			"name": biomes[i], "tier": 1, "player": {"Spearmen": 8, "Bowmen": 4}, "hero": true,
			"enemy": game.garrison(6, "lair"), "champion": ""}
	change_scene_to_file("res://scenes/game/Battlefield.tscn")
	t0 = f


func _physics_process(_d: float) -> bool:
	f += 1
	if game == null:
		game = root.get_node_or_null("Game")
		_battle()
		return false
	var sc := current_scene
	if sc == null:
		return false
	if not world:
		if sc.name == "Battlefield" and f - t0 == 25:
			_shot("g_%s" % biomes[i])
			i += 1
			if i < biomes.size():
				_battle()
			else:
				game.pending_battle = {}
				world = true
				change_scene_to_file("res://scenes/world/WorldMap.tscn")
				t0 = f
		return false
	if sc.name != "WorldMap":
		return false
	var k := f - t0
	var views := [["heart", 30.0], ["pass1_1", 30.0], ["behemoth", 30.0]]
	var vi := k / 30
	if vi >= views.size():
		return true
	if k % 30 == 1:
		var s: Dictionary = sc.gen.site(views[vi][0])
		sc.cam.distance = views[vi][1]
		sc.cam._zoom_target = views[vi][1]
		sc.cam.look_at_point(Vector3(s["pos"].x, 0, s["pos"].y))
	elif k % 30 == 28:
		_shot("w_%s" % views[vi][0])
	return false
