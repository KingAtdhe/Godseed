extends SceneTree
## Writes the rules of the game (buildings, troops, costs, times, power, loot, the season) as one JSON file for the
## online world's server, so both play by the same numbers: server/rules/rules.json. Every table is asked from the
## game's own classes, level by level; the server holds no formula of its own for them. The "golden" part is a set of
## defences fought by Game._auto_defend, which the server's battle must repeat to the last troop.
##
## Run it with server/tools/export_rules.sh (works in a checkout without art). TestRulesMatchGame in server/rules
## runs it again and fails when the file and the game have drifted apart.
##   godot --headless --path . -s tools/export_rules.gd -- <out.json>

const LAIR_MAX := 16


func _init() -> void:
	process_frame.connect(_go, CONNECT_ONE_SHOT)


func _go() -> void:
	var out := "res://server/rules/rules.json"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	var g = load("res://scripts/game/game_state.gd").new()
	var d := {
		"note": "Made by tools/export_rules.gd from the game's classes. Do not edit by hand.",
		"version": 1,
		"resources": g.RES,
		"troop_order": UnitDefs.TROOP_ORDER, "troops": _troops(g),
		"buildings": _buildings(), "class_building": Buildings.CLASS_BUILDING, "start_buildings": Buildings.START,
		"max_level": Buildings.MAX_LEVEL,
		"research_order": Buildings.RESEARCH_ORDER, "research": _research(),
		"domains": UnitDefs.DOMAIN_ORDER, "stages": UnitDefs.STAGES, "stage_faith": UnitDefs.STAGE_FAITH,
		"start": _start(g), "city": _city(g), "hollow": _hollow(g), "lairs": _lairs(g), "season": _season(),
		"battle": {"god_worth": g.GOD_WORTH, "champion_worth": g.CHAMPION_WORTH, "level_worth": _level_worth(),
				"win_share": 0.15, "lose_share": 0.3, "max_share": 0.45, "field_wounded": 0.6, "plunder": 0.25,
				"faith_lost": 0.1, "line": UnitDefs.LINE},
		"world": {"march_speed": g.MARCH_SPEED, "tile": Divine.TILE, "scout_speed": 2.5, "scout_tower": 0.05,
				"node_respawn": g.NODE_RESPAWN, "lair_respawn": g.LAIR_RESPAWN, "node_levels": WorldGen.NODE_LEVELS,
				"lair_levels": WorldGen.LAIR_LEVELS, "node_size": range(0, 7).map(func(l): return 500 + l * 350),
				"gather_base_secs": 8.0, "gather_per_sec": 60.0, "sectors": WorldGen.SECTORS.map(func(s): return s["biome"]),
				"scout_cost": g.SCOUT_COST, "hero_recovery": g.HERO_RECOVERY, "wound_secs": g.WOUND_SECS,
				"shield_secs": g.SHIELD_SECS, "day_length": g.DAY_LENGTH, "mail_keep": g.MAIL_KEEP},
		"golden": _golden(),
		"places": _places(g), "champions": _champions(), "gods": _gods(g), "rites": _rites(), "behemoth": _behemoth(g),
		"shop": _shop(g),
	}
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f == null:
		printerr("cannot write ", out)
		quit(1)
		return
	f.store_string(JSON.stringify(d, "\t", true) + "\n")
	f.close()
	print("rules written: ", out)
	g.free()
	quit()


func _troops(g) -> Dictionary:
	var out := {}
	for t in UnitDefs.TROOP_ORDER:
		var d: Dictionary = UnitDefs.TROOPS[t]
		var cost: Dictionary = g.COST[t].duplicate()
		var secs: float = cost["time"]
		cost.erase("time")
		out[t] = {"name": d["name"], "cls": d["cls"], "tier": d["tier"], "cost": cost, "time": secs,
				"carry": g.CARRY[t], "upkeep": UnitDefs.upkeep(t), "weight": UnitDefs.weight(t),
				"speed": UnitDefs.troop_stats(t)["speed"], "def": UnitDefs.troop_stats(t)["def"], "elite": d.get("elite", ""), "special": d.get("special", false)}
	return out


func _buildings() -> Dictionary:
	var out := {}
	for id in Buildings.DEFS:
		var d: Dictionary = Buildings.DEFS[id]
		var lv := {"cost": [], "time": [], "rate": [], "store": []}
		for l in Buildings.MAX_LEVEL + 1:   # index = level; level 1 of a building that is not there from the start
			lv["cost"].append(Buildings.build_cost(id, l) if l > 0 else {})
			lv["time"].append(Buildings.build_time(id, l) if l > 0 else 0.0)
			lv["rate"].append(Buildings.rate(id, l))
			lv["store"].append(Buildings.storage(id, l))
		out[id] = {"name": d["name"], "group": d["group"], "stage": d["stage"], "domain": d.get("domain", ""),
				"cls": d.get("cls", ""), "out": d.get("out", ""), "levels": lv}
	return out


func _research() -> Dictionary:
	var out := {}
	for id in Buildings.RESEARCH:
		var d: Dictionary = Buildings.RESEARCH[id]
		out[id] = {"name": d["name"], "tree": d["tree"], "domain": d.get("domain", ""), "per": d["per"],
				"cost": range(0, 6).map(func(l): return Buildings.research_cost(l) if l > 0 else {}),
				"time": range(0, 6).map(func(l): return Buildings.research_time(l) if l > 0 else 0.0)}
	return out


func _start(g) -> Dictionary:
	g._reset()
	var army := {}
	for t in g.army:
		if int(g.army[t]) > 0:
			army[t] = g.army[t]
	return {"resources": g.resources, "army": army}


## What a level of a building does, asked from the game with nothing else built.
func _by_level(g, id: String, f: Callable) -> Array:
	g._reset()
	g.champion_home = false
	var out := []
	for l in Buildings.MAX_LEVEL + 1:
		g.buildings = {id: l}
		out.append(f.call())
	g._reset()
	return out


func _city(g) -> Dictionary:
	g._reset()
	var slots := []
	for s in 5:
		g.faith_total = UnitDefs.STAGE_FAITH[s]
		g.buildings["sanctum"] = 25
		slots.append(g.march_slots())
	return {
		"march_slots": slots,
		"march_cap": _by_level(g, "warcamp", func(): return g.march_cap()),
		"hospital": _by_level(g, "hospital", func(): return g.hospital_room()),
		"wall_guard": _by_level(g, "walls", func(): return g.wall_guard()),
		"protected": _by_level(g, "storehouse", func(): return g.protected_res()),
		"warning": _by_level(g, "watchtower", func(): return g.warning_secs()),
		"train_speed": _by_level(g, "barracks", func(): return g.class_speed("Militia")),
		"heal_speed": range(0, Buildings.MAX_LEVEL + 1).map(func(l): return 1.0 + 0.1 * l),
		"heal_time": 0.5, "heal_cost": 0.25, "grove_heal_speed": 2.0, "greatforge_breach": 1.05, "harbor_march": 1.1,
		"novice_secs": g.NOVICE_SECS, "novice_builders": 3, "second_builder_days": 7,
		"timer_caps": [[1800.0, 60.0], [g.DAY_LENGTH, 1800.0]],
	}


func _hollow(g) -> Dictionary:
	var out := {}
	for id in UnitDefs.HOLLOW:
		out[id] = {"name": UnitDefs.HOLLOW[id]["name"], "weight": UnitDefs.weight(id), "boss": UnitDefs.is_boss(id)}
	return out


func _level_worth() -> Array:
	return range(0, 21).map(func(l): return UnitDefs.level_worth(l))


func _lairs(g) -> Array:
	var out := []
	for l in LAIR_MAX + 1:
		out.append({} if l == 0 else {"garrison": g.garrison(l), "loot": g.loot(l), "strength": g.strength(g.garrison(l), l)})
	return out


func _season() -> Dictionary:
	return {"length": Season.LENGTH, "outer_pass_day": Season.OUTER_PASS_DAY, "inner_day": Season.INNER_DAY,
			"ages": Season.AGES, "age_order": Season.AGE_ORDER, "tide_level_up": Season.TIDE_LEVEL_UP, "tide_respawn": Season.TIDE_RESPAWN,
			"tide_raid_every": Season.TIDE_RAID_EVERY, "horde_level": Season.HORDE_LEVEL, "horde_share": Season.HORDE_SHARE,
			"horde_reward": range(1, 8).map(func(d): return Season.horde_reward(35 + d)), "rewards": Season.REWARDS,
			"phases": Season.PHASES.map(func(p): return {"id": p["id"], "from": p["from"], "to": p["to"]})}


# ------------------------------------------------------------------------------------------------ what alliances hold

func _places(g) -> Dictionary:
	var out := {}
	for k in [["pass1", "pass", 6], ["pass2", "pass", 10], ["shrine", "shrine", 8], ["gate", "gate", Season.GATE_LEVEL], ["heart", "heart", Season.HEART_LEVEL]]:
		var a: Dictionary = g.garrison(k[2], k[1])
		out[k[0]] = {"level": k[2], "garrison": a, "strength": g.strength(a, k[2]), "walls": UnitDefs.walls(k[1], k[2]),
				"loot": g.spoils({"site_kind": k[1], "level": k[2]})}
	out["shrine"]["faith_hour"] = g.SHRINE_FAITH
	return out


func _champions() -> Dictionary:
	var out := {}
	for id in UnitDefs.CHAMPION_ORDER:
		var c: Dictionary = UnitDefs.CHAMPIONS[id]
		out[id] = {"name": c["name"], "domain": c["domain"], "rarity": c["rarity"], "skill": c["skill"]}
	var first := {}
	for dm in UnitDefs.DOMAIN_ORDER:
		first[dm] = Tutorial.first_champion(dm)
	return {"order": UnitDefs.CHAMPION_ORDER, "list": out, "first": first, "max_level": Champions.MAX_LV, "max_stars": Champions.MAX_STARS,
			"recruit": Champions.RECRUIT, "star_cost": Champions.STAR_COST, "rarity": UnitDefs.RARITY,
			"xp_need": range(0, Champions.MAX_LV + 1).map(func(l): return Champions.xp_need(l)),
			"xp_won": Champions.battle_xp(1, true), "xp_lost": Champions.battle_xp(1, false),
			"gear_cost": range(0, 6).map(func(t): return Champions.gear_cost(t) if t > 0 else {}),
			"forge_needed": range(0, 6).map(func(t): return Champions.forge_needed(t) if t > 0 else 0),
			"slots": Champions.SLOTS, "talents": Champions.TALENTS, "talent_from": Champions.TALENT_FROM, "talent_max": Champions.TALENT_MAX,
			"passives": Champions.PASSIVES, "kinship": Champions.KINSHIP, "set_power": Champions.SET_POWER, "charm_attack": 0.02,
			"level_power": 0.02, "star_power": 0.1, "armor_power": 0.1, "weapon_power": 0.08, "reset_ichor": 50}


func _gods(g) -> Dictionary:
	var asp := {}
	for dm in Divine.ASPECTS:
		asp[dm] = {}
		for st in Divine.ASPECTS[dm]:
			asp[dm][str(st)] = Divine.ASPECTS[dm][st].map(func(a): return {"id": a["id"], "amt": a["amt"]})
	var pw := {}
	for id in Divine.POWERS:
		var p: Dictionary = Divine.POWERS[id]
		pw[id] = {"domain": p["domain"], "stage": p["stage"], "hours": p["hours"], "mins": p["mins"], "target": p["target"], "area": p.get("area", 0), "amt": p["amt"]}
	var bodies := {}
	for dm in UnitDefs.DOMAINS:
		bodies[dm] = UnitDefs.DOMAINS[dm]["bodies"]
	return {"aspects": asp, "powers": pw, "power_order": Divine.ORDER, "bodies": bodies, "grave_mins": Divine.GRAVE_MINS,
			"worldsmith_mins": Divine.WORLDSMITH_MINS, "rank_cost": g.RANK_COST, "rebirths": 1}


func _rites() -> Dictionary:
	var pool := {}
	for id in Rites.POOL:
		var d: Dictionary = Rites.POOL[id]
		pool[id] = {"event": d["event"], "goal": d["goal"], "grow": d["grow"], "stage": d.get("stage", 0), "needs": d.get("needs", "")}
	var pay := []
	var all := []
	for st in 5:
		pay.append(range(0, 26).map(func(l): return Rites.reward(st, l)))
		all.append(range(0, 26).map(func(l): return Rites.bonus(st, l)))
	return {"pool": pool, "order": Rites.POOL.keys(), "per_day": Rites.PER_DAY, "reward": pay, "bonus": all}


func _behemoth(g) -> Dictionary:
	var by := []
	for st in 5:
		var a: Dictionary = g.garrison(12, "behemoth", g.BEHEMOTH_HOST[st])
		var l: Dictionary = g.loot(12, "behemoth", g.BEHEMOTH_HOST[st])
		for r in l:
			l[r] = int(int(l[r]) * g.BEHEMOTH_PRIZE)
		for b in UnitDefs.BEHEMOTHS:   # which one comes today is the server's to say
			a.erase(b)
		var full := a.duplicate()
		full[UnitDefs.BEHEMOTHS[0]] = 1
		by.append({"host": a, "strength": g.strength(full, 12), "loot": l})
	return {"level": 12, "names": UnitDefs.BEHEMOTHS, "by_stage": by, "weekend": Events.BEHEMOTH_RAID}


func _shop(g) -> Dictionary:
	var steps := []
	for n in range(0, SeasonPass.STEPS + 1):
		steps.append({} if n == 0 else {"free": SeasonPass.gift(n, false), "paid": SeasonPass.gift(n, true)})
	var store = load("res://scripts/game/store.gd")
	var looks := {}
	for b in store.BANNERS:
		if int(store.BANNERS[b][1]) > 0:
			looks["banner:" + b] = int(store.BANNERS[b][1])
	for t in Trails.DEFS:
		if int(Trails.DEFS[t]["cost"]) > 0:
			looks["trail:" + t] = int(Trails.DEFS[t]["cost"])
	return {"products": store.PRODUCTS, "ichor_looks": looks, "teen_cap": store.TEEN_CAP, "tithe_days": store.TITHE_DAYS, "tithe_ichor": store.TITHE_ICHOR,
			"pact_builder_days": 7, "speedups": g.SPEEDUPS, "ichor_week_mins": g.ICHOR_WEEK_MINS,
			"pass": {"steps": steps, "step": SeasonPass.STEP, "rite": SeasonPass.RITE, "rites": SeasonPass.RITES}}


# ------------------------------------------------------------------------------------------------ golden battles

func _golden() -> Array:
	var out := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 2612
	var pool: Array = UnitDefs.TROOP_ORDER
	for i in 60:
		var g = load("res://scripts/game/game_state.gd").new()
		g._reset()
		g.clock = 300000.0
		for t in g.army:
			g.army[t] = 0
		var home := {}
		var foes := {}
		for k in 1 + rng.randi() % 5:
			home[pool[rng.randi() % pool.size()]] = 1 + rng.randi() % 400
			foes[pool[rng.randi() % pool.size()]] = 1 + rng.randi() % 400
		for t in home:
			g.army[t] = home[t]
		var lv := {"walls": rng.randi() % 26, "hospital": rng.randi() % 26, "storehouse": rng.randi() % 26, "sanctum": 25}
		g.buildings = lv.duplicate()
		g.age = "plenty"
		g.hero_home = rng.randi() % 2 == 0
		g.champion_home = i % 2 == 1   # every second one with a champion in the lead, some with Aspects
		var ch: Dictionary = g.champs[g.champion]
		if g.champion_home:
			ch["stars"] = 1 + rng.randi() % 5
			ch["gear"]["charm"] = rng.randi() % 6
			ch["talents"] = {"vanguard": rng.randi() % 6, "bulwark": rng.randi() % 6, "stalwart": rng.randi() % 6, "mender": rng.randi() % 6,
					"quartermaster": rng.randi() % 6}
		g.aspects = {1: rng.randi() % 2} if i % 3 == 0 else {}
		g.research = {"drill": rng.randi() % 6, "plate": rng.randi() % 6, "emberforged": rng.randi() % 6}
		g.faith_total = 3000 + rng.randi() % 100000
		for r in ["grain", "timber", "stone", "ore"]:
			g.resources[r] = rng.randi() % 300000
		var before: Dictionary = g.resources.duplicate()
		var faith: int = g.faith_total
		var strong: float = g.defence_strength(home)
		g.raid = {"lord": "x", "name": "x", "level": 9, "army": foes.duplicate(), "arrive": 0.0}
		g._auto_defend()
		var res: Dictionary = g.defence_result
		out.append({"home": home, "foes": foes, "levels": lv, "god_home": g.hero_home, "research": g.research,
				"champion_home": g.champion_home, "champion": ch, "aspects": {"1": g.aspects[1]} if g.aspects.has(1) else {},
				"resources": before, "faith": faith, "ours": strong, "theirs": g.strength(foes),
				"won": res["won"], "lost": res["lost"], "wounded": g.wounded, "plunder": res["plunder"],
				"faith_lost": res.get("faith_lost", 0)})
		g.free()
	return out
