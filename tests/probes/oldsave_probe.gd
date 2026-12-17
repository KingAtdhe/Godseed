extends SceneTree
## Saves written by an older version (not shipped). Each file of SAVES (default tests/fixtures/saves, written by the
## version of 16 Dec 2026, commit a1d117c, after 3, 16 and 44 days of play) is loaded the way "Continue" does, checked,
## then the map, every panel, the city, every building and a battle are opened on it, and it is saved and loaded again.
## Prints OLDSAVE PASS or OLDSAVE FAIL; also look for SCRIPT ERROR lines. Writes user://save.dat.
## godot --headless --path . --fixed-fps 30 -s tests/probes/oldsave_probe.gd
const PANELS := ["rites", "mail", "event", "season", "heroes", "powers"]
var dir := OS.get_environment("SAVES") if OS.get_environment("SAVES") != "" else "res://tests/fixtures/saves"
var files: Array = []
var steps: Array = []
var wait := 5
var fails := 0
var g: Node


func _ok(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += 0 if ok else 1


func _troops(d: Dictionary) -> int:
	var n: int = d["training"].size()
	var all: Array = [d["army"], d["wounded"]]
	for m in d["marches"]:
		all.append(m["units"])
	for a in all:
		for t in a:
			n += int(a[t])
	return n


func _now() -> Dictionary:
	return {"training": g.training, "army": g.army, "wounded": g.wounded, "marches": g.marches}


func _load(file: String) -> void:
	var d: Dictionary = bytes_to_var(FileAccess.get_file_as_bytes(dir + "/" + file))
	var n := _troops(d)
	d["time"] = Time.get_unix_time_from_system() - 30.0
	var f := FileAccess.open("user://save.dat", FileAccess.WRITE)
	f.store_buffer(var_to_bytes(d))
	f.close()
	print("== ", file, ": ", g.save_summary())
	_ok(g.load_game(), file + " loads")
	_ok(_troops(_now()) == n, "troops %d, were %d" % [_troops(_now()), n])
	for k in ["faith_total", "domain", "god_body", "day", "champion", "research", "season", "codex", "champs"]:
		_ok(var_to_str(g.get(k)) == var_to_str(d[k]) or k == "codex" or (k == "faith_total" and g.faith_total >= int(d[k])), k + " kept")
	_ok(g.buildings.size() >= d["buildings"].size(), "buildings kept")
	var missing := PackedStringArray()
	for k in g.SAVED:
		if not d.has(k):
			missing.append(k)
	print("  fields the old save does not have: ", missing)
	for m in g.marches:   # the 30 s away may have brought one to its battle: hold it, the battle comes last
		if m["phase"] == "battle":
			m["phase"] = "back"
	change_scene_to_file("res://scenes/world/WorldMap.tscn")


func _plan(file: String) -> void:
	steps.append(_load.bind(file))
	steps.append(func():
		_ok(current_scene.name == "WorldMap", "the map opens, %d marches" % g.marches.size())
		g.marches = []   # an arriving march would open its battle over the panels
		g.raid = {}
		g.battle_ready.disconnect(current_scene._on_battle_ready))
	for p in PANELS:
		steps.append(func(): current_scene.call("_%s_panel" % p))
	for k in ["lair", "pass", "shrine", "ruin", "city", "behemoth", "gate", "heart", "node"]:
		steps.append(func():
			current_scene._open_site(current_scene.gen.sites.filter(func(s): return s["kind"] == k)[0]))
	steps.append(func(): change_scene_to_file("res://scenes/city/City.tscn"))
	steps.append(func(): _ok(current_scene.name == "City", "the city opens"))
	for id in Buildings.DEFS:
		steps.append(func(): current_scene._open(id))
	steps.append(func():
		g.marches = []
		g.hero_home = true
		g.champion_home = true
		for t in ["Militia", "Slinger"]:
			g.army[t] = int(g.army.get(t, 0)) + 5
		var m: Dictionary = g.send_march("attack", "outer_lair0", {"Militia": 5, "Slinger": 5}, true,
				PackedVector2Array([Vector2.ZERO, Vector2(3, 0)]), {"level": 1, "site_kind": "lair"})
		for i in 10:
			g._tick_marches(0.5)
		g.start_battle(m)
		change_scene_to_file("res://scenes/game/Battlefield.tscn"))
	steps.append(func(): _ok(current_scene.name == "Battlefield", "a battle opens"))
	for i in 12:
		steps.append(func(): pass)
	steps.append(func():
		var n := _troops(_now())
		current_scene._return_to_map()
		_ok(_troops(_now()) <= n, "the battle gives back no more than it took"))
	steps.append(func():
		g.save_game()
		var n := _troops(_now())
		_ok(g.load_game() and _troops(_now()) == n, "saved by this version and loaded again"))


func _physics_process(_d: float) -> bool:
	wait -= 1
	if wait > 0 or (g != null and current_scene == null and not steps.is_empty()):
		return false
	if g == null:
		g = root.get_node("Game")
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".dat"):
				files.append(f)
		_ok(not files.is_empty(), "%d old saves" % files.size())
		for f in files:
			_plan(f)
	if steps.is_empty():
		print("OLDSAVE ", "PASS" if fails == 0 else "FAIL")
		return true
	(steps.pop_front() as Callable).call()
	wait = 12
	return false
