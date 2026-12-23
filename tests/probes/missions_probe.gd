extends SceneTree
## The mission chain (not shipped): plays the whole chain for each god through the real rules (builds and stages as
## state, events through Game.note with the battle that is being settled, Aspects, bodies, stars and recruits through
## Game's own calls), checking for each mission that it waits while its need is unmet and starts by itself after,
## that events from before it started do not count, that it is not done before its goal, that the claim pays and moves
## on, and that its Go points at a real place. Then: a save in the middle, the end of the chain, the next Age, and every
## old save in tests/fixtures/saves. Prints MISSIONS PASS or MISSIONS FAIL. Writes user://save.dat.
## godot --headless --path . --fixed-fps 30 -s tests/probes/missions_probe.gd
const PANELS := ["powers", "heroes", "mail", "season", "rites"]
const SITES := ["lair", "node", "pass", "shrine", "ruin", "behemoth", "gate", "heart", "city", "caravan", "siege", "vault"]
var fails := 0
var g: Node


func _ok(ok: bool, what: String) -> void:
	if not ok:
		print("FAIL  " + what)
		fails += 1


func _note(d: Dictionary, n: int) -> void:
	var ev: String = d.get("ev", "")
	if d["k"] == "vow":
		ev = Missions._vow(g)["ev"]
	g.pending_battle = {"level": int(d.get("lv", 1)), "site_kind": "lair"}
	g.note(ev, n)
	g.pending_battle = {}


## Makes the realm meet mission d.
func _meet(d: Dictionary) -> void:
	var need: int = Missions._goal(g, d)
	match d["k"]:
		"lv":
			g.buildings[d["b"]] = maxi(int(g.buildings.get(d["b"], 0)), need)
			g.buildings["sanctum"] = maxi(int(g.buildings["sanctum"]), need)
		"stage":
			g.faith_total = maxi(g.faith_total, UnitDefs.STAGE_FAITH[need])
			g.buildings["sanctum"] = maxi(int(g.buildings["sanctum"]), 5 * need)
		"aspect":
			_ok(g.pick_aspect(need, 1), "%s: Aspect picked" % d["id"])
		"body":
			_ok(g.set_god_body(UnitDefs.DOMAINS[g.domain]["bodies"][1]), "%s: body picked" % d["id"])
		"champ":
			g.champs[g.champion]["lv"] = need
		"stars":
			while int(g.champs[g.champion]["stars"]) < need:
				g.sigils += Champions.STAR_COST[int(g.champs[g.champion]["stars"])]
				_ok(g.star_up(g.champion) == "", "%s: star up" % d["id"])
		"gear":
			g.buildings["forge"] = maxi(int(g.buildings.get("forge", 0)), 9)
			while Missions._have(g, d) < need:
				for s in Champions.SLOTS:
					if Missions._have(g, d) < need:
						var t := int(g.champs[g.champion]["gear"][s]) + 1
						var c := Champions.gear_cost(t)
						g.relics += int(c["relics"])
						g.resources["ore"] = int(g.resources["ore"]) + int(c["ore"])
						_ok(g.forge_gear(g.champion, s) == "", "%s: gear forged" % d["id"])
		"champs":
			for id in UnitDefs.CHAMPION_ORDER:
				if g.champs.size() < need and not g.champs.has(id):
					g.sigils += 40
					_ok(g.recruit(id) == "", "%s: recruit" % d["id"])
		"rank":
			var p: String = Divine.ORDER[g.domain][0]
			g.resources["faith"] = int(g.resources["faith"]) + 100000
			_ok(g.buy_rank(p) == "", "%s: rank bought" % d["id"])
		"hold":
			var k := 1
			while Missions._have(g, d) < need:
				g.sites["%s_%d" % [d["site"], k] if d["site"] != "shrine" else "shrine%d" % k] = {"alive": true, "held": true}
				k += 1
		"gates":
			for k in need:
				g.sites["gate%d" % k] = {"alive": true, "held": true}
		"saga":
			g.saga["chain"][g.domain] = {"step": need, "n": 0}
		"end":
			g._end_season()
		"ev", "vow":
			_note(d, need - 1)
			_ok(not Missions.current(g)["done"], "%s: not done one short" % d["id"])
			if d.has("lv"):   # a lair below the level does not count
				g.pending_battle = {"level": int(d["lv"]) - 1, "site_kind": "lair"}
				g.note(String(d["ev"]), 1)
				g.pending_battle = {}
				_ok(not Missions.current(g)["done"], "%s: a lower level does not count" % d["id"])
			_note(d, 1)


func _go_ok(go: Dictionary) -> bool:
	match go.get("to", ""):
		"city":
			return Buildings.DEFS.has(go.get("building", ""))
		"site":
			return SITES.has(go.get("site", "")) and go.has("level")
		"panel":
			return PANELS.has(go.get("panel", ""))
		"world":
			return true
	return false


## The line that opens each chapter: the running god's own, 50 different ones, no audio tag on the screen, translated.
func _chapter_lines() -> void:
	var code := Lang.code
	var seen := {}
	g._reset()
	g.tut = -1
	for dm in UnitDefs.DOMAINS:
		g.set_domain(dm)
		for ch in Missions.CHAPTERS.size():
			g.missions["id"] = Missions.CHAIN[Missions._first_of(ch)]["id"]
			var raw: String = Lore.GOD_VOICE[dm].get("chapter%d" % (ch + 1), "")
			var n := Lore.subtitle(raw).length()
			_ok(raw.begins_with("[") and n >= 60 and n <= 130 and not seen.has(raw), "%s chapter %d: a line of its own, 60-130 characters (%d)" % [dm, ch + 1, n])
			seen[raw] = true
			for c in ["en", "de", "fr", "es", "it", "pt_BR", "pl"]:
				Lang.use(c)
				var t: String = Missions.current(g)["chapter_text"]
				_ok(t.length() > 40 and not t.contains("[") and not t.contains("%") and (t.contains(Lore.subtitle(raw)) == (c == "en")),
						"%s chapter %d in %s: %s" % [dm, ch + 1, c, t])
	Lang.use(code)
	_ok(seen.size() == 50 and Lore.chapter_line("nobody", 1) == "" and Lore.chapter_line("ember", 11) == "", "50 lines; none for an unknown god or chapter")


func _play_chain(dm: String, save_at: int) -> void:
	seed(7)
	g._reset()
	g.new_game()
	g.playing = false
	g.set_domain(dm)
	g.champion = Tutorial.first_champion(dm)
	g.champs = {g.champion: Champions.new_entry()}
	var cur: Dictionary = Missions.current(g)
	_ok(cur["id"] == Missions.CHAIN[0]["id"] and cur["waiting"] != "", "%s: waits for the tutorial (%s)" % [dm, cur["waiting"]])
	g.note("collect", 5)
	g._process(1.0)
	_ok(not g.missions["on"], "%s: does not start during the tutorial" % dm)
	g.tut = -1
	g._process(1.0)
	_ok(g.missions["on"] and Missions.current(g)["waiting"] == "", "%s: starts by itself after the tutorial" % dm)
	g.resources = {"grain": 0, "timber": 0, "stone": 0, "ore": 0, "faith": 0}
	var claimed := 0
	var chapters := 0
	var guard := 0
	while Missions.current(g)["id"] != "" and guard < 200:
		guard += 1
		cur = Missions.current(g)
		var i: int = cur["index"] - 1
		var d: Dictionary = Missions.CHAIN[i]
		_ok(cur["title"] != "" and cur["text"] != "" and cur["chapter_title"] != "" and cur["reward_text"] != "",
				"%s %s: words" % [dm, d["id"]])
		_ok(_go_ok(cur["go"]), "%s %s: go %s" % [dm, d["id"], cur["go"]])
		var r: Dictionary = d.get("req", {})
		if int(r.get("day", 0)) > g.day:
			_ok(cur["waiting"] != "" and not g.missions["on"], "%s %s: waits for day %d" % [dm, d["id"], r["day"]])
			if d["k"] == "ev":   # an event before it starts does not count
				_note(d, Missions._goal(g, d))
			g.day = int(r["day"])
			g._process(1.0)
			_ok(g.missions["on"] and Missions.current(g)["waiting"] == "", "%s %s: starts by itself on day %d" % [dm, d["id"], g.day])
		_ok(g.missions["on"], "%s %s: running" % [dm, d["id"]])
		if d["k"] in ["ev", "vow"]:
			_ok(int(Missions.current(g)["have"]) == 0, "%s %s: counts from zero (%d)" % [dm, d["id"], Missions.current(g)["have"]])
		_meet(d)
		cur = Missions.current(g)
		_ok(cur["done"] and Missions.ready(g), "%s %s: done (%d / %d)" % [dm, d["id"], cur["have"], cur["need"]])
		var grain0 := int(g.resources["grain"])
		var ichor0: int = g.ichor
		var champs0: int = g.champs.size()
		var out: Array = Missions.claim(g)
		claimed += 1
		_ok(out[0] != "" and out[1] in ["mission", "chapter", "chain"], "%s %s: claim says %s" % [dm, d["id"], out])
		_ok(int(g.resources["grain"]) - grain0 == int(cur["reward"]["grain"]), "%s %s: Grain paid" % [dm, d["id"]])
		_ok(g.ichor - ichor0 == int(cur["reward"].get("ichor", 0)), "%s %s: Ichor paid" % [dm, d["id"]])
		if String(cur["reward"].get("champion", "")) != "":
			_ok(g.champs.size() == champs0 + 1 and g.champs.has(cur["reward"]["champion"]), "%s %s: champion joined" % [dm, d["id"]])
		if cur["chapter_end"]:
			chapters += 1
			_ok(out[1] != "mission", "%s %s: chapter's sound" % [dm, d["id"]])
		_ok(Missions.claim(g)[0] == "" or Missions.current(g)["done"], "%s %s: a claim pays once" % [dm, d["id"]])
		if claimed == save_at:
			if Missions.CHAIN[i + 1]["k"] in ["ev", "vow"] and g.missions["on"]:
				_note(Missions.CHAIN[i + 1], 1)   # a count in the middle of a mission
			var mid: Dictionary = g.missions.duplicate(true)
			g.save_game()
			g.missions = Missions.fresh()
			_ok(g.load_game(), "%s: loads in the middle" % dm)
			_ok(g.missions["id"] == mid["id"] and int(g.missions["n"]) == int(mid["n"]) and g.missions["on"] == mid["on"] \
					and int(g.missions["claimed"]) == int(mid["claimed"]), "%s: the mission survives a save (%s)" % [dm, g.missions])
			g.tut = -1
			g.playing = false
			g.missions["n"] = 0   # the next checks count from zero again
	_ok(claimed == Missions.CHAIN.size(), "%s: all %d missions claimed (%d)" % [dm, Missions.CHAIN.size(), claimed])
	_ok(chapters == Missions.CHAPTERS.size(), "%s: %d chapters" % [dm, chapters])
	cur = Missions.current(g)
	_ok(cur["id"] == "" and cur["waiting"] != "" and not Missions.ready(g) and Missions.claim(g)[0] == "", "%s: the end of the chain" % dm)
	_ok(Saga.banner_won(g, "keeper"), "%s: the Keeper's banner is won" % dm)
	print("  %s: %d missions, %d chapters, now: %s" % [dm, claimed, chapters, cur["waiting"]])
	# the next Age: the chain starts again at chapter 1, the banner stays
	g.new_season()
	g.playing = false
	_ok(g.missions["id"] == Missions.CHAIN[0]["id"] and g.missions["banner"] and int(g.missions["ages"]) == 1, "%s: next Age starts again" % dm)
	g._process(1.0)
	_ok(g.missions["on"], "%s: next Age's first mission runs" % dm)


func _old_saves() -> void:
	var dir := "res://tests/fixtures/saves"
	for file in DirAccess.get_files_at(dir):
		if not file.ends_with(".dat"):
			continue
		var d: Dictionary = bytes_to_var(FileAccess.get_file_as_bytes(dir + "/" + file))
		# r43_*: the Behemoth down, or fought, under the rules before 23 Dec 2026; r42_*: from the first version with missions, in the middle of the shrine or the Inner Pass (missions_play SAVE= plays on)
		_ok(d.has("missions") == (file.begins_with("r42_") or file.begins_with("r43_")), file + ": an old save")
		d["time"] = Time.get_unix_time_from_system() - 30.0
		var f := FileAccess.open("user://save.dat", FileAccess.WRITE)
		f.store_buffer(var_to_bytes(d))
		f.close()
		_ok(g.load_game(), file + " loads")
		g.playing = false
		g._process(1.0)
		var cur: Dictionary = Missions.current(g)
		_ok(cur["id"] != "" and cur["title"] != "", file + ": a mission")
		if file.begins_with("r42_"):   # one of the two it stood at, nothing lost of what was claimed
			_ok(cur["id"] in ["w_inner", "w_shrine"] and int(g.missions["claimed"]) == 38, file + ": goes on where it was (%s)" % cur["id"])
		print("  %s: day %d, Sanctum %d -> chapter %d, %s (%d / %d) %s" % [file, g.day, g.level("sanctum"), cur["chapter"], cur["title"],
				cur["have"], cur["need"], cur["waiting"]])
		g.save_game()
		_ok(g.load_game() and g.missions["id"] == cur["id"], file + ": saved and loaded again")
		g.playing = false


## Which chapter lines an old save still hears (Missions "said"): none in the middle of a chapter, its own once on the
## chapter's first mission; a new Age starts from nothing.
func _said() -> void:
	g._reset()
	g.tut = -1
	for i in Missions.CHAIN.size():
		var m := Missions.fresh()
		m.erase("said")
		m["id"] = Missions.CHAIN[i]["id"]
		var ch := int(Missions.CHAIN[i]["ch"])
		m = Missions.fix(m, g)
		_ok(m["said"] == (ch if i == Missions._first_of(ch) else ch + 1), "%s without `said`: %d" % [Missions.CHAIN[i]["id"], m["said"]])
	var over := Missions.fresh()
	over.erase("said")
	over["id"] = ""
	_ok(Missions.fix(over, g)["said"] == 10, "chain done: nothing left to say")
	g.buildings["sanctum"] = 12
	g.day = 20
	var first: Dictionary = Missions.fix({}, g)
	_ok(first["said"] == int(Missions.CHAIN[Missions._index(first["id"])]["ch"]), "a save from before the missions: the chapter it starts in is still to come (%d)" % first["said"])
	var m2 := Missions.fresh()
	m2["said"] = 7
	_ok(Missions.fix(m2.duplicate(), g)["said"] == 7 and Missions.carry(m2)["said"] == 0, "kept in a save, forgotten with the Age")


## Chapter 6 asks for the Inner Pass before the shrine behind it since 23 Dec 2026. Saves from the old order, written and
## loaded: each of the two missions is paid once, in an order that leads somewhere.
func _swapped() -> void:
	_ok(Missions._index("w_inner") < Missions._index("w_shrine"), "the Inner Pass comes before the shrine")
	# [the old mission, held places, done, day] -> what is asked and claimed from there
	for c in [["w_shrine", [], false, 16, ["w_inner", "w_shrine"]], ["w_shrine", [], false, 13, ["w_inner", "w_shrine"]],
			["w_shrine", ["pass2_0"], false, 16, ["w_inner", "w_shrine"]], ["w_shrine", ["pass2_0", "shrine0"], true, 16, ["w_shrine", "w_inner"]],
			["w_shrine", ["pass2_0"], true, 16, ["w_shrine", "w_inner"]], ["w_inner", ["shrine0"], false, 16, ["w_inner"]],
			["w_inner", ["pass2_0", "shrine0"], true, 16, ["w_inner"]]]:
		g._reset()
		g.tut = -1
		g.day = c[3]
		g.clock = (c[3] - 1) * 86400.0
		g.buildings["sanctum"] = 12
		for id in c[1]:
			g.sites[id] = {"alive": true, "held": true}
		g.missions = {"id": c[0], "n": 0, "on": c[3] >= 15, "ok": c[2], "since": 100, "claimed": 46, "banner": false, "ages": 0}
		var name := "old order, %s%s, day %d, holding %s" % [c[0], " done" if c[2] else "", c[3], c[1]]
		g.save_game()
		_ok(g.load_game(), name + ": loads")
		g.playing = false
		if c[2]:
			_ok(Missions.ready(g), name + ": what was done can still be claimed")
		g.day = maxi(15, g.day)
		var got := []
		var ichor: int = g.ichor
		while g.missions["id"] != "w_sanctum14" and got.size() < 5:
			got.append(g.missions["id"])
			g.save_game()   # closed and opened again at every step
			g.load_game()
			g.playing = false
			Missions.tick(g)
			for id in ["pass2_0", "shrine0"]:
				g.sites[id] = {"alive": true, "held": true}
			_ok(Missions.claim(g)[1] == "mission", name + ": %s claimed" % got[-1])
		_ok(got == c[4] and g.ichor - ichor == 5 * got.size() and int(g.missions["claimed"]) == 46 + got.size(), name + ": %s, %d Ichor" % [got, g.ichor - ichor])
		_ok(not g.missions["old6"], name + ": the old order is over")


## The level a lair mission asks for exists on every Age's map, in the Tide and out of it.
func _lairs() -> void:
	for age in Season.AGE_ORDER:
		g._reset()
		g.tut = -1
		g.age = age
		Saga.patch_map(WorldGen.island().sites, age)
		var best := 0
		for id in Saga.map:
			if Saga.map[id]["kind"] == "lair":
				best = maxi(best, int(Saga.map[id]["level"]))
		_ok(best == Saga.top_lair(age), "%s: the strongest lair is %d (%d)" % [age, best, Saga.top_lair(age)])
		var asked := []
		for d in Missions.CHAIN:
			if not d.has("lv"):
				continue
			for day in [10, 25, 38, 45]:
				g.day = day
				g.missions = Missions.fresh()
				g.missions["id"] = d["id"]
				Missions.tick(g)
				var cur := Missions.current(g)
				var lv := int(cur["go"]["level"])
				_ok(lv <= best + (Season.TIDE_LEVEL_UP if day == 38 else 0) and lv <= int(d["lv"]) and cur["title"].contains(str(lv)),
						"%s, day %d, %s: '%s' (the map has %d)" % [age, day, d["id"], cur["title"], best])
				if day in [25, 38]:
					asked.append("%s day %d: %d" % [d["id"], day, lv])
				g.pending_battle = {"level": lv, "site_kind": "lair"}
				g.note("hunt", 1)
				g.pending_battle = {}
				_ok(int(Missions.current(g)["have"]) == 1, "%s %s: a lair of level %d counts" % [age, d["id"], lv])
		print("  %s, strongest lair %d: %s" % [age, best, asked])
	Saga.patch_map(WorldGen.island().sites, "plenty")


func _process(_d: float) -> bool:
	g = root.get_node("Game")
	var k := 0
	_chapter_lines()
	for dm in UnitDefs.DOMAIN_ORDER:
		k += 1
		_play_chain(dm, 10 + 15 * k)
	_old_saves()
	_swapped()
	_said()
	_lairs()
	# every mission's words exist for each god and language
	for code in ["de", "fr", "es", "it", "pt_BR", "pl"]:
		Lang.use(code)
		for i in Missions.CHAIN.size():
			g.missions = Missions.fresh()
			g.missions["id"] = Missions.CHAIN[i]["id"]
			g.missions["on"] = true
			var cur: Dictionary = Missions.current(g)
			_ok(not "%" in cur["title"] and not "%" in cur["reward_text"] and not "%" in cur["text"] and not "{" in cur["text"], "%s %s: filled" % [code, cur["id"]])
	Lang.use("en")
	print("MISSIONS %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
	return true
