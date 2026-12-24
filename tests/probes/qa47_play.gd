extends "res://tests/probes/behemoth_probe.gd"
## Test round on rounds 44-46 (not shipped, qa 23 Dec 2026): what the makers' own probes left out.
## ONLY=rules | cards | voice | cross (default: the first three). `voice` needs real time, so run the whole without --fixed-fps:
## godot --headless --path . -s tests/probes/qa47_play.gd        Prints QA47 PASS / FAIL.
var sfx: Node


func _secs(s: float) -> void:
	await create_timer(s).timeout


func _speaks() -> String:
	return sfx._voice.stream.resource_path.get_file().get_basename() if sfx._voice.playing and sfx._voice.stream != null else ""


func _sub_text() -> String:
	return sfx._sub.text if sfx._sub != null and sfx._sub.visible and sfx._sub.modulate.a > 0.5 else ""


func _until(line: String, secs: float) -> bool:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < secs * 1000.0:
		if _speaks() == line:
			return true
		await process_frame
	return false


# ------------------------------------------------------------------------------------------------------ rules

func _qa_rules() -> void:
	# ---- a wanderer (or a caravan) at a place that is cleared or empty meanwhile: the march that comes for it fights
	for ev in ["wander", "caravan"]:
		_realm(30)
		_ok(Saga.spawn_wander(game, false) if ev == "wander" else Saga.spawn_caravan(game, true, false), "%s is out" % ev)
		var at: String = game.saga[ev]["site"]
		var m := _march(at, "lair" if ev == "wander" else "node", 6, ev)
		game.site_state(at)["alive"] = false   # a march sent before it came beat the lair / gatherers took the last of it
		game.site_state(at)["respawn"] = 9999.0
		m["dist"] = m["length"] - 0.1
		game._process(1.0)
		_ok(m["phase"] == "battle", "%s at a place cleared meanwhile: the march fights (%s)" % [ev, m["phase"]])
		game.start_battle(m)
		_ok(game.pending_battle.get("event", "") == ev, "  against it")
		game.finish_battle(true, full, true)
		_ok(game.saga[ev].is_empty() and not game.site_state(at)["alive"], "  and the place stays as it was")
		# left before the march came: back home, the place untouched
		_realm(30)
		if ev == "wander":
			Saga.spawn_wander(game, false)
		else:
			Saga.spawn_caravan(game, true, false)
		at = game.saga[ev]["site"]
		m = _march(at, "lair" if ev == "wander" else "node", 6, ev)
		game.saga[ev] = {}
		m["dist"] = m["length"] - 0.1
		game._process(1.0)
		_ok(m["phase"] == "back", "%s gone when the march comes: it turns back" % ev)

	# ---- lost and fled: it stands as before, nothing counted, nothing paid
	_realm(30)
	game.rites = []
	var r0 := int(game.rites_today()[0]["n"])
	var m2 := _march("behemoth", "behemoth", 12)
	m2["phase"] = "battle"
	game.start_battle(m2)
	game.finish_battle(false, {"Templars": 10}, false)
	_ok(not _down() and int(game.rites[0]["n"]) == r0 and m2["loot"].is_empty() and m2["phase"] == "back", "lost: it stands, no loot, no count")
	_win("behemoth", "behemoth", 12)
	_ok(_down() and int(game.rites[0]["n"]) == r0 + 1, "beaten after that: down, counted once")

	# ---- the phone's clock set back while it is down
	game.save_game()
	var d: Dictionary = game._read_save()
	d["time"] = Time.get_unix_time_from_system() + 5 * DAY
	var w := FileAccess.open("user://save.dat", FileAccess.WRITE)
	w.store_buffer(var_to_bytes(d))
	w.close()
	var left: float = game.site_state("behemoth")["respawn"]
	game._reset()
	game.load_game()
	_ok(_down() and game.day == 30 and absf(game.site_state("behemoth")["respawn"] - left) < 5.0, "clock set back 5 days: still down, %d s left" % game.site_state("behemoth")["respawn"])
	_pass(left + 2.0)
	_ok(not _down() and game.day == 31, "and up when the game's day turns")

	# ---- every save in the fixtures: no lair goal shows more than it asks
	for f in DirAccess.get_files_at("res://tests/fixtures/saves"):
		var raw := FileAccess.get_file_as_bytes("res://tests/fixtures/saves/" + f)
		var s: Dictionary = str_to_var(raw.get_string_from_utf8()) if raw[0] == 0x7B else bytes_to_var(raw)
		s["time"] = Time.get_unix_time_from_system() - 5.0
		var o := FileAccess.open("user://save.dat", FileAccess.WRITE)
		o.store_buffer(var_to_bytes(s))
		o.close()
		_ok(game.load_game(), "%s loads (day %d)" % [f, game.day])
		game.hero_home = true
		game.tut = -1
		var before := _hunts()
		var was_down := _down()
		game.marches.clear()
		game.army["Templars"] = 300
		game.army["Arbalests"] = 200
		if not was_down:
			_win("behemoth", "behemoth", 12)
			var after := _hunts()
			for k in after:
				_ok(after[k][0] <= maxi(after[k][1], before[k][0]) and after[k][0] - before[k][0] in ([1] if before[k][0] < before[k][1] else [0]),
						"  %s: %s -> %s" % [k, before[k], after[k]])
			_ok(_down(), "  its Behemoth falls once")


## Every goal that asks for lairs: [have, need].
func _hunts() -> Dictionary:
	var out_h := {}
	for r in game.rites_today():
		if r["id"] == "hunt":
			out_h["Rite"] = [int(r["n"]), int(r["goal"])]
	for q in game.saga["orders"]:
		if q["id"] == "hunt":
			out_h["Order"] = [int(q["n"]), int(q["goal"])]
	for q in game.saga["weekly"]:
		if q["id"] == "hunt":
			out_h["Labour"] = [int(q["n"]), int(q["goal"])]
	return out_h


# ------------------------------------------------------------------------------------------------------ cards

func _qa_cards() -> void:
	# ---- midnight with the mission card open
	_realm(30, 67640.0)
	var s: Dictionary = await _map(true)
	_win("behemoth", "behemoth", 12)
	game.marches.clear()
	_set_mission("d_behemoth")
	await _open_card()
	_ok("slain" in _texts(_card()), "the card says it is slain")
	game._day_t = DAY - 0.05
	await _secs(1.6)
	_ok(game.day == 31 and not _down() and _card() != null and not "slain" in _texts(_card()), "midnight with the card open: its text turns with the day")
	# the mission is done under the open card (a march's battle elsewhere, builders, training)
	game.missions["n"] = 1
	Missions.tick(game)
	await _secs(1.6)
	_ok(_main_text() == "Claim", "done under the open card: the button is Claim (%s)" % _main_text())
	UiKit.close_modal(_card())
	await _wait(10)
	# a mission that waits for a day, the day comes
	for d in Missions.CHAIN:
		if int(d.get("req", {}).get("day", 0)) > 31:
			_set_mission(d["id"])
			game.day = int(d["req"]["day"]) - 1
			await _open_card()
			_ok(_main_text() == "Close", "%s waits for day %d" % [d["id"], d["req"]["day"]])
			game._day_t = DAY - 0.05
			await _secs(2.4)
			_ok(_main_text() != "Close", "the day comes under the open card: it starts (%s)" % _main_text())
			break
	if _card() != null:
		UiKit.close_modal(_card())
	await _wait(10)

	# ---- the panel of a wanderer that is beaten, or goes, while it is open
	_realm(30)
	s = await _map(true)
	Saga.spawn_wander(game, false)
	var at: String = game.saga["wander"]["site"]
	current_scene._open_site(current_scene.gen.site(at))
	await _wait(3)
	_ok("wandering" in Lang.en(_texts(current_scene._panel_box)), "the wanderer's panel")
	var mine := {}   # what the player has picked: 2 of each kind at home, without the god
	for t in current_scene._send_counts:
		current_scene._send_counts[t] = mini(2, int(game.army[t]))
		mine[t] = current_scene._send_counts[t]
	current_scene._send_hero = false
	game.saga["wander"] = {}
	await _secs(1.4)
	_ok(not "wandering" in Lang.en(_texts(current_scene._panel_box)), "it goes: the open panel does not offer it any more")
	_ok(mine.values().max() == 2 and current_scene._send_counts == mine and not current_scene._send_hero, "  and the troops picked stay picked: %s" % [current_scene._send_counts])
	current_scene._open_site(current_scene.gen.site(at))
	await _wait(3)
	_ok(current_scene._send_counts != mine, "  a panel opened by hand fills the march again")

	# ---- Go to a Behemoth in every state
	for state in ["up", "down", "wander", "both"]:
		_realm(30)
		s = await _map(true)
		if state in ["down", "wander"]:
			_win("behemoth", "behemoth", 12)
			game.marches.clear()
		if state in ["wander", "both"]:
			Saga.spawn_wander(game, false)
		_set_mission("d_behemoth")
		await _open_card()
		await _tap_button(_card_part("Main") as Control)
		await _wait(12)
		var p: String = current_scene._panel_site
		var want: Array = ["behemoth"] if state in ["up", "down"] else ([game.saga["wander"]["site"]] if state == "wander" else ["behemoth", game.saga["wander"]["site"]])
		_ok(p in want, "Go with it %s: %s" % [state, p])
		var atk := _find(current_scene._panel_box, func(n): return n is Button and Lang.en(n.text) == "Attack")
		_ok((atk != null) == (state != "down"), "  Attack %s" % ("offered" if atk else "not offered"))


# ------------------------------------------------------------------------------------------------------ voice

func _qa_voice() -> void:
	_realm(3)
	game.rites = []
	game.missions = Missions.fresh()
	change_scene_to_file("res://scenes/world/WorldMap.tscn")
	await _secs(3.0)
	sfx.voice("")
	await _secs(1.2)

	# ---- a line that begins while the one before still fades: its subtitle stays
	sfx.voice("ember_idle1")
	await _secs(0.5)
	sfx.voice("ember_idle2")
	await _secs(1.6)
	_ok(_speaks() == "ember_idle2" and _sub_text() != "", "a line right after another keeps its subtitle ('%s')" % _sub_text())
	sfx.voice("")
	await _secs(1.2)

	# ---- quick claims over two chapters: only the last one's line, none over another
	for g2 in ["ember", "tide", "verdant", "umbra", "aurum"]:
		game.set_domain(g2)
		game.missions = Missions.fresh()
		game.missions["said"] = 1
		game.missions["id"] = Missions.CHAIN[Missions._first_of(1) - 1]["id"]
		game.missions["on"] = true
		game.missions["ok"] = true
		var box = MC.open(current_scene)
		await _wait(4)
		MC._claim(current_scene, box)
		await _wait(10)
		game.missions["id"] = Missions.CHAIN[Missions._first_of(2) - 1]["id"]
		game.missions["on"] = true
		game.missions["ok"] = true
		MC._claim(current_scene, box)
		_ok(await _until(g2 + "_chapter3", 9.0) and int(game.missions["said"]) == 3, "%s: two chapters claimed at once: chapter 3 speaks (%s)" % [g2, _speaks()])
		_ok(Lore.chapter_line(g2, 3) in _texts(box), "  its own words on the card")
		sfx.voice("")
		UiKit.close_modal(box)
		await _secs(0.3)

	# ---- a chapter without a recording: silent, no horn, nothing left over from the chapter before it
	for q in [["ember", 9], ["tide", 9], ["verdant", 8], ["umbra", 9], ["aurum", 9]]:
		game.set_domain(q[0])
		game.missions["said"] = int(q[1]) - 1
		game.missions["id"] = Missions.CHAIN[Missions._first_of(int(q[1])) - 1]["id"]
		game.missions["on"] = true
		game.missions["ok"] = true
		var b2 = MC.open(current_scene)
		await _wait(4)
		MC._claim(current_scene, b2)
		await _wait(6)
		await _secs(3.0)
		_ok(_speaks() == "" and sfx._ch_next.is_empty(), "%s: chapter %d has no recording: silent (%s)" % [q[0], int(q[1]) + 1, _speaks()])
		_ok(b2.find_child("LineRow", true, false).get_child_count() == 1 and Lore.chapter_line(q[0], int(q[1]) + 1) in _texts(b2), "  its words without a horn")
		sfx.voice("")
		UiKit.close_modal(b2)
		await _secs(0.3)

	# ---- map -> city, the city slow to open (a phone): the line is not lost
	for slow in [0, 3000, 12000]:
		game.set_domain("ember")
		game.missions = Missions.fresh()
		game.missions["said"] = 1
		game.missions["id"] = Missions.CHAIN[Missions._first_of(1)]["id"]
		game.missions["on"] = true
		change_scene_to_file("res://scenes/world/WorldMap.tscn")
		await _secs(2.5)
		sfx.voice("")
		var b3 = MC.open(current_scene)
		_ok(await _until("ember_chapter2", 4.0), "chapter 2 on the map")
		var pos: float = sfx._voice.get_playback_position()
		UiKit.close_modal(b3)
		var t := Time.get_ticks_msec()
		change_scene_to_file("res://scenes/city/City.tscn")
		OS.delay_msec(slow)
		await process_frame
		await process_frame
		await _secs(0.15)
		var took := (Time.get_ticks_msec() - t) / 1000.0
		var len: float = Sfx_len("ember_chapter2")
		print("info  city open after %.1f s, the line is %.1f s long, was at %.1f: speaks '%s'" % [took, len, pos, _speaks()])
		_ok(_speaks() == "ember_chapter2" or pos + took > len - 0.5, "over to the city (%.1f s): he goes on, or had finished" % took)
	# waiting, not begun: it is spoken in the city
	game.missions["said"] = 1
	change_scene_to_file("res://scenes/world/WorldMap.tscn")
	await _secs(2.5)
	sfx.voice("")
	var b4 = MC.open(current_scene)
	await _wait(2)
	UiKit.close_modal(b4)
	change_scene_to_file("res://scenes/city/City.tscn")
	OS.delay_msec(4000)
	_ok(await _until("ember_chapter2", 6.0), "left for the city before he began: he speaks there")

	# ---- the next Age, with another god, while a line waits or sounds: the old god does not speak
	sfx.voice("")
	await _secs(0.3)
	game.missions["said"] = 1
	var b5 = MC.open(current_scene)
	await _wait(2)
	UiKit.close_modal(b5)
	game.new_season()
	change_scene_to_file("res://scenes/ui/Intro.tscn")   # where the next Age's god is chosen
	await _secs(1.5)
	game.set_domain("tide")
	game.tut = -1
	change_scene_to_file("res://scenes/city/City.tscn")
	await _secs(2.5)
	_ok(_speaks() != "ember_chapter2" and int(game.missions["said"]) == 0, "a new Age under another god: the old one's line is dropped (%s)" % _speaks())
	sfx.voice("")

	# ---- the app in the background while he speaks and while a line waits
	game.set_domain("ember")
	game.missions["id"] = Missions.CHAIN[Missions._first_of(1)]["id"]
	game.missions["on"] = true
	game.missions["said"] = 1
	var b6 = MC.open(current_scene)
	await _until("ember_chapter2", 4.0)
	await _secs(1.0)
	sfx._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var p0: float = sfx._voice.get_playback_position()
	await _secs(2.0)
	sfx._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await _secs(0.3)
	_ok(_speaks() == "ember_chapter2" and sfx._voice.get_playback_position() < p0 + 1.2, "back from the background: he goes on where he was (%.1f, %.1f)" % [p0, sfx._voice.get_playback_position()])
	sfx.voice("")
	UiKit.close_modal(b6)
	# chimes: three in one moment, all heard; into the background and back: none stuck
	var t0 := Time.get_ticks_msec()
	await _secs(1.0)
	t0 = Time.get_ticks_msec()
	for n in ["mail", "stage_up", "capture"]:
		sfx.play(n)
	await _secs(1.6)
	var heard: Array = sfx.starts.filter(func(e): return e[0] >= t0).map(func(e): return e[1])
	_ok(heard == ["mail", "stage_up", "capture"] and sfx._waiting.is_empty(), "three chimes in one moment, one after another: %s" % [heard])
	await _secs(0.6)
	t0 = Time.get_ticks_msec()
	for n in ["mail", "stage_up", "capture"]:
		sfx.play(n)
	sfx._notification(Node.NOTIFICATION_APPLICATION_PAUSED)   # a phone runs nothing between these two
	sfx._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await _secs(1.6)
	heard = sfx.starts.filter(func(e): return e[0] >= t0).map(func(e): return e[1])
	_ok(heard == ["mail"] and sfx._waiting.is_empty(), "back from the background: no chime from before it: %s" % [heard])
	paused = true
	t0 = Time.get_ticks_msec()
	for n in ["research", "deed"]:
		sfx.play(n)
	await create_timer(1.2, true).timeout
	paused = false
	heard = sfx.starts.filter(func(e): return e[0] >= t0).map(func(e): return e[1])
	_ok(heard == ["research", "deed"], "with the game paused too: %s" % [heard])


## The way from the map to the city N times (CROSS=20), left at any moment of the line: who sounds, frame by frame.
func _cross() -> void:
	var len: float = Sfx_len("ember_chapter2")
	for i in int(OS.get_environment("CROSS")):
		_realm(3)
		game.missions = Missions.fresh()
		game.missions["said"] = 1
		game.missions["id"] = Missions.CHAIN[Missions._first_of(1)]["id"]
		game.missions["on"] = true
		change_scene_to_file("res://scenes/world/WorldMap.tscn")
		await _secs(2.0)
		sfx.voice("")
		var box = MC.open(current_scene)
		await _secs(randf() * 2.5)
		var began := _speaks() != ""
		var pos: float = sfx._voice.get_playback_position() if began else 0.0
		UiKit.close_modal(box)
		if i % 2 == 0:
			await _wait(1)
		change_scene_to_file("res://scenes/city/City.tscn")
		var t := Time.get_ticks_msec()
		var heard := 0.0
		var log := []
		var last := "?"
		while Time.get_ticks_msec() - t < 9500:
			await process_frame
			var now := _speaks()
			if now != last:
				log.append("%.1f %s" % [(Time.get_ticks_msec() - t) / 1000.0, now])
				last = now
			if now == "ember_chapter2":
				heard = maxf(heard, sfx._voice.get_playback_position())
		_ok(heard > len - 0.7, "crossing %d, left at %.1f s (%s): %.1f of %.1f s heard  %s" % [i, pos, "speaking" if began else "waiting", heard, len, log])


func Sfx_len(n: String) -> float:
	return sfx._stream(sfx.VOICE_DIR, n).get_length()


func _run() -> void:
	await _wait(2)
	game = root.get_node("Game")
	sfx = root.get_node("Sfx")
	MC = load("res://scripts/ui/mission_card.gd")
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(1600, 900)
	GameSettings.big_text = false
	GameSettings.apply()
	tag = "_%dx%d" % [root.size.x, root.size.y]
	var only := OS.get_environment("ONLY")
	if only in ["", "rules"]:
		_qa_rules()
	if only in ["", "cards"]:
		await _qa_cards()
	if only in ["", "voice"]:
		await _qa_voice()
	if only == "cross":
		await _cross()
	print("QA47 %s (%d checks, %d failed)" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit()
