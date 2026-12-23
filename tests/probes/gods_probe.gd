extends SceneTree
## What each choice is worth in battle (not shipped): the same army fights the same enemies with one thing changed
## (a god body, an elite, a champion, an Aspect, a power), SEEDS times each with jittered places, and the table shows
## the mean margin: the share of our health left after a win, minus the share of theirs left after a loss.
## "eq" turns the margin into the attack bonus that would have done the same (measured on the same bench first).
## timeout 540 godot --headless --path . --fixed-fps 60 -s tests/probes/gods_probe.gd
##   ONLY=calib,bodies,saplings,elites,champs,aspects,powers,crowd,triangle,upkeep,siege (and hosts, scan, kin)   SEEDS=3   MATCH=<text in the label>
const T3 := {"Shieldwardens": 8, "Longbows": 6, "Knights": 4}
const T4 := {"Templars": 8, "Arbalests": 6, "DreadRiders": 4}
const T5 := {"Godguard": 8, "Starshot": 6, "Paragons": 4}
## The benches: an even fight for the army alone. level scales the Hollow's health and damage (UnitDefs.scale_hollow).
const HOLLOW_FOE := {"Husk": 10, "Stonegrub": 4, "HollowKnight": 5, "Rotwing": 5, "Dreamweaver": 2}
var seeds := 3
var rows: Array = []        # dictionaries, see _row()
var cur := {}
var game: Node
var f := 0
var t0 := 0
var setup := false
var start_hp := [0.0, 0.0]
var res := {}               # label -> [margins, wins, times]
var order: Array = []
var section := ""
var wall := 0


func _row(label: String, o: Dictionary) -> void:
	var m := OS.get_environment("MATCH")
	if m != "" and not label.contains(m):
		return
	if not order.has(label):
		order.append(label)
	for s in seeds:
		var r := {"label": label, "seed": s, "p": T3, "e": HOLLOW_FOE, "level": BENCH3, "domain": "ember", "body": "", "stage": 2,
				"champ": "", "lv": 1, "stars": 1, "aspects": {}, "fx": [], "kind": "lair", "mods": {}, "fmods": {}, "play": true,
				"ranks": {}}
		r.merge(o, true)
		rows.append(r)


func _both(label: String, a: Dictionary, b: Dictionary) -> void:
	for s in seeds:
		if not order.has(label):
			order.append(label)
		for side in [0, 1]:
			rows.append({"label": label, "seed": s, "p": a if side == 0 else b, "e": b if side == 0 else a, "level": BENCH3,
					"domain": "ember", "body": "", "stage": 2, "champ": "", "lv": 1, "stars": 1, "aspects": {}, "fx": [],
					"kind": "lair", "mods": {}, "fmods": {}, "play": false, "flip": side == 1, "ranks": {}})


func _fill(only: String) -> void:
	var all := only == ""
	if all or only.contains("calib"):
		_row("T3 alone", {})
		for a in [1.1, 1.2, 1.4, 1.8]:
			_row("T3 attack x%.1f" % a, {"mods": {"attack": a}})
	if only.contains("scan"):
		for lv in [10.0, 12.0, 14.0, 16.0]:
			_row("scan T3 v level %d" % lv, {"level": lv})
			_row("scan T5 v level %d" % (lv * 4), {"p": T5, "level": lv * 4.0})
	if all or only.contains("saplings"):
		for dm in UnitDefs.DOMAIN_ORDER:
			_row("sapling " + dm, {"p": {"Spearmen": 8, "Bowmen": 6, "Lancers": 4}, "e": {"Husk": 10, "Stonegrub": 4}, "level": 16.0,
					"extra": UnitDefs.DOMAINS[dm]["sapling"]})
		_row("sapling none", {"p": {"Spearmen": 8, "Bowmen": 6, "Lancers": 4}, "e": {"Husk": 10, "Stonegrub": 4}, "level": 16.0})
	if all or only.contains("bodies"):
		for st in [2, 4]:
			var army: Dictionary = T3 if st == 2 else T5
			var lv := BENCH3 if st == 2 else BENCH5
			_row("body none st%d" % st, {"p": army, "level": lv, "stage": st})
			for dm in UnitDefs.DOMAIN_ORDER:
				for b in UnitDefs.DOMAINS[dm]["bodies"]:
					_row("body %s st%d" % [b, st], {"p": army, "level": lv, "domain": dm, "body": b, "stage": st})
		_row("body Flameborn st2 no button", {"body": "Flameborn", "play": false})
	if all or only.contains("elites"):
		var base := {"Godguard": 6, "Starshot": 6, "Paragons": 6}
		_row("elite none (T5)", {"p": base, "level": BENCH5, "stage": 4})
		for dm in UnitDefs.DOMAIN_ORDER:
			var e: String = UnitDefs.DOMAINS[dm]["elite"]
			var rep: String = {"infantry": "Godguard", "archers": "Starshot", "cavalry": "Paragons", "siege": "Godguard"}[UnitDefs.TROOPS[e]["cls"]]
			var a := base.duplicate()
			a.erase(rep)
			a[e] = 6
			_row("elite %s for %s" % [e, rep], {"p": a, "level": BENCH5, "stage": 4, "domain": dm})
	if all or only.contains("champs"):
		_row("champ none", {})
		for c in UnitDefs.CHAMPION_ORDER:
			_row("champ %s (%s %s)" % [c, UnitDefs.CHAMPIONS[c]["rarity"], UnitDefs.CHAMPIONS[c]["skill"]],
					{"champ": c, "lv": 20, "domain": "none"})
	if all or only.contains("aspects"):
		for dm in UnitDefs.DOMAIN_ORDER:
			var b0: String = UnitDefs.DOMAINS[dm]["bodies"][0]
			_row("%s no Aspect" % dm, {"p": T5, "level": BENCH5X, "stage": 4, "domain": dm, "body": b0, "fx": Divine.ORDER[dm]})
			for st in [1, 3, 4]:
				for p in 2:
					_row("%s %s" % [dm, Divine.ASPECTS[dm][st][p]["name"]], {"p": T5, "level": BENCH5X, "stage": 4, "domain": dm,
							"body": b0, "aspects": {st: p}, "fx": Divine.ORDER[dm]})
	if all or only.contains("powers"):
		for dm in UnitDefs.DOMAIN_ORDER:
			for id in Divine.ORDER[dm]:
				_row("power %s" % id, {"p": T5, "level": BENCH5, "stage": 4, "domain": dm, "fx": [id]})
		_row("power none", {"p": T5, "level": BENCH5, "stage": 4})
	if all or only.contains("crowd"):
		for n in [8, 16, 40, 80]:
			_row("crowd %d of each v level 14" % n, {"p": {"Shieldwardens": n, "Longbows": n, "Knights": n}})
	if all or only.contains("late"):   # a whole Ascendant march against the Heart
		var march := {"Godguard": 90, "Starshot": 70, "Paragons": 60, "TitanEngine": 25}
		var o := {"p": march, "e": _garrison(18, "heart"), "level": 18.0, "kind": "heart", "stage": 4}
		_row("late: army alone", o)
		for c in ["Kael", "Corin", "Nerys", "Fenn", "Oona", "Toma", "Seraphine", "Hale", "Iria", "Kaya"]:
			_row("late: %s (%s %s) lv 60, 4 stars" % [c, UnitDefs.CHAMPIONS[c]["rarity"], UnitDefs.CHAMPIONS[c]["skill"]],
					o.merged({"champ": c, "lv": 60, "stars": 4, "domain": "none"}, true))
		for dm in UnitDefs.DOMAIN_ORDER:
			for b in UnitDefs.DOMAINS[dm]["bodies"]:
				_row("late: god %s" % b, o.merged({"domain": dm, "body": b}, true))
	if only.contains("hosts"):   # what the late game sends against what holds the Godwell
		var full := {"Godguard": 90, "Starshot": 70, "Paragons": 60, "TitanEngine": 25}
		var t4 := {"Templars": 90, "Arbalests": 70, "DreadRiders": 60, "SiegeTower": 25}
		var t3 := {"Shieldwardens": 80, "Longbows": 60, "Knights": 50, "Trebuchet": 10}
		for k in [["Gate", 14, "gate"], ["Heart", 18, "heart"], ["Pass 10", 10, "pass"], ["Behemoth", 12, "behemoth"], ["lair 12", 12, "lair"]]:
			for a in [["T3", t3, 2], ["T4", t4, 3], ["T5", full, 4]]:
				BEH = game.BEHEMOTH_HOST[a[2]]
				_row("%s v %s march of %d with god and champion" % [k[0], a[0], a[1].values().reduce(func(x, y): return x + y, 0)],
						{"p": a[1], "e": _garrison(k[1], k[2]), "level": float(k[1]), "kind": k[2], "stage": a[2], "body": "Flameborn",
						"champ": "Kael", "lv": 10 + 15 * (a[2] - 1), "stars": 3})
		for lv in [4, 6, 8, 10, 13, 16]:
			_row("lord level %d v T%d" % [lv, clampi(1 + lv / 4, 2, 5)], {"p": [{}, {}, {"Spearmen": 40, "Bowmen": 30, "Lancers": 25}, t3, t4, full][clampi(1 + lv / 4, 2, 5)],
					"e": game.lord_army(lv), "level": float(lv), "kind": "city", "stage": clampi(lv / 4, 1, 4), "body": "Flameborn", "champ": "Kael", "lv": 5 * lv, "stars": 3})
	if all or only.contains("triangle"):
		var t := {"inf": ["Militia", "Spearmen", "Shieldwardens", "Templars", "Godguard"],
				"cav": ["Outrider", "Lancers", "Knights", "DreadRiders", "Paragons"],
				"arc": ["Slinger", "Bowmen", "Longbows", "Arbalests", "Starshot"]}
		for k in 5:   # equal cost: 9 infantry = 8 cavalry = 8 archers
			_both("T%d infantry v cavalry" % (k + 1), {t["inf"][k]: 9}, {t["cav"][k]: 8})
			_both("T%d cavalry v archers" % (k + 1), {t["cav"][k]: 8}, {t["arc"][k]: 8})
			_both("T%d archers v infantry" % (k + 1), {t["arc"][k]: 8}, {t["inf"][k]: 9})
	if all or only.contains("upkeep"):
		var t2 := {"infantry": ["Militia", "Spearmen", "Shieldwardens", "Templars", "Godguard"],
				"cavalry": ["Outrider", "Lancers", "Knights", "DreadRiders", "Paragons"],
				"archers": ["Slinger", "Bowmen", "Longbows", "Arbalests", "Starshot"]}
		for c in t2:
			for k in 4:   # equal upkeep: n x tier the same on both sides
				_both("%s T%d v T%d, equal upkeep" % [c, k + 2, k + 1], {t2[c][k + 1]: int(round(10.0 * UnitDefs.upkeep(t2[c][k]) / UnitDefs.upkeep(t2[c][k + 1])))},
						{t2[c][k]: 10})
	if only.contains("kin"):   # named chiefs and broods against modest marches of the days their lairs come in reach
		var small := {"T2 24": {"Spearmen": 10, "Bowmen": 8, "Lancers": 6}, "T2 48": {"Spearmen": 20, "Bowmen": 16, "Lancers": 12},
				"T3 24": {"Shieldwardens": 10, "Longbows": 8, "Knights": 6}, "T3 48": {"Shieldwardens": 20, "Longbows": 16, "Knights": 12}}
		for a in small:
			for lv in ([7, 9] if a.begins_with("T2") else [8, 10, 11]):   # 9 and 10: the Tide or a wave on top; 11: an Age's own wave
				var gar := _garrison(lv, "lair")
				var o2 := {"p": small[a], "e": gar, "level": float(lv), "stage": 1 if a.begins_with("T2") else 2}
				_row("kin %s v Lv %d plain" % [a, lv], o2)
				for c in HollowKin.CHIEFS:
					if int(gar.get(c, 0)) > 0:
						_row("kin %s v Lv %d chief %s" % [a, lv, c], o2.merged({"chief": c}, true))
				if a.ends_with("24"):
					for b in HollowKin.BROOD_ORDER:
						_row("kin %s v Lv %d %s" % [a, lv, b], o2.merged({"brood": b}, true))
					_row("kin %s v Lv %d gilded HollowKnight, god and champion" % [a, lv], o2.merged({"brood": "gilded", "chief": "HollowKnight",
							"body": "Flameborn" if a.begins_with("T3") else "", "champ": "Kael", "lv": 8}, true))
	if all or only.contains("siege"):
		for kind in ["lair", "pass", "city"]:
			for k in 4:
				var base2: Dictionary = [{"Shieldwardens": 8, "Longbows": 6, "Knights": 4}, {"Shieldwardens": 8, "Longbows": 6, "Knights": 4, "Trebuchet": 2},
						{"Shieldwardens": 6, "Longbows": 5, "Knights": 3, "Trebuchet": 4}, {"Shieldwardens": 10, "Longbows": 8, "Knights": 4}][k]
				_row("%s: %s" % [kind, base2], {"p": base2, "kind": kind, "e": HOLLOW_FOE if kind != "city" else LORD, "level": BENCH3})


func _garrison(lv: int, kind: String) -> Dictionary:
	return game.garrison(lv, kind, BEH)


var BEH := 1.0
const BENCH3 := 14.0
const BENCH5 := 48.0
const BENCH5X := 60.0
const LORD := {"Shieldwardens": 7, "Longbows": 5, "Knights": 3}


func _initialize() -> void:
	seeds = int(OS.get_environment("SEEDS")) if OS.get_environment("SEEDS") != "" else 3
	wall = Time.get_ticks_msec()


func _start() -> void:
	cur = rows.pop_front()
	seed(cur["seed"] + 1)
	game._reset()
	game.tut = -1
	game.clock = 500000.0
	game.faith_total = UnitDefs.STAGE_FAITH[cur["stage"]] + 1
	game.buildings["sanctum"] = 25
	if cur["domain"] != "none":
		game.set_domain(cur["domain"])
	else:
		game.domain = "ember"
	if cur["body"] != "":
		game.god_body = cur["body"]
	elif cur["stage"] >= 2:
		pass
	game.aspects = cur["aspects"].duplicate()
	game.ranks = cur["ranks"].duplicate()
	if cur["champ"] != "":
		var c: Dictionary = Champions.new_entry()
		c["lv"] = cur["lv"]
		c["stars"] = cur["stars"]
		game.champs = {cur["champ"]: c}
		if cur["domain"] == "none":   # no Kinship for anybody: rarity and skill only
			game.domain = "tide" if UnitDefs.CHAMPIONS[cur["champ"]]["domain"] == "ember" else "ember"
	else:
		game.champs = {}
	for id in cur["fx"]:
		game.cast_power(id, {"id": "probe", "size": 0}, ["probe"])
	var am: Dictionary = game.army_mods(cur["champ"])
	if cur["body"] == "":   # no god on the field: its Aspect must not count
		am["attack"] = float(am["attack"]) / (1.05 if game.has_aspect("radiant") else 1.0)
	am["breach"] = minf(1.0, UnitDefs.breach(cur["p"], float(am["siege_dmg"])) + \
			(0.5 if cur["body"] != "" and game.has_aspect("kilnwalker") else 0.0))
	am.merge(cur["mods"], true)
	var fm: Dictionary = game.site_mod("probe")
	fm.merge(cur["fmods"], true)
	if cur.has("brood"):
		for k in ["hp", "dmg", "speed", "def"]:
			fm[k] = float(fm.get(k, 1.0)) * float(HollowKin.BROODS[cur["brood"]].get(k, 1.0))
	var foe: Dictionary = cur["e"].duplicate()
	if float(fm.get("knockout", 0.0)) > 0.0:
		for t in foe:
			foe[t] = maxi(0, int(foe[t]) - int(round(int(foe[t]) * float(fm["knockout"]))))
	game.pending_battle = {"march_id": -1, "camp": "probe", "level": cur["level"], "biome": "steppe", "site_kind": cur["kind"],
			"name": cur["label"], "tier": 1, "player": cur["p"].duplicate(), "hero": cur["body"] != "", "enemy": foe, "champion": cur["champ"],
			"foe_mods": fm, "army_mods": am}
	if cur.has("chief"):
		game.pending_battle["chief"] = {"kind": cur["chief"], "name": HollowKin.CHIEFS[cur["chief"]][0][0], "epithet": ""}
	setup = false
	change_scene_to_file("res://scenes/game/Battlefield.tscn")
	t0 = f


func _hp(sc: Node, team: int) -> float:
	var hp := 0.0
	for u in sc._units(team, true):
		hp += u.hp
	return hp


func _physics_process(_d: float) -> bool:
	f += 1
	if f == 1:
		game = root.get_node("Game")
		_fill(OS.get_environment("ONLY"))
		Engine.time_scale = 3.0
		_start()
		return false
	var sc := current_scene
	if sc == null or sc.name != "Battlefield" or f - t0 < 3:
		return false
	if not setup:
		setup = true
		if cur.has("extra"):
			sc._spawn(cur["extra"], 0, Vector3(0, 0, 4.0))
		# the enemies' level changes the strength of troops too on this bench
		for u in sc._units(0) + sc._units(1):
			u.position += Vector3(randf_range(-0.35, 0.35), 0, randf_range(-0.35, 0.35))
			u._cooldown = randf_range(0.0, 0.6)
		start_hp = [_hp(sc, 0), _hp(sc, 1)]
		return false
	if cur["play"] and cur["body"] == "Flameborn" and is_instance_valid(sc.hero) and sc.hero.alive and sc.hero.can_cast():
		var e: Unit = sc.hero.find_enemy(8.0)
		if e != null:
			sc.hero.cast_fire_at(e.global_position)
	if sc.over or sc.time > 200.0:
		var ours := _hp(sc, 0) / maxf(1.0, start_hp[0])
		var theirs := _hp(sc, 1) / maxf(1.0, start_hp[1])
		var margin := ours - theirs
		if cur.get("flip", false):
			margin = -margin
		var r: Array = res.get(cur["label"], [[], 0, []])
		r[0].append(margin)
		r[1] += 1 if margin > 0.0 else 0
		r[2].append(sc.time)
		res[cur["label"]] = r
		if rows.is_empty() or rows[0]["label"] != cur["label"]:
			_print(cur["label"])
		if rows.is_empty():
			game.pending_battle = {}
			print("total %d s" % ((Time.get_ticks_msec() - wall) / 1000))
			return true
		_start()
	return false


func _print(label: String) -> void:
	var r: Array = res[label]
	var mean := 0.0
	var t := 0.0
	for k in r[0].size():
		mean += r[0][k] / r[0].size()
		t += r[2][k] / r[0].size()
	var spread := 0.0
	for k in r[0].size():
		spread = maxf(spread, absf(r[0][k] - mean))
	print("%-46s margin %+.2f (+-%.2f)  won %d/%d  %3.0f s" % [label, mean, spread, r[1], r[0].size(), t])
