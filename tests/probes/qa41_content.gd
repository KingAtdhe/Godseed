extends SceneTree
## Rounds 38-40 at bad moments (not shipped, QA 22 Dec 2026): tidings that come back (across a save, a new Age, time
## away), the moneylender's default with little Grain, the new answer kinds (champion XP, heal, a rival's caravan),
## the Age's own events after a long time away, a lair's chief and brood as the panel and the battle see them (in a
## Hollow wave, the Tide), a chief battle the app was closed in and opened on the next day, second oaths and vows across
## Ages. Prints QA41 PASS or QA41 FAIL.
## XDG_DATA_HOME=/tmp/x godot --headless --path . --fixed-fps 30 -s tests/probes/qa41_content.gd
var g: Node
var fails := 0
var f := 0


func _ok(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += 0 if ok else 1


func _setup(day: int, dm := "ember", age := "plenty", season := 1) -> void:
	g._reset()
	g.tut = -1
	g.domain = dm
	g.age = age
	g.season = season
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


func _mail_of(id: String) -> Dictionary:
	for m in g.mail:
		if m.get("kind", "") == "tiding" and String(m["tiding"]["id"]) == id:
			return m
	return {}


func _reload() -> void:
	g.save_game()
	g._reset()
	g.load_game()
	g.tut = -1


func _process(_d: float) -> bool:
	f += 1
	if f != 3:
		return false   # (_battle_part quits)
	g = root.get_node("Game")

	# 1. a tiding that comes back, across a save
	_setup(10)
	var mw: Dictionary = Tidings.send(g, "well_spirit")
	Tidings.answer(g, mw, 0)
	_reload()
	var lt: Array = g.saga["tidings"]["later"]
	_ok(lt.size() == 1 and String(lt[0][0]) == "well_back", "the well's answer comes back later, kept across a save %s" % [lt])
	g.clock += 2 * 86400 + 60
	Tidings.tick(g)
	_ok(not _mail_of("well_back").is_empty() and g.saga["tidings"]["later"].is_empty(), "two days on: 'The well remembers' arrives")

	# 2. a new Age while one is pending: the follow-up is dropped, the letter waiting runs out without its default
	_setup(53)
	var md: Dictionary = Tidings.send(g, "debt")
	Tidings.answer(g, md, 0)
	g.clock += 3 * 86400 + 60
	g.day = 56
	Tidings.tick(g)
	var back: Dictionary = _mail_of("debt_back")
	_ok(not back.is_empty(), "the moneylender returns on day 56 (not a map tiding)")
	g.new_season()
	g.tut = -1
	g.clock = 3600.0
	var gr0 := int(g.resources.get("grain", 0))
	g.clock = 2 * 86400.0
	Tidings.tick(g)
	_ok(int(back["tiding"]["answer"]) == 99 and int(g.resources.get("grain", 0)) >= gr0, "in the next Age his letter runs out, nothing taken (grain %d -> %d)" % [gr0, int(g.resources.get("grain", 0))])
	_setup(40)
	var mw2: Dictionary = Tidings.send(g, "well_spirit")
	Tidings.answer(g, mw2, 0)
	g.new_season()
	g.tut = -1
	_ok(g.saga["tidings"]["later"].is_empty(), "a new Age drops a follow-up still to come")

	# 3. the moneylender's default with little Grain: never below 0, the bane comes, a paid boon stays
	_setup(20)
	var lv: int = g.level("sanctum")
	var ml: Dictionary = Tidings.send(g, "debt")
	Tidings.answer(g, ml, 0)
	var mf: Dictionary = Tidings.send(g, "festival")
	Tidings.answer(g, mf, 0)
	g.clock += 3 * 86400 + 60
	Tidings.tick(g)
	var mb: Dictionary = _mail_of("debt_back")
	g.resources["grain"] = 300 * lv
	g.clock = int(mb["tiding"]["until"]) + 1
	Tidings.tick(g)
	print("      moneylender's default: grain %d (had %d), production x%.2f" % [int(g.resources["grain"]), 300 * lv, Saga.bonus(g, "production")])
	_ok(int(mb["tiding"]["answer"]) == 99 and int(g.resources["grain"]) == 0, "the default takes what Grain there is, never below 0")
	_ok(is_equal_approx(Saga.bonus(g, "production"), 0.9), "its bane x0.9 (the festival's boon ran out by then: %s)" % Tidings.mood_line(g))
	var buttons: Array = Tidings.buttons(g, mb)
	_ok(buttons.is_empty(), "no buttons on a lapsed letter")
	# paying back with too little Grain is refused, the letter stays open
	_setup(20)
	var mb2: Dictionary = Tidings.send(g, "debt_back")
	g.resources["grain"] = 10
	var r2: Array = Tidings.answer(g, mb2, 0)
	_ok(r2[0] != "" and int(mb2["tiding"]["answer"]) == -1 and Tidings.buttons(g, mb2)[0][1] != "", "paying back with 10 Grain: refused, still open (%s)" % r2[0])

	# 4. new answer kinds: champion XP (with and without a champion), heal (with and without wounded), a rival caravan
	_setup(20)
	var cid: String = g.champion
	var xp0 := int(g.champs[cid]["xp"]) + int(g.champs[cid]["lv"]) * 100000
	Tidings.answer(g, Tidings.send(g, "hermit"), 0)
	var xp1 := int(g.champs[cid]["xp"]) + int(g.champs[cid]["lv"]) * 100000
	_ok(xp1 > xp0, "the hermit teaches %s (lv %d xp %d)" % [cid, int(g.champs[cid]["lv"]), int(g.champs[cid]["xp"])])
	g.champion = ""
	var rh: Array = Tidings.answer(g, Tidings.send(g, "hermit"), 0)
	_ok(rh[0] == "", "the hermit with no champion: answered, nothing breaks")
	g.champion = cid
	g.wounded = {"Militia": 100}
	var a0: int = g.army["Militia"]
	Tidings.answer(g, Tidings.send(g, "healer"), 0)
	_ok(int(g.wounded.get("Militia", 0)) == 70 and int(g.army["Militia"]) == a0 + 30, "the healer: 30 of 100 wounded stand up (%s)" % [g.wounded])
	g.wounded = {}
	_ok(Tidings.answer(g, Tidings.send(g, "grove_back"), 1)[0] == "", "the grove's song with no wounded: fine")
	for r in 3:
		_setup(44)
		var mc: Dictionary = Tidings.send(g, "defector_back", r)
		Tidings.answer(g, mc, 0)
		var cv: Dictionary = g.saga["caravan"]
		_ok(not cv.is_empty() and cv["raid"] and cv["who"] == Season.RIVALS[r]["name"],
				"the captain's maps of %s lead to a caravan of %s" % [Season.RIVALS[r]["name"], cv.get("who", "-")])

	# 5. a map follow-up is not sent when its answer could fall after the map events' days
	_setup(52)
	var mdf: Dictionary = Tidings.send(g, "war_defector", 0)
	Tidings.answer(g, mdf, 0)
	g.day = Saga.ASC_END
	g.clock += 2 * 86400 + 60
	Tidings.tick(g)
	_ok(_mail_of("defector_back").is_empty(), "the captain's maps (a caravan to raid) do not come on day %d" % Saga.ASC_END)
	_setup(50)
	Tidings.answer(g, Tidings.send(g, "war_defector", 0), 0)
	g.day = 52
	g.clock += 2 * 86400 + 60
	Tidings.tick(g)
	_ok(not _mail_of("defector_back").is_empty(), "but they come on day 52")

	# 6. the Age's own event after a long time away (save on day 16, 3 days away): it happened while away, once
	for age in ["plenty", "ash", "storms", "iron", "hunt"]:
		_setup(16, "tide", age, 2)
		g.saga["next"] = {"wander": 1 << 40, "wave": 1 << 40, "caravan": 1 << 40, "siege": 1 << 40}
		g.save_game()
		var sv = bytes_to_var(FileAccess.get_file_as_bytes("user://save.dat"))
		sv["time"] = float(sv["time"]) - 3.0 * 86400.0
		var w0 := FileAccess.open("user://save.dat", FileAccess.WRITE)
		w0.store_buffer(var_to_bytes(sv))
		w0.close()
		g._reset()
		g.load_game()
		var n := 0
		for m in g.mail:
			if String(m["title"]).contains(SagaMore.AGE_EVENTS[age][0]["name"]):
				n += 1
		_ok(g.saga["age_ev"].has(0) and n <= 1 and int(g.day) >= 17, "%s: 3 days away from day 16 -> day %d, event 0 done %s, letters %d" % [age, g.day, g.saga["age_ev"], n])

	# 7. a lair's chief and brood: what the panel reads is what the battle holds (a Hollow wave raises the level)
	_setup(20)
	var ids: Array = []
	for id in Saga.map:
		if Saga.map[id]["kind"] == "lair":
			ids.append(id)
	var differ := PackedStringArray()
	var tried := 0
	var by_base := 0
	for d in range(10, 50):
		g.day = d
		for id in ids:
			var base := int(Saga.map[id]["level"])
			if base < 3 or base > 8:
				continue
			g.saga["wave"] = {"sector": Saga.sector_of(Saga.map[id]["pos"]), "until": int(g.clock) + 9999, "up": 3}
			var lvp := Saga.lair_level(g, id, base)
			var m := {"id": 1, "target": id, "info": {"level": base, "site_kind": "lair"}, "units": {"Militia": 10}, "hero": false}
			g.start_battle(m)
			var pb: Dictionary = g.pending_battle
			tried += 1
			var pc := HollowKin.chief(g, id, lvp, g.guards(lvp))
			if HollowKin.chief(g, id, base, g.guards(base)) != pc or HollowKin.brood(g, id, base) != HollowKin.brood(g, id, lvp):
				by_base += 1   # what the panel showed before 22 Dec 2026 (the base level)
			if pb.get("chief", {}) != pc or pb.get("brood", "") != HollowKin.brood(g, id, lvp) or int(pb["level"]) != lvp:
				differ.append("%s d%d" % [id, d])
	g.pending_battle = {}
	print("      in a wave (+3), %d of %d lair-days had another chief or brood than the base level reads" % [by_base, tried])
	_ok(differ.is_empty(), "in a Hollow wave the lair panel's level, chief and brood are the battle's (%d tried, %d differ %s)" % [tried, differ.size(), differ.slice(0, 4)])

	# 8. a chief battle the app is closed in and opened the next day: the same chief and brood fight on
	_setup(20)
	var cm := {}
	var cday := 0
	for d in range(10, 60):
		g.day = d
		for id in ids:
			var lv8 := int(Saga.map[id]["level"])
			var ch8 := HollowKin.chief(g, id, lv8, g.guards(lv8))
			g.day = d + 1
			var nx8 := HollowKin.chief(g, id, lv8, g.guards(lv8))
			g.day = d
			if lv8 >= 6 and not ch8.is_empty() and nx8 != ch8:   # the next day it holds another chief, or none
				cm = {"id": 77, "kind": "attack", "target": id, "info": {"level": lv8, "site_kind": "lair"}, "units": {"Militia": 40},
						"hero": false, "path": PackedVector2Array([Vector2.ZERO, Vector2.ONE]), "length": 1.0, "dist": 1.0, "phase": "battle",
						"work": 0.0, "work_total": 0.0, "loot": {}, "champion": ""}
				cday = d
				break
		if not cm.is_empty():
			break
	if cm.is_empty():
		_ok(false, "no chief lair found")
	else:
		g.army["Militia"] -= 40
		g.marches = [cm]
		g.start_battle(cm)
		var c0: Dictionary = g.pending_battle.get("chief", {}).duplicate()
		var b0: String = g.pending_battle.get("brood", "")
		g.pending_battle["left"] = {"mine": {"Militia": [30, 0.5]}, "foes": {String(c0["kind"]): [1, 0.4]}, "hero": 0.0, "champ": 0.0, "second": 0.0}
		g.save_game()
		g._reset()
		g.load_game()
		g.tut = -1
		g.day = cday + 1
		var m2: Dictionary = g.marches[0] if g.marches.size() > 0 else {}
		g.start_battle(m2)
		var c1: Dictionary = g.pending_battle.get("chief", {})
		print("      chief %s brood '%s' on day %d; after closing and opening on day %d: %s brood '%s'" % [c0.get("name"), b0, cday, cday + 1, c1.get("name", "-"), g.pending_battle.get("brood", "")])
		_ok(c1.get("name", "") == c0.get("name", "") and g.pending_battle.get("brood", "") == b0, "the chief and brood fight on after the app was closed overnight")
		g.pending_battle = {}

	# 9. vows across Ages: kept in Age 1, gift in Age 2 with another god, not sworn again, told once per Age
	_setup(10, "verdant")
	SagaMore._tick_vows(g)
	var told := 0
	for m in g.mail:
		if String(m["title"]).contains("vows"):
			told += 1
	g.saga["vow_n"]["verdant_heal"] = 2000
	SagaMore._tick_vows(g)
	_ok(told == 1 and SagaMore.kept(g, "verdant_heal") and g.titles.has("Mender of Sylvara"), "Verdant: told once, the Vow of the Mended kept")
	SagaMore._tick_vows(g)
	_reload()
	g.new_season()
	g.tut = -1
	g.domain = "ember"
	g.day = 3
	_ok(SagaMore.kept(g, "verdant_heal") and is_equal_approx(Saga.bonus(g, "production") / Tidings.mood(g, "production"), SagaMore.bonus(g, "production")) and is_equal_approx(SagaMore.bonus(g, "production"), 1.02),
			"next Age with Ember: the Mended's +2%% production carries (x%.2f)" % SagaMore.bonus(g, "production"))
	SagaMore._tick_vows(g)
	var lines: Array = SagaMore.season_lines(g)
	_ok(lines.size() == 2 and String(lines[0]).contains("Kharzul") and String(lines[1]).contains("1 of 10"), "Season panel: Ember's vows, 1 of 10 kept over every Age %s" % [lines])
	g.domain = "verdant"
	g.saga["vow_told"] = false
	SagaMore._tick_vows(g)
	var last: Dictionary = g.mail[0] if g.mail.size() > 0 else {}   # the newest letter
	_ok(String(last.get("text", "")).contains("Full Basket") and not String(last.get("text", "")).contains("Mended"), "Verdant again: the kept vow is not sworn again")
	g.day = 34
	g.domain = "ember"
	_ok(SagaMore.broken(g, SagaMore.VOWS["ember"][1]), "Ember's Short Fuse is broken after day 33")
	g.new_season()
	g.tut = -1
	g.day = 20
	_ok(not SagaMore.broken(g, SagaMore.VOWS["ember"][1]) and g.saga["vow_n"].is_empty(), "and sworn again in the next Age, counts from 0")

	# 10. a deeper oath across a save and an Age
	_setup(20)
	var oc: Dictionary = g.champs[g.champion]
	oc["oath"] = true
	oc["oath2_n"] = SagaMore.oath2_goal(g.champion) - 1
	_reload()
	g.new_season()
	g.tut = -1
	var oc2: Dictionary = g.champs[g.champion]
	_ok(oc2.get("oath", false) and int(oc2.get("oath2_n", 0)) == SagaMore.oath2_goal(g.champion) - 1, "a deeper oath's count carries over a save and an Age (%d of %d)" % [int(oc2.get("oath2_n", 0)), SagaMore.oath2_goal(g.champion)])

	# 12. Tide with each Aspect (every pick of tiers 1, 3, 4 and both bodies): a broken siege pays 20% more only with
	# Wavecaller, production +5% only with Pearlkeeper, the Aspect texts read their numbers
	var bad := PackedStringArray()
	var n12 := 0
	for a1 in 2:
		for a3 in 2:
			for a4 in 2:
				for body in UnitDefs.DOMAINS["tide"]["bodies"]:
					_setup(46, "tide")
					g.faith_total = 9000000
					g.god_body = body
					g.aspects = {1: a1, 3: a3, 4: a4}
					var base_p: int = Saga.dominion_prize(g, Saga.SIEGE_DOMINION, Saga.SIEGE_SHARE)
					var want_k := 1.2 if a1 == 0 else 1.0
					if Saga.siege_prize(g) != int(base_p * want_k):
						bad.append("prize %d/%d %s" % [a1, a3, body])
					var pr: float = g.bonus("production")
					g.aspects = {1: 1 - a1, 3: a3, 4: a4}
					var pr2: float = g.bonus("production")
					if a1 == 1 and not is_equal_approx(pr / pr2, 1.05):
						bad.append("production %.3f/%.3f" % [pr, pr2])
					n12 += 1
	_ok(bad.is_empty(), "Tide: %d Aspect picks, Wavecaller's siege prize and Pearlkeeper's production as written %s" % [n12, bad])
	_battle_part()
	return false


## 11. in the real battle: a chief that fell before the app closed stays down when the battle goes on (and is counted)
func _battle_part() -> void:
	_setup(20)
	var pb := {}
	for d in range(1, 200):
		g.day = d
		pb = {"march_id": -1, "camp": "probe_lair", "level": 8, "biome": "steppe", "site_kind": "lair", "name": "Chief probe",
				"tier": 1, "player": {"Militia": 30}, "hero": false, "enemy": {"Husk": 8, "Stonegrub": 3}, "champion": "",
				"foe_mods": {}}
		HollowKin.apply(g, pb)
		if pb.has("chief"):
			break
	g.pending_battle = pb.duplicate(true)
	change_scene_to_file("res://scenes/game/Battlefield.tscn")
	for i in 20:
		await process_frame
	var chief: Node = null
	for u in current_scene._units(1):
		if u.has_meta("chief"):
			chief = u
	_ok(chief != null, "a chief stands in battle (%s)" % pb.get("chief", {}).get("name", "-"))
	var st0: Dictionary = g.battle_state.call()
	_ok(not st0.get("chief_down", false), "the battle's state: chief standing")
	if chief != null:
		chief.die()
	for i in 3:
		await process_frame
	var st: Dictionary = g.battle_state.call()
	_ok(st.get("chief_down", false), "after it falls the state says so")
	st["sent"] = pb["player"].duplicate()
	var pb2 := pb.duplicate(true)
	pb2["left"] = st
	g.pending_battle = pb2
	change_scene_to_file("res://scenes/game/Battlefield.tscn")
	for i in 20:
		await process_frame
	var again := 0
	for u in current_scene._units(1):
		if u.has_meta("chief"):
			again += 1
	_ok(again == 0 and g.battle_state.call().get("chief_down", false), "the battle goes on without it (%d chiefs), still down in its state" % again)
	print("QA41 PASS" if fails == 0 else "QA41 FAIL (%d)" % fails)
	quit(1 if fails else 0)
