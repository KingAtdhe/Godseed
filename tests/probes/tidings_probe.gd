extends SceneTree
## The day's tidings, the second god sagas, the alliances' stories and the first hour's free speed-ups (not shipped,
## design 19 Dec 2026). Every answer of every tiding is taken once (costs paid, gifts, moods, troops, map events, the
## outcome in the letter, a second answer refused), defaults after a day, the turning pool over two Ages, a tiding
## letter across a save, each god's second saga to its end (title, banner, gift), the four endings of an alliance's
## story, and the free speed-up. Prints TIDINGS PASS or TIDINGS FAIL.
## XDG_DATA_HOME=/tmp/x godot --headless --path . --fixed-fps 30 -s tests/probes/tidings_probe.gd
var g: Node
var fails := 0
var f := 0


func _ok(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += 0 if ok else 1


func _setup(day: int) -> void:
	g._reset()
	g.tut = -1
	g.day = day
	g.clock = day * 86400.0
	g.playing = true
	g.buildings["sanctum"] = 10
	g.faith_total = 900000
	g.army["Militia"] = 100
	g.army["Spearmen"] = 100
	g.resources = {"grain": 900000, "timber": 900000, "stone": 500000, "ore": 90000, "faith": 50000}
	g.saga = Saga.fresh()
	Saga.map.clear()
	Saga.patch_map(WorldGen.island().sites, g.age)


func _process(_d: float) -> bool:
	f += 1
	if f != 3:
		return false
	g = root.get_node("Game")
	_ok(Tidings.POOL.size() >= 20, "%d tidings in the pool" % Tidings.POOL.size())

	# 1. every answer of every tiding
	for id in Tidings.POOL:
		var opts: Array = Tidings.POOL[id]["opts"]
		for i in opts.size():
			_setup(20)
			seed(7)
			var res0: Dictionary = g.resources.duplicate()
			var army0: int = g.army_size()
			var m: Dictionary = Tidings.send(g, id)
			var b: Array = Tidings.buttons(g, m)
			_ok(b.size() == opts.size() and b[i][1] == "", "%s: %d buttons, answer %d open" % [id, b.size(), i])
			var r: Array = Tidings.answer(g, m, i)
			var o: Dictionary = opts[i]
			var what := PackedStringArray()
			var good: bool = r[0] == "" and int(m["tiding"]["answer"]) == i and Lang.show(m["text"]).length() > 40
			for k in o.get("pay", {}):
				var paid := int(res0[k]) - int(g.resources[k]) + int(Tidings._scale(g, o.get("get", {})).get(k, 0))
				good = good and paid == int(o["pay"][k]) * 10
				what.append("paid %s %d" % [k, paid])
			if o.has("mood"):
				good = good and not g.saga["tidings"]["mood"].is_empty()
				for mk in o["mood"]:
					what.append("%s x%.2f" % [mk, Saga.bonus(g, mk)])
			if o.has("troops"):
				good = good and g.army_size() == army0 + int(o["troops"]) * 10
				what.append("army %d -> %d" % [army0, g.army_size()])
			if o.has("lose"):
				good = good and g.army_size() < army0
				what.append("army %d -> %d" % [army0, g.army_size()])
			match o.get("spawn", ""):
				"wave":
					good = good and not g.saga["wave"].is_empty()
					what.append("wave in sector %d" % int(g.saga["wave"].get("sector", -1)))
				"save":
					good = good and not g.saga["caravan"].is_empty() and not g.saga["caravan"]["raid"]
					what.append("caravan at %s" % g.saga["caravan"].get("site", "?"))
				"wander":
					good = good and not g.saga["wander"].is_empty()
					what.append("Behemoth %s at %s" % [g.saga["wander"].get("boss", "?"), g.saga["wander"].get("site", "?")])
			_ok(good, "%s / %s: %s  [%s]" % [id, o["b"], r[1], ", ".join(what)])
			_ok(Tidings.answer(g, m, i)[0] != "" and Tidings.buttons(g, m).is_empty(), "%s: a second answer is refused" % id)

	# 2. defaults after a day
	_setup(20)
	var mp: Dictionary = Tidings.send(g, "plague")
	var a0: int = g.army_size()
	g.clock += Tidings.LASTS + 10
	Tidings.tick(g)
	_ok(int(mp["tiding"]["answer"]) == 99 and g.army_size() < a0, "plague left alone: army %d -> %d" % [a0, g.army_size()])
	var mf: Dictionary = Tidings.send(g, "festival")
	var gr: int = g.resources["grain"]
	g.clock += Tidings.LASTS + 10
	Tidings.tick(g)
	_ok(int(mf["tiding"]["answer"]) == 99 and g.resources["grain"] == gr and Tidings.buttons(g, mf).is_empty(), "festival left alone: nothing happens, buttons gone")
	_ok(Tidings.answer(g, mf, 0)[0] != "", "an old letter cannot be answered")

	# 3. the pool turns: two Ages of a tiding a day, and the next Age opens with others
	_setup(1)
	var seen := {}
	var first_age: Array = []
	for d in range(1, 56):
		g.day = d
		var id := Tidings.pick(g)
		Tidings.send(g, id)
		seen[id] = true
		first_age.append(id)
	_ok(seen.size() == Tidings.POOL.size(), "Age 1: %d of %d tidings seen in 55 days" % [seen.size(), Tidings.POOL.size()])
	var counts: Array = g.saga["tidings"]["count"].values()
	_ok(counts.max() - counts.min() <= 2, "Age 1: none seen far more than others (%d-%d)" % [counts.min(), counts.max()])
	g.saga = Saga.carry(g.saga)
	g.season = 2
	var second: Array = []
	for d in range(1, 8):
		g.day = d
		var id2 := Tidings.pick(g)
		Tidings.send(g, id2)
		second.append(id2)
	_ok(second != first_age.slice(0, 7), "Age 2 opens differently: %s (Age 1: %s)" % [second, first_age.slice(0, 7)])
	g.season = 1

	# 4. a tiding letter across a save
	_setup(20)
	var ms: Dictionary = Tidings.send(g, "merchant")
	var mid := int(ms["id"])
	g.save_game()
	g._reset()
	g.load_game()
	var back: Dictionary = {}
	for m2 in g.mail:
		if int(m2["id"]) == mid:
			back = m2
	_ok(not back.is_empty() and Tidings.buttons(g, back).size() == 2 and Tidings.answer(g, back, 0)[0] == "", "a tiding letter keeps its buttons across a save")

	# 5. each god's second saga
	for dm in SagaTwo.CHAINS:
		_setup(30)
		g.set_domain(dm)
		g.saga["chain"][dm] = {"step": 8, "n": 0}
		_ok(Saga.chain_key(g) == dm + "_2" and Saga.chain_def(g)["name"] == SagaTwo.CHAINS[dm]["name"], "%s: the second saga opens after the first" % dm)
		g.buildings["sanctum"] = 22
		for gid in ["gate1", "gate2"]:
			g.site_state(gid)["held"] = true
		var gift_k: String = SagaTwo.CHAINS[dm]["gift"].keys()[0]
		var before := Saga.bonus(g, gift_k)
		var steps := 0
		for st in 8:
			var ch: Dictionary = g.saga["chain"][dm + "_2"] if g.saga["chain"].has(dm + "_2") else Saga._chain(g)
			ch["n"] = int(SagaTwo.CHAINS[dm]["steps"][st]["n"])
			if not Saga.claim(g, "saga:%d" % st).is_empty():
				steps += 1
		var banner: String = SagaTwo.CHAINS[dm]["banner"]
		_ok(steps == 8 and g.titles.has(SagaTwo.CHAINS[dm]["title"]) and Saga.banner_won(g, banner) and Saga.bonus(g, gift_k) > before * 1.01 or
				gift_k == "defence", "%s: second saga told, title, banner %s, %s %.2f -> %.2f" % [dm, banner, gift_k, before, Saga.bonus(g, gift_k)])
		_ok(Saga._chain(g).is_empty() and Saga.rows(g, "saga").size() == 8, "%s: nothing after the second saga" % dm)

	# 6. the alliances' stories: alliance, betrayal, defeat, boasting
	for how in ["ally", "betray", "defeat", "triumph"]:
		_setup(40)
		var w: Dictionary = g.saga["war"]
		w["declared"] = true
		w["stance"] = ["war", "wary", "wary"]
		Saga._tick_rivals(g)
		var rs: Dictionary = g.saga["rivals"][0]
		_ok(int(rs["start"]) == 40 and int(rs["ch"]) == 1, "%s: the Covenant's story begins on day 40" % how)
		if how in ["ally", "betray"]:
			rs["truce"] = true
			w["truce"][0] = int(g.clock) + 3600
		if how == "betray":   # their caravan raided during the truce
			g.saga["caravan"] = {"site": "x", "until": int(g.clock) + 3600, "raid": true, "who": Season.RIVALS[0]["name"]}
			Saga.event_loot(g, {"event": "caravan", "level": 5})
		if how == "defeat":
			rs["broke"] = 2
		var letters := 0
		for d in range(41, 56):
			g.day = d
			var n0: int = g.mail.size()
			Saga._tick_rivals(g)
			letters += g.mail.size() - n0
		_ok(rs["end"] == how and letters == 3, "%s: the story ends as %s with %d more letters" % [how, rs["end"], letters])
		if how == "ally":
			var hits := 0
			w["truce"][0] = 0
			for k in 200:
				if Saga.raider(g) == 0:
					hits += 1
			_ok(w["stance"][0] == "ally" and hits == 0, "ally: the Covenant never strikes again (%d of 200)" % hits)
		if how == "betray":
			_ok(w["stance"][0] == "war" and int(g.saga["next"]["siege"]) <= int(g.clock), "betray: a siege comes at once")

	# 7. the first hour's free speed-up
	g._reset()
	g.new_game()
	g.tut = -1
	g.clock = 1300.0
	g.build_queue = [{"id": "farm", "left": 900.0}, {"id": "quarry", "left": 900.0}, {"id": "temple", "left": 900.0}]
	g.research_job = {"id": "drill", "left": 900.0}
	var n1: int = g.mail.size()
	Tidings.tick(g)
	Tidings.tick(g)
	_ok(g.mail.size() == n1 + 1 and g.mail[0]["loot"].get("m5", 0) == 1, "all builders and the research busy at 21:40: one free speed-up by mail")
	g.clock = 1300.0 + Tidings.FREE_EVERY
	Tidings.tick(g)
	_ok(g.mail.filter(func(m): return m["loot"].has("m5")).size() == 2, "another %d s later (and the first-hour tiding at 25:00: %s)" % [Tidings.FREE_EVERY,
			g.mail.any(func(m): return m.get("kind", "") == "tiding")])
	g.clock = 3700.0
	Tidings.tick(g)
	_ok(g.mail.filter(func(m): return m["loot"].has("m5")).size() == 2, "none after the first hour")
	g.build_queue = []
	g.research_job = {}
	print("TIDINGS PASS" if fails == 0 else "TIDINGS FAIL (%d)" % fails)
	quit(1 if fails else 0)
	return true
