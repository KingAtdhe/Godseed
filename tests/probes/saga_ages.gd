extends "res://tests/probes/pacing_sim.gd"
## Three whole Ages in a row (not shipped, QA 18 Dec 2026): the computer player of pacing_sim.gd plays 56 days, the
## Age ends, the next one begins with another god (as "Begin the next Age" does), three times. After each Age: the
## saved Saga and save size, letters that came twice, Saga rewards paid twice, Age events, the Crown, the island
## letter, Codex pages still locked. Prints AGES PASS or AGES FAIL.
## GODS=ember,tide,umbra STEP=20 QUIET=1 godot --headless --path . --fixed-fps 30 -s tests/probes/saga_ages.gd
var f := 0
var fails := 0


func _ok(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += 0 if ok else 1


## The day loop of pacing_sim's _play without the reset: the Age goes on from the state as it is.
func _play_age() -> void:
	var day_secs: float = g.DAY_LENGTH
	stats = STATS.duplicate()
	day0 = STATS.duplicate()
	reached = {}
	gen = WorldGen.island()
	Saga.patch_map(gen.sites, g.age)
	var session_at: Array = []
	for k in sessions:
		session_at.append(8.0 * 3600.0 + k * 15.0 * 3600.0 / maxf(1, sessions - 1))
	for d in days:
		var t := 0.0
		for sa in session_at:
			while t < float(sa):
				_step()
				t += step
			_session()
		while t < day_secs:
			_step()
			t += step
		g._day_t = 0.0
		g.day += 1
		if not g.season_result.is_empty():
			break


var came: Array = []       # every letter of the Age (the mailbox keeps only 40)


func _age_report(n: int, mail0: int) -> void:
	var sg: Dictionary = g.saga
	var new_mail: Array = came.filter(func(m): return int(m["id"]) >= mail0)
	var seen := {}
	var twice := []
	for m in new_mail:
		var key := "%d|%s|%s" % [int(m["day"]), Lang.show(String(m["title"])), Lang.show(String(m["text"]))]
		if seen.has(key) and not twice.has(key.left(80)) and not key.contains("Defence report"):   # two attacks, two reports
			twice.append(key.left(80))
		seen[key] = true
	var titles: Dictionary = {}
	for m in new_mail:
		var t := Lang.en(Lang.show(String(m["title"])))
		titles[t] = int(titles.get(t, 0)) + 1
	var saved := FileAccess.get_file_as_bytes("user://save.dat").size()
	print("AGE %d (%s, %s): saga %d chars, save %d chars, mail kept %d, new letters %d, codex %d, titles %d" % [n, g.age, g.domain,
			var_to_str(sg).length(), saved, g.mail.size(), new_mail.size(), g.codex.size(), g.titles.size()])
	print("  letters by title %s" % [titles])
	print("  stats %s deeds %s chain %s keeper %d boons %s crown %s" % [sg["stats"], sg["deeds"], sg["chain"], sg["keeper_paid"], sg["boons"], sg["crown"]])
	_ok(twice.is_empty(), "Age %d: no letter came twice on one day %s" % [n, twice])
	_ok(sg["boons"].size() == 3, "Age %d: three Age events %s" % [n, sg["boons"]])
	_ok(sg["crown"] != "", "Age %d: the Crown went to %s" % [n, sg["crown"]])
	_ok(int(titles.get("The island has changed", 0)) == (0 if n == 1 else 1), "Age %d: the island letter %d time(s)" % [n, int(titles.get("The island has changed", 0))])
	# 3 truce days, and on day 46 the Drowned Moon offers one instead of war when you hold 2 Gates
	_ok(int(titles.get("A truce offered", 0)) in [3, 4], "Age %d: 3 or 4 truce letters (%d)" % [n, int(titles.get("A truce offered", 0))])
	# what makes this Age its own: its Hollow, its map, its page, its events (19 Dec 2026)
	var kind: String = Saga.AGE_HOLLOW[g.age]["kind"]
	var gar := Saga.age_garrison(g.age, {"Husk": 20})
	_ok(kind == "Husk" or int(gar.get(kind, 0)) > 0, "Age %d (%s): its Hollow %s in a garrison %s" % [n, g.age, kind, gar])
	var changed := 0
	for e in Saga.AGE_MAP[g.age]:
		var id: String = e["swap"][0] if e.has("swap") else e["id"]
		if Saga.map.has(id) and (e.has("collapse") and Saga.collapsed(id) or e.has("to") and Saga.map[id]["kind"] == e["to"] or e.has("swap")):
			changed += 1
	_ok(changed == Saga.AGE_MAP[g.age].size(), "Age %d (%s): %d of %d island changes in place" % [n, g.age, changed, Saga.AGE_MAP[g.age].size()])
	_ok(g.codex.has("age_" + g.age) or not Lore.PAGES.has("age_" + g.age), "Age %d: its Codex page age_%s opened" % [n, g.age])
	var boon_names: Array = Saga.BOONS[g.age].map(func(b): return b["name"])
	_ok(boon_names.all(func(b): return titles.keys().any(func(t): return String(t).ends_with(b))), "Age %d: its three events came %s" % [n, boon_names])
	var tid: Array = new_mail.filter(func(m): return m.get("kind", "") == "tiding")
	var tid_ids := {}
	for m in tid:
		tid_ids[m["tiding"]["id"]] = true
	print("  tidings %d letters, %d kinds, answered %d; alliances' stories %s" % [tid.size(), tid_ids.size(),
			tid.filter(func(m): return int(m["tiding"]["answer"]) >= 0 and int(m["tiding"]["answer"]) < 99).size(),
			sg["rivals"].map(func(r): return r["end"])])
	_ok(tid_ids.size() >= 20, "Age %d: %d kinds of tidings" % [n, tid_ids.size()])
	_ok(sg["rivals"][0]["end"] != "", "Age %d: the Covenant's story ended (%s)" % [n, sg["rivals"][0]["end"]])
	_ok(sg["siege"].is_empty() or g.held(sg["siege"]["site"]), "Age %d: no siege left on a place not held %s" % [n, sg["siege"]])
	for dm in sg["chain"]:
		_ok(int(sg["chain"][dm]["step"]) <= 8 and (not dm.ends_with("_2") or int(sg["chain"].get(dm.trim_suffix("_2"), {}).get("step", 0)) >= 8), "saga %s step %d of 8" % [dm, int(sg["chain"][dm]["step"])])
	var deed_mail := int(titles.get("A Deed done", 0))
	print("  deed letters %d, sim %s" % [deed_mail, stats])
	came.clear()


func _process(_d: float) -> bool:
	f += 1
	if f != 3:
		return false
	g = root.get_node("Game")
	g.battle_ready.connect(_resolve)
	g.raid_coming.connect(func(_r): stats["raids"] += 1)
	g.mail_came.connect(func(m): came.append(m))
	days = Season.LENGTH
	var gods := (OS.get_environment("GODS") if OS.get_environment("GODS") != "" else "ember,tide,umbra").split(",")
	_play(gods[0])
	var sizes := []
	var mail0 := 0
	for n in range(1, gods.size() + 1):
		if n > 1:
			mail0 = g._mail_id
			var ichor0: int = g.ichor
			var deeds0: Array = g.saga["deeds"].duplicate()
			g.new_season()
			_ok(g.saga["deeds"] == deeds0 and g.ichor == ichor0, "Age %d begins: Deeds and Ichor kept" % n)
			g.set_domain(gods[n - 1])
			g.army["EmberSapling"] = 1 if gods[n - 1] == "ember" else 0
			g.playing = false
			_play_age()
		if g.season_result.is_empty():
			Saga.crown(g)
			g._end_season()
		g.save_game()
		_age_report(n, mail0)
		sizes.append(var_to_str(g.saga).length())
	var locked := []
	for id in Lore.PAGES:
		if not g.codex.has(id) and Lore.PAGES[id].get("group", "") in ["Sagas", "The Ages", "The alliances", "The Hollow"]:
			locked.append(id)
	print("codex still locked after %d Ages (saga groups): %s" % [gods.size(), locked])
	_ok(sizes[-1] < sizes[0] * 2 + 2000, "the saved Saga does not grow Age by Age %s" % [sizes])
	print("AGES ", "PASS" if fails == 0 else "FAIL")
	return true
