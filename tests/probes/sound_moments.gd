extends SceneTree
## Sound moments (not shipped, sound designer 23 Dec 2026): are the sounds at the right moment, once, and gone when
## their scene is? Real time, the audio clock runs beside it:
## godot --headless --path . -s tests/probes/sound_moments.gd
## 1 every fighter's attack: the loudest moment of its sound against the blow or the missile (Sfx.MOMENT)
## 2 title, city, map, battle, its end, a retreat: the music and the beds that play, nothing left over
## 3 missions: done, claimed, a chapter's and the chain's end, one that starts by itself; the city's works; a new stage
##   and the line that opens a chapter: once an Age, over no other line, its subtitle only without the card
##   (ONLY=chapters runs this part alone)
## 4 the volume settings are kept on disk and reach every bus
var g: Node
var sfx: Node
var fails := 0


func _ok(good: bool, what: String) -> void:
	print(("  ok    " if good else "  FAIL  ") + what)
	if not good:
		fails += 1


func _initialize() -> void:
	await process_frame
	g = root.get_node("Game")
	sfx = root.get_node("Sfx")
	if OS.get_environment("ONLY") == "chapters":
		await _chapters()
		print("RESULT sound_moments (chapters only): %d failed" % fails)
		quit()
		return
	await _blows()
	await _scenes()
	await _moments()
	await _chapters()
	_settings()
	print("RESULT sound_moments: %d failed" % fails)
	quit()


func _wait(s: float) -> void:
	await create_timer(s).timeout


## What started since ms `t`, in order.
func _since(t: int) -> Array:
	return sfx.starts.filter(func(e): return e[0] >= t).map(func(e): return e[1])


func _playing(dir: String) -> Array:
	var out := []
	for p in sfx.get_children():
		if (p is AudioStreamPlayer or p is AudioStreamPlayer3D) and p.playing and p.stream != null \
				and p.stream.resource_path.contains("/%s/" % dir):
			out.append(p.stream.resource_path.get_file().get_basename())
	return out


# ------------------------------------------------------------------------------------------------------ 1 blows

func _blows() -> void:
	print("blows: the sound's loudest moment against the blow")
	var ids: Array = UnitDefs.TROOPS.keys() + UnitDefs.CHAMPIONS.keys() + UnitDefs.GODS.keys() + UnitDefs.SAPLINGS.keys() + UnitDefs.HOLLOW.keys()
	var field := Node3D.new()
	root.add_child(field)
	var cam := Camera3D.new()
	field.add_child(cam)
	cam.current = true
	var worst := 0.0
	var old_worst := 0.0
	var n := 0
	for id in ids:
		var u: Unit = UnitDefs.make(id)
		var foe: Unit = UnitDefs.make("Militia")
		for x in [u, foe]:
			field.add_child(x)
			x.set_physics_process(false)
			x.set_process(false)
		foe.global_position = Vector3(0, 0, -1.2)
		foe.max_hp = 1e6
		foe.hp = 1e6
		if u.damage <= 0.0 or not u.has_state("Attack"):
			u.queue_free()
			foe.queue_free()
			continue
		await process_frame
		sfx._last_start.clear()
		for p in sfx._pool3d:
			p.stop()
		sfx.starts.clear()
		u.target = foe
		u._start_attack()
		var t := 0.0
		var heard := []        # [time, name, how far into the file]
		var hit := -1.0
		var hp0: float = foe.hp
		while t < 6.0 and hit < 0.0:
			var c: int = sfx.starts.size()
			var missiles := field.find_children("*", "Projectile", false, false).size() + field.get_child_count()
			u._tick_action(1.0 / 60.0)
			t += 1.0 / 60.0
			for i in range(c, sfx.starts.size()):
				heard.append([t, sfx.starts[i][1]])
			if u.ranged and field.get_child_count() > missiles - field.find_children("*", "Projectile", false, false).size() and t >= u.hit_time - 0.001:
				hit = t
			elif not u.ranged and foe.hp < hp0:
				hit = t
			if not u.busy() and hit < 0.0:
				break
		if hit < 0.0:   # (out of reach here: the time the clip says)
			hit = u.hit_time
		var attack: Array = heard.filter(func(e): return e[1] in ["swing", "swing_spear", "ram", "bow", "crossbow", "sling", "spell", "catapult"])
		n += 1
		if attack.is_empty():
			_ok(false, "%s: no sound with its attack" % id)
		else:
			var nm: String = attack[0][1]
			var into: float = sfx.MOMENT.get("swing" if nm == "swing_spear" else nm, 0.0)
			var from := maxf(0.0, into - u.hit_time)   # a late start into the file
			var off: float = attack[0][0] + into - from - hit
			worst = maxf(worst, absf(off))
			old_worst = maxf(old_worst, absf(into - u.hit_time))
			if absf(off) > 0.1:
				_ok(false, "%s: %s peaks %+.2f s from its blow at %.2f" % [id, nm, off, hit])
		for x in field.get_children():
			if x != cam:
				x.queue_free()
		await process_frame
	_ok(worst <= 0.1, "%d fighters: at most %.2f s between ear and eye (started with the clip it was up to %.2f)" % [n, worst, old_worst])
	field.queue_free()
	for p in sfx._pool3d:
		p.stop()


# ------------------------------------------------------------------------------------------------------ 2 scenes

func _go(path: String, secs: float = 3.0) -> void:
	change_scene_to_file(path)
	await _wait(secs)


func _realm() -> void:
	g._reset()
	g.tut = -1
	g.set_domain("ember")
	g.champion = "Kael"
	g.champs = {"Kael": Champions.new_entry()}
	g.playing = true
	g.buildings["sanctum"] = 6
	g.day = 3
	g.clock = 2 * 86400.0
	g.story_seen.append("1:awakening")
	Notify  # (the offer needs a long build: none here)


func _music(want: String, where: String) -> void:
	var m := _playing("music")
	_ok(sfx._music["name"] == want and (m == [want] if want != "" else m.is_empty()), "%s: music %s, playing %s" % [where, sfx._music["name"], m])


func _scenes() -> void:
	print("scenes:")
	_realm()
	await _go("res://scenes/ui/Title.tscn")
	_music("world", "title")
	_ok(_playing("ambient") == ["coast"], "title: bed %s" % [_playing("ambient")])
	await _go("res://scenes/city/City.tscn", 4.0)
	_music("theme_ember", "city")
	_ok(_playing("ambient") == ["city"], "city: bed %s" % [_playing("ambient")])
	_ok(_playing("voice").size() == 1, "city: the god greets (%s)" % [_playing("voice")])
	await _go("res://scenes/world/WorldMap.tscn", 5.0)
	_music("theme_ember", "map")
	_ok(_playing("ambient").size() == 1, "map: bed %s" % [_playing("ambient")])
	g.day = 41                                   # a war day: the drums under the bed
	g.saga["wars"] = g.saga.get("wars", {})
	var war := Saga.at_war(g)
	sfx.war_bed(true)
	await _wait(0.3)
	_ok("war" in _playing("ambient"), "war drums on (at war by the rules here: %s)" % war)
	g.day = 3
	g.pending_battle = {"march_id": -1, "camp": "probe", "level": 5, "biome": "steppe", "site_kind": "lair", "name": "Probe",
			"tier": 1, "player": {"Militia": 8, "Outrider": 6}, "hero": true, "enemy": {"Militia": 12, "PassGuardian": 1}, "champion": "Kael"}
	await _go("res://scenes/game/Battlefield.tscn", 5.0)
	_music("battle", "battle")
	_ok(not "war" in _playing("ambient"), "battle: the drums stopped (%s)" % [_playing("ambient")])
	var t := 0.0
	while not sfx._crowd.playing and t < 25.0:
		await _wait(0.5)
		t += 0.5
	_ok(sfx._crowd.playing, "battle: the roar of the fight is up")
	var out_at := Time.get_ticks_msec()
	current_scene._return_to_map()
	await _wait(2.5)
	_ok(not sfx._crowd.playing, "retreat: the roar stops with the battle")
	_ok(sfx._pool3d.all(func(p): return not p.playing), "retreat: no blow sounds on over the map")
	_music("theme_ember", "map after a retreat")
	_ok(not "roar" in _since(out_at), "nothing of the battle starts on the map: %s" % [_since(out_at)])
	# left in its first second: the boss's roar was still to come
	g.pending_battle = {"march_id": -1, "camp": "probe", "level": 5, "biome": "steppe", "site_kind": "lair", "name": "Probe",
			"tier": 1, "player": {"Militia": 8}, "hero": true, "enemy": {"Militia": 2, "PassGuardian": 1}, "champion": "Kael"}
	await _go("res://scenes/game/Battlefield.tscn", 0.1)
	while current_scene == null or not current_scene.has_method("_return_to_map"):
		await process_frame
	out_at = Time.get_ticks_msec()
	current_scene._return_to_map()
	await _wait(3.5)
	_ok(not "roar" in _since(out_at), "left before the boss roars: %s" % [_since(out_at)])
	# won: silence, then the fanfare and the god
	g.pending_battle = {"march_id": -1, "camp": "probe", "level": 5, "biome": "steppe", "site_kind": "lair", "name": "Probe",
			"tier": 1, "player": {"Militia": 8}, "hero": true, "enemy": {"Militia": 2}, "champion": "Kael"}
	await _go("res://scenes/game/Battlefield.tscn", 2.0)
	for u in current_scene._units(1):
		u.die()
	await _wait(2.4)
	_music("", "battle won")
	_ok("victory" in _since(0) and _playing("voice").size() == 1, "won: the fanfare, then the god (%s)" % [_playing("voice")])
	current_scene._return_to_map()
	await _wait(3.0)
	_music("theme_ember", "map after a victory")
	sfx.voice("ember_idle1")
	await _go("res://scenes/ui/Title.tscn", 1.0)
	_ok(_playing("voice").is_empty(), "title: a god's line begun on the map stops")


# ------------------------------------------------------------------------------------------------------ 3 moments

func _moments() -> void:
	print("moments:")
	var MC = load("res://scripts/ui/mission_card.gd")
	for where in ["res://scenes/world/WorldMap.tscn", "res://scenes/city/City.tscn"]:
		var tag: String = where.get_file().get_basename()
		_realm()
		g.missions = Missions.fresh()
		g.missions["id"] = "k_barracks8"   # not done yet in this realm
		g.missions["on"] = true
		await _go(where, 3.0)
		sfx.voice("")
		# done
		var t := Time.get_ticks_msec()
		g.missions["ok"] = true
		await _wait(1.4)
		_ok(_since(t).count("order_done") == 1, "%s: a mission is done: %s" % [tag, _since(t)])
		# the card, claimed
		var box = MC.open(current_scene)
		await _wait(0.3)
		t = Time.get_ticks_msec()
		MC._claim(current_scene, box)
		await _wait(0.8)
		_ok(_since(t).count("claim") == 1 and not "deed" in _since(t), "%s: claimed: %s" % [tag, _since(t)])
		# a chapter's end
		for i in Missions.CHAIN.size():
			if Missions._last_of_chapter(i):
				g.missions["id"] = Missions.CHAIN[i]["id"]
				break
		g.missions["on"] = true
		g.missions["ok"] = true
		await _wait(1.2)
		t = Time.get_ticks_msec()
		MC._claim(current_scene, box)
		await _wait(0.8)
		_ok(_since(t).count("deed") == 1 and not "claim" in _since(t), "%s: a chapter's end sounds once: %s" % [tag, _since(t)])
		# the chain's end
		g.missions["id"] = Missions.CHAIN[Missions.CHAIN.size() - 1]["id"]
		g.missions["on"] = true
		g.missions["ok"] = true
		await _wait(1.2)
		t = Time.get_ticks_msec()
		MC._claim(current_scene, box)
		await _wait(2.2)
		_ok(_since(t).count("deed") == 1 and not "claim" in _since(t) and _playing("voice").size() == 1,
				"%s: the chain's end: %s, the god %s" % [tag, _since(t), _playing("voice")])
		sfx.voice("")
		UiKit.close_modal(box)
		# one that waits for a day starts by itself
		for d in Missions.CHAIN:
			if int(d.get("req", {}).get("day", 0)) > 4:
				g.missions = Missions.fresh()
				g.missions["id"] = d["id"]
				g.missions["on"] = false
				g.buildings["sanctum"] = 25
				g.faith_total = UnitDefs.STAGE_FAITH[4] + 10
				await _wait(1.2)
				t = Time.get_ticks_msec()
				g.missions["on"] = true
				break
		await _wait(1.3)
		_ok(_since(t).count("saga_step") == 1, "%s: a waiting mission starts by itself: %s" % [tag, _since(t)])
		# works that end: a building (the Walls have no plot), research
		for id in ["walls", "farm"]:
			g.build_queue = [{"id": id, "to": g.level(id) + 1, "left": 0.05, "total": 60.0}]
			t = Time.get_ticks_msec()
			await _wait(0.8)
			_ok(_since(t).count("build_done") == 1, "%s: %s done: %s" % [tag, id, _since(t)])
		g.research_job = {"id": "harvest", "to": 1, "left": 0.05, "total": 60.0}
		t = Time.get_ticks_msec()
		await _wait(0.8)
		_ok(_since(t).count("build_done") == 1, "%s: research done: %s" % [tag, _since(t)])
		# the Sanctum's end raises the god
		sfx.voice("")
		g.buildings["sanctum"] = 4
		g.faith_total = UnitDefs.STAGE_FAITH[1] + 10
		g.build_queue = [{"id": "sanctum", "to": 5, "left": 0.05, "total": 60.0}]
		t = Time.get_ticks_msec()
		await _wait(2.6)
		var h := _since(t)
		_ok(h.count("stage_up") == 1 and _playing("voice") == ["ember_stage1"], "%s: a new stage: %s, the god %s" % [tag, h, _playing("voice")])
		if tag == "City":
			var words: String = Lore.STAGE_LINES["ember"][1]
			var card := root.find_children("*", "Label", true, false).filter(func(l): return l.is_visible_in_tree() and l.text.contains(words))
			_ok(card.size() == 1, "City: the stage line stands on its card, once")
		var close := 0
		var prev := [-1000, ""]
		var pair := ""
		for e in sfx.starts:
			if e[0] >= t and e[0] - prev[0] < 40 and e[1] != "panel_open":
				close += 1
				pair = "%s, %s" % [prev[1], e[1]]
			prev = e
		_ok(close == 0, "%s: no two chimes in one moment there %s" % [tag, pair])


## Waits until `line` sounds (true) or `secs` are over (false).
func _heard(line: String, secs: float) -> bool:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < secs * 1000.0:
		if _playing("voice") == [line]:
			return true
		await process_frame
	return false


func _subtitle() -> String:
	return sfx._sub.text if sfx._sub != null and sfx._sub.visible else ""


func _chapters() -> void:
	print("the line that opens a chapter:")
	var MC = load("res://scripts/ui/mission_card.gd")
	var music := AudioServer.get_bus_index("Music")
	_realm()
	g.missions = Missions.fresh()
	await _go("res://scenes/world/WorldMap.tscn", 3.0)
	sfx.voice("")
	g.tut = 3
	var box = MC.open(current_scene)
	_ok(not await _heard("ember_chapter1", 2.0), "in the tutorial: nothing")
	UiKit.close_modal(box)
	g.tut = -1
	# another god line sounds: it is not cut
	sfx.voice("ember_idle1")
	var idle: float = sfx._voice.stream.get_length()
	box = MC.open(current_scene)
	await _wait(1.5)
	_ok(_playing("voice") == ["ember_idle1"] and g.missions["said"] == 0, "the card opens while he speaks: he finishes (%.1f s)" % idle)
	_ok(await _heard("ember_chapter1", idle + 2.0) and g.missions["said"] == 1, "then chapter 1, remembered")
	await _wait(0.4)
	_ok(not _subtitle().contains("one coal"), "the card shows the words: no subtitle")
	_ok(AudioServer.get_bus_volume_db(music) < sfx.music_volume_db - 7.5, "the music steps back (%.1f dB)" % (AudioServer.get_bus_volume_db(music) - sfx.music_volume_db))
	SfxBus.god("ember", "idle2")
	_ok(_playing("voice") == ["ember_chapter1"], "small talk does not cut it")
	UiKit.close_modal(box)
	await _wait(0.4)
	_ok(_playing("voice") == ["ember_chapter1"] and _subtitle().contains("one coal is enough"), "the card closes: he goes on, with a subtitle")
	box = MC.open(current_scene)
	await _wait(0.2)
	_ok(_subtitle() == "" and _playing("voice") == ["ember_chapter1"], "opened again: the subtitle goes, the line goes on once")
	sfx.voice("")
	UiKit.close_modal(box)
	# saved, loaded, opened again: silent
	g.save_game()
	_ok(g.load_game() and g.missions["said"] == 1, "the save knows it")
	g.playing = true
	g.tut = -1
	await _wait(0.2)
	box = MC.open(current_scene)
	_ok(not await _heard("ember_chapter1", 2.0), "opened again: nothing")
	# a tap on the words
	await process_frame
	var row := box.find_child("LineRow", true, false) as Control
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = row.get_global_rect().get_center()
		e.global_position = e.position
		root.push_input(e, true)
		await process_frame
	_ok(await _heard("ember_chapter1", 1.0), "a tap on the words: once more")
	sfx.voice("")
	# a chapter claimed: the horn, then the next chapter's line
	g.missions["id"] = Missions.CHAIN[Missions._first_of(1) - 1]["id"]
	g.missions["on"] = true
	g.missions["ok"] = true
	var t := Time.get_ticks_msec()
	MC._claim(current_scene, box)
	_ok(await _heard("ember_chapter2", 8.0), "a chapter claimed: chapter 2's line")
	var horn: Array = sfx.starts.filter(func(x): return x[0] >= t and x[1] == "deed")
	_ok(horn.size() == 1 and Time.get_ticks_msec() - int(horn[0][0]) >= 1700, "after the horn (%d ms from its start)" % (Time.get_ticks_msec() - int(horn[0][0])))
	# to the city: he goes on; to a battle: he stops
	UiKit.close_modal(box)
	t = Time.get_ticks_msec()
	change_scene_to_file("res://scenes/city/City.tscn")
	await process_frame
	await process_frame
	await _wait(0.1)
	_ok(_playing("voice") == ["ember_chapter2"] and _subtitle().contains("sap and smoke"),
			"over to the city: he goes on (%d ms later: %s, \"%s\")" % [Time.get_ticks_msec() - t, _playing("voice"), _subtitle()])
	await _wait(2.5)   # past the city's greeting
	_ok(_playing("voice") == ["ember_chapter2"] and _subtitle().contains("sap and smoke"),
			"and is not cut by the greeting (%s, \"%s\", %.1f s in)" % [_playing("voice"), _subtitle(), sfx._voice.get_playback_position()])
	sfx.voice("")
	g.missions["said"] = 1
	box = MC.open(current_scene)
	_ok(await _heard("ember_chapter2", 3.0), "in the city too")
	g.pending_battle = {"march_id": -1, "camp": "probe", "level": 5, "biome": "steppe", "site_kind": "lair", "name": "Probe",
			"tier": 1, "player": {"Militia": 8}, "hero": true, "enemy": {"Militia": 12}, "champion": "Kael"}
	await _go("res://scenes/game/Battlefield.tscn", 1.5)
	_ok(_playing("voice").is_empty() and _subtitle() == "" and sfx._duck < 0.05, "into a battle: he stops, the music comes back")
	g.pending_battle = {}
	await _go("res://scenes/city/City.tscn", 3.0)
	sfx.voice("")
	# the sound off: read, not heard; it does not come later
	g.missions["said"] = 1
	sfx.set_muted(true)
	box = MC.open(current_scene)
	await _wait(1.5)
	sfx.set_muted(false)
	_ok(_playing("voice").is_empty() and g.missions["said"] == 2, "muted: silent, and it does not come later")
	UiKit.close_modal(box)
	# no recording: nothing to play
	g.missions["id"] = Missions.CHAIN[Missions._first_of(4)]["id"]
	g.domain = "nobody"
	_ok(not SfxBus.has_chapter("nobody", 5), "a line without a recording is known as such")
	g.set_domain("ember")
	_ok(Missions.carry(g.missions)["said"] == 0, "the next Age starts from nothing")
	sfx.voice("")


# ------------------------------------------------------------------------------------------------------ 4 settings

func _settings() -> void:
	print("settings:")
	var m0 := GameSettings.music
	var s0 := GameSettings.sound
	GameSettings.music = 0.0
	GameSettings.sound = 0.0
	GameSettings.save()
	GameSettings.music = 1.0
	GameSettings.sound = 1.0
	GameSettings.load_and_apply(self)
	_ok(GameSettings.music == 0.0 and GameSettings.sound == 0.0, "both sliders at 0 are read back from disk")
	_ok(sfx.BUSES.all(func(b): return AudioServer.is_bus_mute(AudioServer.get_bus_index(b))), "every bus is mute then")
	sfx._set_duck(1.0)
	_ok(sfx.BUSES.all(func(b): return AudioServer.is_bus_mute(AudioServer.get_bus_index(b))), "also while a god speaks")
	sfx._set_duck(0.0)
	GameSettings.music = m0
	GameSettings.sound = s0
	GameSettings.save()
	GameSettings.apply()
	_ok(sfx.BUSES.all(func(b): return not AudioServer.is_bus_mute(AudioServer.get_bus_index(b))), "and back")
