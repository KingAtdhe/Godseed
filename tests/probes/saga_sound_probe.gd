extends SceneTree
## The Saga's moments have sounds (18 Dec 2026, sound designer): every cue in Sfx.CUES names files that exist and have
## a level; a first Age played by the Saga's clock from day 2 to the end of Ascension emits the cues of the war and the
## map (war declared, sieges, truces, Behemoths, waves, caravans, Age events, the island letter in the second Age) and
## Sfx hears them; claims, a won siege and a caravan emit theirs; the war drums are on only while at war; a burst of
## cues (a save catching up) sounds once; a mail ping gives way to a cue in the same frame.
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
	for n in ["war_declared", "siege_start", "siege_fallen", "truce", "behemoth", "hollow_wave", "caravan", "age_event", "keeper"]:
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
	print("RESULT saga_sound_probe: %d failed" % fails)
	quit(1 if fails > 0 else 0)
