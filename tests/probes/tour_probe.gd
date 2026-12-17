extends SceneTree
## What a player sees as the realm grows, and what it costs (not shipped): the city at every stage with each of the five
## gods, a battle in every biome and against every kind of site, and the time each scene takes to open. Then every
## scene and panel is opened again and again: the count of nodes, objects and megabytes must settle (a leak keeps
## climbing). ONLY=city|battle|leak   FROM=3 (first battle)   LOW=1 BIG=1
## SHOT_DIR=out xvfb-run -a godot --path . --resolution 1600x900 --fixed-fps 10 -s tests/probes/tour_probe.gd
const WORLD := "res://scenes/world/WorldMap.tscn"
const CITY := "res://scenes/city/City.tscn"
const BATTLE := "res://scenes/game/Battlefield.tscn"
const BATTLES := [["grass", "lair", 2, 0], ["forest", "ruin", 5, 1], ["marsh", "pass", 8, 1], ["steppe", "lair", 7, 2],
		["snow", "shrine", 10, 2], ["ember", "behemoth", 12, 3], ["grass", "city", 10, 3], ["ember", "heart", 18, 4], ["grass", "defend", 8, 4]]
var out := OS.get_environment("SHOT_DIR")
var steps: Array = []
var wait := 3
var g: Node
var t0 := 0
var opened := ""
var base := {}
var fails := 0


func _add(a: Callable, w: int) -> void:
	steps.append([a, w])


func _shot(n: String) -> void:
	if out != "":
		root.get_texture().get_image().save_png("%s/tour_%s.png" % [out, n])


func _go(path: String) -> void:
	t0 = Time.get_ticks_msec()
	opened = path.get_file()
	change_scene_to_file(path)


func _realm(st: int, dm: String) -> void:
	g._reset()
	g.tut = -1
	g.playing = false
	g.day = [1, 4, 12, 25, 45][st]
	g.clock = 500000.0
	var lv: int = [4, 9, 14, 19, 25][st]
	for id in Buildings.DEFS:
		if not Buildings.DEFS[id].has("domain") or Buildings.DEFS[id]["domain"] == dm:
			g.buildings[id] = lv if id == "sanctum" else maxi(1, lv - 2)
	if st == 0:
		for id in ["academy", "forge", "warcamp", "watchtower"]:
			g.buildings.erase(id)
	g.faith_total = UnitDefs.STAGE_FAITH[st] + 10
	g.set_domain(dm)
	g.set_god_body(UnitDefs.DOMAINS[dm]["bodies"][st % 2])
	for k in [1, 3, 4]:
		g.pick_aspect(k, st % 2)
	g.champion = Tutorial.first_champion(dm)
	g.champs = {g.champion: Champions.new_entry()}
	for t in g.TROOPS:
		g.army[t] = 12 if int(UnitDefs.TROOPS[t]["tier"]) in [st, st + 1] and not UnitDefs.TROOPS[t].has("elite") \
				and not UnitDefs.TROOPS[t].get("special", false) else 0


func _battle(b: Array, dm: String) -> void:
	_realm(b[3], dm)
	if b[1] == "defend":
		g.raid = {"lord": "lord1", "name": "Lord QA", "level": b[2], "army": g.raid_army(b[2], 0.8), "arrive": g.clock}
		g.start_defence()
	else:
		var u := {}
		for t in g.army:
			if int(g.army[t]) > 0:
				u[t] = int(g.army[t])
		var m: Dictionary = g.send_march("attack", "outer_lair0", u, true, PackedVector2Array([Vector2.ZERO, Vector2(3, 0)]),
				{"level": b[2], "site_kind": b[1], "biome": b[0], "tier": 2, "name": "QA"})
		for i in 20:
			g._tick_marches(0.5)
		g.start_battle(m)
	_go(BATTLE)


func _setup() -> void:
	g = root.get_node("Game")
	GameSettings.quality = "low" if OS.get_environment("LOW") != "" else "high"
	GameSettings.big_text = OS.get_environment("BIG") != ""
	GameSettings.apply()
	var only := OS.get_environment("ONLY")
	if only in ["", "city"]:
		for st in 5:
			var dm: String = UnitDefs.DOMAIN_ORDER[st]
			_add(func():
				_realm(st, dm)
				_go(CITY), 25)
			_add(func(): _shot("city_%d_%s" % [st, dm]), 1)
			_add(func():
				current_scene.cam.distance = 45.0
				current_scene.cam._zoom_target = 45.0
				current_scene.cam.look_at_point(Vector3(0, 0, 10)), 10)
			_add(func(): _shot("city_%d_%s_close" % [st, dm]), 1)
	if only in ["", "battle"]:
		var i := 0
		for b in BATTLES.slice(int(OS.get_environment("FROM"))):
			var dm: String = UnitDefs.DOMAIN_ORDER[i % 5]
			i += 1
			var tag := "battle_%s_%s" % [b[0], b[1]]
			_add(_battle.bind(b, dm), 20)
			_add(func(): _shot(tag), 45)
			_add(func(): _shot(tag + "_fight"), 1)
			_add(func(): current_scene._return_to_map(), 12)
	if only in ["", "leak"]:
		for r in 8:
			_add(func():
				_realm(3, "ember")
				_go(WORLD), 10)
			for p in ["rites", "mail", "event", "season", "heroes", "powers"]:
				_add(func(): _timed("panel " + p, func(): current_scene.call("_%s_panel" % p)), 3)
			_add(func(): _timed("menu", func(): current_scene._open_menu()), 3)
			_add(func(): _go(CITY), 10)
			for id in ["sanctum", "barracks", "academy", "hospital"]:
				_add(func(): _timed("card " + id, func(): current_scene._open(id)), 3)
			_add(_battle.bind(BATTLES[0], "ember"), 60)
			_add(func(): current_scene._return_to_map(), 10)
			_add(_measure.bind(r), 1)


func _timed(n: String, what: Callable) -> void:
	var t := Time.get_ticks_usec()
	what.call()
	var ms := (Time.get_ticks_usec() - t) / 1000.0
	if ms > 30.0 or not base.has(n):
		base[n] = ms
		print("  %-16s %.0f ms" % [n, ms])


func _measure(r: int) -> void:
	var now := {"nodes": get_node_count(), "objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
			"resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
			"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), "mb": int(OS.get_static_memory_usage() / 1048576)}
	print("round %d  %s" % [r, now])
	if r == 2:
		base["round"] = now
	if r == 7:   # about 50 small objects a battle stay (no nodes, no memory to speak of): known, see GODOT.md
		for k in now:
			if float(now[k]) > float(base["round"][k]) * 1.05 + (400 if k == "objects" else 5):
				fails += 1
				print("LEAK  %s: %d in round 2, %d in round 7" % [k, base["round"][k], now[k]])


func _process(_d: float) -> bool:
	if g == null:
		_setup()
	if opened != "" and current_scene != null and current_scene.scene_file_path.get_file() == opened:
		print("open  %-18s %5d ms" % [opened, Time.get_ticks_msec() - t0])
		opened = ""
	wait -= 1
	if wait > 0:
		return false
	if steps.is_empty():
		print("TOUR ", "PASS" if fails == 0 else "FAIL")
		return true
	var s: Array = steps.pop_front()
	s[0].call()
	wait = s[1]
	return false
