extends SceneTree
## Look round 48 (not shipped): characters close up and battles, without the HUD, in the game's own battle scene and light.
##   SET=units   IDS=Militia,Husk or a group (troops, elites, champs, gods, saplings, hollow, bosses): rows on the real
##               field, three quarters to the camera, at the closest zoom (D=8). BIOME=grass. BACK=1 shows their backs.
##   SET=battle  ONLY=grass,steppe,snow,marsh,ember,caravan,vault,siege,night,behemoth,defend  VIEWS=start,fight,close,edge
##   SET=fx      WHAT=fire,hit,ember,tide,verdant,umbra,aurum,great,win,loss  AT=4,10,20,36 (frames after it breaks out): the effects
## QUALITY=low, HUD=1 keeps the interface, TAG=x prefixes the names. The 3D view is drawn only for the frames that count.
## SET=battle SHOT_DIR=out xvfb-run -a godot --path . --resolution 2400x1080 --fixed-fps 30 -s tests/probes/look48.gd
const GROUPS := {
	"troops": ["Militia", "Spearmen", "Shieldwardens", "Templars", "Godguard", "Slinger", "Bowmen", "Longbows", "Arbalests", "Starshot"],
	"cavalry": ["Outrider", "Lancers", "Knights", "DreadRiders", "Paragons", "Stormriders"],
	"engines": ["Ram", "Catapult", "Trebuchet", "SiegeTower", "TitanEngine", "Rootbreaker"],
	"elites": ["Ashborn", "Veil", "Sunguard", "Rootbreaker"],
	"gods": ["Flameborn", "Kilnwalker", "Leviathan", "Tempest", "Elderwood", "Huntmother", "Reaper", "Wraithlord", "Sunknight", "Radiant"],
	"saplings": ["EmberSapling", "TideSapling", "VerdantSapling", "UmbraSapling", "AurumSapling"],
	"hollow": ["Husk", "Stonegrub", "Rotwing", "HollowKnight", "Dreamweaver"],
	"bosses": ["PassGuardian", "Tidelord", "Ashmaw", "DrownedChoir", "Rotroot", "BoneBell", "GildedTyrant"]}
const BATTLES := ["grass", "steppe", "snow", "marsh", "ember", "caravan", "vault", "siege", "night", "behemoth", "defend"]
const DOM := {"grass": "ember", "steppe": "aurum", "snow": "tide", "marsh": "verdant", "ember": "umbra"}
var game: Node
var out := OS.get_environment("SHOT_DIR")
var tag := OS.get_environment("TAG")
var biome := "grass"


func _initialize() -> void:
	_run.call_deferred()


func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(n: String) -> void:
	root.disable_3d = false
	await _frames(5)
	var img := root.get_texture().get_image()
	img.save_png("%s/%s%s.png" % [out, tag, n])
	var rs := RenderingServer
	print("shot %-22s draws %5d  tris %8d  tex %4.0f MB" % [n, rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			rs.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0])
	if OS.get_environment("CENSUS") != "":     # what each part of the scene costs
		var all: Dictionary = {}
		for g in current_scene.get_children():
			var parts: Array = g.get_children() if g.name == "Land" else [g]
			for c in parts:
				if c is Node3D and not c is Camera3D and not c is Light3D and (c as Node3D).visible:
					var k := "units" if c is Unit else String(c.name).rstrip("0123456789")
					if c is MultiMeshInstance3D:
						k = "mm%d" % ((c as MultiMeshInstance3D).multimesh.mesh.get_faces().size() / 3)
					if not all.has(k):
						all[k] = []
					all[k].append(c)
		var d0 := rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var t0 := rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		for k in all:
			for c in all[k]:
				c.visible = false
			await _frames(2)
			print("   %-28s x%3d  draws %4d  tris %7d" % [k, all[k].size(), d0 - rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
					t0 - rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
			d0 = rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)      # (what is hidden stays hidden)
			t0 = rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	root.disable_3d = true


func _look(p: Vector3, d: float) -> void:
	var cam: Node = current_scene.cam
	cam.distance = d
	cam._zoom_target = d
	cam.look_at_point(p)


func _open(b: Dictionary) -> void:
	game.pending_battle = b
	root.disable_3d = true
	if current_scene:
		current_scene.free()
	seed(3)
	var bf: Node = load("res://scenes/game/Battlefield.tscn").instantiate()
	root.add_child(bf)
	current_scene = bf
	await _frames(3)
	if OS.get_environment("HUD") == "":
		for c in bf.get_children():
			if c is CanvasLayer and c.name != "Vignette":
				(c as CanvasLayer).visible = false


func _camp(kind: String) -> Dictionary:
	var dm: String = DOM.get(kind, "ember")
	game.domain = dm
	game.god_body = UnitDefs.DOMAINS[dm]["bodies"][0]
	game.saga = game.saga if game.saga else {}
	var b := {"march_id": -5, "camp": "x%s" % _env("CAMP", ""), "level": 6, "biome": kind if DOM.has(kind) else "grass", "site_kind": "lair", "name": "Audit",
			"tier": 1, "player": {"Spearmen": 6, "Bowmen": 5, "Slinger": 3, "Lancers": 3}, "hero": true,
			"enemy": game.garrison(6, "lair"), "champion": {"ember": "Kael", "aurum": "Tavian", "tide": "Nerys", "verdant": "Fenn", "umbra": "Vesper"}[dm],
			"foe_mods": game.site_mod(""), "army_mods": game.army_mods("")}
	var till := int(game.clock) + 36000
	match kind:
		"steppe":
			b.merge({"player": {"Templars": 6, "Arbalests": 5, "Knights": 4}, "enemy": game.lord_army(5), "camp": "lord", "site_kind": "city"}, true)
		"snow":
			b.merge({"player": {"Shieldwardens": 7, "Longbows": 5, "Knights": 3}, "enemy": game.guards(7, "pass"), "site_kind": "pass"}, true)
		"marsh":
			b.merge({"player": {"Godguard": 6, "Starshot": 5, "DreadRiders": 3}, "enemy": game.guards(8, "shrine"), "site_kind": "shrine"}, true)
		"ember":
			b.merge({"player": {"Godguard": 6, "Veil": 5, "Paragons": 3}, "enemy": game.garrison(9, "lair")}, true)
		"caravan":
			b.merge({"event": "caravan", "camp": "heart_node2", "site_kind": "caravan", "name": "The Thornbound", "enemy": game.lord_army(8),
					"biome": "steppe"}, true)
			game.saga["caravan"] = {"site": "heart_node2", "until": till, "raid": true, "who": "The Thornbound"}
		"vault":
			b.merge({"event": "vault", "camp": "outer_ruin0", "site_kind": "ruin", "name": "The deep vault", "enemy": game.guards(9, "lair")}, true)
		"siege":
			b.merge({"event": "siege", "camp": "pass1_2", "site_kind": "siege", "name": "The Iron Covenant", "enemy": game.lord_army(9),
					"biome": "snow"}, true)
			game.saga["siege"] = {"site": "pass1_2", "r": 0, "ends": till, "last": false}
		"night":
			b.merge({"event": "siege", "camp": "heart", "site_kind": "siege", "name": "The Iron Covenant", "enemy": game.lord_army(10)}, true)
			game.saga["siege"] = {"site": "heart", "r": 0, "ends": till, "last": true}
		"behemoth":
			b.merge({"site_kind": "behemoth", "level": 8, "enemy": game.garrison(8, "behemoth"), "player": {"Templars": 8, "Arbalests": 6, "DreadRiders": 5}}, true)
		"defend":
			b.merge({"site_kind": "defend", "enemy": game.lord_army(5)}, true)
	return b


func _run() -> void:
	await _frames(2)
	game = root.get_node("Game")
	seed(3)
	game._reset()
	game.tut = -1
	game.day = 47
	game.faith_total = UnitDefs.STAGE_FAITH[2] + 10
	game.buildings["sanctum"] = 20
	if OS.get_environment("QUALITY") == "low":
		GameSettings.quality = "low"
		GameSettings.apply()
	if _env("SET", "battle") == "units":
		await _units()
	elif _env("SET", "battle") == "fx":
		await _effects()
	elif _env("SET", "battle") == "faces":
		await _faces()
	else:
		await _battles()
	quit()


func _effects() -> void:
	for w in _env("WHAT", "fire,hit,ember,tide,verdant,umbra,aurum,great,win,loss").split(","):
		var land := _env("BIOME", {"tide": "snow", "verdant": "marsh", "umbra": "ember", "aurum": "steppe"}.get(w, "grass"))
		await _open(_camp(land))
		var bf := current_scene
		bf.enemy_attack_at = 999.0
		var foe: Unit = bf._units(1, true)[3]
		var at := Vector3(foe.global_position.x, 0, foe.global_position.z)
		_look(at + Vector3(0, 0, 1.5), float(_env("D", "11")))
		root.disable_3d = false
		await _frames(10)
		match w:
			"fire":
				ImpactFX.spawn(bf, at, "fire", 4.5)
			"hit":
				for u in bf._units(1, true).slice(1, 6):
					ImpactFX.spawn(bf, u.global_position + Vector3.UP, "hit", 1.0 if u != foe else 2.2)
			"great":
				ImpactFX.spawn(bf, at, "great", 1.0)
			"win", "loss":
				_look(Vector3(0, 0, 4), 18.0)
				bf._end(w == "win")
			_:
				FxLayer.power(bf, at, w, 4.0, true)
				var c: Unit = bf.champ
				if c:
					FxLayer.power(bf, c.global_position, w, 5.0, false)
		var t := 0
		for f in _env("AT", "1,9,20,40").split(","):
			await _frames(maxi(1, int(f) - t))
			t = int(f)
			await _shot("fx_%s_%02d" % [w, t])
			root.disable_3d = false      # (particles stand still while nothing is drawn)
			t += 5


func _units() -> void:
	biome = _env("BIOME", "grass")
	var ids: Array = []
	for s in _env("IDS", "troops").split(","):
		if GROUPS.has(s):
			ids += GROUPS[s]
		elif s == "champs":
			ids += UnitDefs.CHAMPION_ORDER
		else:
			ids.append(s)
	var b := _camp(biome)
	b["player"] = {"Militia": 1}
	b["enemy"] = {"Husk": 1}
	b["hero"] = false
	b["champion"] = ""
	await _open(b)
	var bf := current_scene
	bf.set_physics_process(false)
	bf.set_process(false)
	for u in bf._units(0) + bf._units(1):
		u.free()
	var per := int(_env("PER", "5"))
	var gap := float(_env("GAP", "2.0"))
	var n := 0
	var hollow: Array = UnitDefs.HOLLOW.keys()
	for i in range(0, ids.size(), per):
		var row: Array = ids.slice(i, i + per)
		var made: Array = []
		for j in row.size():
			var u := UnitDefs.make(row[j]) as Unit
			if u == null:
				print("NO UNIT ", row[j])
				continue
			u.position = Vector3((j - (row.size() - 1) * 0.5) * gap, 0, 0)
			bf.add_child(u)
			u.setup_battle(1 if row[j] in hollow else 0)
			u.ai_enabled = false
			u.set_physics_process(false)
			u.rotation.y = PI * (0.9 if OS.get_environment("BACK") == "" else -0.12)
			made.append(u)
		_look(Vector3(0, 0, float(_env("Z", "0"))), float(_env("D", "8")))
		await _frames(12)
		await _shot("u_%s" % _env("NAME", "%s_%02d" % [_env("IDS", "troops").replace(",", "_").left(20), n]))
		n += 1
		for u in made:
			u.free()


## One body a picture with a camera of its own, level with it: CLOSE=1 the head and shoulders, else the whole of it.
## YAW=degrees he turns away. ANIM=clip,seconds. Use a tall window: --resolution 540x810.
func _faces() -> void:
	var land := _env("BIOME", "grass")
	var b := _camp(land)
	b["player"] = {"Militia": 1}
	b["enemy"] = {"Husk": 1}
	b["hero"] = false
	b["champion"] = ""
	await _open(b)
	var bf := current_scene
	bf.set_physics_process(false)
	bf.set_process(false)
	for u in bf._units(0) + bf._units(1):
		u.free()
	var hollow: Array = UnitDefs.HOLLOW.keys()
	var cam := Camera3D.new()
	cam.fov = 28.0
	bf.add_child(cam)
	cam.make_current()
	var ids: Array = []
	for s in _env("IDS", "champs").split(","):
		ids += GROUPS[s] if GROUPS.has(s) else (UnitDefs.CHAMPION_ORDER if s == "champs" else [s])
	for id in ids:
		var u := UnitDefs.make(id) as Unit
		if u == null:
			print("NO UNIT ", id)
			continue
		bf.add_child(u)
		u.setup_battle(1 if id in hollow else 0)
		u.ai_enabled = false
		u.set_physics_process(false)
		u.rotation.y = PI + deg_to_rad(float(_env("YAW", "20")))
		await _frames(14)
		var top := 0.0
		for sk in u.find_children("*", "Skeleton3D", true, false):
			var k := sk as Skeleton3D
			for i in k.get_bone_count():
				top = maxf(top, (k.global_transform * k.get_bone_global_pose(i)).origin.y)
		if top < 0.3:
			top = 2.0
		if OS.get_environment("CLOSE") != "":
			var h := Vector3(0, top * 0.93, 0)
			for sk in u.find_children("*", "Skeleton3D", true, false):
				var k := sk as Skeleton3D
				for i in k.get_bone_count():
					if String(k.get_bone_name(i)).to_lower().ends_with("head"):
						h = (k.global_transform * k.get_bone_global_pose(i)).origin
			var d := top * float(_env("NEAR", "0.95"))
			cam.position = h + Vector3(0, top * 0.10, d)
			cam.look_at(h + Vector3(0, top * 0.01, 0))
		else:
			cam.position = Vector3(0, top * 1.05, top * 2.75)
			cam.look_at(Vector3(0, top * 0.52, 0))
		await _shot("f_%s" % id)
		u.free()


func _battles() -> void:
	var only: Array = Array(_env("ONLY", ",".join(BATTLES)).split(","))
	var views: Array = Array(_env("VIEWS", "start,fight,close,edge").split(","))
	for k in only:
		await _open(_camp(k))
		var bf := current_scene
		bf.enemy_attack_at = 0.0
		if "start" in views:
			await _frames(20)
			await _shot("%s_start" % k)
		if "north" in views:      # as far as a finger can drag the camera, near and far
			_look(Vector3(0, 0, -28), 12.0)
			await _shot("%s_north" % k)
			_look(Vector3(25, 0, -28), 30.0)
			await _shot("%s_north2" % k)
		if not ("fight" in views or "close" in views):
			continue
		bf._select_all()
		bf._formation_move(Vector3(0, 0, -5))
		await _frames(100)
		if OS.get_environment("KEEP") == "":
			bf._clear_selection()
		await _frames(int(_env("WAIT", "210")))
		var mid := Vector3.ZERO
		var c := 0
		for u in bf._units(0, true) + bf._units(1, true):
			mid += u.global_position
			c += 1
		mid /= maxi(c, 1)
		if "fight" in views:
			_look(mid, 22.0)
			await _shot("%s_fight" % k)
		if "close" in views:
			_look(mid, 11.0)
			await _shot("%s_close" % k)
		if "edge" in views:
			_look(Vector3(24, 0, -26), 30.0)
			await _shot("%s_edge" % k)
