extends SceneTree
## Daily Rites logic (not shipped): the day's five are stable for a day and change the next, events count, claims
## pay once, the Rite of the Day needs all five, and the first-day timer caps hold.
## godot --headless --path . -s tests/probes/rites_probe.gd
var fails := PackedStringArray()


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		fails.append(what)


func _process(_d: float) -> bool:
	var g: Node = root.get_node("Game")
	g._reset()
	var a: Array = g.rites_today().duplicate(true)
	_check(a.size() == Rites.PER_DAY, "five rites")
	_check(a[0]["id"] == "hunt", "hunting is always one")
	_check(var_to_str(g.rites_today()) == var_to_str(a), "same rites while the day lasts")
	print("  day 1: ", a.map(func(r): return Rites.text(r)))
	var before: int = g.resources["faith"]
	for k in 3:
		g.note("hunt")
	_check(int(g.rites_today()[0]["n"]) == 3, "hunts counted")
	_check(g.rites_ready() >= 1, "one ready to claim")
	var got: Dictionary = g.claim_rite(0)
	_check(int(got.get("faith", 0)) > 0 and int(g.resources["faith"]) > before, "claim pays Faith")
	_check(g.claim_rite(0).is_empty(), "a claim pays once")
	_check(g.claim_rites_bonus().is_empty(), "no Rite of the Day before all five")
	for r in g.rites_today():
		r["n"] = r["goal"]
	for i in Rites.PER_DAY:
		g.claim_rite(i)
	_check(not g.claim_rites_bonus().is_empty(), "Rite of the Day after all five")
	g.day = 2
	var b: Array = g.rites_today()
	_check(not g.rites_bonus and b.all(func(r): return not r["claimed"] and int(r["n"]) == 0), "new day, new rites")
	print("  day 2: ", b.map(func(r): return Rites.text(r)))
	# first-day timers
	g.clock = 10.0
	_check(g.timer_cap(900.0) == 60.0, "first 30 minutes: 1 minute cap")
	g.clock = 4000.0
	_check(g.timer_cap(7200.0) == 1800.0, "day 1: 30 minute cap")
	g.clock = 90000.0
	_check(g.timer_cap(7200.0) == 7200.0, "after day 1: no cap")
	# speed-ups and Ichor
	g._reset()
	g.clock = 200000.0
	g.resources = {"grain": 99999, "timber": 99999, "stone": 99999, "ore": 99999, "faith": 0}
	g.add({"ichor": 500, "m5": 2, "h1": 1})
	_check(g.ichor == 500 and int(g.speedups["m5"]) == 2, "Ichor and speed-ups added from loot")
	g.faith_total = 50000
	g.buildings["sanctum"] = 12
	_check(g.start_build("sanctum") == "", "sanctum upgrade started")
	var t0: float = g.timer_left("build:sanctum")
	g.use_speedup("build:sanctum", "m5")
	var t1: float = g.timer_left("build:sanctum")
	print("  farm timer ", t0, " -> ", t1)
	_check(absf((t0 - t1) - 300.0) < 1.0 or t1 == 0.0, "5 min speed-up takes 5 minutes")
	_check(int(g.speedups["m5"]) == 1, "speed-up used up")
	var cost: int = g.ichor_cost("build:sanctum")
	var lv0: int = g.level("sanctum")
	_check(g.finish_with_ichor("build:sanctum") == "" and g.level("sanctum") == lv0 + 1, "finish with Ichor builds it")
	_check(g.ichor == 500 - cost, "Ichor spent: %d" % cost)
	g.train("Militia", 10)
	var tt: float = g.timer_left("training")
	g.use_speedup("training", "h1")
	_check(g.training.is_empty() and tt < 3600.0, "an hour speed-up finishes a short training queue")
	g.ichor_week_mins = g.ICHOR_WEEK_MINS
	g.ichor_week = g.day / 7
	g.start_build("lumbercamp")
	_check(g.finish_with_ichor("build:lumbercamp") != "", "weekly Ichor finishing cap holds")
	# champions: recruiting, stars, gear, XP, ruins
	g._reset()
	_check(g.champs.has(g.champion), "the starting champion is owned")
	_check(int(g.loot(4).get("relics", 0)) > 0 and int(g.loot(4).get("sigils", 0)) > 0, "lairs drop Relics and Sigils")
	_check(int(g.ruin_loot(3)["sigils"]) >= 4, "ruins drop more Sigils")
	_check(g.recruit("Dorran") != "", "recruiting needs Sigils")
	g.add({"sigils": 200, "relics": 200, "ore": 5000})
	_check(g.recruit("Dorran") == "" and g.champs.has("Dorran"), "recruit with Sigils")
	var p0: Dictionary = g.champ_power("Dorran")
	_check(g.star_up("Dorran") == "" and int(g.champs["Dorran"]["stars"]) == 2, "star up")
	_check(float(g.army_mods("Dorran")["attack"]) > float(g.army_mods("")["attack"]), "2 stars: march attack up")
	_check(g.forge_gear("Dorran", "weapon") != "", "gear needs a Forge")
	g.buildings["forge"] = 1
	_check(g.forge_gear("Dorran", "weapon") == "" and int(g.champs["Dorran"]["gear"]["weapon"]) == 1, "forge a weapon")
	g.add_champion_xp("Dorran", 500)
	_check(int(g.champs["Dorran"]["lv"]) > 1, "XP raises the level: %d" % int(g.champs["Dorran"]["lv"]))
	var p1: Dictionary = g.champ_power("Dorran")
	print("  Dorran power ", p0, " -> ", p1)
	_check(float(p1["dmg"]) > float(p0["dmg"]) and float(p1["hp"]) > float(p0["hp"]), "champion grows stronger")
	print("RITES ", "PASS" if fails.is_empty() else "FAIL " + ", ".join(fails))
	return true
