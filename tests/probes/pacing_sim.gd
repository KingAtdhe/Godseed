extends SceneTree
## Pacing simulation (not shipped): a computer player plays a whole 56-day Age in fast-forward, the way an active
## player would (five sessions a day), and the result is compared with the GDD's pacing targets:
##   Sapling day 2, Awakened day 7, Exalted day 21, Ascendant day 35, Sanctum 25 by day 56.
## Battles are resolved by an army-strength estimate (no battlefield), so numbers are approximate.
## godot --headless --path . -s tests/probes/pacing_sim.gd        (SESSIONS=5 DAYS=56 STEP=5)
const TARGET := {1: 2, 2: 7, 3: 21, 4: 35}
var g: Node
var gen: WorldGen
var step := 5.0
var sessions := 5
var days := 56
var reached := {}
var unreachable := {}
var log_rows := PackedStringArray()
var stats := {"hunts": 0, "lost": 0, "gathers": 0, "lords": 0, "ruins": 0, "passes": 0, "raids": 0, "raids_lost": 0}


## Resources in and out by source since the start, in thousands.
func _ledger(day: int) -> void:
	print("  ledger to day %d (thousands):" % day)
	var keys: Array = g.ledger.keys()
	keys.sort()
	for k in keys:
		var row: Dictionary = g.ledger[k]
		print("    %-18s G %7.1f  T %7.1f  S %7.1f  O %7.1f  F %7.1f" % [k, row.get("grain", 0) / 1000.0, row.get("timber", 0) / 1000.0,
				row.get("stone", 0) / 1000.0, row.get("ore", 0) / 1000.0, row.get("faith", 0) / 1000.0])


func _troop_power(t: String) -> Vector2:  # (hp, dps) of one troop
	var d: Dictionary = UnitDefs.TROOPS[t]
	var b: Dictionary = UnitDefs.BASE[d["cls"]]
	var m: float = UnitDefs.TIER_STAT[int(d["tier"]) - 1]
	return Vector2(b["hp"] * UnitDefs.HP_SCALE * m, b["atk"] * UnitDefs.DPS_SCALE * m)


func _hollow_power(t: String, lv: int) -> Vector2:
	if UnitDefs.TROOPS.has(t):
		return _troop_power(t)
	var d: Dictionary = UnitDefs.HOLLOW[t]
	var k := 0.55 + 0.05 * lv
	return Vector2(float(d["hp"]) * k, float(d["dmg"]) * k / 2.0)


func _strength(units: Dictionary, lv: int, hollow: bool, hero: bool, champ: String) -> float:
	var hp := 0.0
	var dps := 0.0
	for t in units:
		var p := _hollow_power(t, lv) if hollow else _troop_power(t)
		hp += p.x * int(units[t])
		dps += p.y * int(units[t])
	if hero:
		hp += 1500.0
		dps += 40.0
	if champ != "":
		var pw: Dictionary = g.champ_power(champ)
		hp += 520.0 * float(pw["hp"])
		dps += 15.0 * float(pw["dmg"])
	return sqrt(hp * dps)


## The march reached its camp: fight it out by strength.
func _resolve(m: Dictionary) -> void:
	g.start_battle(m)
	var pb: Dictionary = g.pending_battle
	var hollow: bool = pb.get("site_kind", "lair") != "city"
	var mods: Dictionary = pb["army_mods"]
	var ours := _strength(pb["player"], 1, false, pb["hero"], pb.get("champion", "")) * \
			sqrt(float(mods.get("attack", 1.0)) / float(mods.get("defence", 1.0)))
	var theirs := _strength(pb["enemy"], int(pb["level"]), hollow, false, "")
	var won := ours >= theirs
	var loss := clampf(pow(theirs / maxf(ours, 1.0), 2.0) * (0.6 if won else 1.0), 0.0, 1.0)
	var surv := {}
	for t in pb["player"]:
		surv[t] = int(round(int(pb["player"][t]) * (1.0 - loss)))
	match pb.get("site_kind", "lair"):
		"lair", "behemoth":
			stats["hunts"] += 1
		"city":
			stats["lords"] += 1
		"ruin":
			stats["ruins"] += 1
		"pass", "shrine", "gate", "heart":
			stats["passes"] += 1
	if not won:
		stats["lost"] += 1
	g.finish_battle(won, surv, won or not pb["hero"])
	if won and pb.get("site_kind", "") == "pass":
		gen.set_pass_open(pb["camp"], true)
		unreachable.clear()


func _route(s: Dictionary) -> PackedVector2Array:
	var home: Vector2 = gen.site("home")["pos"]
	var to := gen.approach(s)
	return gen.find_path(home + Vector2(0, -11.5 if to.y < home.y + 5.0 else 11.5), to)


## An active player's session: collect, claim, build, research, train, send marches.
func _session() -> void:
	g.collect_all()
	for i in g.rites_today().size():
		g.claim_rite(i)
	g.claim_rites_bonus()
	for i in Events.MILESTONES.size():
		g.claim_event(i)
	for st in [1, 3, 4]:
		g.pick_aspect(st, 0)
	# builds: the Sanctum first, then the lowest useful building
	var order := ["sanctum", "farm", "lumbercamp", "quarry", "mine", "temple", "barracks", "archeryrange", "warcamp",
			"hospital", "academy", "storehouse", "walls", "watchtower", "stables", "forge", "rallyhall", "market"]
	var guard := 0
	while g.build_queue.size() < g.builders() and guard < 20:
		guard += 1
		var best := ""
		var sb: String = g.build_block("sanctum")
		if sb == "":
			best = "sanctum"
		elif sb == "Not enough resources":   # a focused player saves for the Sanctum instead of spending elsewhere
			break
		else:
			for id in order:
				if g.build_block(id) == "" and (best == "" or g.level(id) < g.level(best)):
					best = id
		if best == "" or g.start_build(best) != "":
			break
	# speed up the Sanctum with what the player has (an active player does)
	for j in g.build_queue:
		if j["id"] == "sanctum":
			for k in ["h8", "h1", "m5"]:
				while int(g.speedups.get(k, 0)) > 0 and g.timer_left("build:sanctum") > g.SPEEDUPS[k] * 0.8:
					g.use_speedup("build:sanctum", k)
	if g.research_job.is_empty():
		for id in Buildings.RESEARCH_ORDER:
			if g.research_block(id) == "":
				g.start_research(id)
				break
	# train: the best unlocked infantry and archers, keeping a Grain reserve for upkeep
	var room: int = g.march_cap() * g.march_slots() - g.army_size() - g.training.size()
	var best_inf := "Militia"
	var best_arc := "Slinger"
	for t in g.TROOPS:
		if g.unlocked(t) and not UnitDefs.TROOPS[t].has("elite") and not UnitDefs.TROOPS[t].get("special", false):
			if UnitDefs.TROOPS[t]["cls"] == "infantry" and UnitDefs.TROOPS[t]["tier"] > UnitDefs.TROOPS[best_inf]["tier"]:
				best_inf = t
			if UnitDefs.TROOPS[t]["cls"] == "archers" and UnitDefs.TROOPS[t]["tier"] > UnitDefs.TROOPS[best_arc]["tier"]:
				best_arc = t
	var n := 0
	while room > 0 and n < 200 and int(g.resources["grain"]) > g.upkeep() * 6:
		var t := best_inf if n % 3 != 2 else best_arc
		if g.train(t, 1) == 0:
			break
		room -= 1
		n += 1
	# power ranks after Ascendant: the cheapest next rank first
	var cheapest := ""
	for id in Divine.ORDER[g.domain]:
		if g.rank_block(id) == "" and (cheapest == "" or g.power_rank(id) < g.power_rank(cheapest)):
			cheapest = id
	if cheapest != "":
		g.buy_rank(cheapest)
		stats["ranks"] = int(stats.get("ranks", 0)) + 1
	# marches: gather with a third, hunt with the rest
	_send_marches()


func _send_marches() -> void:
	var home: Vector2 = gen.site("home")["pos"]
	var tries := 0
	while g.marches.size() < g.march_slots() and g.army_size() > 4 and tries < 6 and unreachable.size() < 200:
		tries += 1
		var gather: bool = g.marches.filter(func(m): return m["kind"] == "gather").size() == 0 and g.army_size() > 20
		var best := {}
		var best_v := -1.0
		var mine := {}
		for t in g.TROOPS:
			if int(g.army[t]) > 0:
				mine[t] = int(g.army[t])
		var cap: int = g.march_cap()
		var units := {}
		var left := cap if not gather else mini(cap, g.army_size() / 3)
		var order: Array = g.TROOPS.duplicate()
		order.reverse()
		for t in order:
			if left <= 0:
				break
			var k := mini(left, int(mine.get(t, 0)))
			if k > 0:
				units[t] = k
				left -= k
		var my := _strength(units, 1, false, g.hero_home and not gather, g.champion if g.champion_home and not gather else "")
		for s in gen.sites:
			if unreachable.has(s["id"]) or g.marches.any(func(m): return m["target"] == s["id"]):
				continue
			var st: Dictionary = g.site_state(s["id"])
			var kind: String = s["kind"]
			var v := -1.0
			if gather and kind == "node" and st["alive"]:
				v = 1000.0 - (s["pos"] as Vector2).distance_to(home) * 0.5 + (300.0 if s["res"] == "grain" and g.starving() else 0.0)
			elif not gather and st["alive"] and kind in ["lair", "ruin", "city", "pass", "shrine", "behemoth"]:
				if kind == "city" and s["team"] == 0:
					continue
				if kind in ["pass", "shrine"] and (g.held(s["id"]) or Season.site_block(kind, int(s.get("tier", 0)), g.day) != ""):
					continue
				if kind == "ruin" and not g.champion_home:
					continue
				var lv: int = g.lord_level(WorldGen.ring_of(s["pos"])) if kind == "city" else int(s.get("level", 1))
				var foe: Dictionary = g.lord_army(lv) if kind == "city" else g.garrison(lv, kind)
				var their := _strength(foe, lv, kind != "city", false, "")
				if my < their * 1.25:
					if OS.get_environment("DEBUG") != "" and kind == "lair" and lv <= 2:
						print("  skip lair lv%d my %.0f their %.0f units %s" % [lv, my, their, units])
					continue
				var faith: float = {"lair": 15 + 10 * lv, "ruin": 10 * lv + 60, "city": 10 + 4 * lv, "behemoth": 400,
						"pass": 300, "shrine": 300}[kind]
				v = faith - (s["pos"] as Vector2).distance_to(home) * 0.3
			if v > best_v:
				best_v = v
				best = s
		if best.is_empty():
			if gather:
				continue
			return
		var path := _route(best)
		if OS.get_environment("DEBUG") != "":
			print("  pick ", best["id"], " gather=", gather, " path ", path.size(), " v ", best_v)
		if path.size() < 2:
			unreachable[best["id"]] = true  # until a Pass opens the way
			tries -= 1
			continue
		var info := {"level": g.lord_level(WorldGen.ring_of(best["pos"])) if best["kind"] == "city" else best.get("level", 1),
				"res": best.get("res", ""), "biome": "grass", "site_kind": best["kind"], "name": best["id"],
				"tier": best.get("tier", 0)}
		if best["kind"] == "node":
			stats["gathers"] += 1
		var m: Dictionary = g.send_march("gather" if gather else "attack", best["id"], units,
				g.hero_home and not gather, path, info)
		if m.is_empty():
			return


func _initialize() -> void:
	step = float(OS.get_environment("STEP")) if OS.get_environment("STEP") != "" else 5.0
	sessions = int(OS.get_environment("SESSIONS")) if OS.get_environment("SESSIONS") != "" else 5
	days = int(OS.get_environment("DAYS")) if OS.get_environment("DAYS") != "" else 56


func _step() -> void:
	g._process(step)
	if not g.defence_result.is_empty():
		if not g.defence_result["won"]:
			stats["raids_lost"] += 1
		g.defence_result = {}


func _process(_d: float) -> bool:
	g = root.get_node("Game")
	g._reset()
	g.tut = -1
	g.playing = false
	gen = WorldGen.new()
	g.battle_ready.connect(_resolve)
	g.raid_coming.connect(func(_r): stats["raids"] += 1)
	var day_secs: float = g.DAY_LENGTH
	var session_at: Array = []
	for k in sessions:   # waking hours 8:00-23:00
		session_at.append(8.0 * 3600.0 + k * 15.0 * 3600.0 / maxf(1, sessions - 1))
	var t0 := Time.get_ticks_msec()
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
		var st: int = g.stage()
		for s in range(1, st + 1):
			if not reached.has(s):
				reached[s] = d + 1
		if d + 1 in [7, 14, 21, 28, 35, 42, 49, 56]:
			print("        attacks so far: %d, lost %d" % [stats["raids"], stats["raids_lost"]])
		log_rows.append("day %2d  %-9s faith %6d  sanctum %2d  army %4d  wounded %3d  grain %6d  upkeep %4d/h  ichor %4d  champ lv %d" % [
				d + 1, UnitDefs.STAGES[st], g.faith_total, g.level("sanctum"), g.army_size(),
				g.wounded.values().reduce(func(a, b): return a + b, 0), g.resources["grain"], g.upkeep(), g.ichor,
				int(g.champs[g.champion]["lv"])])
		print(log_rows[log_rows.size() - 1])
		if d + 1 in [3, 7, 14, 21, 35, 56]:
			_ledger(d + 1)
		print("        res G %7d  T %7d  S %7d  O %7d  F %6d  | buildings sum %d" % [g.resources["grain"], g.resources["timber"],
				g.resources["stone"], g.resources["ore"], g.resources["faith"], g.buildings.values().reduce(func(a, b): return a + b, 0)])
	print("\nsimulated %d days in %d s; stats %s" % [days, (Time.get_ticks_msec() - t0) / 1000, stats])
	for s in TARGET:
		print("%-10s target day %2d   reached %s" % [UnitDefs.STAGES[s], TARGET[s], str(reached.get(s, "never"))])
	print("Sanctum at the end: %d (target 25)" % g.level("sanctum"))
	return true
