extends SceneTree
## The Saga's look (not shipped): every map event near and far, and the battles they open, without the HUD.
## Day 47 of the Age of Ash (Pass pass1_3 collapsed), at war with the Covenant: a siege on a held shrine, a wandering
## Behemoth, a Hollow wave, a caravan, open deep vaults, shrine blessings, the Godwell Crown on the Heart. Then the
## caravan, vault, siege-relief and Last Night battles. Prints draw calls per picture. QUALITY=low for the Low look,
## ONLY=a,b keeps the pictures whose name starts with a or b.
## SHOT_DIR=out xvfb-run -a godot --path . --resolution 1280x720 --fixed-fps 30 -s tests/probes/saga_look.gd
const SETTLE := 16
var f := 0
var t0 := 0
var i := 0
var game: Node
var out := OS.get_environment("SHOT_DIR")
var only := OS.get_environment("ONLY").split(",", false)
var views: Array = []
var battles: Array = []
var phase := "world"


func _want(n: String) -> bool:
	if only.is_empty():
		return true
	for o in only:
		if n.begins_with(o):
			return true
	return false


func _shot(n: String) -> void:
	var rs := RenderingServer
	print("shot %-20s draws %5d  tris %8d" % [n, rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	if out != "":
		root.get_texture().get_image().save_png("%s/%s.png" % [out, n])


func _hide_ui(n: Node) -> void:
	for c in n.get_children():
		if c is CanvasLayer and c.name != "Vignette":
			(c as CanvasLayer).visible = false


func _look(p: Vector3, d: float) -> void:
	var cam: Node = current_scene.cam
	cam.distance = d
	cam._zoom_target = d
	cam.look_at_point(p)


func _at(id: String) -> Vector3:
	var p: Vector2 = current_scene.gen.site(id)["pos"]
	return Vector3(p.x, 0, p.y)


func _first(kind: String, ring: String = "") -> String:
	for s in current_scene.gen.sites:
		if s["kind"] == kind and (ring == "" or WorldGen.ring_of(s["pos"]) == ring):
			return s["id"]
	return ""


func _setup_world() -> void:
	var s: Dictionary = game.saga
	for k in 6:
		for pid in ["pass1_%d" % k, "pass2_%d" % k]:
			if not Saga.collapsed(pid):
				game.site_state(pid)["held"] = true
				current_scene.gen.set_pass_open(pid, true)
	game.site_state("shrine0")["held"] = true
	game.site_state("shrine2")["held"] = true
	game.site_state("heart")["held"] = true
	Saga.tick(game, Saga.TICK)
	var wave_lair := _first("lair", "heart")
	s["siege"] = {"site": "shrine0", "r": 0, "ends": int(game.clock) + 5 * 3600, "last": false}
	s["caravan"] = {"site": "heart_node2", "until": int(game.clock) + 5 * 3600, "raid": true, "who": "The Thornbound"}
	s["wander"] = {"site": "heart_lair1", "until": int(game.clock) + 5 * 3600, "boss": "Ashmaw"}
	s["wave"] = {"sector": Saga.sector_of(Saga.map[wave_lair]["pos"]), "until": int(game.clock) + 5 * 3600}
	s["crown"] = "you"
	var ruin := _first("ruin")
	var views0 := [
		["w_collapsed_near", _at("pass1_3"), 42.0], ["w_collapsed_far", _at("pass1_3"), 150.0],
		["w_siege_near", _at("shrine0"), 42.0], ["w_siege_far", _at("shrine0"), 150.0],
		["w_wander_near", _at("heart_lair1"), 40.0], ["w_wander_far", _at("heart_lair1"), 150.0],
		["w_wave_near", _at(wave_lair), 45.0], ["w_wave_far", _at(wave_lair), 160.0],
		["w_caravan_near", _at("heart_node2"), 40.0], ["w_caravan_far", _at("heart_node2"), 150.0],
		["w_vault_near", _at(ruin), 32.0], ["w_vault_far", _at(ruin), 150.0],
		["w_bless_near", _at("shrine2"), 34.0], ["w_bless_far", _at("shrine3"), 150.0],
		["w_crown_near", Vector3.ZERO, 60.0], ["w_whole", Vector3(0, 0, 10), 330.0],
	]
	for v in views0:
		if _want(v[0]):
			views.append(v)


func _battle(tag: String) -> void:
	var b := {"march_id": -5, "camp": "x", "level": 9, "biome": "grass", "tier": 2,
			"player": {"Spearmen": 8, "Bowmen": 6, "Lancers": 4, "Ram": 1}, "hero": true, "champion": "Kael",
			"foe_mods": game.site_mod(""), "army_mods": game.army_mods("")}
	match tag:
		"b_caravan":
			b.merge({"event": "caravan", "camp": "heart_node2", "site_kind": "caravan", "name": "The Thornbound", "enemy": game.lord_army(8),
					"biome": "steppe"}, true)
			game.saga["caravan"] = {"site": "heart_node2", "until": int(game.clock) + 3600, "raid": true, "who": "The Thornbound"}
		"b_vault":
			b.merge({"event": "vault", "camp": "outer_ruin0", "site_kind": "ruin", "name": "The deep vault", "enemy": game.guards(9, "lair")}, true)
		"b_siege":
			b.merge({"event": "siege", "camp": "pass1_2", "site_kind": "siege", "name": "The Iron Covenant", "enemy": game.lord_army(9),
					"biome": "snow"}, true)
			game.saga["siege"] = {"site": "pass1_2", "r": 0, "ends": int(game.clock) + 3600, "last": false}
		"b_lastnight":
			b.merge({"event": "siege", "camp": "heart", "site_kind": "siege", "name": "The Iron Covenant", "enemy": game.lord_army(10)}, true)
			game.saga["siege"] = {"site": "heart", "r": 0, "ends": int(game.clock) + 3600, "last": true}
	game.pending_battle = b
	change_scene_to_file("res://scenes/game/Battlefield.tscn")


func _physics_process(_d: float) -> bool:
	f += 1
	if game == null:
		game = root.get_node("Game")
		seed(5)
		game._reset()
		game.tut = -1
		if OS.get_environment("QUALITY") == "low":
			GameSettings.quality = "low"
		game.age = "ash"
		game.day = 47
		game.faith_total = 900000
		game.buildings["sanctum"] = 20
		game.playing = true
		for ph in ["awakening", "shrinewars", "tide", "ascension"]:
			game.story_seen.append("1:" + ph)
		for tb in ["b_caravan", "b_vault", "b_siege", "b_lastnight"]:
			if _want(tb):
				battles.append(tb)
		change_scene_to_file("res://scenes/world/WorldMap.tscn")
		t0 = f
		return false
	var sc := current_scene
	if sc == null:
		return false
	var k := f - t0
	if phase == "world":
		if k == 30:
			_setup_world()
			_hide_ui(sc)
		elif k > 30 and i < views.size():
			var j := (k - 31) % SETTLE
			if j == 0:
				_look(views[i][1], views[i][2])
			elif j == SETTLE - 1:
				_shot(views[i][0])
				i += 1
		elif k > 30 and phase == "world" and not has_meta("truce"):
			var sl: Node = sc.find_child("SagaLook*", false, false)
			for c in sc.get_children():
				if c.has_method("_mood"):
					sl = c
			print("WAR LIGHT at war: %.2f  sun %s" % [sl._war, sl._sun.light_color])
			for r in 3:
				game.saga["war"]["truce"][r] = int(game.clock) + 99999
			set_meta("truce", f)
		elif k > 30 and f - int(get_meta("truce")) < 200:
			pass
		elif k > 30:
			for c in sc.get_children():
				if c.has_method("_mood"):
					print("WAR LIGHT in truce: %.2f  sun %s (calm %s)" % [c._war, c._sun.light_color, c._calm["sun"]])
			phase = "battle"
			i = 0
			if battles.is_empty():
				print("SAGA LOOK DONE")
				quit()
				return true
			_battle(battles[0])
			t0 = f
		return false
	if k == 40:
		_hide_ui(sc)
	if k == 70:
		_shot(battles[i])
		sc.cam.look_at_point(Vector3(0, 0, -20))
	if k == 86:
		_shot(battles[i] + "_back")
		i += 1
		if i >= battles.size():
			print("SAGA LOOK DONE")
			quit()
			return true
		_battle(battles[i])
		t0 = f
	return false
