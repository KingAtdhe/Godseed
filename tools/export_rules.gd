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
				"speed": UnitDefs.troop_stats(t)["speed"], "elite": d.get("elite", ""), "special": d.get("special", false)}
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
			"ages": Season.AGES, "age_order": Season.AGE_ORDER,
			"phases": Season.PHASES.map(func(p): return {"id": p["id"], "from": p["from"], "to": p["to"]})}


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
		g.champion_home = false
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
				"resources": before, "faith": faith, "ours": strong, "theirs": g.strength(foes),
				"won": res["won"], "lost": res["lost"], "wounded": g.wounded, "plunder": res["plunder"],
				"faith_lost": res.get("faith_lost", 0)})
		g.free()
	return out
