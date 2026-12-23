extends SceneTree
## Pacing simulation (not shipped): a computer player plays a whole 56-day Age in fast-forward, the way an active
## player would (five sessions a day), and the result is compared with the GDD's pacing targets:
##   Sapling day 2, Awakened day 7, Exalted day 21, Ascendant day 35, Sanctum 25 by day 56.
## Battles are resolved by an army-strength estimate (no battlefield), so numbers are approximate.
## The player casts the god's powers, raises the champion, races for the Gates, and every day's work is counted
## ("todo" rows), so empty days show.
## godot --headless --path . -s tests/probes/pacing_sim.gd        (SESSIONS=5 DAYS=56 STEP=5)
##   FIRST_HOUR=1 (CITY=1 WAIT=120): the first hour only; SPEND=1 spends Ichor and speed-ups at once
##   MISSIONS=0 | claim | follow   KINDBG=1: a line per fight against a brood or chief
##   DOMAIN=ember|tide|verdant|umbra|aurum|all   PICKS=0000 (Aspect A or B at Sapling, Awakened, Exalted, Ascendant)
##   QUIET=1: only the summary line   DOMAIN=ember,tide: a list   EVFREEZE=1: one weekly event window all Age (before 22 Dec)
##   The same seed plays the same Age every time (22 Dec 2026: sounds silenced, leftover timers zeroed).
var g: Node
var gen: WorldGen
var step := 5.0
var sessions := 5
var days := 56
var reached := {}
var unreachable := {}
const STATS := {"hunts": 0, "lost": 0, "gathers": 0, "lords": 0, "ruins": 0, "passes": 0, "raids": 0, "raids_lost": 0,
		"casts": 0, "gates": 0, "behemoths": 0, "stars": 0, "gear": 0, "builds": 0, "research": 0, "ranks": 0, "recruits": 0, "trained": 0, "sent": 0}
var stats := STATS.duplicate()
var day0 := {}             # stats when the day began
var idle_s := 0.0          # seconds today with no build running
var picks := "0000"
var domains: Array = []
var quiet := false
## How keen the player is (SKILL=0 sloppy, 1 attentive, 2 strong): sessions a day, whether lords, sieges and the
## Godwell are fought for, and how big an edge a march wants before it goes.
var skill := 1
var held_min := {"heart": 0.0, "gates": 0.0}
var goals := {}            # goals that ask for lairs: {rite / labour / order: [met, asked]} (GOALS line)


## The day ends: were the day's Rite, Order and the week's Labour for Hollow lairs met?
func _goals_today() -> void:
	var asked := []
	for r in g.rites:
		if r["id"] == "hunt" and int(g.rites_day) == int(g.day):
			asked.append(["rite", int(r["n"]) >= int(r["goal"]) or r["claimed"]])
	for q in g.saga["orders"]:
		if q["id"] == "hunt" and int(g.saga["orders_day"]) == int(g.day):
			asked.append(["order", int(q["n"]) >= int(q["goal"]) or q["claimed"]])
	if int(g.day) % 7 == 0:
		for q in g.saga["weekly"]:
			if q["id"] == "hunt":
				asked.append(["labour", int(q["n"]) >= int(q["goal"]) or q["claimed"]])
	for a in asked:
		var row: Array = goals.get(a[0], [0, 0])
		row[0] += 1 if a[1] else 0
		row[1] += 1
		goals[a[0]] = row


var by_kind := {}          # kind of battle won -> [how many, Sigils, Relics, Faith, {day: how many}]


## Resources in and out by source since the start, in thousands.
func _ledger(day: int) -> void:
	print("  ledger to day %d (thousands):" % day)
	var keys: Array = g.ledger.keys()
	keys.sort()
	for k in keys:
		var row: Dictionary = g.ledger[k]
		print("    %-18s G %7.1f  T %7.1f  S %7.1f  O %7.1f  F %7.1f" % [k, row.get("grain", 0) / 1000.0, row.get("timber", 0) / 1000.0,
				row.get("stone", 0) / 1000.0, row.get("ore", 0) / 1000.0, row.get("faith", 0) / 1000.0])


func _strength(units: Dictionary, lv: int, _hollow: bool, hero: bool, champ: String) -> float:
	return g.strength(units, lv) * (1.0 + (g.GOD_WORTH[g.stage()] if hero else 0.0) + (g.CHAMPION_WORTH if champ != "" else 0.0))


## Walls the march's siege did not break make the defenders this much stronger.
func _walls(kind: String, lv: int, breach: float) -> float:
	return 1.0 / sqrt(1.0 - UnitDefs.walls(kind, lv) * (1.0 - breach))


## What the site's powers leave of its defenders.
func _cursed(m: Dictionary) -> float:
	return sqrt(float(m["hp"]) * float(m["dmg"]) * (1.0 - float(m["knockout"])) * \
			(1.0 - float(m["unaware"]) / 60.0) * (1.0 + 0.5 * (1.0 - float(m["def"])) * -1.0))


## The march reached its camp: fight it out by strength.
func _resolve(m: Dictionary) -> void:
	g.start_battle(m)
	var pb: Dictionary = g.pending_battle
	if "kin" in OS.get_environment("NOMORE") and (pb.has("brood") or pb.has("chief")):
		pb.erase("brood")
		pb.erase("chief")
		pb["foe_mods"] = g.site_mod(pb["camp"])
	var hollow: bool = pb.get("site_kind", "lair") != "city"
	stats["fights"] = int(stats.get("fights", 0)) + 1
	for id in Divine.ORDER[g.domain]:   # how often each power is still working when a battle starts
		if g.has_effect(id, String(pb["camp"])) or g.has_effect(id) and Divine.POWERS[id]["target"] == "":
			stats["up_" + id] = int(stats.get("up_" + id, 0)) + 1
	var mods: Dictionary = pb["army_mods"]
	var ours := _strength(pb["player"], 1, false, pb["hero"], pb.get("champion", "")) * \
			sqrt(float(mods.get("attack", 1.0)) / float(mods.get("defence", 1.0)))
	var theirs := (_strength(pb["enemy"], int(pb["level"]), hollow, false, "") + HollowKin.chief_strength(pb)) * _cursed(pb["foe_mods"])
	if pb["army_mods"].has("breach"):
		theirs *= _walls(pb["site_kind"], int(pb["level"]), float(pb["army_mods"]["breach"]))
	var won := ours >= theirs
	if OS.get_environment("KINDBG") != "" and (pb.has("brood") or pb.has("chief")):   # the fight as chief_probe takes it
		print("KIN ", JSON.stringify({"day": g.day, "domain": g.domain, "level": pb["level"], "brood": pb.get("brood", ""), "chief": pb.get("chief", {}).get("kind", ""),
				"player": pb["player"], "hero": pb["hero"], "stage": g.stage(), "champ": pb.get("champion", ""), "champ_lv": int(g.champ(pb.get("champion", "")).get("lv", 1)),
				"stars": int(g.champ(pb.get("champion", "")).get("stars", 1)), "enemy": pb["enemy"], "odds": snappedf(ours / theirs, 0.01)}))
	var loss := clampf(pow(theirs / maxf(ours, 1.0), 2.0) * (0.6 if won else 1.0), 0.0, 1.0)
	var surv := {}
	for t in pb["player"]:
		surv[t] = int(round(int(pb["player"][t]) * (1.0 - loss)))
	match pb.get("site_kind", "lair"):
		"lair":
			stats["hunts"] += 1
		"behemoth":
			stats["behemoths"] += 1
		"city":
			stats["lords"] += 1
		"ruin":
			stats["ruins"] += 1
		"pass", "shrine":
			stats["passes"] += 1
		"gate", "heart":
			stats["gates"] += 1
	if not won:
		stats["lost"] += 1
	var pk: String = String(pb.get("event", "")) if pb.has("event") else String(pb.get("site_kind", "lair"))
	g.finish_battle(won, surv, won or not pb["hero"])
	if won:   # what each kind of battle paid (KINDS line)
		var row: Array = by_kind.get(pk, [0, 0, 0, 0, {}])
		row[0] += 1
		row[1] += int(m["loot"].get("sigils", 0))
		row[2] += int(m["loot"].get("relics", 0))
		row[3] += int(m["loot"].get("faith", 0))
		row[4][int(g.day)] = int(row[4].get(int(g.day), 0)) + 1
		by_kind[pk] = row
	if won and pb.get("site_kind", "") == "pass":
		gen.set_pass_open(pb["camp"], true)
		unreachable.clear()


func _route(s: Dictionary) -> PackedVector2Array:
	var home: Vector2 = gen.site("home")["pos"]
	var to := gen.approach(s)
	return gen.find_path(home + Vector2(0, -11.5 if to.y < home.y + 5.0 else 11.5), to)


## An active player's session: collect, claim, build, research, train, send marches.
func _session() -> void:
	if "vows" in OS.get_environment("NOMORE"):
		g.saga["vow_n"] = {}
	for id in Divine.ORDER[g.domain]:   # powers without a target; the rest when a march goes out
		var veil: bool = id == "veilstep" and not (OS.get_environment("MISSIONS") == "follow" and Missions._def(g).get("ev", "") == "power")
		if Divine.POWERS[id]["target"] == "" and not veil and g.power_state(id) == "ready" and g.cast_power(id) == "":
			stats["casts"] += 1
	g.collect_all()
	for i in g.rites_today().size():
		g.claim_rite(i)
	g.claim_rites_bonus()
	_godwell()
	_tidings()
	_saga()
	_missions()
	for i in Events.MILESTONES.size():
		if not g.claim_event(i).is_empty():
			stats["ev%d" % i] = int(stats.get("ev%d" % i, 0)) + 1
	for st in [1, 3, 4]:
		g.pick_aspect(st, int(picks[st - 1]))
	if g.stage() >= 2 and not g.body_picked:
		g.set_god_body(UnitDefs.DOMAINS[g.domain]["bodies"][int(picks[1])])
	_champions()
	# builds: the Sanctum first, then the lowest useful building
	var order := ["sanctum", "farm", "lumbercamp", "quarry", "mine", "temple", "barracks", "archeryrange", "warcamp",
			"hospital", "academy", "storehouse", "walls", "watchtower", "stables", "siegeworkshop", "forge", "greatforge",
			"stormharbor", "groveofbeasts", "ossuary", "hall_of_law", "rallyhall", "market", "embassy"]
	var guard := 0
	while g.build_queue.size() < g.builders() and guard < 20:
		guard += 1
		var best := ""
		var sb: String = g.build_block("sanctum")
		if sb == "":
			best = "sanctum"
		elif _mission_build() != "":   # MISSIONS=follow: the mission's building next, as its Go button leads
			best = _mission_build()
		elif sb == "Not enough resources" and OS.get_environment("FIRST_HOUR") == "":   # a focused player saves for the Sanctum
			break
		else:
			for id in order:
				if g.build_block(id) == "" and (best == "" or g.level(id) < g.level(best)):
					best = id
		if best == "" or g.start_build(best) != "":
			break
		stats["builds"] += 1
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
				stats["research"] += 1
				break
	# train: the best unlocked infantry and archers, keeping a Grain reserve for upkeep
	var room: int = g.march_cap() * g.march_slots() - g.army_size() - g.training.size()
	var best_inf := "Militia"
	var best_arc := "Slinger"
	var best_cav := ""
	var best_sie := ""
	for t in g.TROOPS:
		if g.unlocked(t) and not UnitDefs.TROOPS[t].has("elite") and not UnitDefs.TROOPS[t].get("special", false):
			if UnitDefs.TROOPS[t]["cls"] == "infantry" and UnitDefs.TROOPS[t]["tier"] > UnitDefs.TROOPS[best_inf]["tier"]:
				best_inf = t
			if UnitDefs.TROOPS[t]["cls"] == "archers" and UnitDefs.TROOPS[t]["tier"] > UnitDefs.TROOPS[best_arc]["tier"]:
				best_arc = t
			if UnitDefs.TROOPS[t]["cls"] == "cavalry" and (best_cav == "" or UnitDefs.TROOPS[t]["tier"] > UnitDefs.TROOPS[best_cav]["tier"]):
				best_cav = t
			if UnitDefs.TROOPS[t]["cls"] == "siege" and (best_sie == "" or UnitDefs.TROOPS[t]["tier"] > UnitDefs.TROOPS[best_sie]["tier"]):
				best_sie = t
	var el: String = UnitDefs.DOMAINS[g.domain]["elite"]
	var mix := [best_inf, best_arc, best_inf, best_cav if best_cav != "" else best_inf, best_arc, best_inf, best_inf,
			best_cav if best_cav != "" else best_arc, best_arc, best_sie if best_sie != "" else best_inf]
	if g.unlocked(el):
		mix[0] = el
		mix[6] = el
	var n := 0
	while room > 0 and n < 200 and int(g.resources["grain"]) > g.upkeep() * 6:
		var t: String = mix[n % mix.size()]
		if g.train(t, 1) == 0:
			break
		room -= 1
		n += 1
		stats["trained"] += 1
	# power ranks after Ascendant: the cheapest next rank first
	var cheapest := ""
	for id in Divine.ORDER[g.domain]:
		if g.rank_block(id) == "" and (cheapest == "" or g.power_rank(id) < g.power_rank(cheapest)):
			cheapest = id
	if cheapest != "":
		g.buy_rank(cheapest)
		stats["ranks"] += 1
	# marches: gather with a third, hunt with the rest
	_send_marches()


## The mission chain (MISSIONS=0 leaves it alone): every mission done is claimed; the day each chapter ends is kept.
var chapter_days := []


func _missions() -> void:
	if OS.get_environment("MISSIONS") == "0":
		return
	var guard := 0
	while Missions.ready(g) and guard < 20:
		guard += 1
		var cur := Missions.current(g)
		Missions.claim(g)
		stats["missions"] = int(stats.get("missions", 0)) + 1
		var back: String = OS.get_environment("MISSBACK")   # measuring: MISSBACK=res,speed takes those rewards back
		for k in cur["reward"]:
			if ("res" in back and k in ["grain", "timber", "stone", "ore"]) or ("speed" in back and k in ["m5", "h1", "h8"]):
				if k in g.resources:
					g.resources[k] = int(g.resources[k]) - int(cur["reward"][k])
				else:
					g.speedups[k] = int(g.speedups[k]) - int(cur["reward"][k])
		if OS.get_environment("MISSDBG") != "":
			print("  mission day %d %s" % [g.day, cur["id"]])
		if cur["chapter_end"]:
			chapter_days.append(int(g.day))


func _mission_build() -> String:
	if OS.get_environment("MISSIONS") != "follow":
		return ""
	var d: Dictionary = Missions._def(g)
	if not g.missions["on"] or d.get("k", "") != "lv" or d["b"] == "sanctum" or g.level(d["b"]) >= int(d["n"]):
		return ""
	return d["b"] if g.build_block(d["b"]) == "" else ""


## Sigils into the lead's stars, then into a second champion; Relics into the lead's gear; talents into the Field.
func _champions() -> void:
	var c: Dictionary = g.champs[g.champion]
	if g.star_up(g.champion) == "":
		stats["stars"] += 1
	for s in Champions.SLOTS:
		if g.forge_gear(g.champion, s) == "":
			stats["gear"] += 1
	for t in ["vanguard", "bulwark", "warlord", "swiftblade", "steward", "forager", "stalwart", "mender"]:
		while Champions.talent_points(c) > 0 and g.learn_talent(g.champion, t) == "":
			pass
	if int(c["stars"]) >= 5:
		for id in UnitDefs.CHAMPION_ORDER:
			if UnitDefs.CHAMPIONS[id]["domain"] == g.domain and g.recruit(id) == "":
				stats["recruits"] += 1
				if g.second == "":
					g.set_second(id)
		if g.second != "":
			if g.star_up(g.second) == "":
				stats["stars"] += 1


func _cast_on(id: String, s: Dictionary) -> void:
	if g.power_state(id) == "ready" and g.cast_power(id, s, [s["id"]]) == "":
		stats["casts"] += 1


## The day's tidings (Tidings): an attentive player answers each with the first answer it can pay for; a sloppy one
## (SKILL=0) leaves them, and their defaults happen. Mail gifts are claimed and speed-ups used on the longest build.
func _tidings() -> void:
	for m in g.mail:
		if m.get("kind", "") == "tiding" and int(m["tiding"]["answer"]) < 0 and skill > 0:
			var opts := Tidings.buttons(g, m)
			for i in opts.size():
				if opts[i][1] == "" and Tidings.answer(g, m, i)[0] == "":
					stats["tidings"] = int(stats.get("tidings", 0)) + 1
					break
		if not m["claimed"] and m["loot"].has("m5"):
			g.claim_mail(int(m["id"]))
	if int(g.speedups.get("m5", 0)) > 0 and g.clock < Tidings.FREE_UNTIL + 600:
		var best := ""   # the shortest build that is still over 2 minutes: a builder comes free sooner
		for j in g.build_queue:
			var left: float = g.timer_left("build:" + j["id"])
			if left > 120.0 and (best == "" or left < g.timer_left(best)):
				best = "build:" + j["id"]
		if best != "" and g.use_speedup(best, "m5"):
			stats["hurries"] = int(stats.get("hurries", 0)) + 1


## The Saga as a keen player meets it (SAGA=0 leaves it alone): claims what is done, answers truces it can pay for,
## and goes for sieges, caravans, wandering Behemoths and the deep vaults when the march is strong enough.
func _saga() -> void:
	if OS.get_environment("SAGA") == "0":
		return
	var dom0 := float(g.dominion["you"])
	stats["saga_claims"] = int(stats.get("saga_claims", 0)) + Saga.claim_all(g)
	stats["claim_dom"] = int(stats.get("claim_dom", 0)) + int(float(g.dominion["you"]) - dom0)
	for m in g.mail:
		if m.get("kind", "") == "truce" and m["truce"]["answer"] == "":
			# a truce is worth its price when there is something to keep: Gates, or a place under siege
			var worth: bool = g.gates_held() > 0 or not g.saga["siege"].is_empty()
			if Saga.answer_truce(g, m, worth and g.can_afford(m["truce"]["cost"])) == "" and m["truce"]["answer"] == "yes":
				stats["truces"] = int(stats.get("truces", 0)) + 1
	if skill == 0:   # a sloppy player claims what is done, and leaves sieges, caravans and vaults alone
		return
	for id in Saga.map:   # one Saga march a session: the hunts and the Behemoth stay the heart of the day
		if g.marches.size() >= g.march_slots() or g.army_size() < 10 or g.marches.any(func(m): return m["info"].has("event")):
			return
		var ev := Saga.event_at(g, id)
		if ev == "" and Saga.map[id]["kind"] == "ruin" and g.champion_home and g.site_state(id)["alive"] and g.stage() >= 3 and Saga.vault_open(g, id) \
				and not g.saga["vaults"].values().has(int(g.day)):   # one vault a day: the champion is wanted elsewhere
			ev = "vault"
		if ev == "" or g.marches.any(func(m): return m["target"] == id):
			continue
		var s := gen.site(id)
		var eb := Saga.event_battle(g, ev, id, int(s.get("level", 1)))
		var units := {}
		var left: int = g.march_cap()
		var order: Array = g.TROOPS.duplicate()
		order.reverse()
		for t in order:
			var k := mini(left, int(g.army[t]))
			if k > 0 and UnitDefs.TROOPS[t]["cls"] != "siege":
				units[t] = k
				left -= k
		var god: bool = g.hero_home and ev == "wander"   # the god stays for the Behemoth and the Gates
		var my := _strength(units, 1, false, god, g.champion if g.champion_home else "")
		var their := _strength(eb["enemy"], int(eb["level"]), eb["site_kind"] != "caravan" and eb["site_kind"] != "siege", false, "")
		if OS.get_environment("SAGADBG") != "":
			print("  saga day %d %s at %s my %.0f their %.0f" % [g.day, ev, id, my, their])
		if my < their * 1.1:
			continue
		var path := _route(s)
		if path.size() < 2:
			continue
		var info := {"level": int(s.get("level", 1)), "biome": "grass", "site_kind": s["kind"], "name": id, "tier": s.get("tier", 0),
				"event": ev}
		if not g.send_march("attack", id, units, god, path, info).is_empty():
			stats["saga_" + ev] = int(stats.get("saga_" + ev, 0)) + 1


## The strongest march the army can make now: the best troops first, siege only a tenth.
func _full_march() -> Dictionary:
	var types: Array = g.TROOPS.filter(func(t): return int(g.army[t]) > 0)
	types.sort_custom(func(a, b): return g.strength({a: 1}, 1) > g.strength({b: 1}, 1))
	var units := {}
	var left: int = g.march_cap()
	var gave := true
	while left > 0 and gave:   # a few of each in turn, best first: mixed marches fight best
		gave = false
		for t in types:
			var cap: int = g.march_cap() / 10 if UnitDefs.TROOPS[t]["cls"] == "siege" else 100000
			var k := mini(mini(left, 5), mini(int(g.army[t]), cap) - int(units.get(t, 0)))
			if k > 0 and (types.find(t) < 6 or left > g.march_cap() / 2):
				units[t] = int(units.get(t, 0)) + k
				left -= k
				gave = true
	return units


## Ascension: the Gates and the Heart first, with the god, the champion and full marches (an attentive player).
## The Heart once two Gates are held; a lost Gate or Heart is taken back at the next session.
func _godwell() -> void:
	if not Season.is_phase(g.day, "ascension"):
		return
	var edge: float = [1.15, 1.0, 1.0][skill]   # a sloppy player waits for a clear edge
	# a siege on the Godwell first (the Last Night's on the Heart decides the Crown): the god and a full march
	var sg: Dictionary = g.saga["siege"]
	if skill > 0 and not sg.is_empty() and Saga.event_at(g, sg["site"]) == "siege" and g.marches.size() < g.march_slots() \
			and not g.marches.any(func(m): return m["target"] == sg["site"]):
		var ss := gen.site(sg["site"])
		var eb := Saga.event_battle(g, "siege", sg["site"], int(ss.get("level", 1)))
		var su := _full_march()
		var mine := _strength(su, 1, false, g.hero_home, g.champion if g.champion_home else "")
		var path0 := _route(ss)
		if mine >= _strength(eb["enemy"], int(eb["level"]), false, false, "") and path0.size() >= 2 and not g.send_march("attack",
				sg["site"], su, g.hero_home, path0, {"level": int(ss.get("level", 1)), "biome": "grass", "site_kind": ss["kind"],
				"name": sg["site"], "tier": ss.get("tier", 0), "event": "siege"}).is_empty():
			stats["saga_siege"] = int(stats.get("saga_siege", 0)) + 1
	var tries := 0
	if g.marches.size() >= g.march_slots() and (g.gates_held() < 2 or not g.held("heart")):
		stats["gw_busy"] = int(stats.get("gw_busy", 0)) + 1
	while g.marches.size() < g.march_slots() and tries < 4:
		tries += 1
		var going: Array = g.marches.filter(func(m): return m["phase"] != "back" and (String(m["target"]).begins_with("gate") or m["target"] == "heart"))
		var held: int = g.gates_held() + going.filter(func(m): return String(m["target"]).begins_with("gate")).size()
		var target := ""
		if held >= 2 and not g.held("heart") and not going.any(func(m): return m["target"] == "heart"):
			target = "heart"
		elif held < 2 or (held < 3 and skill == 2):   # a strong player keeps a spare Gate against storms
			var best_d := INF
			for s in gen.sites:
				if s["kind"] == "gate" and not g.held(s["id"]) and not going.any(func(m): return m["target"] == s["id"]):
					var d := (s["pos"] as Vector2).distance_to(gen.site("home")["pos"])
					if d < best_d:
						best_d = d
						target = s["id"]
		if target == "":
			return
		var s := gen.site(target)
		var units := _full_march()
		var god: bool = g.hero_home
		var my := _strength(units, 1, false, god, g.champion if g.champion_home else "")
		var lv := int(s.get("level", 14))
		var their := _strength(g.guards(lv, s["kind"]), lv, true, false, "") * _walls(s["kind"], lv, UnitDefs.breach(units))
		if OS.get_environment("GATEDBG") != "":
			print("  godwell day %d %s my %.0f their %.0f god %s held %d heart %s" % [g.day, target, my, their, god, g.gates_held(), g.held("heart")])
		if my < their * edge:
			stats["gw_weak"] = int(stats.get("gw_weak", 0)) + 1
			return
		var path := _route(s)
		if path.size() < 2:
			return
		var info := {"level": lv, "biome": "grass", "site_kind": s["kind"], "name": target, "tier": 0}
		if g.send_march("attack", target, units, god, path, info).is_empty():
			return
		stats["sent"] += 1
		stats["godwell"] = int(stats.get("godwell", 0)) + 1


## A Rite, Order or Labour still asks for Hollow lairs (only lairs count since 23 Dec 2026): an attentive player goes
## for them first.
func _lairs_wanted() -> bool:
	if skill == 0:
		return false
	var going: int = g.marches.filter(func(m): return m["phase"] != "back" and m["info"].get("site_kind", "") in ["lair", "behemoth"]).size()
	for q in g.rites_today() + g.saga["orders"] + g.saga["weekly"]:
		if q["id"] == "hunt" and not q["claimed"] and int(q["n"]) + going < int(q["goal"]):
			# a Labour is spread over its week: only what is due by today
			if not q in g.saga["weekly"] or int(q["n"]) + going < int(q["goal"]) * ((int(g.day) - 1) % 7 + 1) / 7:
				return true
	return false


func _send_marches() -> void:
	var home: Vector2 = gen.site("home")["pos"]
	var tries := 0
	while g.marches.size() < g.march_slots() and g.army_size() > 4 and tries < 6 and unreachable.size() < 200:
		tries += 1
		var wants_lairs := _lairs_wanted()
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
		# the two best tiers, every type of them, a few of each in turn: mixed marches fight best
		var top := 0
		for t in mine:
			top = maxi(top, int(UnitDefs.TROOPS[t]["tier"]))
		var gave := true
		while left > 0 and gave:
			gave = false
			for t in order:
				var tier := int(UnitDefs.TROOPS[t]["tier"])
				if left <= 0 or tier < top - 1 and g.army_size() > 60 or (UnitDefs.TROOPS[t]["cls"] == "siege" and int(units.get(t, 0)) > cap / 10):
					continue
				var k := mini(mini(left, 3), int(mine.get(t, 0)) - int(units.get(t, 0)))
				if k > 0:
					units[t] = int(units.get(t, 0)) + k
					left -= k
					gave = true
		var my := _strength(units, 1, false, g.hero_home and not gather, g.champion if g.champion_home and not gather else "")
		for s in gen.sites:
			if unreachable.has(s["id"]) or g.marches.any(func(m): return m["target"] == s["id"]):
				continue
			var st: Dictionary = g.site_state(s["id"])
			var kind: String = s["kind"]
			var v := -1.0
			if gather and kind == "node" and st["alive"]:
				v = 1000.0 - (s["pos"] as Vector2).distance_to(home) * 0.5 + (300.0 if s["res"] == "grain" and g.starving() else 0.0)
			elif not gather and st["alive"] and kind in ["lair", "ruin", "city", "pass", "shrine", "behemoth", "gate", "heart"]:
				if kind == "city" and (s["team"] == 0 or skill == 0):
					continue
				if kind in ["pass", "shrine", "gate", "heart"] and (g.held(s["id"]) or Season.site_block(kind, int(s.get("tier", 0)), g.day) != "" or Saga.collapsed(s["id"])):
					continue
				if kind == "heart" and g.gates_held() < 2:
					continue
				if kind == "ruin" and not g.champion_home:
					continue
				var lv: int = g.lord_level(WorldGen.ring_of(s["pos"])) if kind == "city" else int(s.get("level", 1))
				var foe: Dictionary = g.lord_army(lv) if kind == "city" else g.guards(lv, kind)
				var their := _strength(foe, lv, kind != "city", false, "")
				if true:
					their *= _walls(kind, lv, UnitDefs.breach(units))
				if OS.get_environment("GATEDBG") != "" and kind in ["gate", "behemoth"] and g.day % 4 == 0:
					print("  day %d %s lv %d my %.0f their %.0f units %s" % [g.day, kind, lv, my, their, units])
				if my < their * (1.0 if kind in ["behemoth", "gate", "heart"] else 1.25):
					if OS.get_environment("DEBUG") != "" and kind == "lair" and lv <= 2:
						print("  skip lair lv%d my %.0f their %.0f units %s" % [lv, my, their, units])
					continue
				var faith: float = {"lair": 15 + 10 * lv, "ruin": 10 * lv + 60, "city": 40 + 12 * lv, "behemoth": 400,
						"pass": 300, "shrine": 300, "gate": 900, "heart": 1200}[kind]
				if kind == "lair" and wants_lairs:
					faith += 300.0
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
			g.init_site(best["id"], int(best.get("size", 0)))   # the world map fills a field when it is shown
			stats["gathers"] += 1
			if g.domain == "verdant":
				_cast_on("overgrowth", best)
		elif best["kind"] in ["lair", "pass", "shrine", "behemoth"]:
			for id in Divine.ORDER[g.domain]:
				if Divine.POWERS[id]["target"] == "hollow":
					_cast_on(id, best)
		var m: Dictionary = g.send_march("gather" if gather else "attack", best["id"], units,
				g.hero_home and not gather, path, info)
		if OS.get_environment("DEBUG") != "":
			print("    sent ", not m.is_empty(), " units ", units, " res ", best.get("res", ""), " amount ", g.site_state(best["id"]).get("amount", "?"))
		if m.is_empty():
			return
		stats["sent"] += 1


func _initialize() -> void:
	step = float(OS.get_environment("STEP")) if OS.get_environment("STEP") != "" else 5.0
	sessions = int(OS.get_environment("SESSIONS")) if OS.get_environment("SESSIONS") != "" else 5
	days = int(OS.get_environment("DAYS")) if OS.get_environment("DAYS") != "" else 56
	picks = OS.get_environment("PICKS") if OS.get_environment("PICKS") != "" else "0000"
	quiet = OS.get_environment("QUIET") != ""
	skill = int(OS.get_environment("SKILL")) if OS.get_environment("SKILL") != "" else 1
	if OS.get_environment("SESSIONS") == "":
		sessions = [4, 5, 6][skill]
	var dm := OS.get_environment("DOMAIN")
	domains = UnitDefs.DOMAIN_ORDER.duplicate() if dm == "all" else (Array(dm.split(",")) if dm != "" else ["ember"])
	if OS.get_environment("SEEDS") != "":   # SEEDS=1,2,3: every god with every seed (Ages with other luck)
		var runs: Array = []
		for sd in OS.get_environment("SEEDS").split(","):
			for d in domains:
				runs.append("%s:%s" % [d, sd])
		domains = runs


var s25_at := 0.0         # the game clock when the Sanctum reached 25 (finer than the day)


func _step() -> void:
	if s25_at == 0.0 and g.level("sanctum") >= 25:
		s25_at = g.clock
	# the weekly events follow the simulated days, not today's date (EVFREEZE=1: one window all Age, as before 22 Dec)
	g.event_clock = EVENT_EPOCH + (0.0 if OS.get_environment("EVFREEZE") != "" else float(g.clock))
	g._process(step)
	if Season.is_phase(g.day, "ascension"):
		held_min["gates"] += g.gates_held() * step / 60.0
		if g.held("heart") and g.gates_held() >= 2:
			held_min["heart"] += step / 60.0
	if g.build_queue.is_empty():
		idle_s += step
	if not g.defence_result.is_empty():
		if not g.defence_result["won"]:
			stats["raids_lost"] += 1
		g.defence_result = {}


## The first hour of a new realm, acted on every 5 s as a keen player would: every stretch over two minutes with
## nothing that could be started is printed, with what everything is waiting for.
func _first_hour(dm: String) -> void:
	seed(1)
	g._reset()
	g.new_game()
	g.tut = -1
	g.set_domain(dm)
	g.buildings = Buildings.START.duplicate()
	g.champion = Tutorial.first_champion(dm)
	g.champs = {g.champion: Champions.new_entry()}
	stats = STATS.duplicate()
	gen = WorldGen.new()
	print("\n===== first hour, %s =====" % dm)
	var idle_from := -1.0
	var t := 0.0
	var acts := 0
	while t < 3600.0:
		var before := _busy_sig()
		_session()
		if OS.get_environment("SPEND") != "":   # a player who spends what missions pay at once: Ichor and 1 h speed-ups too
			for j in g.build_queue.duplicate():
				var tg := "build:" + String(j["id"])
				if g.timer_left(tg) > 120.0 and g.ichor_cost(tg) <= g.ichor and g.finish_with_ichor(tg) == "":
					stats["hurries"] = int(stats.get("hurries", 0)) + 1
				elif g.timer_left(tg) > 600.0 and g.use_speedup(tg, "h1"):
					stats["hurries"] = int(stats.get("hurries", 0)) + 1
		var did := _busy_sig() != before
		if did:
			acts += 1
			if idle_from >= 0.0 and t - idle_from > WAIT:
				print("  wait %3.0f s from %s to %s | %s" % [t - idle_from, _mmss(idle_from), _mmss(t), _why])
			idle_from = -1.0
		elif idle_from < 0.0:
			idle_from = t
			_why = _waiting()
		g._process(5.0)
		t += 5.0
	if idle_from >= 0.0 and t - idle_from > WAIT:
		print("  wait %3.0f s from %s to the end | %s" % [t - idle_from, _mmss(idle_from), _why])
	print("FIRST HOUR %s: %d acting moments; stage %s, Sanctum %d, buildings %d, army %d, faith %d; missions %d (now %s), left: ichor %d, m5 %d, h1 %d" % [
			dm, acts, g.stage_name(), g.level("sanctum"), g.buildings.values().reduce(func(x, y): return x + y, 0), g.army_size(), g.faith_total,
			int(stats.get("missions", 0)), g.missions["id"], g.ichor, int(g.speedups["m5"]), int(g.speedups["h1"])])


var _why := ""
var WAIT := float(OS.get_environment("WAIT")) if OS.get_environment("WAIT") != "" else 120.0


func _mmss(t: float) -> String:
	return "%d:%02d" % [int(t) / 60, int(t) % 60]


func _busy_sig() -> String:
	return "%d|%d|%d|%d|%d|%d|%d|%d|%d" % [stats.get("hurries", 0) + stats.get("tidings", 0), stats["builds"], stats["research"], 0, 0 if OS.get_environment("CITY") != "" else stats["sent"], stats["casts"], stats["stars"],
			stats["gear"], stats["recruits"]]


func _waiting() -> String:
	var w := PackedStringArray()
	for j in g.build_queue:
		w.append("build %s %s" % [j["id"], _mmss(g.timer_left("build:" + j["id"]))])
	if g.build_queue.size() < g.builders():
		w.append("builder free: sanctum %s" % g.build_block("sanctum"))
	if not g.research_job.is_empty():
		w.append("research %s" % _mmss(g.timer_left("research")))
	w.append("train room %d, grain %d" % [g.march_cap() * g.march_slots() - g.army_size() - g.training.size(), int(g.resources["grain"])])
	w.append("marches %d/%d, army %d" % [g.marches.size(), g.march_slots(), g.army_size()])
	w.append("res T%d S%d" % [int(g.resources["timber"]), int(g.resources["stone"])])
	return ", ".join(w)


func _process(_d: float) -> bool:
	g = root.get_node("Game")
	if OS.get_environment("FIRST_HOUR") != "":
		if gen == null:
			g.battle_ready.connect(_resolve)
		for dm in domains:
			_first_hour(dm)
		return true
	if gen == null:
		g.battle_ready.connect(_resolve)
		g.raid_coming.connect(func(_r): stats["raids"] += 1)
		g.site_lost.connect(_site_lost)
		# nobody listens (22 Dec 2026): a sound takes random pitch and takes from the shared random numbers, and whether
		# it plays goes by the wall clock, so the same seed played out differently from run to run
		var sfx := root.get_node_or_null("Sfx")
		if sfx != null:
			sfx.set("_away", true)
	var dm: String = domains.pop_front()
	_play(dm)
	return domains.is_empty()


func _site_lost(id: String, _why: String) -> void:
	if id.begins_with("gate") or id == "heart":
		stats["gw_lost"] = int(stats.get("gw_lost", 0)) + 1


func _saga_step() -> String:
	if OS.get_environment("SAGADBG") != "":
		print("  chain ", g.saga["chain"], " ledger ", g.ledger.keys(), " gathers ", stats["gathers"], " sent ", stats["sent"])
	return str(int(g.saga["chain"].get(g.domain, {}).get("step", 0)))


func _say(t: String) -> void:
	if not quiet:
		print(t)


var run_seed := 1
const EVENT_EPOCH := 1797638400.0   # 19 Dec 2026, a Saturday (UTC)


func _play(dm: String) -> void:
	run_seed = int(OS.get_environment("SEED")) if OS.get_environment("SEED") != "" else 1
	if ":" in dm:
		run_seed = int(dm.get_slice(":", 1))
		dm = dm.get_slice(":", 0)
	seed(run_seed)
	g._reset()
	# timers _reset leaves alone (22 Dec 2026): without this an Age played after another had other storms and gate
	# raids than the same Age played alone (Tide seed 1: lost 97k v 145k alone, won 124k v 118k after Ember)
	for v in ["_tide_t", "_gate_t", "_heal_t", "_upkeep_t", "_faith_t", "_autosave_t"]:
		g.set(v, 0.0)
	Saga._t = 0.0
	g.event_clock = EVENT_EPOCH
	g.ledger = {}
	g.tut = -1
	g.playing = false
	g.set_domain(dm)
	g.champion = Tutorial.first_champion(dm)
	g.champs = {g.champion: Champions.new_entry()}
	g.army["EmberSapling"] = 1 if dm == "ember" else 0
	stats = STATS.duplicate()
	by_kind = {}
	goals = {}
	day0 = STATS.duplicate()
	reached = {}
	unreachable = {}
	held_min = {"heart": 0.0, "gates": 0.0}
	chapter_days = []
	s25_at = 0.0
	gen = WorldGen.new()
	Saga.patch_map(gen.sites, g.age)
	var nomore := OS.get_environment("NOMORE")   # measuring: NOMORE=tidings,ageev leaves the 21 Dec content out
	Tidings._all = Tidings.POOL.duplicate() if "tidings" in nomore else {}
	if "ageev" in nomore:
		g.saga["age_ev"] = [0, 1]
	var day_secs: float = g.DAY_LENGTH
	var session_at: Array = []
	for k in sessions:   # waking hours 8:00-23:00
		session_at.append(8.0 * 3600.0 + k * 15.0 * 3600.0 / maxf(1, sessions - 1))
	var t0 := Time.get_ticks_msec()
	var sanctum25 := 0
	var faith_day := 0
	print("\n===== %s, picks %s =====" % [dm, picks])
	for d in days:
		var t := 0.0
		idle_s = 0.0
		for sa in session_at:
			while t < float(sa):
				_step()
				t += step
			_session()
		while t < day_secs:
			_step()
			t += step
		_goals_today()
		g._day_t = 0.0
		g.day += 1
		var st: int = g.stage()
		for s in range(1, st + 1):
			if not reached.has(s):
				reached[s] = d + 1
		if sanctum25 == 0 and g.level("sanctum") >= 25:
			sanctum25 = d + 1
		if d + 1 in [7, 14, 21, 28, 35, 42, 49, 56]:
			_say("        attacks so far: %d, lost %d" % [stats["raids"], stats["raids_lost"]])
		_say("day %2d  %-9s faith %6d  sanctum %2d  army %4d  wounded %3d  grain %6d  upkeep %4d/h  ichor %4d  champ lv %d" % [
				d + 1, UnitDefs.STAGES[st], g.faith_total, g.level("sanctum"), g.army_size(),
				g.wounded.values().reduce(func(a, b): return a + b, 0), g.resources["grain"], g.upkeep(), g.ichor,
				int(g.champs[g.champion]["lv"])])
		var did := PackedStringArray()
		for k in STATS:
			if int(stats[k]) > int(day0[k]):
				did.append("%s %d" % [k, int(stats[k]) - int(day0[k])])
		day0 = stats.duplicate()
		_say("        todo day %2d %-12s +%d Faith, no build running %2.0f h | %s" % [d + 1, Season.phase(d + 1)["name"],
				g.faith_total - faith_day, idle_s / 3600.0, ", ".join(did)])
		faith_day = g.faith_total
		if d + 1 in [3, 7, 14, 21, 35, 56] and not quiet:
			_ledger(d + 1)
		_say("        res G %7d  T %7d  S %7d  O %7d  F %6d  | buildings sum %d" % [g.resources["grain"], g.resources["timber"],
				g.resources["stone"], g.resources["ore"], g.resources["faith"], g.buildings.values().reduce(func(a, b): return a + b, 0)])
	print("simulated %d days in %d s; stats %s" % [days, (Time.get_ticks_msec() - t0) / 1000, stats])
	var rank := 1
	for i in 3:
		if float(g.dominion["r%d" % i]) > float(g.dominion["you"]):
			rank += 1
	print("AGE %-8s skill %d seed %d rank %d %s  Dominion %d v %d/%d/%d  Heart %.0f h  Gates %.1f avg  crown %s  lords %d  sieges %d  claimed %d  saga %s" % [
			dm, skill, run_seed, rank, "WON" if rank == 1 else "lost", int(g.dominion["you"]), int(g.dominion["r0"]),
			int(g.dominion["r1"]), int(g.dominion["r2"]), held_min["heart"] / 60.0, held_min["gates"] / (12.0 * 1440.0),
			g.saga["crown"], stats["lords"], int(stats.get("saga_siege", 0)), int(stats.get("claim_dom", 0)), _saga_step()])
	print("GW %-8s seed %d  weak %d  busy %d  sent %d  army %d  strength %.0f  slots %d  cap %d  lost %d  gw lost %d" % [dm, run_seed, int(stats.get("gw_weak", 0)),
			int(stats.get("gw_busy", 0)), int(stats.get("godwell", 0)), g.army_size(), g.strength(g.army), g.march_slots(), g.march_cap(), stats["lost"], int(stats.get("gw_lost", 0))])
	var up := PackedStringArray()
	for id in Divine.ORDER[dm]:
		up.append("%s %.0f%%" % [id, 100.0 * int(stats.get("up_" + id, 0)) / maxf(1, int(stats.get("fights", 0)))])
	var sr := [0, 0, 0]
	for src in g.ledger:
		sr[0] += int(g.ledger[src].get("sigils", 0))
		sr[1] += int(g.ledger[src].get("relics", 0))
		sr[2] += int(g.ledger[src].get("ichor", 0))
	print("EARNED %-8s seed %d  Sigils %d  Relics %d  Ichor %d" % [dm, run_seed, sr[0], sr[1], sr[2]])
	for k in by_kind:
		var dd: Dictionary = by_kind[k][4]
		var ph := [0, 0, 0, 0]   # won on days 1-14, 15-35, 36-42, 43-54
		for d2 in dd:
			ph[0 if d2 <= 14 else (1 if d2 <= 35 else (2 if d2 <= 42 else 3))] += int(dd[d2])
		print("DAYS %-8s seed %d %s %s" % [dm, run_seed, k, JSON.stringify(dd)])
		print("KIND %-8s seed %d  %-9s won %d  Sigils %d  Relics %d  Faith %d  days %d, most a day %d, by phase %s, first day %d" % [dm, run_seed, k,
				by_kind[k][0], by_kind[k][1], by_kind[k][2], by_kind[k][3], dd.size(), dd.values().max(), ph, dd.keys().min()])
	print("GOALS %-8s seed %d  met of asked: %s  Deed Hollowbane %d  stage days %s" % [dm, run_seed, goals, int(g.saga["stats"].get("hunt", 0)), reached])
	print("EVENTS %-8s milestones claimed %s (of %d windows)" % [dm, [int(stats.get("ev0", 0)), int(stats.get("ev1", 0)), int(stats.get("ev2", 0)),
			int(stats.get("ev3", 0)), int(stats.get("ev4", 0))], days * 4 / 7])
	print("UP %-8s seed %d  battles %d  power working at the battle: %s" % [dm, run_seed, int(stats.get("fights", 0)), ", ".join(up)])
	var vw := PackedStringArray()
	for v in SagaMore.vows_of(dm):
		vw.append("%s %d/%d%s" % [v["id"], SagaMore.progress(g, v), int(v["n"]), " KEPT" if SagaMore.kept(g, v["id"]) else ""])
	print("VOWS %-8s %s  age events %d  chiefs %d  oaths2 %d  tidings %d" % [dm, ", ".join(vw), int(g.saga["stats"].get("age_ev", 0)),
			int(g.saga["stats"].get("chiefs", 0)), int(g.saga["stats"].get("oaths2", 0)), int(stats.get("tidings", 0))])
	var mc := Missions.current(g)
	print("MISSIONS %-8s claimed %d, chapters ended on days %s, now at %s (%d/%d) %s; Sanctum 25 after %.2f days" % [dm, int(stats.get("missions", 0)),
			chapter_days, mc["id"], int(mc["have"]), int(mc["need"]), mc["waiting"], s25_at / g.DAY_LENGTH])
	print("SUMMARY %-8s %s  Sapling %s  Awakened %s  Exalted %s  Ascendant %s  Sanctum 25 %s (ends at %d)  Faith %dk  raids %d lost %d  Dominion %d v %d" % [
			dm, picks, reached.get(1, "-"), reached.get(2, "-"), reached.get(3, "-"), reached.get(4, "-"),
			sanctum25 if sanctum25 > 0 else "-", g.level("sanctum"), g.faith_total / 1000, stats["raids"], stats["raids_lost"],
			int(g.dominion["you"]), int(g.dominion["r0"])])
