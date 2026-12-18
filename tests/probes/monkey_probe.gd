extends SceneTree
## A player that presses real buttons and taps the map at random, for a long time (not shipped). Looks for script
## errors (grep the output), impossible numbers, buttons off the screen, scenes it cannot leave and leaked nodes.
## Also: troops appearing out of a battle, the app closed at any moment (save, load), objects and memory growing.
## GOD=umbra (else by seed), LOW=1 low graphics, BIG=1 larger text, --resolution 2400x1080 for a 20:9 phone.
## PACK_AT=<frame> with GODSEED_NO_PACK=1: the extra pack lands at that frame (stand-ins first, then the real art).
## SEED=1 MINUTES=20 STAGE=0..4 godot --headless --path . --fixed-fps 30 -s tests/probes/monkey_probe.gd
## LOG=1: a census of what the session keeps every game minute (leak_census.gd), for long runs.
## With SHOT_DIR and xvfb-run it also saves a picture every 20 s of play.
var rng := RandomNumberGenerator.new()
var f := 0
var g: Node
var minutes := 20.0
var out := OS.get_environment("SHOT_DIR")
var visits := {}
var pressed := {}
var seen := {}
var last_scene := ""
var scene_f := 0
var lost := {}
var nodes_at := {}
var troops_in := -1


func _bad(what: String) -> void:
	if not seen.has(what):
		seen[what] = true
		print("BAD  f%d %s: %s" % [f, last_scene, what])


func _buttons(n: Node, into: Array) -> void:
	if n is CanvasItem and not (n as CanvasItem).visible:
		return
	if n is BaseButton and not (n as BaseButton).disabled:
		into.append(n)
	for c in n.get_children():
		_buttons(c, into)


func _setup() -> void:
	g = root.get_node("Game")
	var st := int(OS.get_environment("STAGE"))
	g._reset()
	g.playing = true
	g.tut = -1
	g.clock = 300000.0
	g.day = [1, 4, 10, 25, 45][st]
	var lv: int = [4, 8, 13, 18, 24][st]
	for id in Buildings.DEFS:
		if rng.randf() < 0.85 or id == "sanctum":
			g.buildings[id] = lv if id == "sanctum" else maxi(1, lv - rng.randi_range(0, 3))
	g.faith_total = UnitDefs.STAGE_FAITH[st] + 10
	g.resources = {"grain": 90000, "timber": 90000, "stone": 90000, "ore": 90000, "faith": 150000}
	g.sigils = 60
	g.relics = 200
	g.ichor = 400
	for t in g.TROOPS:
		if int(UnitDefs.TROOPS[t]["tier"]) <= st + 1:
			g.army[t] = rng.randi_range(0, 12 + st * 15)
	g.set_domain(UnitDefs.DOMAIN_ORDER[rng.randi() % 5]) if st == 0 else null
	if st > 0:
		g.domain = UnitDefs.DOMAIN_ORDER[int(OS.get_environment("SEED")) % 5]
		g.god_body = UnitDefs.DOMAINS[g.domain]["bodies"][rng.randi() % 2]
	var dm := OS.get_environment("GOD")
	if dm != "":
		g.set_domain(dm)
		g.god_body = UnitDefs.DOMAINS[dm]["bodies"][rng.randi() % 2]
	if OS.get_environment("LOW") != "":
		GameSettings.quality = "low"
	if OS.get_environment("BIG") != "":
		GameSettings.big_text = true
	GameSettings.apply()
	print("  %s, %s, stage %d" % [g.domain, g.god_body, g.stage()])
	g.raid_coming.connect(func(_r): print("  raid"))


func _physics_process(_d: float) -> bool:
	f += 1
	if f == 1:
		rng.seed = int(OS.get_environment("SEED"))
		seed(rng.seed)
		if OS.get_environment("MINUTES") != "":
			minutes = float(OS.get_environment("MINUTES"))
		_setup()
		change_scene_to_file("res://scenes/city/City.tscn")
		return false
	var sc := current_scene
	if sc == null:
		return false
	if sc.name != last_scene:
		var n := _troops()
		if sc.name == "Battlefield":
			troops_in = n
		elif last_scene == "Battlefield" and troops_in >= 0 and n > troops_in:
			_bad("a battle made troops: %d before, %d after" % [troops_in, n])
		last_scene = sc.name
		scene_f = f
		visits[last_scene] = int(visits.get(last_scene, 0)) + 1
		if f - int(nodes_at.get("_f", 0)) > 900:
			nodes_at["_f"] = f
			print("  f%d in %s, nodes %d, orphans %d, objects %d, resources %d, %.0f MB, day %d" % [f, last_scene, get_node_count(),
					Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT),
					Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT), OS.get_static_memory_usage() / 1048576.0, g.day])
	if f % 1800 == 0 and OS.get_environment("LOG") != "":
		var c: Dictionary = load("res://tests/probes/leak_census.gd").take(self)
		var line := "CENSUS min %d %s " % [f / 1800, sc.name]
		for k in c:
			line += "%s %s  " % [k, str(c[k])]
		print(line)
	if OS.get_environment("PACK_AT") != "" and f == int(OS.get_environment("PACK_AT")):
		# the extra pack lands mid-game (start with GODSEED_NO_PACK=1): as Packs.install does after loading it
		Packs._simulate = false
		Packs.state = "ready"
		Packs.progress = 1.0
		call_group(Packs.GROUP, "_on_pack_loaded")
		print("  f%d the pack lands in %s" % [f, sc.name])
	if f % 90 == 0:   # time flies: a minute and a half of realm time every 3 s
		if sc.name != "Battlefield":
			for i in 60:
				g._process(1.0)
	if f % 30 == 0:
		_check(sc)
	if out != "" and OS.get_environment("EVERY") != "" and f % int(OS.get_environment("EVERY")) == 0:
		root.get_texture().get_image().save_png("%s/monkey_%s_%05d_%s.png" % [out, OS.get_environment("SEED"), f, sc.name])
	if f % 6 == 0:
		_act(sc)
	if f % 601 == 0 and rng.randf() < 0.25 and sc.name in ["WorldMap", "City", "Battlefield"] and g.season_result.is_empty():
		_close_app(sc)
		return false
	if sc.name == "Battlefield" and f - scene_f > 30 * 300:
		_bad("battle still running after 5 minutes")
		sc._return_to_map()
	if f > minutes * 1800:
		var rare: Array = pressed.keys()
		print("DONE seed %s visits %s, %d kinds of button, bad %d" % [OS.get_environment("SEED"), visits, rare.size(), seen.size()])
		print("  moved: ", rare.filter(func(x): return String(x).begins_with("  moved") or String(x).begins_with("closed")))
		return true
	return false


## Everyone: at home, marching, wounded, in training, defending the city.
func _troops() -> int:
	var n: int = g.training.size()
	var all: Array = [g.army, g.wounded]
	if g.pending_battle.get("defend", false):
		all.append(g.pending_battle["player"])
	for m in g.marches:
		all.append(m["units"])
	for d in all:
		for t in d:
			n += int(d[t])
	return n


## The phone kills the app here; the player opens it again. Nothing may be lost or won by it.
func _close_app(sc: Node) -> void:
	var n := _troops()
	var gone := {}
	for k in g.SAVED:
		gone[k] = var_to_str(g.get(k))
	var defending: bool = g.pending_battle.get("defend", false)
	g._notification(MainLoop.NOTIFICATION_APPLICATION_PAUSED)
	if not g.load_game():
		_bad("the save of %s does not load" % sc.name)
		return
	pressed["closed in " + sc.name] = true
	if _troops() != n:
		_bad("closed in %s: %d troops, %d after" % [sc.name, n, _troops()])
	for k in g.SAVED:
		if gone[k] != var_to_str(g.get(k)) and k not in ["clock", "_day_t", "_faith_t", "_upkeep_t", "_heal_t", "stored", "away_owed"] \
				and not (defending and k in ["army", "raid"]):
			pressed["  moved by closing: " + k] = true
	troops_in = -1
	change_scene_to_file("res://scenes/world/WorldMap.tscn")


func _act(sc: Node) -> void:
	var r := rng.randf()
	if sc.name == "WorldMap" and rng.randf() < 0.02 and not sc._leaving:
		if rng.randf() < 0.25:
			change_scene_to_file("res://scenes/city/City.tscn")
			return
		var all: Array = sc.gen.sites.filter(func(q): return q["kind"] in ["lair", "ruin", "city", "pass", "shrine", "behemoth", "node"] \
				and g.site_state(q["id"])["alive"])
		all.sort_custom(func(a, b): return a["pos"].length() > b["pos"].length())
		var q: Dictionary = all[rng.randi() % all.size()]
		sc._open_site(q)
		pressed["site " + q["kind"]] = true
		for b in _all_buttons():
			if Lang.en(b.text) in ["Attack", "Gather"]:
				b.pressed.emit()
				break
		return
	if r < 0.55 or sc.name in ["Title", "Intro"]:
		var b := []
		_buttons(root, b)
		b = b.filter(func(x): return x.text not in ["Quit", "Battle test", "Showcase", "New realm", "Begin the next Age"] and x.is_visible_in_tree())
		if b.is_empty():
			return
		var x: BaseButton = b[rng.randi() % b.size()]
		# a card is on top: only its buttons can be reached
		var tops := b.filter(func(y): return _in_modal(y))
		if not tops.is_empty():
			x = tops[tops.size() - 1 - rng.randi() % mini(3, tops.size())]
		if x.text == "Retreat" and rng.randf() < 0.97:
			return
		if x.text in ["Save and exit"] and rng.randf() < 0.97:
			return
		if sc.name == "City" and x.text == "World map" and rng.randf() < 0.9:
			return
		pressed[x.text.get_slice(":", 0).left(24)] = true
		var rect := x.get_global_rect()
		var view := root.get_visible_rect()
		if not view.grow(2).encloses(rect) and not _in_scroll(x):
			_bad("button '%s' off the screen %s" % [x.text.left(30), rect])
		if x.toggle_mode:
			x.button_pressed = not x.button_pressed
		x.pressed.emit()
	elif r < 0.95:
		var p := Vector2(rng.randf_range(100, 1800), rng.randf_range(100, 1000))
		_tap(p)
	else:
		var a := Vector2(rng.randf_range(300, 1600), rng.randf_range(300, 800))
		_touch(a, true)
		var d := Vector2(rng.randf_range(-60, 60), rng.randf_range(-60, 60))
		for i in 6:
			var e := InputEventScreenDrag.new()
			e.position = a + d * (i + 1)
			e.relative = d
			Input.parse_input_event(e)
		_touch(a + d * 6, false)


func _all_buttons() -> Array:
	var b := []
	_buttons(root, b)
	return b


func _in_modal(b: Node) -> bool:
	var p := b.get_parent()
	while p != null:
		if p is ColorRect:
			return true
		p = p.get_parent()
	return false


func _in_scroll(b: Node) -> bool:
	var p := b.get_parent()
	while p != null:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false


func _touch(p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.position = p
	e.pressed = down
	Input.parse_input_event(e)


func _tap(p: Vector2) -> void:
	_touch(p, true)
	_touch(p, false)


func _check(sc: Node) -> void:
	for r in g.resources:
		if int(g.resources[r]) < 0:
			_bad("%s is negative: %d" % [r, g.resources[r]])
	for t in g.army:
		if int(g.army[t]) < 0:
			_bad("army %s is negative" % t)
	for k in ["ichor", "sigils", "relics"]:
		if int(g.get(k)) < 0:
			_bad(k + " is negative")
	if g.marches.size() > g.march_slots():
		_bad("more marches than slots")
	if g.level("sanctum") > 25:
		_bad("sanctum above 25")
	for id in g.buildings:
		if int(g.buildings[id]) > g.level("sanctum") and id != "sanctum":
			_bad("%s above the Sanctum" % id)
	if sc.name == "Battlefield":
		for u in get_nodes_in_group("units"):
			if u is Node3D:
				var p: Vector3 = u.global_position
				if not p.is_finite():
					_bad("%s at a broken position" % u.name)
				elif absf(p.x) > 60 or absf(p.z) > 60 or p.y < -3 or p.y > 8:
					_bad("%s far off the field" % u.get_meta("type", u.name))
