extends SceneTree
## Rewards that could be farmed, paid twice or leave a stock below zero (not shipped, design 22 Dec 2026).
##   1. fuzz: every god at five days of an Age, rich and poor, does random things a player can do (tidings, rites,
##      claims of every kind, letters, builds, research, training, speed-ups, Ichor, stars, gear, powers, truces, battles
##      won and lost, saves); after each step no stock is below zero, and every claim made a second time pays nothing.
##   2. a chief beaten today is gone until tomorrow; the moneylender only comes while he can be paid back in the same
##      Age; a tiding whose map event is on already is not drawn, and says so when it is on by the time it is answered.
##   3. a table: what each chapter's mission pays against a Rite of the same day (scale), and the first hour's speed-ups.
## STEPS=600 a run. Prints REWARDS PASS or REWARDS FAIL.
## XDG_DATA_HOME=/tmp/x godot --headless --path . --fixed-fps 30 -s tests/probes/rewards_probe.gd
var g: Node
var fails := 0
var f := 0
var twice := 0
var tried := {}
const DAYS := [[3, 5, 1], [12, 10, 2], [25, 15, 3], [39, 20, 4], [48, 24, 4]]   # day, Sanctum, stage


func _ok(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += 0 if ok else 1


func _setup(dm: String, day: int, sanctum: int, st: int, rich: bool) -> void:
	g._reset()
	g.tut = -1
	g.set_domain(dm)
	g.champion = Tutorial.first_champion(dm)
	g.champs = {g.champion: Champions.new_entry()}
	g.day = day
	g.clock = (day - 1) * 86400.0 + 3600.0
	g.event_clock = 1797638400.0 + day * 86400.0
	g.playing = false
	for id in Buildings.DEFS:
		if not Buildings.DEFS[id].has("domain") or Buildings.DEFS[id]["domain"] == dm:
			g.buildings[id] = maxi(1, sanctum - 2)
	g.buildings["sanctum"] = sanctum
	g.faith_total = UnitDefs.STAGE_FAITH[st] + 10
	g.army["Militia"] = 80
	g.army["Spearmen"] = 60
	g.wounded = {"Militia": 12}
	g.resources = {"grain": 300000, "timber": 300000, "stone": 100000, "ore": 50000, "faith": 60000} if rich else \
			{"grain": 40, "timber": 25, "stone": 5, "ore": 3, "faith": 2}
	g.ichor = 500 if rich else 3
	g.sigils = 60 if rich else 1
	g.relics = 60 if rich else 1
	g.saga = Saga.fresh()
	g.missions = Missions.fresh()
	Saga.map.clear()
	Saga.patch_map(WorldGen.island().sites, g.age)


## Everything a reward can pay, in one number each.
func _worth() -> Dictionary:
	var w := {"ichor": g.ichor, "sigils": g.sigils, "relics": g.relics, "champs": g.champs.size(), "faith_total": g.faith_total,
			"you": int(g.dominion["you"]), "army": g.army_size()}
	for r in g.RES:
		w[r] = int(g.resources[r])
	for k in g.SPEEDUPS:
		w[k] = int(g.speedups[k])
	return w


func _below_zero() -> String:
	for r in g.RES:
		if int(g.resources[r]) < 0:
			return r
	for k in g.speedups:
		if int(g.speedups[k]) < 0:
			return k
	for t in g.army:
		if int(g.army[t]) < 0:
			return "army " + t
	for t in g.wounded:
		if int(g.wounded[t]) < 0:
			return "wounded " + t
	if g.ichor < 0 or g.sigils < 0 or g.relics < 0:
		return "ichor %d sigils %d relics %d" % [g.ichor, g.sigils, g.relics]
	for k in g.dominion:
		if float(g.dominion[k]) < 0.0:
			return "dominion " + k
	for id in g.champs:
		if int(g.champs[id]["xp"]) < 0 or Champions.talent_points(g.champs[id]) < 0:
			return "champion " + id
	return ""


## Claims, then claims the very same again: the second time must pay nothing.
func _claim_twice(what: String, c: Callable) -> void:
	var w0 := _worth()
	c.call()
	var w1 := _worth()
	tried[what] = int(tried.get(what, 0)) + (1 if w1 != w0 else 0)
	c.call()
	if _worth() != w1:
		twice += 1
		_ok(false, "%s paid twice: %s -> %s" % [what, w1, _worth()])


func _step() -> void:
	match randi() % 17:
		0:
			var ids: Array = Tidings.all().keys()
			var m: Dictionary = Tidings.send(g, ids[randi() % ids.size()])
			var i := randi() % 2
			_claim_twice("tiding", func(): Tidings.answer(g, m, i))
			_claim_twice("tiding, the other answer", func(): Tidings.answer(g, m, 1 - i))
		1:
			g.claim_rites_bonus()
			for r in g.rites_today():
				r["n"] = int(r["goal"]) if randf() < 0.5 else int(r["n"])
			for i in g.rites_today().size():
				if int(g.rites_today()[i]["n"]) >= int(g.rites_today()[i]["goal"]):
					g.claim_rite(i)
					_claim_twice("rite again", func(): g.claim_rite(i))
			_claim_twice("rites bonus", func(): g.claim_rites_bonus())
		2:
			g.event_points += 100.0
			for i in Events.MILESTONES.size():
				_claim_twice("event milestone", func(): g.claim_event(i))
		3:
			var tabs: Array = Saga.tabs(g)
			if tabs.is_empty():
				return
			var tab: String = tabs[randi() % tabs.size()]
			for q in g.saga["weekly"] + g.saga["orders"]:
				q["n"] = int(q["goal"]) if randf() < 0.4 else int(q["n"])
			for r in Saga.rows(g, tab):
				var key: String = r["key"]
				if key != "":
					_claim_twice("saga " + tab, func(): Saga.claim(g, key))
		4:
			for m in g.mail.slice(0, 6):
				var id := int(m["id"])
				_claim_twice("letter", func(): g.claim_mail(id))
		5:
			Missions.tick(g)
			var d := Missions._def(g)
			if not d.is_empty() and g.missions["on"]:
				g.missions["ok"] = true
			var was := String(g.missions["id"])
			var w0 := _worth()
			Missions.claim(g)
			tried["mission"] = int(tried.get("mission", 0)) + (1 if _worth() != w0 else 0)
			if was != "" and String(g.missions["id"]) == was and _worth() != w0:
				_ok(false, "mission %s paid and is still open" % was)
			if g.missions["ok"]:
				_ok(false, "the next mission %s starts as met" % g.missions["id"])
		6:
			g.start_build(Buildings.DEFS.keys()[randi() % Buildings.DEFS.size()])
		7:
			g.start_research(Buildings.RESEARCH.keys()[randi() % Buildings.RESEARCH.size()])
		8:
			g.train(g.TROOPS[randi() % g.TROOPS.size()], 1 + randi() % 5)
		9:
			var tg: Array = ["training", "research"] + g.build_queue.map(func(j): return "build:" + String(j["id"]))
			var t: String = tg[randi() % tg.size()]
			if randf() < 0.5:
				g.use_speedup(t, ["m5", "h1", "h8"][randi() % 3])
			else:
				g.finish_with_ichor(t)
		10:
			g.star_up(g.champion)
			g.forge_gear(g.champion, Champions.SLOTS[randi() % Champions.SLOTS.size()])
			g.recruit(UnitDefs.CHAMPION_ORDER[randi() % UnitDefs.CHAMPION_ORDER.size()])
			g.reset_talents(g.champion)
		11:
			var pid: String = Divine.ORDER[g.domain][randi() % 3]
			g.cast_power(pid, {"id": "outer_lair1", "size": 0}, ["outer_lair1"])
			g.buy_rank(pid)
		12:
			for m in g.mail:
				if m.get("kind", "") == "truce":
					_claim_twice("truce", func(): Saga.answer_truce(g, m, true))
		13:
			_battle()
		14:
			g._process(randf() * 3600.0)
		15:
			g.collect_all()
			_claim_twice("collect again", func(): g.collect_all())
		16:
			for i in 3:
				g._process(60.0)


## A march fights at a random place or map event and comes home.
func _battle() -> void:
	var ids: Array = Saga.map.keys()
	var id: String = ids[randi() % ids.size()]
	var kind: String = Saga.map[id]["kind"]
	var ev := ""
	for k in ["wander", "caravan", "siege"]:
		if not g.saga[k].is_empty() and randf() < 0.7:
			id = g.saga[k]["site"]
			kind = Saga.map[id]["kind"]
			ev = k
	if ev == "" and kind in ["node", "home"]:
		return
	var units := {"Militia": mini(10, int(g.army["Militia"])), "Spearmen": mini(10, int(g.army["Spearmen"]))}
	var m: Dictionary = g.send_march("attack", id, units, false, PackedVector2Array([Vector2.ZERO, Vector2(5, 5)]),
			{"level": int(Saga.map[id]["level"]), "site_kind": kind, "name": id, "event": ev, "biome": "grass", "tier": 1})
	if m.is_empty():
		return
	g.start_battle(m)
	var surv := {}
	for t in units:
		surv[t] = randi() % (int(units[t]) + 1)
	var won := randf() < 0.7
	g.finish_battle(won, surv, true)
	tried["battle"] = int(tried.get("battle", 0)) + 1
	var w := _worth()
	g.finish_battle(won, surv, true)   # nothing is fought: nothing is paid
	if _worth() != w:
		_ok(false, "a battle settled twice pays twice (%s)" % id)
	g._process(120.0)


func _process(_d: float) -> bool:
	f += 1
	if f != 3:
		return false
	g = root.get_node("Game")
	var steps := int(OS.get_environment("STEPS")) if OS.get_environment("STEPS") != "" else 600
	var low := 0
	var runs := 0
	for dm in UnitDefs.DOMAIN_ORDER:
		for d in DAYS:
			for rich in [true, false]:
				runs += 1
				seed(runs)
				_setup(dm, d[0], d[1], d[2], rich)
				for k in steps:
					_step()
					var z := _below_zero()
					if z != "":
						low += 1
						_ok(false, "below zero: %s (%s, day %d, %s, step %d)" % [z, dm, d[0], "rich" if rich else "poor", k])
						break
	_ok(low == 0, "%d runs of %d random steps: no stock below zero" % [runs, steps])
	_ok(twice == 0, "nothing paid twice; paid once: %s" % [tried])

	# 2. a chief beaten today
	_setup("ember", 20, 12, 2, true)
	var at := ""
	for d in range(20, 40):
		g.day = d
		for id in Saga.map:
			if Saga.map[id]["kind"] == "lair" and at == "" and not HollowKin.chief(g, id, 8, g.guards(8)).is_empty():
				at = id
		if at != "":
			break
	var pb := {"camp": at, "level": 8, "site_kind": "lair", "chief": HollowKin.chief(g, at, 8, g.guards(8))}
	var got := HollowKin.loot(g, pb, {})
	_ok(int(got.get("ichor", 0)) == 5 and HollowKin.chief(g, at, 8, g.guards(8)).is_empty() and not "Led by" in HollowKin.panel_line(g, at, 8),
			"a chief at %s pays once a day; its lair is plain for the rest of day %d" % [at, g.day])
	g.save_game()
	g._reset()
	g.load_game()
	g.tut = -1
	_ok(HollowKin.fallen(g, at), "it stays down after closing the app")
	g.day = 1000
	_ok(not HollowKin.fallen(g, at), "another day another chief can come")

	# the moneylender
	_setup("ember", 20, 12, 2, true)
	var last := {}
	for d in range(1, 57):
		g.day = d
		for id in ["debt", "mine", "well_spirit", "whelp", "war_defector"]:
			if Tidings._can(g, id):
				last[id] = d
	print("      last day each tiding that comes back is offered: %s" % last)
	_ok(int(last["debt"]) == 50 and int(last["mine"]) == 51, "a loan is offered up to day 50: answered a day late it is back on day 54, and runs out before day 56")

	# a map event that is on already
	for c in [["nest", 0, "wave"], ["lost_caravan", 0, "caravan"], ["tracks", 0, "wander"], ["hunt_horn", 0, "wander"], ["defector_back", 0, "caravan"]]:
		_setup("ember", 45, 20, 4, true)
		g.age = "hunt" if c[0] == "hunt_horn" else "plenty"
		Saga.patch_map(WorldGen.island().sites, g.age)
		var could: bool = Tidings._can(g, c[0]) or c[0] == "defector_back"
		var m1: Dictionary = Tidings.send(g, c[0], 1)
		match c[2]:
			"wave": Saga.spawn_wave(g)
			"caravan": Saga.spawn_caravan(g, true)
			"wander": Saga.spawn_wander(g)
		var on: Dictionary = g.saga[c[2]].duplicate()
		var said: String = Tidings.answer(g, m1, c[1])[1]
		_ok(could and not Tidings._can(g, c[0]) and g.saga[c[2]] == on and said == Tidings.SPAWN_BUSY[Tidings.all()[c[0]]["opts"][c[1]]["spawn"]],
				"%s with a %s on: not drawn, the event stays as it was, the letter says: %s" % [c[0], c[2], said])
	_setup("ember", 45, 20, 4, true)   # the captain's maps wait for the road
	Saga.spawn_caravan(g, false)
	g.saga["tidings"]["later"] = [["defector_back", int(g.clock) - 5, 1]]
	Tidings.tick(g)
	var waits: bool = g.saga["tidings"]["later"].size() == 1
	g.saga["caravan"] = {}
	Tidings.tick(g)
	_ok(waits and g.saga["tidings"]["later"].is_empty() and g.mail.any(func(m): return m.get("tiding", {}).get("id", "") == "defector_back"),
			"the captain's maps come when the caravan on the road is gone")

	# Ember's day-33 vow in the Season panel
	_setup("ember", 20, 12, 2, true)
	var ln: String = " ".join(SagaMore.season_lines(g))
	_ok("now: Awakened" in ln and not "of 4" in ln, "Ember's vow by its stage: %s" % ln)

	# 3. scale
	print("\n      a mission against a Rite of the same day (Grain, Faith, Ichor)")
	var c_lv := [2, 4, 7, 10, 12, 15, 18, 20, 22, 24]
	var c_st := [0, 0, 1, 2, 2, 2, 3, 3, 4, 4]
	for ch in Missions.CHAPTERS.size():
		var r := Missions.reward(Missions._first_of(ch))
		var e := Missions.chapter_reward(ch)
		var rt := Rites.reward(c_st[ch], c_lv[ch])
		var farm := Buildings.rate("farm", c_lv[ch]) * 60.0
		print("      chapter %2d  G %5d F %4d I %2d | its end G %5d F %4d I %3d S %2d R %2d | a Rite G %5d F %4d I %2d | a Farm hour %6d" % [ch + 1, r["grain"], r["faith"], r["ichor"],
				e["grain"], e["faith"], e["ichor"], e["sigils"], e["relics"], rt["grain"], rt["faith"], rt["ichor"], farm])
		_ok(int(r["grain"]) <= int(rt["grain"]) * 2 and int(r["faith"]) <= int(rt["faith"]) * 2, "chapter %d: a mission pays no more than two Rites" % (ch + 1))
	print("REWARDS PASS" if fails == 0 else "REWARDS FAIL (%d)" % fails)
	quit(1 if fails else 0)
	return true
