extends SceneTree
## Does the game leak over a long session? (not shipped) One activity for a long time, a census every game minute:
## Performance monitors, every cache the game keeps, the Game autoload's signal connections, tweens, nodes by class.
## MODE=idle|panels|marches|zoom|battles|mix   MINUTES=15   GODS=ember,umbra (mix and battles change god each round)
## XDG_DATA_HOME=/tmp/x godot --headless --path . --fixed-fps 30 -s tests/probes/leak_probe.gd
## A leak keeps climbing in the census; a cache climbs to its cap and stays. The last line says LEVEL or CLIMB.
const WORLD := "res://scenes/world/WorldMap.tscn"
const CITY := "res://scenes/city/City.tscn"
const BATTLE := "res://scenes/game/Battlefield.tscn"
const Census := preload("res://tests/probes/leak_census.gd")
var g: Node
var f := 0
var mode := "idle"
var minutes := 15.0
var gods: Array = ["ember"]
var god_i := 0
var rng := RandomNumberGenerator.new()
var rows: Array = []        # census, one per game minute
var last_nodes := {}
var wait := 0
var phase := ""


func _realm(dm: String) -> void:
	g._reset()
	g.tut = -1
	g.playing = true
	g.day = 25
	g.clock = 500000.0
	for id in Buildings.DEFS:
		if not Buildings.DEFS[id].has("domain") or Buildings.DEFS[id]["domain"] == dm:
			g.buildings[id] = 19 if id == "sanctum" else 17
	g.faith_total = UnitDefs.STAGE_FAITH[3] + 10
	g.set_domain(dm)
	g.set_god_body(UnitDefs.DOMAINS[dm]["bodies"][0])
	for k in [1, 3]:
		g.pick_aspect(k, 0)
	g.champion = Tutorial.first_champion(dm)
	g.champs = {g.champion: Champions.new_entry()}
	g.resources = {"grain": 900000, "timber": 900000, "stone": 900000, "ore": 900000, "faith": 900000}
	for t in g.TROOPS:
		g.army[t] = 400 if int(UnitDefs.TROOPS[t]["tier"]) in [2, 3] and not UnitDefs.TROOPS[t].has("elite") \
				and not UnitDefs.TROOPS[t].get("special", false) else 0


func census() -> Dictionary:
	return Census.take(self)


func _nodes(n: Node, into: Dictionary) -> void:
	var c := n.get_class()
	into[c] = int(into.get(c, 0)) + 1
	for k in n.get_children(true):
		_nodes(k, into)


func _log() -> void:
	var c := census()
	c["scene"] = current_scene.name if current_scene != null else "-"
	rows.append(c)
	var line := "%s %3d " % ["round" if mode == "battles" else "min", rows.size() - 1]
	for k in c:
		line += "%s %s  " % [k, str(c[k])]
	print(line)
	var by := {}
	_nodes(root, by)
	var moved := []
	for k in by:
		var d: int = by[k] - int(last_nodes.get(k, 0))
		if d != 0 and not last_nodes.is_empty():
			moved.append("%s%+d" % [k, d])
	if not moved.is_empty() and moved.size() < 12:
		print("        nodes: ", " ".join(moved))
	last_nodes = by


func _world() -> Node:
	return current_scene if current_scene != null and current_scene.name == "WorldMap" else null


func _act() -> void:
	var w := _world()
	match mode:
		"idle":
			pass
		"zoom":
			if w != null:
				if f % 2 == 0:
					w.cam.zoom_by(rng.randf_range(0.8, 1.25))
				var a := Vector2(rng.randf_range(400, 1500), rng.randf_range(300, 800))
				w.cam.pan_screen(a, a + Vector2(rng.randf_range(-80, 80), rng.randf_range(-80, 80)))
				if f % 900 == 0:
					w._go_home()
		"panels":
			if w != null and f % 20 == 0:
				var p: String = ["rites", "mail", "event", "season", "heroes", "powers", "menu", "city", "site", "march"][rng.randi() % 10]
				match p:
					"menu":
						w._open_menu()
					"city":
						w._city_panel()
					"site":
						var all: Array = w.gen.sites.filter(func(q): return q["kind"] != "home")
						w._open_site(all[rng.randi() % all.size()])
					"march":
						w._open_site(w.gen.site("home"))
					_:
						w.call("_%s_panel" % p)
			elif w != null and f % 20 == 10:
				w._close_panel()
				if w._modal_parent != null:   # as a card's own Close does
					for c in w._modal_parent.get_children():
						c.queue_free()
		"marches":
			if w != null and f % 15 == 0:
				if g.marches.size() < g.march_slots():
					var all: Array = w.gen.sites.filter(func(q): return q["kind"] == "node" and g.site_state(q["id"])["alive"])
					if not all.is_empty():
						var s: Dictionary = all[rng.randi() % all.size()]
						var u := {}
						for t in g.army:
							if int(g.army[t]) > 20:
								u[t] = 5
								break
						g.send_march("gather", s["id"], u, false, w._route_from_home(w.gen.approach(s)),
								{"level": s.get("level", 1), "res": s.get("res", ""), "site_kind": "node", "name": "QA", "tier": 0})
				elif rng.randf() < 0.3:
					g.recall(g.marches[rng.randi() % g.marches.size()])
			if f % 30 == 0:
				for i in 20:
					g._process(1.0)


func _battle_round() -> void:
	var dm: String = gods[god_i % gods.size()]
	god_i += 1
	_realm(dm)
	var u := {}
	for t in g.army:
		if int(g.army[t]) > 0:
			u[t] = mini(int(g.army[t]), 12)
	var kind: String = ["lair", "ruin", "pass", "shrine", "city"][god_i % 5]
	var m: Dictionary = g.send_march("attack", "outer_lair0", u, true, PackedVector2Array([Vector2.ZERO, Vector2(3, 0)]),
			{"level": 3 + god_i % 6, "site_kind": kind, "biome": ["grass", "forest", "marsh", "snow", "steppe"][god_i % 5], "tier": 2, "name": "QA"})
	for i in 20:
		g._tick_marches(0.5)
	g.start_battle(m)
	change_scene_to_file(BATTLE)


func _process(_d: float) -> bool:
	f += 1
	if f == 1:
		g = root.get_node("Game")
		mode = OS.get_environment("MODE") if OS.get_environment("MODE") != "" else "idle"
		if OS.get_environment("MINUTES") != "":
			minutes = float(OS.get_environment("MINUTES"))
		if OS.get_environment("GODS") != "":
			gods = OS.get_environment("GODS").split(",")
		rng.seed = 7
		GameSettings.quality = "low" if OS.get_environment("LOW") != "" else "high"
		GameSettings.apply()
		_realm(gods[0])
		print("leak_probe %s, %.0f minutes, %s" % [mode, minutes, gods])
		change_scene_to_file(BATTLE if mode == "battles" else WORLD)
		if mode == "battles":
			god_i = 0
			_battle_round()
		return false
	if f % 1800 == 0 and mode != "battles":
		_log()
	if mode == "battles":
		var sc := current_scene
		if sc != null and sc.name == "Battlefield":
			wait += 1
			if wait > 600 or not g.pending_battle.is_empty() and wait > 600:
				wait = 0
				sc._return_to_map()
		elif sc != null and sc.name == "WorldMap":
			wait += 1
			if wait == 55:   # battles: one census a round, always at the same moment on the map
				_log()
			if wait > 60:
				wait = 0
				_battle_round()
	elif mode == "mix":
		if f % 9000 == 0:   # every 5 minutes: the city, another god, back to the map
			god_i += 1
			_realm(gods[god_i % gods.size()])
			change_scene_to_file(CITY)
		elif current_scene != null and current_scene.name == "City" and f % 9000 == 300:
			change_scene_to_file(WORLD)
	else:
		_act()
	if f > minutes * 1800:
		# the highest value of each third of the run (caches that are swept make a saw-tooth): a leak keeps raising it
		var third := maxi(1, (rows.size() - 2) / 3)
		var verdict := []
		for k in ["objects", "resources", "nodes", "mb", "game_conns", "tweens"]:
			var top := []
			for i in 3:
				var hi := -INF
				for r in rows.slice(2 + i * third, 2 + (i + 1) * third if i < 2 else rows.size()):
					hi = maxf(hi, float(r[k]))
				top.append(hi if hi > -INF else float(rows[rows.size() - 1][k]))   # a run too short for thirds
			var climb: bool = top[2] > top[1] + maxf(5.0, 0.02 * top[2]) and top[1] > top[0] + maxf(5.0, 0.02 * top[1])
			verdict.append("%s %s -> %s -> %s%s" % [k, top[0], top[1], top[2], " CLIMB" if climb else ""])
		if OS.get_environment("DUMP") != "":
			for sg in g.get_signal_list():
				for c in g.get_signal_connection_list(sg["name"]):
					print("  conn %s -> %s" % [sg["name"], c["callable"]])
		print("END %s  %s" % [mode, "; ".join(verdict)])
		return true
	return false
