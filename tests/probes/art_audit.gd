extends SceneTree
## Art audit (not shipped): the game as a stranger sees it, without the HUD. SET=world (every sector near, middle and
## far, the coast, a Pass, a shrine, a ruin, the Behemoth), battle (all five biomes, play view and edge view),
## city (each Godseed stage), fx (hits, Fire Burst, every god's power on the map). ONLY=a,b keeps shots whose name
## starts with a or b. QUALITY=low for the Low look. Prints draw calls and triangles of each picture.
## SET=world SHOT_DIR=out xvfb-run -a godot --path . --resolution 1280x720 --fixed-fps 30 -s tests/probes/art_audit.gd
const SETTLE := 14
var f := 0
var t0 := 0
var i := 0
var game: Node
var out := OS.get_environment("SHOT_DIR")
var views: Array = []
var only := OS.get_environment("ONLY").split(",", false)
var mode := OS.get_environment("SET")


func _want(n: String) -> bool:
	if only.is_empty():
		return true
	for o in only:
		if n.begins_with(o):
			return true
	return false


func _shot(n: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, n])
	var rs := RenderingServer
	print("shot %-18s draws %5d  tris %8d" % [n, rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])


func _hide_ui(n: Node) -> void:
	for c in n.get_children():
		if c is CanvasLayer and c.name != "Vignette":
			(c as CanvasLayer).visible = false


func _look(p: Vector3, d: float) -> void:
	var cam: Node = current_scene.cam
	cam.distance = d
	cam._zoom_target = d
	cam.look_at_point(p)


func _world_views(w: Node) -> void:
	var at := func(a: float, r: float) -> Vector3:
		var p := WorldGen.polar(a, r)
		return Vector3(p.x, 0, p.y)
	var sec := {"forest": 330.0, "marsh": 150.0, "steppe": 270.0, "snow": 210.0, "grass": 90.0}
	for b in sec:
		views.append(["w_%s_near" % b, at.call(sec[b] + 6.0, 134.0), 30.0])
		views.append(["w_%s_mid" % b, at.call(sec[b], 132.0), 80.0])
		views.append(["w_%s_far" % b, at.call(sec[b], 115.0), 180.0])
	views.append(["w_ember_near", at.call(45.0, 17.0), 30.0])
	views.append(["w_ember_mid", Vector3.ZERO, 62.0])
	views.append(["w_whole", Vector3(0, 0, 10), 330.0])
	views.append(["w_coast_near", at.call(80.0, 166.0), 34.0])
	views.append(["w_coast_mid", at.call(25.0, 165.0), 90.0])
	views.append(["w_river", at.call(WorldGen.RIVER_ANGS[1], 140.0), 45.0])
	var seen := {}
	for s in w.gen.sites:
		var k: String = s["kind"]
		if k in ["pass", "shrine", "ruin", "behemoth", "lair", "city"] and not seen.has(k) and (k != "lair" or s["level"] >= 4):
			seen[k] = true
			views.append(["w_%s" % k, Vector3(s["pos"].x, 0, s["pos"].y), 40.0 if k != "ruin" else 30.0])
	views = views.filter(func(v): return _want(v[0]))


func _start_battle(biome: String, dm: String = "ember") -> void:
	game.domain = dm
	game.god_body = UnitDefs.DOMAINS[dm]["bodies"][0]
	game.pending_battle = {"march_id": -5, "camp": "x", "level": 6, "biome": biome, "site_kind": "lair", "name": "Audit",
			"tier": 1, "player": {"Spearmen": 6, "Bowmen": 5, "Slinger": 3, "Lancers": 3}, "hero": true,
			"enemy": game.garrison(6, "lair"), "champion": OS.get_environment("CHAMP"),
			"foe_mods": game.site_mod(""), "army_mods": game.army_mods("")}
	change_scene_to_file("res://scenes/game/Battlefield.tscn")


func _start_city(stage: int) -> void:
	game._reset()
	game.tut = -1
	game.faith_total = [0, 2500, 25000, 130000, 460000][stage]
	var lv: int = [1, 6, 11, 16, 25][stage]
	for id in Buildings.DEFS:
		game.buildings[id] = lv if stage > 0 or id in ["sanctum", "farm", "lumbercamp"] else 0
	change_scene_to_file("res://scenes/city/City.tscn")


func _physics_process(_d: float) -> bool:
	f += 1
	if game == null:
		game = root.get_node("Game")
		seed(3)
		game._reset()
		game.tut = -1
		if OS.get_environment("QUALITY") == "low":
			GameSettings.quality = "low"
		match mode:
			"battle":
				for b in ["grass", "steppe", "snow", "marsh", "ember"]:
					if _want("b_" + b):
						views.append(b)
				_start_battle(views[0])
			"city":
				for s in 5:
					if _want("c_%d" % s):
						views.append(s)
				_start_city(views[0])
			_:
				change_scene_to_file("res://scenes/world/WorldMap.tscn")
		t0 = f
		return false
	var sc := current_scene
	if sc == null:
		return false
	var k := f - t0
	match mode:
		"battle":
			if sc.name != "Battlefield":
				return false
			if k == 4:
				_hide_ui(sc)
				sc.enemy_attack_at = 0.0
				sc._select_all()
				sc._formation_move(Vector3(0, 0, -5))
			elif k == 30:
				_shot("b_%s_start" % views[i])
			elif k == 420:
				_shot("b_%s_fight" % views[i])
				_look(Vector3(0, 0, -4), 14.0)
			elif k == 440:
				_shot("b_%s_close" % views[i])
				_look(Vector3(24, 0, -26), 30.0)
			elif k == 460:
				_shot("b_%s_edge" % views[i])
				i += 1
				if i >= views.size():
					return true
				_start_battle(views[i])
				t0 = f
		"city":
			if sc.name != "City":
				return false
			if k == 10:
				_hide_ui(sc)
				_look(Vector3(0, 0, 8), 110.0)
			elif k == 40:
				_shot("c_%d_far" % views[i])
				_look(Vector3(0, 0, 14), 40.0)
			elif k == 60:
				_shot("c_%d_near" % views[i])
				i += 1
				if i >= views.size():
					return true
				_start_city(views[i])
				t0 = f
		"fx":
			return _fx(sc, k)
		_:
			if sc.name != "WorldMap":
				return false
			if views.is_empty():
				_world_views(sc)
				_hide_ui(sc)
				t0 = f
				_look(views[0][1], views[0][2])
				return false
			if k >= SETTLE:
				_shot(views[i][0])
				i += 1
				if i >= views.size():
					return true
				_look(views[i][1], views[i][2])
				t0 = f
	return false


var _lair := {}


## Every god's power on one lair (two moments each), then a battle: Fire Burst frame by frame and a champion's skill.
func _fx(sc: Node, k: int) -> bool:
	if sc.name == "WorldMap":
		var doms: Array = UnitDefs.DOMAIN_ORDER
		if _lair.is_empty():
			_hide_ui(sc)
			var home: Vector2 = sc.gen.site("home")["pos"]
			for s in sc.gen.sites:
				if s["kind"] == "lair" and (_lair.is_empty() or s["pos"].distance_to(home) < _lair["pos"].distance_to(home)):
					_lair = s
			t0 = f
			return false
		var step := k % 90
		var di := k / 90
		if di >= doms.size():
			_start_battle("grass")
			t0 = f
			return false
		if step == 1:
			_look(Vector3(_lair["pos"].x, 0, _lair["pos"].y), 60.0)
		elif step == 4:
			sc._power_fx(Divine.ORDER[doms[di]][2], sc.site_nodes[_lair["id"]].global_position)
		elif step in [20, 50]:
			_shot("f_map_%s_%d" % [doms[di], step])
		return false
	if sc.name != "Battlefield":
		return false
	if k == 4:
		_hide_ui(sc)
		sc.enemy_attack_at = 0.0
		sc._select_all()
		sc._formation_move(Vector3(0, 0, -5))
	if k > 60 and k < 480:
		var mid := Vector3.ZERO
		var c := 0
		for u in sc._units(0, true) + sc._units(1, true):
			mid += u.global_position
			c += 1
		if c > 0:
			_look(mid / c, 20.0)
	if k in [300, 324, 348, 372, 396, 420]:
		_shot("f_fight_%d" % k)
	if k == 424 and sc.hero and sc.hero.has_method("cast_fire_at"):
		var foes: Array = sc._units(1)
		if not foes.is_empty():
			sc.hero.cast_fire_at(foes[0].global_position)
	if k > 440 and k < 560 and k % 12 == 0:
		_shot("f_burst_%d" % k)
	return k > 570
