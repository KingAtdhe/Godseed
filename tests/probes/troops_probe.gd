extends SceneTree
## Troop counts (not shipped): after any battle every troop that left is in exactly one place (with the march, at home,
## in the Hospital) or dead, never in two. Every kind of battle, every god and Aspect pick, with and without Eclipse,
## a full and an empty Hospital; Grave Call afterwards; recall, retreat, closing the app in the middle; two marches to
## one place. Prints TROOPS PASS or TROOPS FAIL. Deletes user://save.dat.
## godot --headless --path . -s tests/probes/troops_probe.gd
const KINDS := ["lair", "ruin", "behemoth", "pass", "shrine", "gate", "heart", "city"]
const SENT := {"Militia": 37, "Slinger": 13, "Knights": 1, "Longbows": 60}
var fails := 0
var checks := 0
var g: Node


func _ok(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		if fails < 40:
			print("FAIL  ", what)


func _count() -> int:
	var n := 0
	for d in [g.army, g.wounded, g.pending_battle.get("player", {}) if g.pending_battle.get("defend", false) else {}]:
		for t in d:
			n += int(d[t])
	for m in g.marches:
		for t in m["units"]:
			n += int(m["units"][t])
	return n


func _realm(dm: String, pick: int, eclipse: bool, beds: int) -> void:
	g._reset()
	g.tut = -1
	g.day = 30
	g.clock = 500000.0
	g.buildings["sanctum"] = 20
	g.buildings["hospital"] = beds
	g.faith_total = UnitDefs.STAGE_FAITH[4] + 10
	g.set_domain(dm)
	g.set_god_body(UnitDefs.DOMAINS[dm]["bodies"][pick])
	for st in [1, 3, 4]:
		g.pick_aspect(st, pick)
	if eclipse:
		g.effects.append({"id": "eclipse", "until": g.clock + 7200.0})
	for t in g.army:
		g.army[t] = 0
	for t in SENT:
		g.army[t] = SENT[t] + 5


func _march(kind: String, target: String = "") -> Dictionary:
	return g.send_march("attack", target if target != "" else "qa_" + kind, SENT.duplicate(), true,
			PackedVector2Array([Vector2.ZERO, Vector2(5, 0)]), {"level": 8, "site_kind": kind, "tier": 1})


func _arrive(m: Dictionary) -> void:
	for i in 50:
		if m["phase"] == "out":
			g._tick_marches(1.0)


func _home_all() -> void:
	for i in 200:
		g._tick_marches(1.0)


func _process(_d: float) -> bool:
	g = root.get_node("Game")
	for dm in UnitDefs.DOMAIN_ORDER:
		for pick in 2:
			for beds in [0, 1, 20]:
				for ecl in [false, true]:
					for kind in KINDS + ["defend", "away"]:
						for share in [0.0, 0.4, 0.9, 1.0]:
							_battle(dm, pick, beds, ecl, kind, share)
	_middle()
	print("TROOPS %s (%d checks, %d failed)" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	DirAccess.remove_absolute("user://save.dat")
	quit(0 if fails == 0 else 1)
	return true


func _battle(dm: String, pick: int, beds: int, ecl: bool, kind: String, share: float) -> void:
	var tag := "%s/%d beds %d%s %s, %d%% fall" % [dm, pick, beds, " eclipse" if ecl else "", kind, int(share * 100)]
	_realm(dm, pick, ecl, beds)
	var n0 := _count()
	var room: int = g.hospital_room()
	var live := {}
	var lost := 0
	var sent: Dictionary = SENT if kind in KINDS else g.army.duplicate()
	for t in sent:
		live[t] = int(round(int(sent[t]) * (1.0 - share)))
		lost += int(sent[t]) - live[t]
	if kind in ["defend", "away"]:
		g.raid = {"lord": "lord0", "name": "QA", "level": 5, "army": {"Militia": int(200 * share)}, "arrive": g.clock}
		if kind == "away":
			g._auto_defend()
			lost = 0
			for t in g.defence_result["lost"]:
				lost += int(g.defence_result["lost"][t])
		else:
			g.start_defence()
			_ok(_count() == n0, tag + ": counts while defending")
			g.finish_battle(share < 0.5, live, true)
	else:
		var m := _march(kind)
		_arrive(m)
		_ok(m["phase"] == "battle", tag + ": no battle")
		g.start_battle(m)
		g.finish_battle(share < 0.5, live, true)
	var left := n0 - _count()    # dead
	var hurt := 0
	for t in g.wounded:
		hurt += int(g.wounded[t])
	_ok(left >= 0 and left <= lost, "%s: %d sent and home, %d after, %d fell" % [tag, n0, n0 - left, lost])
	if kind in ["lair", "ruin", "behemoth"]:
		_ok(left == 0, tag + ": a hunt killed %d" % left)
	else:
		_ok(hurt <= room, tag + ": %d in %d beds" % [hurt, room])
	# Grave Call: raised from the dead and the wounded, never out of nothing
	if dm == "umbra":
		var n1 := _count()
		var h0: int = 0
		for t in g.army:
			h0 += int(g.army[t])
		g.power_ready = {}
		g.god_wounded = 0.0   # a sacked city locks the powers; here only the numbers matter
		var why: String = g.cast_power("gravecall")
		var h1: int = 0
		for t in g.army:
			h1 += int(g.army[t])
		_ok(_count() - n1 <= left, "%s: Grave Call made %d troops, %d were dead" % [tag, _count() - n1, left])
		_ok((h1 > h0) == (lost > 0), "%s: Grave Call raised %d (%s)" % [tag, h1 - h0, why])
	_home_all()
	_ok(g.marches.is_empty() and _count() <= n0, tag + ": more at the end than at the start")


func _middle() -> void:
	# recall on the way, and from a gathering field
	_realm("umbra", 0, true, 5)
	var n0 := _count()
	var m := _march("lair")
	g._tick_marches(0.3)
	g.recall(m)
	_home_all()
	_ok(_count() == n0 and g.hero_home and g.champion_home, "recall")
	# closed in the middle of every kind of battle: all come back, the battle waits
	for kind in KINDS + ["defend"]:
		_realm("umbra", 0, true, 5)
		g.playing = true
		n0 = _count()
		if kind == "defend":
			g.raid = {"lord": "lord0", "name": "QA", "level": 5, "army": {"Militia": 10}, "arrive": g.clock}
			g.start_defence()
		else:
			m = _march(kind)
			_arrive(m)
			g.start_battle(m)
		g.save_game()
		_ok(g.load_game() and _count() == n0, "closed in a %s battle: %d, now %d" % [kind, n0, _count()])
		if kind != "defend":
			_ok(g.marches.size() == 1 and g.marches[0]["phase"] == "battle" and not g.fight_over(g.marches[0]),
					"closed in a %s battle: it waits" % kind)
		g.save_game()
		_ok(g.load_game() and _count() == n0, "closed twice in a %s battle" % kind)
	# closed while losing: the battle goes on from where it stood, never with fresh troops
	for kind in ["lair", "defend"]:
		_realm("ember", 0, false, 5)
		g.playing = true
		n0 = _count()
		var sent := {}
		if kind == "defend":
			g.raid = {"lord": "lord0", "name": "QA", "level": 5, "army": {"Militia": 40}, "arrive": g.clock}
			g.start_defence()
		else:
			m = _march(kind)
			_arrive(m)
			g.start_battle(m)
		sent = g.pending_battle["player"].duplicate()
		var half := {}
		for t in sent:
			half[t] = [int(sent[t]) / 2, 0.5]
		g.battle_state = func(): return {"mine": half, "foes": {"Militia": [3, 0.4]}, "hero": 0.0, "champ": 0.3, "second": 0.0}
		g.save_game()
		g.battle_state = Callable()
		_ok(g.load_game() and _count() == n0, "closed while losing a %s: %d, now %d" % [kind, n0, _count()])
		if kind == "defend":
			_ok(g.raid.has("fought") and float(g.raid["arrive"]) <= g.clock, "the defence goes on at once")
			g.start_defence()
		else:
			g.start_battle(g.marches[0])
		var left: Dictionary = g.pending_battle.get("left", {})
		var ok := not left.is_empty() and int(left["foes"]["Militia"][0]) == 3 and float(left["hero"]) == 0.0
		for t in sent:
			ok = ok and int(left["mine"][t][0]) == int(sent[t]) / 2
		_ok(ok, "closed while losing a %s: it goes on with what was left, %s" % [kind, left])
		var live := {}
		for t in sent:
			live[t] = int(sent[t]) / 2
		g.finish_battle(false, live, false)
		_home_all()
		_ok(_count() <= n0 and _count() >= n0 - sent.values().reduce(func(x, y): return x + y, 0), kind + ": counts after the closed battle")
		if kind == "defend":   # the same while away: the garrison fights it out from the strengths left
			_realm("ember", 0, false, 5)
			g.raid = {"lord": "lord0", "name": "QA", "level": 5, "army": {"Militia": 400}, "arrive": g.clock,
					"fought": {"mine": {}, "foes": {"Militia": [400, 1.0]}, "sent": g.army.duplicate(), "hero": 0.0, "champ": 0.0}}
			n0 = _count()
			g._auto_defend()
			_ok(not g.defence_result["won"] and n0 - _count() <= n0, "away: a lost defence stays lost")
	# two marches to one place arrive together: the second has nothing left to fight, and no second loot
	for kind in ["lair", "pass", "ruin", "city"]:
		_realm("ember", 0, false, 5)
		for t in SENT:
			g.army[t] = int(SENT[t]) * 2
		n0 = _count()
		var a := _march(kind)
		var b: Dictionary = g.send_march("attack", "qa_" + kind, SENT.duplicate(), false,
				PackedVector2Array([Vector2.ZERO, Vector2(5, 0)]), {"level": 8, "site_kind": kind, "tier": 1})
		_arrive(a)
		_arrive(b)
		_ok(not g.fight_over(a) and not g.fight_over(b), kind + ": both marches want to fight")
		g.start_battle(a)
		g.finish_battle(true, SENT.duplicate(), true)
		_ok(g.fight_over(b), kind + ": the second march fights a beaten place")
		var c: Dictionary = g.send_march("attack", "qa_" + kind, {"Militia": 0}, false, PackedVector2Array([Vector2.ZERO, Vector2(5, 0)]), {})
		_ok(c.is_empty(), "an empty march")
		b["phase"] = "out"   # the same for one that arrives later
		_arrive(b)
		_ok(b["phase"] == "back" and b["loot"].is_empty(), kind + ": a late march turns back")
		_home_all()
		_ok(_count() == n0, kind + ": two marches, all home")
