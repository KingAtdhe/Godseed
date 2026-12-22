extends SceneTree
## Silence probe (not shipped): every sound name the scripts ask for must have a file and a level, every file a user;
## and in the city, on the map and in a battle every button must answer a press.
## godot --headless --path . -s tests/probes/silence_probe.gd
const SCENES := ["res://scenes/ui/Title.tscn", "res://scenes/city/City.tscn", "res://scenes/world/WorldMap.tscn",
		"res://scenes/game/Battlefield.tscn"]
var at := -1
var wait := 0
var bad := 0


func _process(_d: float) -> bool:
	if at < 0:
		_names()
		root.get_node("Game")._reset()
		at = 0
		change_scene_to_file(SCENES[0])
		return false
	wait += 1
	if wait < 20 or current_scene == null:
		return false
	wait = 0
	if at == 2:
		for p in ["_rites_panel", "_mail_panel", "_event_panel", "_season_panel", "_heroes_panel", "_powers_panel", "_open_menu"]:
			current_scene.call(p)
			_buttons(current_scene, "map " + p)
	elif at == 1:
		for id in current_scene.plots:
			current_scene._open(id)
			_buttons(current_scene, "city " + id)
	_buttons(current_scene, SCENES[at].get_file())
	at += 1
	if at >= SCENES.size():
		print("silent: %d" % bad)
		return true
	change_scene_to_file(SCENES[at])
	return false


func _buttons(n: Node, where: String) -> void:
	var total := 0
	for b in n.find_children("*", "BaseButton", true, false):
		total += 1
		if not b.has_meta("juice"):   # UiKit.press_juice gives every button its click
			bad += 1
			print("  no click: ", where, " ", b.get_path())
	print("%s: %d buttons" % [where, total])


func _names() -> void:
	var used := {}
	var re := RegEx.create_from_string("\"([a-z_]+)\"")
	var call_re := RegEx.create_from_string("(play|play_at|soft)\\(.*")
	var cue_re := RegEx.create_from_string("(_cue\\(g, |cue\\()\"([a-z_]+)\"")
	var cued := {}
	for f in _scripts("res://scripts"):
		for line in FileAccess.get_file_as_string(f).split("\n"):
			if call_re.search(line) != null or line.contains("\"tap_"):
				for m in re.search_all(line):
					used[m.get_string(1)] = f
			for m in cue_re.search_all(line):
				cued[m.get_string(2)] = f
			if line.contains("_cue(g, \"last_night\" if last else \"siege_start\")"):
				cued["last_night"] = f
				cued["siege_start"] = f
			for k in ["caravan_raided", "caravan_saved", "crown_won", "crown_lost", "truce_refused", "saga2_end"]:
				if line.contains("\"%s\"" % k) and line.contains("cue("):
					cued[k] = f
			if line.contains("\"age_event_\" + String(e[\"slot\"])"):   # SagaMore: the Age's own events by slot
				for k in ["age_event_wave", "age_event_wander", "age_event_caravan"]:
					cued[k] = f
			for k in ["tiding_good", "tiding_bad"]:   # SfxBus.tiding_tone -> SfxBus.cue in world_map
				if line.contains("return \"%s\"" % k) and f.ends_with("sfx_bus.gd"):
					cued[k] = f
	var files := {}
	for f in DirAccess.get_files_at("res://audio/sfx"):
		files[f.get_basename().get_basename()] = true
	for n in files:
		if not SoundLevels.GAIN["sfx"].has(n):
			bad += 1
			print("  no level: ", n)
		if not used.has(n) and not n.begins_with("power_") and not n.begins_with("skill_") \
				and not FileAccess.get_file_as_string("res://scripts/units/unit.gd").contains("\"%s\"" % n) \
				and not FileAccess.get_file_as_string("res://scripts/game/sfx.gd").contains("\"%s\"" % n):
			print("  never played: ", n)
	for c in UnitDefs.CHAMPIONS.values() + UnitDefs.GODS.values():
		if c.get("skill", "") != "" and not files.has("skill_" + c["skill"]):
			bad += 1
			print("  no file for skill ", c["skill"])
	for p in Divine.POWERS:
		if not files.has("power_" + p):
			bad += 1
			print("  no file for power ", p)
	for n in cued:   # Saga moments (Sfx.CUES): a name that is not in the table is silent
		if not root.get_node("Sfx").CUES.has(n):
			bad += 1
			print("  cue without a sound: ", n, " in ", cued[n])
	for n in root.get_node("Sfx").CUES:
		if not cued.has(n):
			print("  cue never sent: ", n)
	print("%d Saga cues sent, %d in the table" % [cued.size(), root.get_node("Sfx").CUES.size()])
	for m in ["city", "grass", "forest", "snow", "marsh", "steppe", "ember", "coast", "battle", "war"]:
		if not ResourceLoader.exists("res://audio/ambient/%s.ogg" % m):
			bad += 1
			print("  no bed ", m)
	for n in used:   # names passed straight to play(): a typo is silent in the game
		if used[n].ends_with("world_map.gd") or used[n].ends_with("city_view.gd"):
			if (n.begins_with("tap_") or n.begins_with("march_") or n.begins_with("panel_")) and not files.has(n):
				bad += 1
				print("  no file: ", n)
	print("%d effects" % files.size())


func _scripts(dir: String) -> Array:
	var out := []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir + "/" + f)
	for sub in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir + "/" + sub))
	return out
