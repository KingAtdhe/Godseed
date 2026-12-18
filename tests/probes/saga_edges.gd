extends SceneTree
## The Saga's edges (not shipped, QA 18 Dec 2026): what a player meets when timing is bad. A march to a wandering
## Behemoth or a caravan that leaves before it arrives, two marches to one event, map events while only the city is
## open (or while away), a siege on a place lost to a storm meanwhile, a truce and the storms, a collapsed Pass,
## Keeper rewards and truce answers twice, and the saved Saga across Ages. Prints EDGES PASS or EDGES FAIL.
## XDG_DATA_HOME=/tmp/x godot --headless --path . --fixed-fps 30 -s tests/probes/saga_edges.gd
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
	g.playing = true
	g.buildings["sanctum"] = 20
	g.faith_total = 900000
	for t in ["Godguard", "Paragons", "Starshot", "Templars"]:
		g.army[t] = 60
	g.resources = {"grain": 900000, "timber": 900000, "stone": 500000, "ore": 9000, "faith": 5000}
	Saga.map.clear()


func _path(id: String) -> PackedVector2Array:
	var p: Vector2 = Saga.map[id]["pos"] if Saga.map.has(id) else Vector2(10, 10)
	return PackedVector2Array([Vector2.ZERO, p])


func _march_to(id: String, ev: String) -> Dictionary:
	return g.send_march("attack", id, {"Godguard": 10}, false, _path(id), {"level": 6, "site_kind": "lair", "event": ev})


## Runs the game until the march reaches its battle (or 4 game hours pass); true when battle_ready came.
func _walk(m: Dictionary) -> bool:
	for i in 14400:
		g._process(1.0)
		if m["phase"] == "battle" or m["phase"] == "back" or not g.marches.has(m):
			break
	return m["phase"] == "battle"


func _win(m: Dictionary) -> Dictionary:
	g.start_battle(m)
	var pb: Dictionary = g.pending_battle
	var before: int = g.sigils
	g.finish_battle(true, pb["player"].duplicate(), true)
	return {"pb": pb, "sigils": g.sigils - before, "loot": m.get("loot", {})}


func _initialize() -> void:
	pass


func _process(_d: float) -> bool:
	f += 1
	if f != 3:
		return false
	g = root.get_node("Game")
	var gen := WorldGen.island()

	# 1. A wandering Behemoth that leaves while the march walks to it
	_setup(14)
	Saga.patch_map(gen.sites, g.age)
	var lair := ""
	for id in Saga.map:
		if Saga.map[id]["kind"] == "lair" and Saga.map[id]["ring"] == "heart":
			lair = id
			break
	var s: Dictionary = g.saga
	s["wander"] = {"site": lair, "until": int(g.clock) + 30, "boss": "Ashmaw"}
	s["next"]["wander"] = int(g.clock) + 999999
	s["next"]["wave"] = int(g.clock) + 999999
	s["next"]["caravan"] = int(g.clock) + 999999
	var m := _march_to(lair, "wander")
	s["wander"]["until"] = int(g.clock) - 1   # it leaves while the march walks
	_ok(not m.is_empty(), "a march goes to the wanderer at %s" % lair)
	var errs0 := Engine.get_frames_drawn()
	var fought := _walk(m)
	print("  wanderer gone: %s, march phase %s" % [s["wander"].is_empty(), m.get("phase", "")])
	if fought:
		g.start_battle(m)
		var pb: Dictionary = g.pending_battle
		_ok(not pb.has("event"), "the wanderer left before the march came: the battle is the plain lair, not an event (%s, %s)" % [pb.get("event", "-"), pb.get("name", "")])
		g.finish_battle(true, pb["player"].duplicate(), true)
	else:
		_ok(true, "the march turned back (the wanderer left)")

	# 2. Two marches to one wanderer
	_setup(14)
	Saga.patch_map(gen.sites, g.age)
	s = g.saga
	s["next"] = {"wander": int(g.clock) + 999999, "wave": int(g.clock) + 999999, "caravan": int(g.clock) + 999999, "siege": 0}
	s["wander"] = {"site": lair, "until": int(g.clock) + 8 * 3600, "boss": "Ashmaw"}
	var a := _march_to(lair, "wander")
	var b := _march_to(lair, "wander")
	_ok(not a.is_empty() and not b.is_empty(), "two marches go to the wanderer")
	_walk(a)
	var r1 := _win(a)
	print("  first: sigils +%d, wander now %s, b phase %s" % [r1["sigils"], s["wander"], b["phase"]])
	var behem := int(s["stats"].get("behemoth", 0))
	var fought2: bool = b["phase"] == "battle" or _walk(b)
	if fought2:
		g.start_battle(b)
		var pb2: Dictionary = g.pending_battle
		_ok(not pb2.has("event"), "the second march does not fight the same wanderer again (%s)" % pb2.get("name", ""))
		g.finish_battle(true, pb2["player"].duplicate(), true)
	_ok(int(s["stats"].get("behemoth", 0)) == behem, "the wanderer counts once (%d -> %d)" % [behem, int(s["stats"].get("behemoth", 0))])

	# 3. A caravan that leaves while the march walks
	_setup(16)
	Saga.patch_map(gen.sites, g.age)
	s = g.saga
	s["next"] = {"wander": int(g.clock) + 999999, "wave": int(g.clock) + 999999, "caravan": int(g.clock) + 999999, "siege": 0}
	var node := ""
	for id in Saga.map:
		if Saga.map[id]["kind"] == "node" and Saga.map[id]["ring"] == "heart":
			node = id
			break
	s["caravan"] = {"site": node, "until": int(g.clock) + 30, "raid": true, "who": "The Thornbound"}
	var c: Dictionary = g.send_march("attack", node, {"Godguard": 10}, false, _path(node), {"level": 6, "site_kind": "caravan", "event": "caravan"})
	_ok(not c.is_empty(), "a march goes to the caravan at %s" % node)
	s["caravan"]["until"] = int(g.clock) - 1
	if _walk(c):
		g.start_battle(c)
		var pb3: Dictionary = g.pending_battle
		_ok(not pb3.has("event") and pb3.get("site_kind", "") != "caravan",
				"the caravan left before the march came: no caravan battle (%s %s)" % [pb3.get("event", "-"), pb3.get("site_kind", "")])
		var rel: int = g.relics
		g.finish_battle(true, pb3["player"].duplicate(), true)
		_ok(int(c["loot"].get("relics", 0)) < 10, "no caravan loot for a caravan that left (%s)" % [c["loot"]])
	else:
		_ok(true, "the march to a gone caravan turned back")

	# 4. Map events while only the city is open (the world map never opened in this run)
	_setup(6)
	Saga.map.clear()
	s = g.saga
	for i in 3 * 1440:
		g._process(60.0)
	var seen: int = int(s["stats"].get("wander_seen", 0))
	var mails: Array = g.mail.map(func(x): return Lang.en(Lang.show(String(x["title"]))))
	print("  three days in the city: wander %s, wave %s, caravan %s, letters %s" % [not s["wander"].is_empty(), not s["wave"].is_empty(), not s["caravan"].is_empty(),
			mails.filter(func(t): return t.contains("Behemoth") or t.contains("caravan") or t.contains("wave"))])
	_ok(mails.any(func(t): return t.contains("A Behemoth wanders")) and mails.any(func(t): return t.contains("caravan")),
			"days 6-9 played without opening the world map still bring wanderers and caravans")

	# 5. A siege on a place lost to a storm meanwhile; a truce and the storms
	_setup(47)
	Saga.patch_map(gen.sites, g.age)
	s = g.saga
	g.site_state("gate0")["held"] = true
	g.site_state("gate1")["held"] = true
	Saga.tick(g, Saga.TICK)
	s["siege"] = {"site": "gate0", "r": 0, "ends": int(g.clock) + 5 * 3600, "last": false}
	g.site_state("gate0")["held"] = false
	_ok(Saga.event_at(g, "gate0") == "", "a siege on a Gate you no longer hold is not offered")
	Saga.tick(g, Saga.TICK)
	_ok(s["siege"].is_empty(), "...and is dropped at the next look")
	for i in 3:
		s["war"]["stance"][i] = "war"
		s["war"]["truce"][i] = int(g.clock) + Saga.TRUCE_SECS
	_ok(Saga.raider(g) == -1 and Saga.raider(g, true) == -1, "every alliance in truce: nobody storms or besieges")
	g.site_state("gate0")["held"] = true
	var lost := 0
	for i in 600:
		g._process(60.0)
		if not g.site_state("gate0")["held"] or not g.site_state("gate1")["held"]:
			lost += 1
			g.site_state("gate0")["held"] = true
			g.site_state("gate1")["held"] = true
	_ok(lost == 0 and s["siege"].is_empty(), "10 hours of truce with all three: no Gate lost (%d), no siege" % lost)

	# 6. Truce answered twice; Keeper rewards paid once
	_setup(44)
	s = g.saga
	Saga.tick(g, Saga.TICK)
	var offer: Dictionary = {}
	for x in g.mail:
		if x.get("kind", "") == "truce":
			offer = x
	_ok(not offer.is_empty(), "day 44 brings a truce letter")
	if not offer.is_empty():
		var t0: int = g.resources["timber"]
		_ok(Saga.answer_truce(g, offer, true) == "", "accepted")
		var t1: int = g.resources["timber"]
		_ok(Saga.answer_truce(g, offer, true) != "" and g.resources["timber"] == t1, "accepting again pays nothing more (%d, %d, %d)" % [t0, t1, g.resources["timber"]])
	var truce_letters: int = g.mail.filter(func(x): return x.get("kind", "") == "truce").size()
	for i in 1440:
		g._process(60.0)
	_ok(g.mail.filter(func(x): return x.get("kind", "") == "truce").size() == truce_letters, "no second truce letter for day 44 on day 45")
	g.keeper_xp = 999999
	var ich: int = g.ichor
	Saga.tick(g, Saga.TICK)
	var ich1: int = g.ichor
	var paid: int = int(s["keeper_paid"])
	g.save_game()
	g.load_game()
	Saga.tick(g, Saga.TICK)
	_ok(g.ichor == ich1 and int(g.saga["keeper_paid"]) == paid, "Keeper rewards are not paid twice across a save (paid to %d, Ichor %d -> %d -> %d)" % [paid, ich, ich1, g.ichor])

	# 7. A collapsed Pass in Age 2
	_setup(20)
	g.season = 2
	g.age = Season.AGE_ORDER[1]
	Saga.patch_map(gen.sites, g.age)
	var col := ""
	for id in Saga.map:
		if Saga.collapsed(id):
			col = id
	_ok(col != "", "Age 2 has a collapsed Pass: %s" % col)
	var pm: Dictionary = g.send_march("attack", col, {"Godguard": 10}, false, _path(col), {"level": 6, "site_kind": "pass"})
	if not pm.is_empty():
		var fp := _walk(pm)
		print("  info: the game state itself lets a march fight a collapsed Pass (phase %s); only the site panel stops it" % pm["phase"])

	# 8. The saved Saga does not grow Age by Age
	_setup(10)
	var sizes := []
	for age_i in 4:
		g.saga["stats"]["hunt"] = int(g.saga["stats"].get("hunt", 0)) + 5
		g.saga["vaults"]["ruin%d" % age_i] = 3
		g.saga = Saga.carry(g.saga)
		sizes.append(var_to_str(g.saga).length())
	_ok(sizes[3] - sizes[1] < 40, "the carried Saga stays the same size Age by Age %s" % [sizes])

	# 9. Closing the app in a siege battle, with a truce letter unanswered
	_setup(47)
	Saga.patch_map(gen.sites, g.age)
	s = g.saga
	g.site_state("gate0")["held"] = true
	Saga.tick(g, Saga.TICK)
	s["siege"] = {"site": "gate0", "r": 0, "ends": int(g.clock) + 5 * 3600, "last": false}
	s["next"]["siege"] = int(g.clock) + 999999
	Saga._offer_truce(g, 1)
	var sm: Dictionary = g.send_march("attack", "gate0", {"Godguard": 20}, false, _path("gate0"), {"level": 9, "site_kind": "gate", "event": "siege"})
	_walk(sm)
	_ok(sm["phase"] == "battle", "the march reaches the siege")
	g.start_battle(sm)
	g.save_game()
	_ok(g.load_game(), "closed in the siege battle: loads")
	s = g.saga
	var sm2: Dictionary = g.marches[0] if not g.marches.is_empty() else {}
	_ok(not sm2.is_empty() and sm2["phase"] == "battle" and Saga.event_at(g, "gate0") == "siege", "the siege and its battle wait (%s)" % sm2.get("phase", "-"))
	var sig0: int = g.sigils
	var st0 := int(s["stats"].get("siege", 0))
	if not sm2.is_empty():
		g.start_battle(sm2)
		_ok(g.pending_battle.get("event", "") == "siege", "the resumed battle is the siege")
		g.finish_battle(true, g.pending_battle["player"].duplicate(), true)
		g.save_game()
		g.load_game()
		g._process(Saga.TICK)
		_ok(int(g.saga["stats"].get("siege", 0)) == st0 + 1 and g.saga["siege"].is_empty(), "the siege broken once (%d -> %d)" % [st0, int(g.saga["stats"].get("siege", 0))])
	var tl: Array = g.mail.filter(func(x): return x.get("kind", "") == "truce")
	_ok(tl.size() == 1 and Saga.answer_truce(g, tl[0], false) == "" and tl[0]["truce"]["answer"] == "no", "the truce letter answered after loading")

	print("EDGES ", "PASS" if fails == 0 else "FAIL")
	return true
