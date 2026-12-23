extends SceneTree
## Do the texts tell the truth? Switches every Aspect and power on and off and compares what Game does with the
## numbers the player reads; checks that no placeholder is left open and that every voice line has its recording.
## godot --headless --path . -s tests/probes/text_probe.gd   (DUMP=file writes every effect value, to compare two
## versions of the rules)
var g: Node
var fails := 0
var checks := 0
const BONUS := ["attack", "defence", "regen", "march", "gather", "train_speed", "build_speed", "production", "faith"]


func _ok(c: bool, what: String) -> void:
	checks += 1
	if not c:
		fails += 1
		print("FAIL ", what)


func _state() -> Dictionary:
	var d := {}
	for k in BONUS:
		d[k] = g.bonus(k)
	d.merge(g.site_mod("x"))
	d["army"] = g.army_mods("")
	d["upkeep"] = g.upkeep()
	d["cost"] = g.cost_of("Templars")
	return d


func _cast(dm: String, rank: int) -> void:
	g.effects = []
	for p in Divine.ORDER[dm]:
		g.ranks[p] = rank
		g.effects.append({"id": p, "until": g.clock + 900.0, "site": "x", "sites": ["x"]})


func _dump(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	for dm in UnitDefs.DOMAIN_ORDER:
		g.domain = dm
		for body in UnitDefs.DOMAINS[dm]["bodies"]:
			g.god_body = body
			for a in [0, 1]:
				g.aspects = {1: a, 3: a, 4: a}
				for rank in [1, 3]:
					for on in [false, true]:
						g.ranks = {}
						_cast(dm, rank)
						if not on:
							g.effects = []
						f.store_line("%s %s %d %d %s %s" % [dm, body, a, rank, on, JSON.stringify(_state())])
	f.close()


func _pct(t: String, i := 0) -> float:   # the i-th number in a text
	var r := RegEx.create_from_string("[0-9]+([.][0-9]+)?")
	var m := r.search_all(t)
	return float(m[i].get_string()) if i < m.size() else -1.0


func _open_text(t: String, what: String) -> void:
	_ok(t != "" and not t.contains("{") and not t.contains("%d") and not t.contains("%s"), "%s: %s" % [what, t])


## One power or Aspect on against off: the value Game gives must be the number in the text.
func _same(what: String, got: float, want: float) -> void:
	_ok(absf(got - want) < 0.051, "%s: the game does %.2f, the text says %.2f" % [what, got, want])


func _on(p: String, f: Callable) -> Array:
	g.effects = []
	var a: float = f.call()
	g.effects = [{"id": p, "until": g.clock + 900.0, "site": "x", "sites": ["x"]}]
	var b: float = f.call()
	g.effects = []
	return [a, b]


func _check() -> void:
	g.aspects = {}
	g.ranks = {}
	var rise := func(v: Array) -> float: return (v[1] / v[0] - 1.0) * 100.0
	var drop := func(v: Array) -> float: return (1.0 - v[1] / v[0]) * 100.0
	var foe := func(k: String) -> Callable: return func(): return g.site_mod("x")[k]
	var own := func(k: String) -> Callable: return func(): return g.bonus(k)
	var body := {"ember": "Kilnwalker", "tide": "Tempest", "verdant": "Elderwood", "umbra": "Wraithlord", "aurum": "Sunknight"}
	for rank in [1, 4]:
		for row in [["ember", "warfire", own.call("attack"), rise, 0], ["ember", "meteorbrand", foe.call("def"), drop, 0],
				["ember", "cataclysm", foe.call("hp"), drop, 1], ["tide", "tidalsurge", foe.call("speed"), drop, 0],
				["tide", "tidalsurge", foe.call("dmg"), drop, 1], ["verdant", "worldtree", own.call("faith"), rise, 0],
				["umbra", "eclipse", foe.call("dmg"), drop, 1], ["aurum", "sunwardshield", own.call("defence"), drop, 0],
				["aurum", "edict", own.call("gather"), rise, 0], ["aurum", "edict", own.call("build_speed"), rise, 0]]:
			g.domain = row[0]
			g.god_body = body[row[0]]
			g.ranks = {row[1]: rank}
			_same("%s rank %d" % [row[1], rank], row[3].call(_on(row[1], row[2])), _pct(Divine.power_text(row[1], g.pw(row[1])), row[4]))
	for p in Divine.POWERS:
		_open_text(Divine.power_text(p, 1.3), p)
	for dm in Divine.ASPECTS:
		for st in Divine.ASPECTS[dm]:
			for k in 2:
				_open_text(Divine.aspect(dm, st, k)["text"], dm)
	for t in Champions.TALENTS:
		var td: Dictionary = Champions.TALENTS[t]
		_same(t, _pct(td["text"]), td["per"] / 60.0 if td["key"] == "warning" else td["per"] * 100.0)
	for t in Buildings.RESEARCH:
		var r: Dictionary = Buildings.RESEARCH[t]
		_same(t, _pct(r["text"]), r["per"] if r["per"] >= 1.0 else r["per"] * 100.0)
	g.buildings["walls"] = Buildings.MAX_LEVEL
	_same("walls", _pct(Buildings.DEFS["walls"]["text"], 1), (1.0 - g.wall_guard()) * 100.0)
	for e in Events.EVENTS:
		_open_text(Events.text(e), e)
	for p in Season.PHASES:
		_open_text(Season.phase_text(p), p["id"])
	for rank in [1, 2, 3, 4]:
		_open_text(Season.verdict("The Thornbound", rank), "verdict")
	for t in UnitDefs.TROOPS:   # every elite trait has its line
		if UnitDefs.TROOPS[t].has("trait"):
			_open_text(load("res://scripts/ui/details.gd").trait_text(UnitDefs.TROOPS[t]["trait"]), t)
	for c in UnitDefs.CHAMPIONS:
		_open_text(load("res://scripts/ui/details.gd").skill_text(UnitDefs.CHAMPIONS[c]["skill"], 1.4), c)
	# voice: a recording for every line, a line for every recording
	for dm in Lore.GOD_VOICE:
		for k in Lore.GOD_VOICE[dm]:
			_ok(ResourceLoader.exists("res://audio/voice/%s_%s.ogg" % [dm, k]), "no recording: %s_%s" % [dm, k])
		for st in [1, 2, 3, 4]:
			_ok(ResourceLoader.exists("res://audio/voice/%s_stage%d.ogg" % [dm, st]), "no recording: %s_stage%d" % [dm, st])
		_ok(ResourceLoader.exists(Tutorial.voice_path(dm)), "no recording: god_" + dm)
	# what changed this round in Game's letters
	g.mail = []
	g.day = 20
	g.sites = {"shrine0": {"alive": true, "held": true}, "pass1_0": {"alive": true, "held": true}}
	g._lost("shrine0", "The Thornbound")
	g._lost("pass1_0", Season.HORDE)
	_ok(g.mail.size() == 1 and g.mail[0]["text"].count("taken by") == 2, "one Land lost letter a day")
	_ok(g.breach({"Knights": 18, "Trebuchet": 2}, false) >= 1.0 and g.breach({"Knights": 20}, false) == 0.0, "breach")


func _initialize() -> void:
	await process_frame
	g = root.get_node("Game")
	g._reset()
	g.playing = false
	g.faith_total = 500000
	g.buildings["sanctum"] = 25
	g.army["Templars"] = 100
	g.clock = 1000.0
	if OS.get_environment("DUMP") != "":
		_dump(OS.get_environment("DUMP"))
	if has_method("_check"):
		call("_check")
	_saga_words()
	_mission_words(root.get_node("Game"))
	_plurals()
	print("text probe: %d checks, %d failed" % [checks, fails])
	quit(1 if fails else 0)


## The Saga's words (SagaText) say what the rules do: each oath letter names its champion's oath, every page they
## unlock exists, every Behemoth, Age and champion has its text.
func _saga_words() -> void:
	var want := {"lead": "victories", "high": "level 8 or more, or Behemoths", "ruin": "ruins", "land": "Passes, shrines or Gates", "lord": "lord"}
	for id in UnitDefs.CHAMPIONS:
		_ok(SagaText.BIO.has(id) and SagaText.OATH_LETTERS.has(id), "champion texts for " + id)
		var st: String = SagaText.OATH_LETTERS.get(id, {}).get("start", "")
		_ok(st.contains(want[Saga.oath_kind(id)]) and st.count("%d") == 1, "oath letter of %s says its oath (%s)" % [id, Saga.oath_kind(id)])
		# the deeper oath in the champion's own voice: its own kind, one count, a kept letter, not the shared one
		var k2 := SagaMore.oath2_kind(id)
		var want2: String = {"lead": "victories", "high": "level 8 or more, or Behemoths", "ruin": "ruins", "land": "Passes, shrines or Gates", "lord": "lords"}[k2]
		var o2: Dictionary = SagaText.OATH2_LETTERS.get(id, {})
		var s2: String = o2.get("start", "")
		var e2: String = o2.get("kept", "")
		_ok(s2.contains(want2) and s2.count("%d") == 1 and s2.count("%") == 1 and e2 != "" and not e2.contains("%") and
				SagaMore.oath2_letter(id, "start") == s2 and SagaMore.oath2_letter(id, "kept") == e2 and s2 != SagaMore.OATH2_SWORN[k2] and
				e2 != SagaMore.OATH2_KEPT and s2.length() <= 160 and e2.length() <= 140,
				"deeper-oath letters of %s in its own voice (%s, %d): %d / %d letters" % [id, k2, SagaMore.oath2_goal(id), s2.length(), e2.length()])
	_ok(SagaText.OATH2_LETTERS.size() == UnitDefs.CHAMPIONS.size() and SagaMore.oath2_letter("nobody", "kept") == SagaMore.OATH2_KEPT,
			"every champion has its own deeper-oath letters (%d), a missing one falls back to the shared" % SagaText.OATH2_LETTERS.size())
	for b in UnitDefs.BEHEMOTHS:
		_ok(SagaText.WANDER.has(b) and Lore.PAGES.has("deep_" + b), "wandering letter and page for " + b)
	for a in Season.AGE_ORDER:
		_ok(Lore.PAGES.has("age_" + a) and SagaText.BOON_LORE[a].size() == Saga.BOONS[a].size(), "Age page and event lines for " + a)
	for v in SagaText.RIVAL_VOICE:
		_ok(Lore.PAGES.has(v["page"]), "alliance page " + v["page"])
	for pg in ["surge", "wander", "vaults", "crown"]:
		_ok(Lore.PAGES.has(pg), "page " + pg)
	for d in Saga.WAR_NEWS:
		_ok(SagaText.WAR_ALT.has(d) and SagaText.WAR_ALT[d].size() == 2, "war council versions for day %d" % d)
		for t in SagaText.WAR_ALT.get(d, []):
			_ok(t.contains("{crown}") == String(Saga.WAR_NEWS[d]["text"]).contains("{crown}"), "war council day %d keeps the Crown's number" % d)
	for t in SagaText.WAVE:
		_ok(t.count("%d") == 2 and t.count("%s") == 1 and t.contains("half as much loot again"), "wave letter: " + t.left(30))
	for dm in Saga.CHAINS:
		_ok(Saga.CHAINS[dm].has("end"), "saga ending for " + dm)


## Each mission's how-to is filled with the rules' numbers, names a place that is there, and has something to beat: in
## every Age a lair of the asked level, or a rival lord of it (the Age of Storms has no lair of level 8), whom Missions
## count too.
func _mission_words(g: Node) -> void:
	var m0: Dictionary = g.missions
	var dm0: String = g.domain
	var day0: int = g.day
	for dm in UnitDefs.DOMAIN_ORDER:
		g.domain = dm
		for d in Missions.CHAIN:
			g.missions = Missions.fresh()
			g.missions["id"] = d["id"]
			g.missions["on"] = true
			var cur: Dictionary = Missions.current(g)
			var t: String = cur["text"]
			_ok(not t.contains("%") and not t.contains("{") and t.ends_with(".") and t.length() <= 175, "how to %s (%s, %d letters)" % [d["id"], dm, t.length()])
			if dm == "ember":
				print("  %s: %s | %s" % [d["id"], cur["title"], t])
	g.day = 38
	var hunts := {}
	for d in Missions.CHAIN:
		if d.has("lv"):
			hunts[d["id"]] = Missions._text(g, d)
	_ok(hunts["h_hunt3"].contains("Outer Wilds") and hunts["k_hunt5"].contains("Heartlands") and hunts["t_hunt9"].contains("2 levels stronger"),
			"a hunt says where lairs of its level are")
	var lairs := {}
	for age in Season.AGE_ORDER:
		Saga.patch_map(WorldGen.island().sites, age)
		var outer := 0
		var top := 0
		for s in WorldGen.island().sites:
			if s["kind"] == "lair":
				top = maxi(top, int(s["level"]))
				if WorldGen.ring_of(s["pos"]) == "outer":
					outer = maxi(outer, int(s["level"]))
		_ok(outer >= 3 and top >= 7 and top + Season.TIDE_LEVEL_UP >= 9, "%s: lairs up to %d in the Outer Wilds, %d in all" % [age, outer, top])
	Saga.patch_map(WorldGen.island().sites, g.age)
	g.day = 21
	_ok(g.lord_level("heart") >= Missions.MAP_LAIR, "a Heartlands lord of level %d stands in on day 21" % g.lord_level("heart"))
	g.missions = Missions.fresh()
	g.missions["id"] = "d_hunt8"
	g.missions["on"] = true
	g.pending_battle = {"level": g.lord_level("heart"), "site_kind": "city"}
	Missions.note(g, "hunt", 1)
	g.pending_battle = {}
	_ok(int(g.missions["n"]) == 1, "and a lord beaten counts")
	# a chapter's champion when every one of that kind is yours: the 20 Sigils are named
	var r := {"grain": 1, "sigils": 10, "champion": ""}
	_ok(Missions.reward_text(r).contains("%d Sigils" % (10 + Missions.ALL_OWNED)), "Sigils instead of a champion: " + Missions.reward_text(r))
	g.missions = m0
	g.domain = dm0
	g.day = day0


## One and many ("20 Slinger", "1 gods", 22 Dec 2026).
func _plurals() -> void:
	for t in UnitDefs.TROOP_ORDER:
		var n: String = UnitDefs.TROOPS[t]["name"]
		var many := Lang.count(20, n).trim_prefix("20 ")
		var one := Lang.count(1, n).trim_prefix("1 ")
		_ok(many != one or n in ["Militia", "Godguard"], "1 %s, 20 %s" % [one, many])
	for h in UnitDefs.HOLLOW:
		if not UnitDefs.is_boss(h):
			var n2: String = UnitDefs.HOLLOW[h]["name"]
			_ok(Lang.count(1, n2).trim_prefix("1 ") != Lang.count(5, n2).trim_prefix("5 "), "1 and 5 " + n2)
	# every text with a number and a word in the plural names its singular, unless the number is never 1
	_ok(Lang.f("Pantheon of %d [god|gods]: +%d%% production", [1, 2]) == "Pantheon of 1 god: +2% production", "Pantheon of 1 god")
