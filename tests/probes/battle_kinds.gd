extends SceneTree
## Every kind of battle in the middle of the fight, with its HUD, then the banner of a won one; and a march seen on the
## map as a player sees it (not shipped, QA 23 Dec 2026). The 3D view draws only near each picture, so it is quick.
## SHOT_DIR=out [ONLY=lair,siege] xvfb-run -a godot --path . --resolution 1280x720 --fixed-fps 30 -s tests/probes/battle_kinds.gd
const KINDS := ["lair", "behemoth", "lord", "gate", "ruin", "caravan", "vault", "siege", "lastnight", "defence", "won"]
var game: Node


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	await process_frame
	game = root.get_node("Game")
	seed(5)
	var only := OS.get_environment("ONLY").split(",", false)
	for k: String in KINDS + ["march"]:
		if not only.is_empty() and k not in only:
			continue
		_realm()
		if k == "march":
			await _march()
		else:
			await _fight(k)
	print("BATTLE KINDS done")
	quit()


func _realm() -> void:
	game._reset()
	game.tut = -1
	game.playing = true
	game.day = 47
	game.clock = 46 * 86400.0
	game.set_domain("tide")
	game.god_body = UnitDefs.DOMAINS["tide"]["bodies"][1]
	game.faith_total = UnitDefs.STAGE_FAITH[4] + 10
	for b in Buildings.DEFS:
		game.buildings[b] = 22
	for ph in ["awakening", "shrinewars", "tide", "ascension"]:
		game.story_seen.append("1:" + ph)


func _fight(k: String) -> void:
	var b := {"march_id": -5, "camp": "x", "level": 8, "biome": "grass", "tier": 3, "site_kind": k, "name": k.capitalize(),
			"player": {"Spearmen": 40, "Longbows": 30, "Knights": 30, "Ram": 2}, "hero": true, "champion": "Nerys", "second": "",
			"foe_mods": {}, "army_mods": game.army_mods(""), "left": {}, "enemy": game.guards(8, "lair")}
	var until := int(game.clock) + 5 * 3600
	match k:
		"behemoth", "ruin":
			b["enemy"] = game.garrison(8, k, 1.0)
			b["biome"] = "ember" if k == "behemoth" else "marsh"
		"lord":
			b.merge({"enemy": game.lord_army(8), "biome": "steppe", "site_kind": "city"}, true)
		"gate":
			b.merge({"enemy": game.garrison(9, "gate", 1.0), "biome": "snow"}, true)
		"caravan":
			b.merge({"event": "caravan", "camp": "heart_node2", "enemy": game.lord_army(8), "biome": "steppe"}, true)
			game.saga["caravan"] = {"site": "heart_node2", "until": until, "raid": true, "who": "The Thornbound"}
		"vault":
			b.merge({"event": "vault", "camp": "outer_ruin0", "site_kind": "ruin"}, true)
		"siege":
			b.merge({"event": "siege", "camp": "pass1_2", "enemy": game.lord_army(9), "biome": "snow"}, true)
			game.saga["siege"] = {"site": "pass1_2", "r": 0, "ends": until, "last": false}
		"lastnight":
			b.merge({"event": "siege", "camp": "heart", "site_kind": "siege", "enemy": game.lord_army(10)}, true)
			game.saga["siege"] = {"site": "heart", "r": 0, "ends": until, "last": true}
	if k == "defence":
		game.army.merge({"Spearmen": 40, "Longbows": 40, "Knights": 20}, true)
		game.raid = {"lord": "lord0", "name": "Lord Hrafn", "level": 6, "army": game.raid_army(6, 1.2), "arrive": game.clock}
		game.start_defence()
	else:
		game.pending_battle = b
	change_scene_to_file("res://scenes/game/Battlefield.tscn")
	await _wait(6)
	root.disable_3d = true
	await _wait(60)
	if k == "won":
		current_scene._end(true)
		await _wait(50)
	else:
		current_scene.enemy_attack_at = 0.0
		await _wait(170)
	await _shot("battle_" + k)


func _march() -> void:
	change_scene_to_file("res://scenes/world/WorldMap.tscn")
	await _wait(20)
	root.disable_3d = true
	var w := current_scene
	game.army.merge({"Paragons": 20, "Knights": 20, "Longbows": 20}, true)
	var a: Vector2 = w.gen.site("home")["pos"]
	var far: Dictionary = {}
	for s in w.gen.sites:
		if s["kind"] == "lair" and w.gen.find_path(a, s["pos"]).size() > 1 and (far.is_empty() or a.distance_to(s["pos"]) > a.distance_to(far["pos"])):
			far = s
	game.send_march("attack", far["id"], {"Paragons": 20, "Knights": 20, "Longbows": 20}, true, w.gen.find_path(a, far["pos"]))
	await _wait(90)
	for d: float in [22.0, 75.0, 130.0]:
		w.cam.distance = d
		w.cam._zoom_target = d
		var p: Vector2 = game.march_pos(game.marches[0])
		w.cam.look_at_point(Vector3(p.x, 0, p.y))
		await _shot("march_%d" % d)


func _shot(n: String) -> void:
	root.disable_3d = false
	await _wait(3)
	await RenderingServer.frame_post_draw
	var out := OS.get_environment("SHOT_DIR")
	if out != "" and DisplayServer.get_name() != "headless":
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, n], 0.88)
	root.disable_3d = true


func _wait(n: int) -> void:
	for i in n:
		await process_frame
