extends SceneTree
## More content (not shipped, design 21 Dec 2026): every Age's two own map events (on their day, their slot and
## marker, the letter, a bigger fight, more loot, a save that slept through them), the Hollow's broods and chiefs
## (each brood's mods and loot, a chief's strength, loot and Deed, the lair panel's words, the same for a day and
## other the next), the champions' deeper oaths (sworn as the first is kept, counted, claimed, +3%), every god's two
## vows (counted, kept, title, gift, banner, broken past its day, carried into the next Age, the Season panel's
## lines), and old saves (Saga.fix fills the new state; a save round trip keeps it). Prints CONTENT PASS or CONTENT FAIL.
## XDG_DATA_HOME=/tmp/x godot --headless --path . --fixed-fps 30 -s tests/probes/content_probe.gd
var g: Node
var fails := 0
var f := 0


func _ok(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += 0 if ok else 1


func _setup(day: int, dm := "ember", age := "plenty") -> void:
	g._reset()
	g.tut = -1
	g.set_domain(dm)
	g.age = age
	g.day = day
	g.clock = day * 86400.0 + 3600.0
	g.playing = true
	g.buildings["sanctum"] = 10
	g.faith_total = 900000
	g.army["Militia"] = 100
	g.resources = {"grain": 900000, "timber": 900000, "stone": 500000, "ore": 90000, "faith": 50000}
	g.champion = Tutorial.first_champion(dm)
	g.champs = {g.champion: Champions.new_entry()}
	g.saga = Saga.fresh()
	Saga.map.clear()
	Saga.patch_map(WorldGen.island().sites, age)


func _ticks(n: int) -> void:
	for i in n:
		Saga._t = Saga.TICK
		Saga.tick(g, 0.0)


func _process(_d: float) -> bool:
	f += 1
	if f != 3:
		return false
	g = root.get_node("Game")
	seed(11)

	# 1. each Age's own map events
	var n_ev := 0
	for age in Season.AGE_ORDER:
		for i in SagaMore.AGE_EVENT_DAYS.size():
			var e: Dictionary = SagaMore.AGE_EVENTS[age][i]
			_setup(SagaMore.AGE_EVENT_DAYS[i] - 1, "ember", age)
			g.saga["next"] = {"wander": 1 << 40, "wave": 1 << 40, "caravan": 1 << 40, "siege": 1 << 40}   # no timed events
			_ticks(1)
			var before: bool = g.saga[e["slot"]].is_empty()
			g.day = SagaMore.AGE_EVENT_DAYS[i]
			var n0: int = g.mail.size()
			_ticks(1)
			var ev: Dictionary = g.saga[e["slot"]]
			var letter: String = Lang.show(g.mail[0]["title"]) if g.mail.size() > n0 else ""
			var good: bool = before and ev.get("age", "") == e["id"] and g.saga["age_ev"].has(i) and g.mail.size() == n0 + 1 and \
					letter.contains(e["name"])
			var what := "letter '%s'" % letter
			if e.has("boss"):
				good = good and ev["boss"] == e["boss"]
			if e.has("who"):
				good = good and ev["who"] == Season.RIVALS[int(e["who"])]["name"]
			match e["slot"]:
				"wave":
					var lair := ""
					for id in Saga.map:
						if Saga.map[id]["kind"] == "lair" and Saga.sector_of(Saga.map[id]["pos"]) == int(ev["sector"]):
							lair = id
							break
					good = good and (lair == "" or (Saga.level_up(g, lair) == int(e["up"]) and is_equal_approx(Saga.wave_loot(g, lair), float(e["loot"]))))
					what += ", lairs +%d levels, loot x%.1f" % [Saga.level_up(g, lair) if lair != "" else -1, Saga.wave_loot(g, lair) if lair != "" else 0.0]
				_:
					var kind := "wander" if e["slot"] == "wander" else "caravan"
					var eb: Dictionary = Saga.event_battle(g, kind, ev["site"], 5)
					var plain := ev.duplicate()
					for k in ["age", "host", "add", "loot_k", "extra"]:
						plain.erase(k)
					var keep: Dictionary = g.saga[kind]
					g.saga[kind] = plain
					var eb0: Dictionary = Saga.event_battle(g, kind, ev["site"], 5)
					var l0: Dictionary = Saga.event_loot(g, {"event": kind, "level": int(eb0["level"]), "camp": ev["site"]})
					g.saga[kind] = keep
					var l1: Dictionary = Saga.event_loot(g, {"event": kind, "level": int(eb["level"]), "camp": ev["site"]})
					var s0: float = g.strength(eb0["enemy"], int(eb0["level"]))
					var s1: float = g.strength(eb["enemy"], int(eb["level"]))
					var more := 0
					var less := 0
					for r in l1:
						more += 1 if int(l1[r]) > int(l0.get(r, 0)) else 0
						less += 1 if int(l1[r]) < int(l0.get(r, 0)) else 0
					good = good and (s1 > s0 * 1.05 or not (e.has("host") or e.has("add"))) and more > 0 and less == 0 and g.saga[kind].is_empty()
					what += ", fight %.0f (plain %.0f), loot %s (plain %s)" % [s1, s0, l1, l0]
			_ok(good, "%s day %d: %s on the %s slot, %s" % [age, SagaMore.AGE_EVENT_DAYS[i], e["id"], e["slot"], what])
			n_ev += 1 if good else 0
	_ok(n_ev == 10, "%d of 10 Age events" % n_ev)
	_setup(16, "ember", "ash")   # the slot is busy: the Age's event waits, then comes
	g.saga["next"] = {"wander": 1 << 40, "wave": 1 << 40, "caravan": 1 << 40, "siege": 1 << 40}
	Saga.spawn_wander(g)
	g.day = 17
	_ticks(1)
	var waited: bool = not g.saga["wander"].has("age") and not g.saga["age_ev"].has(0)
	g.saga["wander"] = {}
	_ticks(1)
	_ok(waited and g.saga["wander"].get("age", "") == "ashmaw_walks", "Ashmaw walks waits for the wandering Behemoth to leave, then comes")
	_setup(20, "ember", "ash")   # a save that slept through day 17
	_ticks(1)
	_ok(g.saga["age_ev"].has(0) and g.saga["wander"].is_empty(), "a save that slept through day 17 does not get it late")

	# 2. broods and chiefs
	var broods := {}
	var chiefs := {}
	var lairs: Array = []
	for id in Saga.map:
		if Saga.map[id]["kind"] == "lair":
			lairs.append(id)
	_setup(20)
	var same := true
	for d in range(1, 60):
		g.day = d
		for id in lairs:
			var b := HollowKin.brood(g, id, 8)
			if b != "":
				broods[b] = int(broods.get(b, 0)) + 1
			var c := HollowKin.chief(g, id, 10, g.guards(10))
			if not c.is_empty():
				chiefs[c["name"]] = int(chiefs.get(c["name"], 0)) + 1
			same = same and HollowKin.brood(g, id, 8) == b
	var tot := 59 * lairs.size()
	var nb := 0
	for b in broods:
		nb += int(broods[b])
	var nc := 0
	for c in chiefs:
		nc += int(chiefs[c])
	_ok(broods.size() == HollowKin.BROODS.size() and absf(float(nb) / tot - HollowKin.BROOD_CHANCE / 100.0) < 0.06 and same,
			"broods over 59 days and %d lairs: %d%% of lair-days, every kind %s" % [lairs.size(), nb * 100 / tot, broods])
	_ok(chiefs.size() >= 9 and absf(float(nc) / tot - HollowKin.CHIEF_CHANCE / 100.0) < 0.05,
			"chiefs: %d%% of lair-days at level 10, %d names %s" % [nc * 100 / tot, chiefs.size(), chiefs])
	_ok(HollowKin.brood(g, lairs[0], 2) == "" and HollowKin.chief(g, lairs[0], 5, g.guards(5)).is_empty(), "no brood below level 3, no chief below 6")
	for b in HollowKin.BROODS:   # each brood: its mods in the battle, its loot
		var found := ""
		var fd := 0
		for d in range(1, 200):
			g.day = d
			for id in lairs:
				if HollowKin.brood(g, id, 8) == b:
					found = id
					break
			if found != "":
				fd = d
				break
		g.day = fd
		var pb := {"camp": found, "level": 8, "site_kind": "lair", "foe_mods": g.site_mod(found), "enemy": g.guards(8)}
		HollowKin.apply(g, pb)
		var want: Dictionary = HollowKin.BROODS[b]
		var good: bool = pb.get("brood", "") == b
		for k in ["hp", "dmg", "speed", "def"]:
			good = good and is_equal_approx(float(pb["foe_mods"][k]), float(want.get(k, 1.0)))
		var l0: Dictionary = g.loot(8)
		var l1: Dictionary = HollowKin.loot(g, pb, g.loot(8))
		var lk := float(want["loot"])
		var lok := true
		for r in l0:
			lok = lok and int(l1[r]) == int(int(l0[r]) * lk) + int(HollowKin.CHIEF_LOOT.get(r, 0) if pb.has("chief") else 0)
		_ok(good and lok and HollowKin.panel_line(g, found, 8).contains(HollowKin.BROODS[b]["name"]),
				"%s (day %d, %s): mods %s, loot x%.2f; panel: %s" % [b, fd, found, pb["foe_mods"], lk, HollowKin.panel_line(g, found, 8)])
	var cfound := ""   # a chief: its strength, loot and Deed
	for d in range(1, 200):
		g.day = d
		for id in lairs:
			if not HollowKin.chief(g, id, 10, g.guards(10)).is_empty():
				cfound = id
				break
		if cfound != "":
			break
	var cpb := {"camp": cfound, "level": 10, "site_kind": "lair", "foe_mods": g.site_mod(cfound), "enemy": g.guards(10)}
	HollowKin.apply(g, cpb)
	var ch: Dictionary = cpb.get("chief", {})
	var cs := HollowKin.chief_strength(cpb)
	var base: float = g.strength(cpb["enemy"], 10)
	var s0n := int(g.saga["stats"].get("chiefs", 0))
	var cl: Dictionary = HollowKin.loot(g, cpb, {})
	_ok(not ch.is_empty() and int(cpb["enemy"].get(ch["kind"], 0)) > 0 and cs > 0.05 * base and cs < 0.6 * base and int(cl.get("sigils", 0)) == int(HollowKin.CHIEF_LOOT["sigils"]) and
			int(g.saga["stats"]["chiefs"]) == s0n + 1, "chief %s, %s (%s): +%.0f strength on %.0f, loot %s; battle line: %s" % [ch.get("name", "?"),
			ch.get("epithet", ""), ch.get("kind", ""), cs, base, cl, HollowKin.battle_line(cpb)])
	var evpb := {"camp": cfound, "level": 10, "site_kind": "lair", "event": "wander", "foe_mods": g.site_mod(cfound), "enemy": g.guards(10)}
	HollowKin.apply(g, evpb)
	_ok(not evpb.has("chief") and not evpb.has("brood"), "map events have no brood or chief")
	g.saga["stats"]["chiefs"] = 10
	_ok(Saga.deed_count(g, "chiefs") >= 10 and not Saga.claim(g, "deed:chiefs").is_empty() and g.titles.has("Chiefbane") and
			Saga.bonus(g, "train_speed") > 1.02, "Deed: 10 chiefs -> Chiefbane, training x%.2f" % Saga.bonus(g, "train_speed"))

	# 3. deeper oaths
	_setup(20)
	var cid: String = g.champion
	var c: Dictionary = g.champs[cid]
	var k1 := Saga.oath_kind(cid)
	var k2 := SagaMore.oath2_kind(cid)
	_ok(k1 != k2 and SagaMore.oath2_goal(cid) == int(ceil(int(Saga.OATHS[k2]["n"]) * 1.5)), "%s: oath %s, then deeper oath %s of %d" % [cid, k1, k2, SagaMore.oath2_goal(cid)])
	var p0: float = Champions.power(c, false)["hp"]
	c["oath_n"] = int(Saga.OATHS[k1]["n"])
	var n1: int = g.mail.size()
	Saga.claim(g, "oath:" + cid)
	_ok(c.get("oath", false) and g.mail.size() >= n1 + 1 and Lang.show(g.mail[0]["title"]).contains("deeper oath") and
			SagaMore.oath_rows(g).size() == 1, "first oath kept: the deeper oath is sworn by letter (%s)" % Lang.show(g.mail[0]["text"]).left(90))
	var own: String = SagaText.OATH2_LETTERS[cid]["start"] % SagaMore.oath2_goal(cid)
	_ok(Lang.show(g.mail[0]["text"]).begins_with(own), "the deeper oath letter is %s's own, with its count %d" % [cid, SagaMore.oath2_goal(cid)])
	var kind_for := {"lead": "lair", "high": "behemoth", "ruin": "ruin", "land": "pass", "lord": "city"}
	for i in SagaMore.oath2_goal(cid) + 3:
		Saga.battle_won(g, {"site_kind": kind_for[k2], "level": 9, "champion": cid, "camp": "x"})
	_ok(int(c["oath2_n"]) == SagaMore.oath2_goal(cid) and SagaMore.oaths_ready(g) == 1 and Saga.ready(g) >= 1, "deeper oath counted to %d, ready to claim" % int(c["oath2_n"]))
	var p1: float = Champions.power(c, false)["hp"]
	var got := Saga.claim(g, "oath2:" + cid)
	var p2: float = Champions.power(c, false)["hp"]
	_ok(not got.is_empty() and c["oath2"] and is_equal_approx(p2 / p1, 1.0 + Champions.OATH2_POWER) and Saga.claim(g, "oath2:" + cid).is_empty() and
			int(g.saga["stats"]["oaths2"]) == 1, "deeper oath kept: %s, power %.3f -> %.3f -> %.3f, once" % [got, p0, p1, p2])
	_ok(Lang.show(g.mail[0]["text"]) == SagaText.OATH2_LETTERS[cid]["kept"], "the kept letter is %s's own: %s" % [cid, Lang.show(g.mail[0]["text"]).left(60)])

	# 4. the gods' vows
	for dm in SagaMore.VOWS:
		for v in SagaMore.VOWS[dm]:
			_setup(10, dm)
			_ticks(2)
			var told: bool = g.mail.any(func(m): return Lang.show(m["title"]).contains("vows"))
			var t0: int = g.titles.size()
			if v.has("ev"):
				g.note(v["ev"], int(v["n"]) - 1)
				_ticks(1)
				var not_yet := not SagaMore.kept(g, v["id"])
				g.note(v["ev"], 1)
				_ticks(1)
				_ok(told and not_yet and SagaMore.kept(g, v["id"]), "%s: %s kept at %d (%s)" % [dm, v["id"], int(v["n"]), SagaMore._goal_text(v)])
			else:
				g.buildings["sanctum"] = int(v["n"]) if v["st"] == "sanctum" else 20
				g.faith_total = 900000
				g.day = int(v["by"]) + 1
				_ticks(1)
				var br := SagaMore.broken(g, v) and not SagaMore.kept(g, v["id"])
				g.day = int(v["by"])
				_ticks(1)
				_ok(told and br and SagaMore.kept(g, v["id"]), "%s: %s broken after day %d, kept on it (%s)" % [dm, v["id"], int(v["by"]), SagaMore._goal_text(v)])
			var gk: String = v["gift"].keys()[0]
			_ok(g.titles.has(v["title"]) and g.titles.size() == t0 + 1 and absf(SagaMore.bonus(g, gk) - float(v["gift"][gk])) < 0.001 and
					Saga.powers_text(g).contains(Lang.t(v["title"])) and g.mail[0]["loot"].get("ichor", 0) == SagaMore.VOW_REWARD["ichor"],
					"%s: title %s, gift %s x%.2f, reward by mail" % [v["id"], v["title"], gk, SagaMore.bonus(g, gk)])
	_setup(10, "tide")   # both of a god's vows: its banner; the Season panel; the next Age keeps them
	_ticks(2)
	var lines0 := SagaMore.season_lines(g)
	for v in SagaMore.VOWS["tide"]:
		g.note(v["ev"], int(v["n"]))
	_ticks(1)
	var lines1 := SagaMore.season_lines(g)
	g.banner = "vow_tide"
	_ok(Saga.banner_won(g, "vow_tide") and not Saga.banner_won(g, "vow_ember") and Saga._banner_name("vow_tide") == "Merrowen's vow",
			"both of Merrowen's vows kept: her vow banner")
	_ok(lines0.size() == 1 and lines0[0].contains("0 of") and lines1.size() == 2 and lines1[0].contains(Lang.t("kept")), "Season panel: %s  /  %s" % [lines0, lines1])
	var carried := Saga.carry(g.saga)
	_ok(carried["vows"].size() == 2 and carried["vow_n"].is_empty() and carried["age_ev"].is_empty() and not carried["vow_told"], "the next Age keeps the kept vows, counts start again")
	_setup(10, "ember")
	g.note("hunt", 5)
	g.set_domain("tide")
	g.note("hunt", 5)
	_ok(int(g.saga["vow_n"].get("ember_hunt", 0)) == 5, "only the god you raise counts its vows")

	# 5. old saves and a save round trip
	var old := Saga.fresh()
	for k in ["age_ev", "vow_n", "vows", "vow_told"]:
		old.erase(k)
	old["tidings"].erase("later")
	var fixed := Saga.fix(old)
	_ok(fixed["age_ev"] == [] and fixed["vows"] == [] and fixed["vow_n"] == {} and fixed["tidings"]["later"] == [] and fixed["vow_told"] == false, "Saga.fix fills the new state of an old save")
	_setup(20, "umbra")
	g.saga["vows"] = ["umbra_lords"]
	g.saga["vow_n"] = {"umbra_tidings": 7}
	g.saga["age_ev"] = [0]
	g.saga["tidings"]["later"] = [["debt_back", int(g.clock) + 3600, 1]]
	g.champs[g.champion]["oath"] = true
	g.champs[g.champion]["oath2_n"] = 3
	g.save_game()
	g._reset()
	g.load_game()
	_ok(g.saga["vows"] == ["umbra_lords"] and int(g.saga["vow_n"]["umbra_tidings"]) == 7 and g.saga["age_ev"] == [0] and
			g.saga["tidings"]["later"].size() == 1 and int(g.champs[g.champion]["oath2_n"]) == 3 and SagaMore.bonus(g, "faith") > 1.02,
			"a save keeps vows, their counts, the Age events done, a tiding to come back and a deeper oath")
	# 6. Tide (22 Dec 2026): Wavecaller makes a broken siege pay 20% more Dominion (and the site panel says so);
	# Pearlkeeper adds 5% city production; neither touches another god
	var prize := {}
	for case in [["tide", 0], ["tide", 1], ["ember", 0]]:
		_setup(46, case[0])
		g.buildings["sanctum"] = 20
		g.faith_total = 3000000
		g.dominion = {"you": 50000.0, "r0": 100000.0, "r1": 20000.0, "r2": 10000.0}
		g.pick_aspect(1, int(case[1]))
		g.saga["siege"] = {"site": "gate0", "r": 0, "ends": int(g.clock) + 3600, "last": false}
		var d0 := float(g.dominion["you"])
		var shown := Saga.siege_prize(g)   # what the siege's site panel says before the march
		Saga.event_loot(g, {"event": "siege", "level": 10})
		prize["%s%d" % case] = [int(float(g.dominion["you"]) - d0), shown, g.bonus("production")]
	print("      siege prize, production: Wavecaller %s, Pearlkeeper %s, Ember %s" % [prize["tide0"], prize["tide1"], prize["ember0"]])
	_ok(int(prize["tide0"][0]) == 1200 and int(prize["tide0"][1]) == 1200 and int(prize["tide1"][0]) == 1000 and int(prize["ember0"][0]) == 1000,
			"a broken siege pays 1% of the leader (1,000), with Wavecaller 1,200; the panel's number agrees")
	_ok(is_equal_approx(float(prize["tide1"][2]), 1.05 * float(prize["ember0"][2])) and is_equal_approx(float(prize["tide0"][2]), float(prize["ember0"][2])),
			"Pearlkeeper: +5%% city production (x%.3f against x%.3f)" % [float(prize["tide1"][2]), float(prize["ember0"][2])])
	_ok(Divine.aspect("tide", 1, 0)["text"].contains("20") and Divine.aspect("tide", 1, 1)["text"].contains("5"), "the Aspect texts carry the numbers")
	print("CONTENT PASS" if fails == 0 else "CONTENT FAIL (%d)" % fails)
	quit(1 if fails else 0)
	return true
