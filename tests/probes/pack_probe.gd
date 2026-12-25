extends SceneTree
## The download split (not shipped): every unit, building, part, theme and god line with the extra pack missing,
## then the pack loaded in the middle of a battle.
## Missing: GODSEED_NO_PACK=1 (the pack's files count as missing), or run from an exported app pack
## (--main-pack, where they really are missing). PACK_FILE=<exported godseed_more.pck> loads that file midway
## (without it, the simulated pack is switched back on).
## GODSEED_NO_PACK=1 PACK_FILE=build/more.zip godot --headless --path . -s tests/probes/pack_probe.gd
## FETCH=1 (from an app pack made by tools/pack_test.sh, with GODSEED_PACK_URL at a local server): first a dead
## address (offline, the line says so), then the real one through Packs.retry(), fetched and checked by its sha256.
var fails := PackedStringArray()
var f := 0
var bf: Node
var phase := 0
var out := OS.get_environment("SHOT_DIR")
var title: Node


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails.append(what)
		print("FAIL ", what)


func _all_ids() -> Array:
	var ids: Array = []
	for t in [UnitDefs.TROOPS, UnitDefs.CHAMPIONS, UnitDefs.GODS, UnitDefs.HOLLOW]:
		ids.append_array(t.keys())
	return ids


## Builds every unit; returns how many stand in for another.
func _build_all(tag: String) -> int:
	var n := 0
	for id in _all_ids():
		var u: Unit = UnitDefs.make(id)
		_check(u != null, "%s: %s not built" % [tag, id])
		if u == null:
			continue
		root.add_child(u)
		var meshes := u.find_children("*", "MeshInstance3D", true, false).size()
		_check(meshes > 0, "%s: %s has no mesh" % [tag, id])
		if u.has_meta("stand_in"):
			n += 1
			_check(not Packs.has(UnitDefs.model_path(id)), "%s: %s stands in although its model is there" % [tag, id])
			_check(Packs.has(UnitDefs.model_path(String(u.get_meta("stand_in")))) or UnitDefs.model_path(String(u.get_meta("stand_in"))) == "",
					"%s: %s's stand-in %s is missing too" % [tag, id, u.get_meta("stand_in")])
		u.queue_free()
	return n


func _start() -> void:
	var missing := Packs.waiting() or not ResourceLoader.exists(UnitDefs.model_path("Aldric"))
	print("pack missing at start: ", missing, "  (simulated: ", OS.get_environment("GODSEED_NO_PACK") == "1", ")")
	_check(missing, "the pack's files are there at the start: run with GODSEED_NO_PACK=1 or from an app pack")
	var n := _build_all("missing")
	print("units built: %d, of them stand-ins: %d" % [_all_ids().size(), n])
	_check(n >= 40, "only %d stand-ins" % n)
	# buildings: a Grand level shows the plain model
	var m := Buildings.model_at("farm", 25)
	print("farm at 25 shows ", m)
	_check(not m.contains("Grand"), "Grand model chosen while missing")
	# parts, theme, god lines: no crash, nothing played
	var god := UnitDefs.make("Kilnwalker")
	root.add_child(god)
	load("res://scripts/fx/god_look.gd").dress(god, "ember", 4, {1: 0, 3: 0, 4: 1})
	god.queue_free()
	SfxBus.music("theme_ember")
	SfxBus.voice("ember_win")
	SfxBus.voice("god_ember")
	# a battle with stand-ins, the pack arrives in the middle
	var game: Node = root.get_node("/root/Game")
	var army := {"Templars": 20, "Knights": 10, "Arbalests": 10, "Trebuchet": 3, "Ashborn": 5}
	game.domain = "ember"
	game.god_body = "Kilnwalker"
	for c in ["Aldric", "Ysra"]:
		game.champs[c] = Champions.new_entry()
	game.pending_battle = {"march_id": -1, "camp": "", "level": 8, "biome": "grass", "site_kind": "lair",
			"name": "pack test", "tier": 1, "player": army, "hero": true, "enemy": {"Husk": 30, "Ashmaw": 1},
			"champion": "Aldric", "second": "Ysra", "foe_mods": {}, "army_mods": {}, "left": {}}
	bf = load("res://scenes/game/Battlefield.tscn").instantiate()
	root.add_child(bf)


func _process(_delta: float) -> bool:
	f += 1
	if OS.get_environment("FETCH") == "1":
		if f == 2:
			_fetch_test()
		return false
	if f == 2:
		_start()
	if f == 119 or f == 239:
		var us := bf.find_children("*", "Unit", true, false)
		var si := us.filter(func(u): return u.has_meta("stand_in"))
		print("frame %d: %d units on the field, %d stand-ins" % [f, us.size(), si.size()])
		_check(us.size() > 20, "the battle has %d units" % us.size())
	if f == 110 and out != "":
		root.get_texture().get_image().save_png(out + "/pack_battle_%s.png" % ("missing" if Packs.waiting() else "full"))
	if f == 160:
		bf.call("_spawn_camp_battle")   # a second wave after the pack: real models
	if f == 120:
		var file := OS.get_environment("PACK_FILE")
		var t0 := Time.get_ticks_msec()
		if file != "":
			_check(Packs.install(file), "the pack did not load: " + file)
		else:
			Packs.simulate_missing(false)
		print("pack loaded mid-battle in %d ms, state %s" % [Time.get_ticks_msec() - t0, Packs.state])
		_check(ResourceLoader.exists(UnitDefs.model_path("Aldric")), "Aldric still missing after the pack")
		var n := _build_all("loaded")
		print("after the pack, stand-ins: ", n)
		_check(n == 0, "%d stand-ins after the pack" % n)
		_check(Buildings.model_at("farm", 25).contains("Grand"), "no Grand model after the pack")
		_check(Packs.has("res://audio/music/theme_ember.ogg"), "theme missing after the pack")
	if f == 240 and out != "":
		bf.queue_free()
		title = load("res://scenes/ui/Title.tscn").instantiate()
		root.add_child(title)
		Packs.state = "fetch"
		Packs.progress = 0.42
	if f == 260 and out != "":
		root.get_texture().get_image().save_png(out + "/pack_title_fetch.png")
		Packs.state = "offline"
	if f == 275 and out != "":
		root.get_texture().get_image().save_png(out + "/pack_title_offline.png")
	if f == (280 if out != "" else 240):
		print("battle nodes alive: ", is_instance_valid(bf))
		print("pack_probe: %d failed" % fails.size())
		for x in fails:
			print("  ", x)
		quit(1 if fails.size() > 0 else 0)
	return false


## The real fetch: a dead address first (offline, retry), then the server; the game waits for nothing meanwhile.
func _fetch_test() -> void:
	var good := OS.get_environment("GODSEED_PACK_URL")
	print("pack wanted: ", Packs.wanted())
	_check(not Packs.wanted().is_empty(), "no res://pack_version.txt in this build")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Packs.LOCAL))
	OS.set_environment("GODSEED_PACK_URL", "http://127.0.0.1:9/none.zip")
	Packs.start(self)
	var t0 := Time.get_ticks_msec()
	while Packs.state != "offline" and Time.get_ticks_msec() - t0 < 20000:
		await process_frame
	print("dead address -> ", Packs.state, ": ", Packs.status_line())
	_check(Packs.state == "offline", "a dead address did not end offline")
	OS.set_environment("GODSEED_PACK_URL", good)
	Packs.retry()
	t0 = Time.get_ticks_msec()
	var shown := 0.0
	while Packs.state == "fetch" and Time.get_ticks_msec() - t0 < 300000:
		if Packs.progress - shown >= 0.25:
			shown = Packs.progress
			print("  ", Packs.status_line())
		await process_frame
	print("fetched in %d ms -> %s" % [Time.get_ticks_msec() - t0, Packs.state])
	_check(Packs.state == "ready", "the fetch did not finish")
	_check(ResourceLoader.exists(UnitDefs.model_path("Aldric")), "Aldric missing after the fetch")
	var n := _build_all("fetched")
	_check(n == 0, "%d stand-ins after the fetch" % n)
	# the next start finds it on the phone and loads it without fetching (checked by its sha256)
	_check(FileAccess.get_sha256(Packs.LOCAL) == Packs.wanted()[0], "the kept pack differs")
	print("pack_probe: %d failed" % fails.size())
	for x in fails:
		print("  ", x)
	quit(1 if fails.size() > 0 else 0)
