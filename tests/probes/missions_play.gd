extends "res://tests/probes/missions_ui.gd"
## Plays the mission chain by hand (not shipped, QA 22 Dec 2026): for every mission a real tap on Missions, a real tap
## on Go, then real taps on the button that does the thing (Upgrade, Attack, Gather, Train, a research, an Aspect, a
## body, Star up, Forge, a champion to recruit, a tiding's answer, Claim of a Rite or a saga step, Cast and its target),
## the battle, the march home, then Missions again and Claim. So a goal with no way to it in the interface, a Go that
## leads nowhere and a claim that pays wrongly show. Only what takes days is handed over: resources, Faith, Sigils,
## troops, champion XP, a build's time, the days. The battle is won by the probe, not fought.
## The app is closed at bad moments all along (a done mission not claimed, the battle just won, right after the claim).
## At the end the Age ends on the world map with the last mission not claimed: its reward must not be lost; then the next
## Age's first missions.
## GODS=ember,umbra SAVE=<file of tests/fixtures/saves> FROM=<mission id> TO=<mission id> AGE2=<missions of the next Age, 9> SEASON=3 (starts in the Age of Storms) BIG=1 LOW=1
## godot --headless --path . --resolution 1600x900 --fixed-fps 30 -s tests/probes/missions_play.gd   (6-10 min a god)
var stuck := []
var log_f := 0


func _run() -> void:
	await _wait(2)
	game = root.get_node("Game")
	MC = load("res://scripts/ui/mission_card.gd")
	GameSettings.big_text = OS.get_environment("BIG") != ""
	if OS.get_environment("LOW") != "":
		GameSettings.quality = "low"
	GameSettings.apply()
	var gods := OS.get_environment("GODS")
	for dm in (gods if gods != "" else "ember,umbra").split(","):
		await _god(dm)
	print("MISSIONS_PLAY %s (%d checks, %d failed) stuck: %s" % ["PASS" if fails == 0 else "FAIL", checks, fails, stuck])
	quit(1 if fails > 0 else 0)


func _god(dm: String) -> void:
	if DisplayServer.get_name() == "headless":   # no window: a phone's shape by hand (it stood at a square 1920x1920)
		root.size = Vector2i(2400, 1080) if OS.get_environment("WIDE") != "" else Vector2i(1600, 900)
	seed(11)
	game._reset()
	game.new_game()
	if OS.get_environment("SEASON") != "":
		game.season = int(OS.get_environment("SEASON"))
		game.age = Season.age_for(game.season)
	game.set_domain(dm)
	game.champion = Tutorial.first_champion(dm)
	game.champs = {game.champion: Champions.new_entry()}
	game.tut = -1
	game.buildings["farm"] = 1
	game.buildings["barracks"] = 1
	for t in ["Militia", "Slinger"]:
		if game.army.has(t):
			game.army[t] = 10
	var old := OS.get_environment("SAVE")   # an old save goes on from the chapter it gets
	if old != "":
		var d: Dictionary = bytes_to_var(FileAccess.get_file_as_bytes("res://tests/fixtures/saves/" + old))
		d["time"] = Time.get_unix_time_from_system() - 30.0
		var f := FileAccess.open("user://save.dat", FileAccess.WRITE)
		f.store_buffer(var_to_bytes(d))
		f.close()
		_ok(game.load_game(), "%s loads: day %d, Sanctum %d, mission %s" % [old, game.day, game.level("sanctum"), Missions.current(game)["title"]])
	var from := OS.get_environment("FROM")
	if from != "":
		_jump(from)
	change_scene_to_file("res://scenes/world/WorldMap.tscn")
	await _wait(50)
	var i0 := int(Missions.current(game)["index"])
	print("== %s from mission %d" % [dm, i0])
	var to := OS.get_environment("TO")
	while true:
		var cur := Missions.current(game)
		if cur["id"] == "" or cur["id"] == "g_end":
			break
		if not await _mission(cur["id"]):
			stuck.append("%s %s" % [dm, cur["id"]])
			game.missions["ok"] = true   # go on with the rest
			if not game.missions["on"]:
				game.missions["on"] = true
			Missions.claim(game)
		if cur["id"] == to:
			return
	await _age_end(dm)


## A realm grown enough to stand at mission `id`.
func _jump(id: String) -> void:
	var i := Missions._index(id)
	for k in i:
		var d: Dictionary = Missions.CHAIN[k]
		game.day = maxi(game.day, int(d.get("req", {}).get("day", 0)))
		match d["k"]:
			"lv":
				game.buildings[d["b"]] = maxi(game.level(d["b"]), int(d["n"]))
			"stage":
				game.faith_total = maxi(game.faith_total, UnitDefs.STAGE_FAITH[int(d["n"])])
			"aspect":
				game.pick_aspect(int(d["n"]), 0)
			"body":
				game.set_god_body(UnitDefs.DOMAINS[game.domain]["bodies"][0])
			"hold":
				game.site_state("pass1_0" if d["site"] == "pass1" else "pass2_0" if d["site"] == "pass2" else "shrine0")["held"] = true
	game.clock = (game.day - 1) * 86400.0
	game.missions["id"] = id


## Plenty of everything a player would have earned by now.
func _supply() -> void:
	for r in game.resources:
		game.resources[r] = maxi(int(game.resources[r]), 400000)
	game.sigils = maxi(game.sigils, 120)
	game.relics = maxi(game.relics, 200)
	var best := ""
	for t in game.TROOPS:
		if game.unlocked(t) and t != "Ram":
			best = t
	if best != "" and game.army_size() < (120 if String(game.missions["id"]) == "k_gather" else 20):
		game.army[best] += 30 if game.missions["id"] != "k_gather" else 120
	if not game.hero_home and game.marches.is_empty():
		game.hero_recover = 0.5


func _busy() -> bool:   # the scene is leaving for a battle, or a battle is on
	return current_scene == null or current_scene.name == "Battlefield" or not game.pending_battle.is_empty()


## Realm time passes (at most `secs`), until `until` says so. Battles that come up are played.
func _ff(secs: int, until: Callable) -> bool:
	var done := 0
	while done < secs:
		if until.call():
			return true
		if _busy():
			await _battle()
			continue
		var fast := 60
		for m in game.marches:
			fast = 10
		for i in fast:
			game._process(1.0)
			done += 1
			if not game.pending_battle.is_empty() or (current_scene and current_scene.get("_leaving") == true):
				break
		await _wait(1)
		if current_scene and current_scene.get("_leaving") == true and current_scene.name == "WorldMap":
			await _wait(50)
	return until.call()


## A battle that came up: the enemy falls, "Return to map" is tapped.
func _battle(close_app := false) -> void:
	for i in 120:
		if current_scene != null and current_scene.name == "Battlefield":
			break
		await _wait(1)
	if current_scene == null or current_scene.name != "Battlefield":
		game.pending_battle = {} if current_scene != null and current_scene.name != "Battlefield" and game.pending_battle.is_empty() else game.pending_battle
		return
	await _wait(10)
	if not current_scene.over:
		current_scene._end(true)
	await _wait(6)
	if close_app:
		await _close_app("a won battle")
		return
	await _tap_button(current_scene._return_btn)
	for i in 90:
		await _wait(1)
		if current_scene != null and current_scene.name == "WorldMap":
			break
	await _wait(20)


## The phone closes the app; the player opens it again (Continue): the mission is what it was.
func _close_app(when: String) -> void:
	var was: Dictionary = game.missions.duplicate(true)
	var done: bool = Missions.current(game)["done"]
	var ichor: int = game.ichor
	game._notification(MainLoop.NOTIFICATION_APPLICATION_PAUSED)
	if not game.load_game():
		_ok(false, "the save loads after closing at %s" % when)
		return
	var now: Dictionary = game.missions
	var same: bool = now["id"] == was["id"] and int(now["n"]) >= int(was["n"]) and int(now["claimed"]) == int(was["claimed"]) \
			and Missions.current(game)["done"] == done and game.ichor == ichor
	if not same:
		_ok(false, "closed at %s: %s -> %s" % [when, was, now])
	closes += 1
	change_scene_to_file("res://scenes/world/WorldMap.tscn")
	await _wait(50)


var closes := 0


func _in_view(c: Control) -> bool:
	return root.get_visible_rect().grow(1.0).has_point(c.get_global_rect().get_center())


## Taps the first enabled button under `at` whose English words begin with one of `words` (scrolled into view first).
func _press(words: Array, at: Node = null) -> bool:
	if at == null:
		at = current_scene
	var b := _find(at, func(n):
		if not n is BaseButton or n.is_queued_for_deletion() or n.disabled or not "text" in n:
			return false
		for w in words:
			if Lang.en(n.text).begins_with(w):
				return true
		return false) as Control
	if b == null:
		return false
	var p := b.get_parent()
	while p != null:
		if p is ScrollContainer:
			(p as ScrollContainer).ensure_control_visible(b)
			await _wait(3)
		p = p.get_parent()
	if not _in_view(b):
		_ok(false, "the button %s is off the screen at %s" % [Lang.en(b.text), b.get_global_rect()])
	await _tap_button(b)
	await _wait(3)
	return true


func _texts(at: Node, out: Array) -> Array:
	if at is CanvasItem and not (at as CanvasItem).visible:
		return out
	if (at is Label or at is BaseButton) and "text" in at and at.text != "":
		out.append(at.text.left(60) + (" (off)" if at is BaseButton and at.disabled else ""))
	for c in at.get_children():
		_texts(c, out)
	return out


func _panel_text() -> String:
	return str(_texts(current_scene._panel, [])) if current_scene and current_scene.get("_panel") and current_scene._panel.visible else "(no panel)"


## Cards in the way are read and closed with their own button.
func _read_cards() -> void:
	for i in 6:
		var mp = current_scene.get("_modal_parent") if current_scene else null
		if not mp is Control or (mp as Control).get_child_count() == 0:
			var hud = current_scene.get("_hud") if current_scene else null
			mp = null
			if hud == null:
				return
		if mp == null:
			return
		if not await _press(["Onward", "Continue", "Thank you", "Welcome", "Close", "Not now", "No, thanks"], mp):
			for c in mp.get_children():
				print("  (no way to close a card: %s)" % str(_texts(c, [])).left(200))
				c.queue_free()
		await _wait(3)


func _mission(id: String) -> bool:
	var t0 := Time.get_ticks_msec()
	var day0: float = game.clock
	var claimed := int(game.missions["claimed"])
	var why := ""
	for round_ in 60:
		if _busy():
			await _battle()
		await _read_cards()
		_supply()
		var cur := Missions.current(game)
		if cur["id"] != id:
			_ok(false, "%s became %s by itself" % [id, cur["id"]])
			return true
		if cur["waiting"] != "":
			await _open_card()
			_ok(_main_text() == "Close", "%s waits (%s): the card only closes" % [id, cur["waiting"]])
			await _press(["Close"], _card())
			var to := int(Missions._def(game)["req"]["day"])
			game.clock += (to - game.day) * 86400.0
			game.day = to
			await _ff(120, func(): return game.missions["on"])
			continue
		if cur["done"]:
			if randf() < 0.3:
				await _close_app("a done mission, not claimed")
				await _read_cards()
			if not await _open_card():
				await _read_cards()
				continue
			if _main_text() != "Claim":
				_ok(false, "%s is done but the card says %s" % [id, _main_text()])
				return false
			var ichor: int = game.ichor
			var pay := int(cur["reward"].get("ichor", 0))
			var b := _card_part("Main") as Button
			await _touch(b.get_global_rect().get_center())   # and at once again, as an impatient thumb does
			await _touch(b.get_global_rect().get_center() if is_instance_valid(b) else Vector2(800, 700))
			await _wait(3)
			var paid: int = int(game.ichor) - ichor
			var steps := int(game.missions["claimed"]) - claimed
			if steps == 0 and round_ < 5:   # a defence report or a story card came over it just then: read it, tap again
				await _read_cards()
				continue
			_ok(steps >= 1 and (paid == pay or steps > 1), "%-14s claimed (%d Ichor) after %.1f h, %.0f s%s" % [id, paid,
					(game.clock - day0) / 3600.0, (Time.get_ticks_msec() - t0) / 1000.0, why])
			if randf() < 0.2:
				await _close_app("the claim")
			else:
				current_scene.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
				await _wait(3)
			return steps >= 1
		if current_scene.has_method("_close_panel"):
			current_scene._close_panel()
		if not await _open_card():
			why = " (the card did not open once)"
			continue
		await _tap_button(_card_part("Main"))
		await _wait(8)
		if cur["go"]["to"] != "city" and current_scene.name != "WorldMap" or cur["go"]["to"] == "city" and current_scene.name != "City":
			await _wait(45)
		var r: String = await _do(cur)
		if r != "" and round_ in [3, 20, 59]:
			print("  %s round %d: %s | %s" % [id, round_, r, _panel_text().left(500)])
	_ok(false, "%s cannot be done by hand: %d / %d" % [id, Missions.current(game)["have"], Missions.current(game)["need"]])
	return false


## Does what the mission asks where Go led. Returns what stood in the way ("" = something was done).
func _do(cur: Dictionary) -> String:
	var d := Missions._def(game)
	var sc = current_scene
	match d["k"]:
		"lv":
			if not game.in_queue(d["b"]):
				if not await _press(["Upgrade", "Build"], sc._panel):
					var block: String = Lang.en(game.build_block(d["b"]))
					if block == "All builders busy":
						for j in game.build_queue:
							j["left"] = 1.0
						await _ff(5, func(): return false)
					elif block == "Raise the Sanctum first":
						sc.mission_go({"to": "city", "building": "sanctum"})
						await _wait(5)
						await _press(["Upgrade"], sc._panel)
						note_need[d["id"]] = true
					elif block.begins_with("Next stage first"):
						game.add({"faith": UnitDefs.STAGE_FAITH[mini(4, game.stage() + 1)]})
					return block
			for j in game.build_queue:
				j["left"] = 1.0
			await _ff(6, func(): return game.build_queue.is_empty())
		"stage":
			game.add({"faith": maxi(0, UnitDefs.STAGE_FAITH[int(d["n"])] - game.faith_total)})
			await _ff(3, func(): return false)
			if game.stage() < int(d["n"]):
				return "stage %d, Sanctum %d" % [game.stage(), game.level("sanctum")]
		"aspect":
			var a: Dictionary = Divine.aspect(game.domain, int(d["n"]), randi() % 2)
			if not await _press([a["name"] + ":"], sc._panel):
				return "no Aspect to tap"
		"body":
			if not await _press(["Awakened: " + UnitDefs.GODS[UnitDefs.DOMAINS[game.domain]["bodies"][randi() % 2]]["name"]], sc._panel):
				return "no body to tap"
		"champ":
			game.add_champion_xp(game.champion, 400)
		"stars":
			if not await _press(["Train champion"], sc._panel) or not await _press(["Star up"], sc._panel):
				return "no Star up"
		"gear":
			var had := Missions._have(game, d)
			if not await _press(["Train champion"], sc._panel) or not await _press(["Forge:"], sc._panel):
				return "no Forge"
			if Missions._have(game, d) == had:   # a tier above 1 needs a higher Forge (the toast says so)
				forge_said = _toast_en()
				game.buildings["forge"] = 15
		"champs":
			var name := ""
			for c in UnitDefs.CHAMPION_ORDER:
				if not game.champs.has(c):
					name = c
					break
			if not await _press([name + "\n"], sc._panel):
				return "no champion to recruit"
		"rank":
			if not await _press(["Rank 2:"], sc._panel):
				return "no rank to buy"
		"saga":
			var ch := Saga._chain(game)
			if not ch.is_empty():
				var step: Dictionary = Saga.chain_def(game)["steps"][int(ch["step"])]
				ch["n"] = int(step["n"])
				if step.has("st"):
					game.saga["chain"][Saga.chain_key(game)]["step"] = int(ch["step"]) + 1   # (a stage or level: other missions)
					return ""
				sc._rites_panel()
				await _wait(3)
			if not await _press(["Claim"], _only_claim(sc._panel)):
				return "no Claim on the saga tab"
		"vow":
			game.note(Missions._vow(game)["ev"], maxi(1, Missions._goal(game, d) / 3))
		"hold", "gates":
			return await _attack()
		"ev":
			match d["ev"]:
				"collect":
					await _ff(120, func(): return game.ready_output("farm") > 0)
					sc._open("farm")
					await _wait(3)
					if not await _press(["Collect"], sc._panel):
						return "no Collect"
				"train":
					if not await _press(["Train"], sc._panel):
						return "no Train in the city's card"
					await _wait(50)
					if not await _press(["Train 10", "Train 5", "Train"], current_scene._panel):
						return "no Train on the map"
				"research":
					if not game.research_job.is_empty():
						game.research_job["left"] = 1.0
						await _ff(4, func(): return game.research_job.is_empty())
						sc._open("academy")
						await _wait(3)
					var names := []
					for r in Buildings.RESEARCH_ORDER:
						names.append(Buildings.RESEARCH[r]["name"] + " ")
					if not await _press(names, sc._panel):
						return "no research to tap"
				"heal":
					if game.wounded.is_empty():
						game.wounded = {"Militia": mini(20, game.hospital_room())}
					await _ff(3600, func(): return game.wounded.is_empty())
				"tiding":
					var row := _find(sc._panel, func(n): return n is Button and "·" in n.text and Lang.en(n.text).begins_with("Day ")) as Button
					if row == null or game.mail.filter(sc.mail_waits).is_empty():
						await _ff(86400, func(): return not game.mail.filter(current_scene.mail_waits if current_scene.name == "WorldMap" else func(_m): return false).is_empty())
						return "no tiding in Mail"
					await _tap_button(row)
					await _wait(3)
					var m: Array = game.mail.filter(sc.mail_waits)
					var words := []
					for o in Tidings.buttons(game, m[0]) if not m.is_empty() else []:
						words.append(Lang.en(o[0]))
					if m[0].get("kind", "") == "truce":
						words = ["Refuse"]
					if not await _press(words, sc._panel):
						return "no answer to tap: %s" % str(words)
				"power":
					game.power_ready.clear()
					if not await _press(["Cast"], sc._panel):
						return "no Cast"
					if sc._targeting != "":
						var want: String = Divine.POWERS[sc._targeting]["target"]
						var s := {}
						for q in sc.gen.sites:
							if (q["kind"] == "lair" if want == "hollow" else q["kind"] == "node") and game.site_state(q["id"])["alive"]:
								if s.is_empty() or q["pos"].distance_to(sc.gen.site("home")["pos"]) < s["pos"].distance_to(sc.gen.site("home")["pos"]):
									s = q
						await _tap_site(s)
				"rite":
					for r in game.rites_today():
						r["n"] = int(r["goal"])
					sc._rites_panel()
					await _wait(3)
					if not await _press(["Claim"], _only_claim(sc._panel)):
						await _ff(86400, func(): return not game.rites_today().all(func(r): return r["claimed"]))
						return "all Rites of the day claimed"
				"gather":
					if not await _press(["Gather"], sc._panel):
						return "no Gather"
					var had := int(game.missions["n"])
					await _ff(20000, func(): return game.marches.is_empty())
					if OS.get_environment("TALK") != "":
						print("  gathered %d at %s, marches %s" % [int(game.missions["n"]) - had, MC.went.get("at", ""), game.marches.size()])
				_:
					return await _attack()
	return ""


var note_need := {}


## The panel, but its "Claimed" buttons do not count as "Claim".
func _only_claim(panel: Node) -> Node:
	var b := _find(panel, func(n): return n is Button and not n.disabled and Lang.en(n.text) == "Claim")
	return b if b else Node.new()


## A tap on a place of the map itself (the camera brought there first, as a player pans).
func _tap_site(s: Dictionary) -> void:
	var sc = current_scene
	sc.cam.look_at_point(Vector3(s["pos"].x, 0, s["pos"].y))
	await _wait(3)
	var p: Vector2 = sc.cam.unproject_position(Vector3(s["pos"].x, sc.gen.height_at(s["pos"].x, s["pos"].y) + 1.5, s["pos"].y))
	await _touch(p)
	await _wait(3)


## Attack from the open panel; the march, the battle, the way home.
func _attack() -> String:
	var sc = current_scene
	if sc.name != "WorldMap" or not sc._panel.visible:
		await _ff(3 * 3600, func(): return false)
		return "none on the map: %s" % _toast_en()
	if not await _press(["Attack"], sc._panel):
		var said := _panel_text().left(400)
		await _ff(1800, func(): return false)
		return "no Attack: " + said
	if game.marches.is_empty():
		var said := _toast_en()
		game.champion_home = true
		if said.begins_with("The way is shut"):   # Heartlands or shrines without a Pass: the player takes one
			shut[String(Missions.current(game)["id"])] = true
			var tier := "pass1_1" if game.sites.keys().filter(func(k): return String(k).begins_with("pass1") and game.held(k)).is_empty() else "pass2_1"
			game.site_state(tier)["held"] = true
			sc.gen.set_pass_open(tier, true)
			print("  shut: held %s; now %s; to the site %d points, home to outer pass %d, to inner pass %d" % [game.sites.keys().filter(func(k): return String(k).begins_with("pass") and game.held(k)), tier,
					sc._route_from_home(sc.gen.approach(sc.gen.site(String(MC.went.get("at", "gate0"))))).size(), sc._route_from_home(sc.gen.approach(sc.gen.site("pass1_1"))).size(), sc._route_from_home(sc.gen.approach(sc.gen.site("pass2_1"))).size()])
		return "the march did not go: " + said
	await _ff(30000, func(): return _busy())
	if _busy():
		await _battle(randf() < 0.15)
	await _ff(30000, func(): return game.marches.is_empty())
	return ""


var shut := {}
var forge_said := ""


func _age_end(dm: String) -> void:
	print("  %s: closed the app %d times; Go led to a place behind a shut Pass: %s; needed the Sanctum first: %s" % [dm, closes, shut.keys(), note_need.keys()])
	_ok(Missions.current(game)["id"] == "g_end", "%s: only the Age's end is left" % dm)
	await _read_cards()
	game.missions["banner"] = false
	var ichor: int = game.ichor
	var h8 := int(game.speedups.get("h8", 0))
	game.clock += (55 - game.day) * 86400.0
	game.day = 55
	for i in 4:
		game._process(1.0)
	for i in 20:   # (a lord may be at the gate just then: the defence first)
		await _wait(20)
		if _busy():
			await _battle()
		elif _find(current_scene, func(n): return n is Button and Lang.en(n.text) == "Begin the next Age") != null:
			break
	_ok(not game.season_result.is_empty(), "%s: the Age ended on day 55" % dm)
	print("  results: %s" % str(_texts(root, []).slice(-30)).left(700))
	var season0: int = game.season
	_ok(await _press(["Begin the next Age"], current_scene), "%s: Begin the next Age" % dm)
	await _wait(40)
	_ok(bool(game.missions["banner"]) and int(game.speedups.get("h8", 0)) > h8 and game.ichor > ichor,
			"%s: the last mission's reward is not lost with the Age (banner %s, 8 h speed-ups %d -> %d, Ichor %d -> %d)" % [dm,
			game.missions["banner"], h8, int(game.speedups.get("h8", 0)), ichor, game.ichor])
	_ok(game.season == season0 + 1 and Missions.current(game)["id"] == Missions.CHAIN[0]["id"], "%s: the chain starts again in the next Age" % dm)
	var sc = current_scene
	if sc.name == "Intro":
		sc._select("tide", false)
		await _wait(5)
		await _press(["Plant "], sc)
		await _wait(60)
	for i in 5:   # the defence's report lay over the results
		if game.season == season0:
			await _read_cards()
	var n := int(OS.get_environment("AGE2")) if OS.get_environment("AGE2") != "" else 9
	for i in n:
		var id: String = Missions.current(game)["id"]
		if not await _mission(id):
			stuck.append("next Age " + id)
			break
