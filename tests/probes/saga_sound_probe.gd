extends SceneTree
## The Saga's moments have sounds (18 Dec 2026, sound designer): every cue in Sfx.CUES names files that exist and have
## a level; a first Age played by the Saga's clock from day 2 to the end of Ascension emits the cues of the war and the
## map (war declared, sieges, truces, Behemoths, waves, caravans, Age events, the island letter in the second Age) and
## Sfx hears them; claims, a won siege and a caravan emit theirs; the war drums are on only while at war; a burst of
## cues (a save catching up) sounds once; a mail ping gives way to a cue in the same frame.
## 22 Dec 2026: the tidings (a letter, one coming back, a good and a bad answer, one left to lapse), the vows (told, kept,
## broken once), each Age's own events by slot, a saga step and the second saga's end, and a named chief in a real
## battle (its call, its fall) are heard by Sfx.
## godot --headless --path . -s tests/probes/saga_sound_probe.gd
var g: Node
var sfx: Node
var fails := 0
var got := {}


func _ok(c: bool, what: String) -> void:
	print(("ok    " if c else "FAIL  ") + what)
	if not c:
		fails += 1


func _on_cue(n: String) -> void:
	got[n] = int(got.get(n, 0)) + 1


func _play(season: int, from: int, to: int) -> Dictionary:
	var war := {}
	for d in range(from, to + 1):
		g.day = d
		for h in 24:
			g.clock += 3600.0
			Saga._t = Saga.TICK
			Saga.tick(g, 0.0)
			if h == 12:
				war[d] = Saga.at_war(g)
	return war


func _initialize() -> void:
	await process_frame
	g = root.get_node("Game")
	sfx = root.get_node("Sfx")
	g._reset()
	g.playing = false
	g.clock = 100000.0
	g.tut = -1
	g.keeper_xp = 150 * 16   # Keeper level 5: the reward letter
	g.saga_cue.connect(_on_cue)
	# every cue's files
	for n in sfx.CUES:
		var c: Array = sfx.CUES[n]
		var files: Array = [c[0]] + ([c[3]] if c.size() > 3 else [])
		for f in files:
			_ok(ResourceLoader.exists("res://audio/sfx/%s.ogg" % f) and SoundLevels.GAIN["sfx"].has(f), "%s: sfx/%s has a file and a level" % [n, f])
	_ok(ResourceLoader.exists("res://audio/ambient/war.ogg") and SoundLevels.GAIN["ambient"].has("war"), "the war bed has a file and a level")
	# a first Age by the Saga's clock
	g.season = 1
	g.age = Season.age_for(1)
	g.saga = Saga.fresh()
	for id in ["shrine0", "shrine1", "shrine2", "pass0", "pass1", "gate0"]:
		g.site_state(id)["held"] = true
	var war := _play(1, 2, 56)
	print("cues in the first Age: ", got, " sieges seen ", g.saga["stats"].get("sieges_seen", 0), " held ", g.sites.keys().filter(func(k): return g.sites[k]["held"]).size(), " next ", int(g.saga["next"]["siege"]) - int(g.clock), " raider ", Saga.raider(g, true))
	for n in ["war_declared", "siege_start", "siege_fallen", "truce", "behemoth", "hollow_wave", "caravan", "age_event", "keeper",
			"tiding", "tiding_lapsed"]:
		_ok(int(got.get(n, 0)) > 0, "%s came (%d)" % [n, int(got.get(n, 0))])
	_ok(not war.get(39, true) and war.get(41, false), "the war drums: off on day 39, on on day 41")
	_ok(not war.get(56, true), "the war drums: off after Ascension (day 56)")
	# a truce stops the drums
	g.day = 47
	g.saga["war"]["stance"] = ["war", "wary", "wary"]
	g.saga["war"]["truce"][0] = int(g.clock) + 3600 * 36
	_ok(not Saga.at_war(g), "the war drums: off in a truce")
	# battles and claims
	got.clear()
	g.saga["siege"] = {"site": "shrine0", "r": 0, "ends": int(g.clock) + 3600, "last": false}
	Saga.event_loot(g, {"event": "siege", "level": 5, "camp": "shrine0"})
	g.saga["caravan"] = {"site": "x", "until": int(g.clock) + 3600, "raid": false, "who": "x"}
	Saga.event_loot(g, {"event": "caravan", "level": 5, "camp": "x"})
	Saga.battle_won(g, {"site_kind": "shrine", "level": 3, "camp": "shrine1"})
	for n in ["siege_broken", "caravan_saved", "blessing"]:
		_ok(int(got.get(n, 0)) == 1, "%s came once" % n)
	# the second Age: the island letter
	got.clear()
	g.season = 2
	g.age = Season.age_for(2)
	g.saga = Saga.carry(g.saga)
	_play(2, 2, 3)
	_ok(int(got.get("island_change", 0)) == 1, "the island changed (second Age) came once")
	# Sfx: a burst sounds once, the big moments always, a ping gives way
	sfx.cues_heard.clear()
	sfx._cue_ms = -100000
	for i in 5:
		sfx.cue("keeper")
	sfx.cue("war_declared")
	_ok(sfx.cues_heard == ["keeper", "war_declared"], "a burst sounds once, war always: %s" % [sfx.cues_heard])
	await _moments_22dec()
	print("RESULT saga_sound_probe: %d failed" % fails)
	quit(1 if fails > 0 else 0)


func _setup(day: int, dm := "ember", age := "plenty") -> void:
	g._reset()
	g.tut = -1
	g.set_domain(dm)
	g.age = age
	g.season = 1
	g.day = day
	g.clock = day * 86400.0 + 3600.0
	g.playing = false
	g.buildings["sanctum"] = 10
	g.army["Militia"] = 100
	g.resources = {"grain": 900000, "timber": 900000, "stone": 500000, "ore": 90000, "faith": 50000}
	g.saga = Saga.fresh()
	Saga.map.clear()
	Saga.patch_map(WorldGen.island().sites, age)


func _heard(n: String, what: String) -> void:
	_ok(int(got.get(n, 0)) > 0, "%s: cue %s came (%d)" % [what, n, int(got.get(n, 0))])


func _moments_22dec() -> void:
	# a tiding that comes back days after its answer
	_setup(10)
	got.clear()
	var back_id := ""
	var back_i := -1
	for id in Tidings.all():
		var e: Dictionary = Tidings.all()[id]
		if e.get("map", false) or e.has("god") or e.has("age") or e.has("war") or e.has("follow"):
			continue
		for i in e["opts"].size():
			if e["opts"][i].has("later") and back_id == "":
				back_id = id
				back_i = i
	var m: Dictionary = Tidings.send(g, back_id)
	_ok(Tidings.answer(g, m, back_i)[0] == "", "answered %s (%d), it comes back later" % [back_id, back_i])
	g.saga["tidings"]["next"] = 1 << 40
	g.clock += 4 * 86400.0
	g.day += 4
	Tidings.tick(g)
	_heard("tiding_return", "a tiding came back")
	# answers: good and bad by what they did
	var tone := {"merchant:0": "tiding_good", "merchant:1": "tiding_good", "plague:1": "tiding_bad", "flood:1": "tiding_bad",
			"drought:1": "tiding_bad", "festival:0": "tiding_good", "festival:1": "tiding_bad", "envoy:0": "tiding_bad",
			"smith:0": "tiding_good", "nest:0": "tiding_good"}
	for k in tone:
		var id: String = k.split(":")[0]
		var i := int(k.split(":")[1])
		_ok(SfxBus.tiding_tone(id, i, "") == tone[k], "answer %s sounds %s" % [k, tone[k]])
	var fail_done := Lang.t(String(Tidings.all()["bandits"]["opts"][0]["fail"]["done"]))
	_ok(SfxBus.tiding_tone("bandits", 0, fail_done) == "tiding_bad" and SfxBus.tiding_tone("bandits", 0, "x") == "tiding_good",
			"the bandits: the odds decide good or bad")
	sfx.cues_heard.clear()
	sfx._cue_ms = -100000
	sfx.cue(SfxBus.tiding_tone("merchant", 0, ""))
	sfx.cue(SfxBus.tiding_tone("plague", 1, ""))
	_ok(sfx.cues_heard == ["tiding_good", "tiding_bad"], "Sfx plays a good and a bad answer: %s" % [sfx.cues_heard])
	# the vows: told on day 2, kept, broken once the day after its last day
	_setup(2, "ember")
	got.clear()
	SagaMore.tick(g)
	_heard("vow_told", "the vows letter")
	var vs := SagaMore.vows_of("ember")
	var lairs: Dictionary = vs.filter(func(v): return not v.has("by"))[0]
	g.saga["vow_n"][lairs["id"]] = int(lairs["n"])
	SagaMore.tick(g)
	_heard("vow_kept", "a vow kept")
	var by: Dictionary = vs.filter(func(v): return v.has("by"))[0]
	g.day = int(by["by"]) + 1
	SagaMore._broke_heard.clear()   # the first Age above already broke it once this session
	SagaMore.tick(g)
	SagaMore.tick(g)
	_ok(int(got.get("vow_broken", 0)) == 1 and int(got.get("deed", 0)) == 0, "a vow broken sounds once, the vow kept is not a Deed (%d)" % int(got.get("vow_broken", 0)))
	# each Age's own events, by slot
	var slots := {}
	for age in SagaMore.AGE_EVENTS:
		for i in SagaMore.AGE_EVENTS[age].size():
			_setup(SagaMore.AGE_EVENT_DAYS[i], "ember", age)
			got.clear()
			var sl: String = SagaMore.AGE_EVENTS[age][i]["slot"]
			if SagaMore.start_age_event(g, i) and int(got.get("age_event_" + sl, 0)) == 1:
				slots[sl] = int(slots.get(sl, 0)) + 1
	_ok(slots.size() == 3, "the Ages' own events sound by slot: %s" % [slots])
	for sl in slots:
		_ok(sfx.CUES.has("age_event_" + sl), "age_event_%s is in the table" % sl)
	# a saga step and the second saga's end
	_setup(30, "tide")
	got.clear()
	g.saga["chain"]["tide"] = {"step": 8, "n": 0}
	g.buildings["sanctum"] = 22
	for gid in ["gate1", "gate2"]:
		g.site_state(gid)["held"] = true
	for st in 8:
		var ch: Dictionary = g.saga["chain"]["tide_2"] if g.saga["chain"].has("tide_2") else Saga._chain(g)
		ch["n"] = int(SagaTwo.CHAINS["tide"]["steps"][st]["n"])
		Saga.claim(g, "saga:%d" % st)
	_ok(int(got.get("saga_step", 0)) == 7 and int(got.get("saga2_end", 0)) == 1 and int(got.get("saga_end", 0)) == 0,
			"the second saga: 7 steps and its own end (%s)" % [got])
	# a named chief in a real battle: its call after the drums, its fall
	_setup(20)
	var enemy := {"Husk": 8, "Militia": 4}
	var pb := {}
	for d in range(1, 200):
		g.day = d
		pb = {"march_id": -1, "camp": "probe_lair", "level": 8, "biome": "steppe", "site_kind": "lair", "name": "Chief probe",
				"tier": 1, "player": {"Militia": 10, "Slinger": 6}, "hero": false, "enemy": enemy.duplicate(), "champion": "",
				"foe_mods": {}}
		HollowKin.apply(g, pb)
		if pb.has("chief"):
			break
	_ok(pb.has("chief"), "a lair with a chief on day %d: %s" % [g.day, pb.get("chief", {}).get("name", "")])
	g.pending_battle = pb
	sfx.cues_heard.clear()
	sfx._cue_ms = -100000
	change_scene_to_file("res://scenes/game/Battlefield.tscn")
	for i in 75:   # 2.5 s at --fixed-fps 30: the call comes 1.8 s in
		await process_frame
	var chief: Node = null
	if current_scene != null:
		for u in current_scene._units(1):
			if u.has_meta("chief"):
				chief = u
	_ok(chief != null and sfx.cues_heard.has("chief"), "the chief's call in battle: %s" % [sfx.cues_heard])
	if chief != null:
		chief.die()
		await process_frame
	_ok(sfx.cues_heard.has("chief_fall"), "the chief's fall in battle: %s" % [sfx.cues_heard])
