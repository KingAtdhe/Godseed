extends SceneTree
## Daily Rites logic (not shipped): the day's five are stable for a day and change the next, events count, claims
## pay once, the Rite of the Day needs all five, and the first-day timer caps hold.
## godot --headless --path . -s tests/probes/rites_probe.gd
var fails := PackedStringArray()


class FakePlugin extends Object:
	var news := 0

	func cancelAll() -> void:
		news = 0

	func show(_title: String, _text: String, _secs: int, _id: int, alert: bool) -> void:
		news += 0 if alert else 1


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		fails.append(what)


func _process(_d: float) -> bool:
	var g: Node = root.get_node("Game")
	g._reset()
	var a: Array = g.rites_today().duplicate(true)
	_check(a.size() == Rites.PER_DAY, "five rites")
	_check(a[0]["id"] == "hunt", "hunting is always one")
	_check(var_to_str(g.rites_today()) == var_to_str(a), "same rites while the day lasts")
	print("  day 1: ", a.map(func(r): return Rites.text(r)))
	var before: int = g.resources["faith"]
	for k in 3:
		g.note("hunt")
	_check(int(g.rites_today()[0]["n"]) == 3, "hunts counted")
	_check(g.rites_ready() >= 1, "one ready to claim")
	var got: Dictionary = g.claim_rite(0)
	_check(int(got.get("faith", 0)) > 0 and int(g.resources["faith"]) > before, "claim pays Faith")
	_check(g.claim_rite(0).is_empty(), "a claim pays once")
	_check(g.claim_rites_bonus().is_empty(), "no Rite of the Day before all five")
	for r in g.rites_today():
		r["n"] = r["goal"]
	for i in Rites.PER_DAY:
		g.claim_rite(i)
	_check(not g.claim_rites_bonus().is_empty(), "Rite of the Day after all five")
	g.day = 2
	var b: Array = g.rites_today()
	_check(not g.rites_bonus and b.all(func(r): return not r["claimed"] and int(r["n"]) == 0), "new day, new rites")
	print("  day 2: ", b.map(func(r): return Rites.text(r)))
	# first-day timers
	g.clock = 10.0
	_check(g.timer_cap(900.0) == 60.0, "first 30 minutes: 1 minute cap")
	g.clock = 4000.0
	_check(g.timer_cap(7200.0) == 1800.0, "day 1: 30 minute cap")
	g.clock = 90000.0
	_check(g.timer_cap(7200.0) == 7200.0, "after day 1: no cap")
	# speed-ups and Ichor
	g._reset()
	g.clock = 200000.0
	g.resources = {"grain": 99999, "timber": 99999, "stone": 99999, "ore": 99999, "faith": 0}
	g.add({"ichor": 500, "m5": 2, "h1": 1})
	_check(g.ichor == 500 and int(g.speedups["m5"]) == 2, "Ichor and speed-ups added from loot")
	g.faith_total = 500000
	g.buildings["sanctum"] = 12
	_check(g.start_build("sanctum") == "", "sanctum upgrade started")
	var t0: float = g.timer_left("build:sanctum")
	g.use_speedup("build:sanctum", "m5")
	var t1: float = g.timer_left("build:sanctum")
	print("  farm timer ", t0, " -> ", t1)
	_check(absf((t0 - t1) - 300.0) < 1.0 or t1 == 0.0, "5 min speed-up takes 5 minutes")
	_check(int(g.speedups["m5"]) == 1, "speed-up used up")
	var cost: int = g.ichor_cost("build:sanctum")
	var lv0: int = g.level("sanctum")
	_check(g.finish_with_ichor("build:sanctum") == "" and g.level("sanctum") == lv0 + 1, "finish with Ichor builds it")
	_check(g.ichor == 500 - cost, "Ichor spent: %d" % cost)
	g.train("Militia", 10)
	var tt: float = g.timer_left("training")
	g.use_speedup("training", "h1")
	_check(g.training.is_empty() and tt < 3600.0, "an hour speed-up finishes a short training queue")
	g.ichor_week_mins = g.ICHOR_WEEK_MINS
	g.ichor_week = g.day / 7
	g.start_build("lumbercamp")
	_check(g.finish_with_ichor("build:lumbercamp") != "", "weekly Ichor finishing cap holds")
	# champions: recruiting, stars, gear, XP, ruins
	g._reset()
	_check(g.champs.has(g.champion), "the starting champion is owned")
	_check(int(g.loot(4).get("relics", 0)) > 0 and int(g.loot(4).get("sigils", 0)) > 0, "lairs drop Relics and Sigils")
	_check(int(g.ruin_loot(3)["sigils"]) >= 4, "ruins drop more Sigils")
	_check(g.recruit("Dorran") != "", "recruiting needs Sigils")
	g.add({"sigils": 200, "relics": 200, "ore": 5000})
	_check(g.recruit("Dorran") == "" and g.champs.has("Dorran"), "recruit with Sigils")
	var p0: Dictionary = g.champ_power("Dorran")
	_check(g.star_up("Dorran") == "" and int(g.champs["Dorran"]["stars"]) == 2, "star up")
	_check(float(g.army_mods("Dorran")["attack"]) > float(g.army_mods("")["attack"]), "2 stars: march attack up")
	_check(g.forge_gear("Dorran", "weapon") != "", "gear needs a Forge")
	g.buildings["forge"] = 1
	_check(g.forge_gear("Dorran", "weapon") == "" and int(g.champs["Dorran"]["gear"]["weapon"]) == 1, "forge a weapon")
	g.add_champion_xp("Dorran", 500)
	_check(int(g.champs["Dorran"]["lv"]) > 1, "XP raises the level: %d" % int(g.champs["Dorran"]["lv"]))
	var p1: Dictionary = g.champ_power("Dorran")
	print("  Dorran power ", p0, " -> ", p1)
	_check(float(p1["dmg"]) > float(p0["dmg"]) and float(p1["hp"]) > float(p0["hp"]), "champion grows stronger")
	# talents
	g._reset()
	var kc: Dictionary = g.champs[g.champion]
	_check(g.learn_talent(g.champion, "forager") != "", "no talents before level 10")
	kc["lv"] = 12
	_check(Champions.talent_points(kc) == 3, "3 points at level 12")
	var gb: float = g.bonus("gather")
	_check(g.learn_talent(g.champion, "forager") == "" and g.learn_talent(g.champion, "forager") == "", "learn Forager twice")
	_check(absf(g.bonus("gather") / gb - 1.04) < 0.001, "Forager 2: +4% gathering for the city")
	var wd: float = g.wall_guard()
	g.learn_talent(g.champion, "stalwart")
	_check(g.wall_guard() < wd and Champions.talent_points(kc) == 0, "Stalwart: defenders safer at home; points spent")
	g.ichor = 100
	_check(g.reset_talents(g.champion) == "" and Champions.talent_points(kc) == 3 and g.ichor == 50, "reset for 50 Ichor")
	kc["stars"] = 3
	_check(float(g.army_mods(g.champion)["defence"]) < float(g.army_mods("")["defence"]), "Iron Will: less damage taken")
	# the Codex
	_check(g.codex.has("maker") and g.codex.has("god_" + g.domain), "the myth and your god from the start")
	g.add({"sigils": 50})
	g.recruit("Odrin")
	_check(g.codex.has("god_tide"), "a Tide champion unlocks Merrowen's page")
	# upkeep, march slots, scouting, healing, Keeper level
	g._reset()
	_check(g.march_slots() == 2, "2 march slots at Seed")
	g.faith_total = 500000
	g.buildings["sanctum"] = 20
	_check(g.march_slots() == 5, "5 at Ascendant")
	g._reset()
	var up: int = g.upkeep()
	var gr0: int = g.resources["grain"]
	g._tick_upkeep(3600.0)
	_check(up > 0 and g.resources["grain"] == gr0 - up, "troops eat %d Grain an hour" % up)
	g.resources["grain"] = 0
	g.resources["timber"] = 500
	g.training = [{"type": "Militia", "left": 1.0}]
	g._tick_training(5.0)
	_check(g.training.size() == 1 and g.starving(), "out of Grain: training stops")
	g.resources["grain"] = 5000
	var m: Dictionary = g.send_march("scout", "lord0", {}, false, PackedVector2Array([Vector2.ZERO, Vector2(10, 0)]), {})
	_check(not m.is_empty(), "a scout march needs no troops")
	for k in 60:
		g._tick_marches(1.0)
	_check(g.scouted_now("lord0"), "the scout report arrives")
	g.army["Militia"] = 10
	g.wounded = {"Militia": 2}
	g._heal_t = 0.0
	var c0: Dictionary = g.resources.duplicate()
	var half: float = float(g.COST["Militia"]["time"]) * 0.5
	g._tick_healing(maxf(1.0, half) + 0.01)
	_check(int(g.army["Militia"]) == 11 and int(c0["grain"]) - int(g.resources["grain"]) == int(ceil(int(g.COST["Militia"]["grain"]) * 0.25)),
			"healing: half the training time, 25% of the cost")
	# hunts wound every loss
	var hm: Dictionary = g.send_march("attack", "outer_lair0", {"Militia": 4}, false, PackedVector2Array([Vector2.ZERO, Vector2(5, 0)]),
			{"level": 1, "site_kind": "lair"})
	g.pending_battle = {"march_id": hm["id"], "site_kind": "lair", "level": 1, "enemy": {"Husk": 3}, "champion": ""}
	g.wounded = {}
	g.finish_battle(true, {"Militia": 1}, false)
	_check(int(g.wounded.get("Militia", 0)) == 3, "a Hollow hunt: every loss is wounded")
	var kl: int = g.keeper_level()
	g.add({"faith": 20000})
	_check(g.keeper_level() > kl, "Faith raises the Keeper level: %d" % g.keeper_level())
	# the weekly event and the Return Gift
	g._reset()
	g.day = 1
	g.event_clock = 1797638400.0   # 19 Dec 2026, a Saturday (UTC); the calendar is local, so check by window id
	var ev0: String = g.event_today()
	print("  event at the test time: ", ev0, " ", g.event_window())
	g.event_points = 0.0
	g.event_claimed = []
	for k in 5:
		g.note("battle" if ev0 != "builders" else "build")
	_check(g.event_points > 0.0, "the running event scores points")
	g.event_points = 60.0
	_check(not g.claim_event(0).is_empty() and g.claim_event(0).is_empty(), "a milestone pays once")
	g.event_clock = float(g.event_window()["ends"]) + 10.0
	_check(g.event_today() != ev0 and g.event_points == 0.0 and g.event_claimed.is_empty(), "the next event starts fresh")
	var seen := {}
	for d in 7:
		g.event_clock = 1797638400.0 + d * 86400.0
		seen[g.event_today()] = true
	_check(seen.size() == 4, "four events over a week: %s" % str(seen.keys()))
	g.event_clock = -1.0
	g.playing = true
	g.save_game()
	var d: Dictionary = bytes_to_var(FileAccess.get_file_as_bytes(g.SAVE_PATH))
	d["time"] = Time.get_unix_time_from_system() - 4 * 86400.0
	var fw := FileAccess.open(g.SAVE_PATH, FileAccess.WRITE)
	fw.store_buffer(var_to_bytes(d))
	fw.close()
	var h1: int = int(g.speedups["h1"])
	g.load_game()
	_check(not g.return_gift.is_empty() and int(g.speedups["h1"]) >= 3, "a Return Gift after 4 days away")
	g.playing = false
	# city defence
	g._reset()
	g.tut = -1
	g.clock = g.SHIELD_SECS - 10.0
	g._tick_raids(1.0)
	_check(g.raid.is_empty(), "no raids during the newcomer shield")
	g.clock = g.SHIELD_SECS + 10.0
	g._raid_next = g.clock - 1.0
	g._tick_raids(1.0)
	_check(not g.raid.is_empty() and float(g.raid["arrive"]) - g.clock >= 590.0, "a raid is announced with warning")
	print("  raid: ", g.raid["name"], " level ", g.raid["level"], " ", g.raid["army"])
	g.resources["grain"] = 10000
	g.army["Militia"] = 0
	g.army["Slinger"] = 0
	g.clock = float(g.raid["arrive"]) + 1.0
	g.defence_ui = false
	g._tick_raids(1.0)
	_check(g.raid.is_empty() and not g.defence_result.is_empty(), "a raid fought without you")
	print("  result: ", g.defence_result)
	_check(not g.defence_result["won"] and int(g.defence_result["plunder"].get("grain", 0)) > 0 and \
			int(g.resources["grain"]) >= g.protected_res(), "a weak city is plundered, the Storehouse keeps its share")
	# notifications plan
	g._reset()
	g.clock = 200000.0
	g.resources = {"grain": 99999, "timber": 99999, "stone": 99999, "ore": 99999, "faith": 0}
	g.faith_total = 500000
	g.buildings["sanctum"] = 12
	g.start_build("sanctum")
	g.start_build("farm")
	g.train("Militia", 40)
	g.raid = {"name": "Lord Hrafn", "arrive": g.clock + 3000.0}
	var plan: Array = Notify.plan(g)
	print("  notifications: ", plan.map(func(n): return "%s in %ds" % [n["title"], int(n["at"])]))
	_check(plan.filter(func(n): return not n["alert"]).size() <= 3 and plan.any(func(n): return n["alert"]),
			"at most 3 a day, plus the attack alert")
	g.raid = {}
	g.clock = 400000.0
	g._raid_next = 407200.0
	# the 3 a day hold over several visits (a stand-in for the Android plugin)
	var fake := FakePlugin.new()
	Engine.register_singleton(Notify.PLUGIN, fake)
	var was_on: bool = GameSettings.notifications
	GameSettings.notifications = true
	DirAccess.remove_absolute(Notify.LOG)
	g.raid = {}
	g.build_queue = []
	g.research_job = {}
	var total := 0
	_check(Notify.plan(g).filter(func(n): return not n["alert"]).size() == 1, "one thing to announce (training)")
	for visit in 5:
		Notify.deliver(g)
		total += fake.news
		var log_cfg := ConfigFile.new()   # time passes: what was planned has been shown
		log_cfg.load(Notify.LOG)
		log_cfg.set_value("planned", "at", log_cfg.get_value("planned", "at").map(
				func(_t): return int(Time.get_unix_time_from_system()) - 60))
		log_cfg.save(Notify.LOG)
	_check(total == Notify.PER_DAY, "five visits in a day still show 3 (%d)" % total)
	# the offer: after the first long build, once
	var asked: bool = GameSettings.notify_asked
	GameSettings.notifications = false
	GameSettings.notify_asked = false
	g.tut = -1
	g.build_queue = [{"id": "farm", "to": 2, "left": 1.0, "total": 300.0}]
	g._tick_city(5.0)
	_check(not Notify.should_offer(g), "a short build: no offer yet")
	g.build_queue = [{"id": "farm", "to": 3, "left": 1.0, "total": 1800.0}]
	g._tick_city(5.0)
	_check(Notify.should_offer(g), "the first long build: notifications are offered")
	GameSettings.notify_asked = true
	_check(not Notify.should_offer(g), "offered once")
	GameSettings.notify_asked = asked
	GameSettings.notifications = was_on
	Engine.unregister_singleton(Notify.PLUGIN)
	fake.free()
	DirAccess.remove_absolute(Notify.LOG)
	_check(Notify.plan(g).any(func(n): return n["alert"] and absf(float(n["at"]) - 7200.0) < 1.0),
			"an attack that sets out while you are away is announced")
	# god voices: every line has its file, every Aspect and body its lines
	var missing := PackedStringArray()
	for dm in Lore.GOD_VOICE:
		for k in Lore.GOD_VOICE[dm]:
			if not ResourceLoader.exists("res://audio/voice/%s_%s.ogg" % [dm, k]):
				missing.append("%s_%s.ogg" % [dm, k])
		for st in [1, 3, 4]:
			for pick in 2:
				if not Lore.GOD_VOICE[dm].has("aspect_" + Divine.aspect(dm, st, pick)["id"]):
					missing.append("line for " + Divine.aspect(dm, st, pick)["id"])
		for body in UnitDefs.DOMAINS[dm]["bodies"]:
			for k in ["greet", "win", "march"]:
				if not Lore.GOD_VOICE[dm].has("%s_%s" % [k, body.to_lower()]):
					missing.append("%s line for %s" % [k, body])
	_check(missing.is_empty(), "god voices complete " + ", ".join(missing))
	_check(Lore.voice_key("ember", "aspect", "pyrelord") == "aspect_pyrelord" and \
			Lore.voice_key("ember", "loss", "Flameborn") == "loss" and Lore.voice_key("ember", "march") == "march",
			"a line without its own variant falls back to the general one")
	# a sacked city wounds the god
	g._reset()
	g.tut = -1
	g.clock = 500000.0
	g.buildings["sanctum"] = 15
	g.add({"faith": 60000})
	var f0: int = g.faith_total
	var st0: int = g.stage()
	g.raid = {"lord": "lord0", "name": "X", "level": 3, "army": {"Templars": 500}, "arrive": g.clock}
	g._auto_defend()
	_check(not g.defence_result["won"] and g.is_wounded() and g.stage() == st0 and \
			g.faith_total == f0 - int((f0 - UnitDefs.STAGE_FAITH[st0]) * 0.1), "sacked: the god is Wounded, a tenth of the way lost, no stage lost")
	_check(g.power_state(Divine.POWERS.keys()[0]) == "wounded" and g.cast_power(Divine.POWERS.keys()[0]) != "", "no powers while Wounded")
	f0 = g.faith_total
	g.add({"faith": 1000})
	var slow: int = g.faith_total - f0
	g.clock = g.god_wounded + 1.0
	f0 = g.faith_total
	g.add({"faith": 1000})
	_check(absf((g.faith_total - f0) - 2.0 * slow) <= 1.0, "Faith income halves for 8 hours")
	# rivals measure themselves against your whole army
	g.army["Knights"] = 300
	var ra: Dictionary = g.raid_army(5, 1.2)
	_check(absf(g.strength(ra) / g.strength(g.army) - 1.2) < 0.05 and g.raid_army(5, 0.0) == g.lord_army(5), "raid strength follows the army")
	# picks hold; one Rite of Rebirth
	var two: Array = UnitDefs.DOMAINS[g.domain]["bodies"]
	g.body_picked = false
	_check(g.set_god_body(two[1]) and not g.set_god_body(two[0]) and g.god_body == two[1], "the body pick holds")
	g.aspects = {1: 0}
	_check(g.rebirth(1) and int(g.aspects[1]) == 1 and not g.rebirth(2) and g.god_body == two[1], "one Rite of Rebirth an Age")
	_check(not g.pick_aspect(1, 0), "the new pick holds")
	# story beats
	g._reset()
	g.tut = -1
	var beat: String = g.story_beat()
	_check(beat != "" and g.story_beat() == "" and g.mail.size() == 1, "the Age's opening beat, once, by mail too")
	# the season
	g._reset()
	_check(Season.phase(3)["id"] == "awakening" and Season.phase(20)["id"] == "shrinewars" and \
			Season.phase(38)["id"] == "tide" and Season.phase(50)["id"] == "ascension" and \
			Season.phase(55)["id"] == "interregnum", "phases by day")
	_check(Season.site_block("pass", 1, 3) != "" and Season.site_block("pass", 1, 5) == "", "Outer Passes open day 5")
	_check(Season.site_block("shrine", 0, 10) != "" and Season.site_block("gate", 0, 30) != "" and \
			Season.site_block("gate", 0, 44) == "", "shrines day 15, Gates in Ascension")
	print("  lord army lv 3: ", g.lord_army(3), "  lv 12: ", g.lord_army(12))
	# Shrine Wars: the rivals come for held shrines; about half their tries succeed
	g.day = 20
	var took := 0
	for k in 20:
		g.site_state("shrine1")["held"] = true
		g._tick_season(Season.SHRINE_RAID_EVERY + 1.0)
		took += 0 if g.held("shrine1") else 1
	_check(took > 3 and took < 17, "Shrine Wars: rivals took the shrine %d times in 20" % took)
	g.site_state("shrine1")["held"] = false
	# the Tide's hordes: bigger every day, weighed like troops; a held city is paid
	g.day = 36
	g.tut = -1
	g.clock = 500000.0
	g.army["Knights"] = 300
	g._raid_next = g.clock - 1.0
	g._tick_raids(1.0)
	_check(g.raid.get("lord", "") == "hollow", "the Tide sends a horde: %s" % str(g.raid.get("army", {})))
	var sh: float = g.strength(g.raid["army"]) / g.strength(g.army)
	_check(absf(sh - Season.HORDE_SHARE[0]) < 0.05, "a first-day horde is %.2f of your strength" % sh)
	var si: int = g.sigils
	g._auto_defend()
	_check(g.defence_result["won"] and g.sigils > si, "a horde driven off pays Sigils and Relics")
	g.day = 42
	_check(g.horde(1.0).has(UnitDefs.behemoth_today()), "the Behemoth walks with the last horde")
	# walls and siege, hosts at the Gates, upkeep
	_check(UnitDefs.breach({"Knights": 90, "Trebuchet": 10}) >= 1.0 and UnitDefs.breach({"Knights": 90}) == 0.0 and \
			UnitDefs.walls("gate", 14) > 0.25 and UnitDefs.walls("lair", 12) == 0.0, "a tenth in siege breaks the walls")
	_check(g.garrison(14, "gate") == g.garrison(14, "pass") and g.strength(g.garrison(14, "gate")) > 100.0, "the panel and the battle see the same Gate host")
	g.defence_result = {}
	g.day = 37
	g.site_state("shrine2")["held"] = true
	g._tick_season(Season.TIDE_RAID_EVERY + 1.0)
	_check(not g.held("shrine2"), "the Hollow Tide takes back a held shrine")
	g.day = 45
	g.site_state("gate0")["held"] = true
	g.site_state("gate1")["held"] = true
	g.site_state("heart")["held"] = true
	g._gate_t = -1e9   # no raids in this test
	g._tick_season(600.0)
	print("  dominion after 10 min with 2 Gates + Heart: ", g.dominion)
	_check(absf(float(g.dominion["you"]) - 80.0) < 0.5, "2 Gates + Heart: 8 Dominion a minute")
	g.add({"sigils": 50})
	g.recruit("Dorran")
	var ich: int = g.ichor
	g.day = 55
	g._tick_season(1.0)
	_check(not g.season_result.is_empty() and int(g.season_result["rank"]) == 1, "first place after the Interregnum")
	_check(g.mail.size() > 0 and int(g.mail[0]["loot"].get("ichor", 0)) == 1000, "the Age's reward comes by mail")
	g.claim_mail(int(g.mail[0]["id"]))
	_check(g.ichor == ich + 1000 and g.pantheon.size() == 1 and g.titles.size() == 1, "rewards, title and Pantheon")
	_check(g.claim_mail(int(g.mail[0]["id"])).is_empty(), "mail pays once")
	var age0: String = g.age
	g.new_season()
	_check(g.season == 2 and g.age != age0 and g.day == 1, "a new Age begins")
	_check(g.champs.has("Dorran") and g.pantheon.size() == 1 and g.ichor >= 1000, "champions, Ichor and Pantheon carry over")
	_check(g.codex.size() >= Lore.START.size(), "the Codex carries over")
	_check(g.level("barracks") == 1 and g.faith_total == 0 and g.season_result.is_empty(), "city and seed start again")
	g.playing = false
	print("RITES ", "PASS" if fails.is_empty() else "FAIL " + ", ".join(fails))
	return true
