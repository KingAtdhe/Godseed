class_name SagaMore
## More content (21 Dec 2026, design): two map events of each Age's own (days 17 and 34, on the markers and battle
## scenery the timed map events already have), a deeper second oath for each champion, and two vows per god that are
## sworn in every Age you raise that god, kept for good with a title and a small gift in every Age after (both kept:
## the god's vow banner). Rules called from saga.gd (tick, event battles and loot, oaths, bonus, banners); state in
## Game.saga: "age_ev" (indices of this Age's events done), "vow_n" (this Age's vow counts), "vows" (kept, carried).
## This script must not name the autoload: rules take the game state as `g`.

# ------------------------------------------------------------------------------------------------ the Age's own map events
const AGE_EVENT_DAYS := [17, 34]
## Each rides on a timed event's slot (and so its marker, site panel and battle): "wander" (a Behemoth at a lair),
## "caravan" (raid: a rival's; else one to save from the Hollow) or "wave" (a sector of lairs). Changes to it:
## boss, who (rival index), host (the fight x this), add (more Hollow with a Behemoth), up and loot (a wave's levels
## and loot), loot_k (the loot x this) and extra (more loot; Grain to Faith per Sanctum level).
const AGE_EVENTS := {
	"plenty": [
		{"id": "golden_caravan", "slot": "caravan", "raid": false, "name": "The Golden Caravan", "extra": {"ichor": 20, "relics": 10, "sigils": 4},
			"text": "The richest caravan of the Age left the Golden Vale, wagons heavy with seed corn, and the Hollow smelled it. Save it, and the merchants will share."},
		{"id": "locusts", "slot": "wave", "name": "The Locust Year", "up": 1, "loot": 1.75,
			"text": "Hollow locusts rise out of the full fields in a cloud you can hear. Their lairs swell with stolen harvest: one level harder, and three quarters more loot."}],
	"ash": [
		{"id": "ashmaw_walks", "slot": "wander", "boss": "Ashmaw", "host": 1.25, "loot_k": 1.5, "name": "Ashmaw walks",
			"text": "The ash clouds part and Ashmaw comes down from the mountain, hungry for another city. Its host is bigger than any wanderer's, and so is its hoard."},
		{"id": "cinder_convoy", "slot": "caravan", "raid": true, "who": 0, "host": 1.2, "extra": {"ore": 150, "sigils": 6}, "name": "The Cinder Convoy",
			"text": "The Iron Covenant is moving forge-iron through the ash, under a heavy guard. Whoever takes the convoy takes the Ore."}],
	"storms": [
		{"id": "thunder_wave", "slot": "wave", "name": "The Thunder Brood", "up": 3, "loot": 2.0,
			"text": "Lightning hatched a brood in the night. The Hollow it woke are three levels harder, and their lairs pay twice."},
		{"id": "wreck", "slot": "caravan", "raid": false, "name": "Wreck on the strand", "extra": {"ichor": 40, "relics": 10},
			"text": "A treasure ship broke on the rocks in the night. Its crew dragged the chests to a field, and the Hollow are coming up the beach after them."}],
	"iron": [
		{"id": "iron_convoy", "slot": "caravan", "raid": true, "who": 0, "host": 1.25, "extra": {"ore": 200, "sigils": 8}, "name": "The Iron Convoy",
			"text": "Marshal Varga sends her new blades to the front in one long convoy, guarded like a city. Break it, and arm your own."},
		{"id": "knight_behemoth", "slot": "wander", "add": {"HollowKnight": 6}, "loot_k": 1.5, "name": "The Black Escort",
			"text": "A Behemoth walks the iron roads with six Hollow Knights in black plate at its side, an escort nobody has seen before. Its hoard is half as big again."}],
	"hunt": [
		{"id": "great_hunt", "slot": "wander", "loot_k": 2.0, "name": "The Great Hunt",
			"text": "The horns of the Hunt sound across the island. A Behemoth has been driven out into the open, and the one who kills it takes twice the trophy."},
		{"id": "blood_wave", "slot": "wave", "name": "The Blood Brood", "up": 2, "loot": 2.5,
			"text": "The Blood Moon wakes a brood in one stretch of the island. Its lairs are two levels harder, and pay two and a half times."}],
}


static func _tick_age_events(g) -> void:
	var s: Dictionary = g.saga
	if not AGE_EVENTS.has(String(g.age)) or int(g.day) > Saga.ASC_END:
		return
	for i in AGE_EVENT_DAYS.size():
		if int(g.day) < AGE_EVENT_DAYS[i] or s["age_ev"].has(i):
			continue
		if int(g.day) > AGE_EVENT_DAYS[i] + 1:   # a save that slept through it
			s["age_ev"].append(i)
			continue
		var e: Dictionary = AGE_EVENTS[g.age][i]
		if not s[e["slot"]].is_empty():
			continue   # the slot's own event is on: this one waits for it to end
		if start_age_event(g, i):
			s["age_ev"].append(i)


## Starts the Age's event i now (false when its slot is taken or no site is free).
static func start_age_event(g, i: int) -> bool:
	var s: Dictionary = g.saga
	var e: Dictionary = AGE_EVENTS[g.age][i]
	var ok := false
	match e["slot"]:
		"wander":
			ok = Saga.spawn_wander(g, false)
		"wave":
			ok = Saga.spawn_wave(g, false)
		"caravan":
			ok = Saga.spawn_caravan(g, e.get("raid", false), false)
	if not ok:
		return false
	var ev: Dictionary = s[e["slot"]]
	ev["age"] = e["id"]
	for k in ["host", "add", "up", "loot", "loot_k", "extra"]:
		if e.has(k):
			ev[k] = e[k]
	if e.has("boss"):
		ev["boss"] = e["boss"]
	if e.has("who"):
		ev["who"] = Season.RIVALS[int(e["who"])]["name"]
	var where := ""
	match e["slot"]:
		"wave":
			where = Lang.k("For %d hours, over %s.", [Saga.WAVE_SECS / 3600, Saga.SECTOR_NAMES[int(ev["sector"])]])
		"wander":
			where = Lang.k("%s waits at a lair for %d hours. Find it on the world map.", [UnitDefs.HOLLOW[ev["boss"]]["name"], Saga.WANDER_SECS / 3600])
		"caravan":
			where = Lang.k("It waits at a field for %d hours. Find it on the world map.", Saga.CARAVAN_SECS / 3600)
			if e.get("raid", false) and e.has("who") and Saga.in_truce(g, int(e["who"])):
				where += "\n" + Lang.k("You are in a truce with them: raiding it breaks your word, and they will remember.")
	g.send_mail(Lang.k("%s: %s", [Season.AGES[g.age]["name"], e["name"]]), Lang.k(e["text"]) + "\n" + where)
	Saga._stat(g, "age_ev")
	var cue_n := "age_event_" + String(e["slot"])   # age_event_wave / _wander / _caravan (Sfx.CUES)
	Saga._cue(g, cue_n)
	return true


## An Age event's fight: its host and extra Hollow (Saga.event_battle calls it with the fight it made).
static func battle(ev: Dictionary, b: Dictionary) -> Dictionary:
	if not ev.has("age") or b.is_empty():
		return b
	var e: Dictionary = b["enemy"]
	var k := float(ev.get("host", 1.0))
	if k != 1.0:
		for t in e:
			if not UnitDefs.is_boss(t):
				e[t] = int(round(int(e[t]) * k))
	for t in ev.get("add", {}):
		e[t] = int(e.get(t, 0)) + int(ev["add"][t])
	return b


## An Age event's loot on top of the timed event's (Saga.event_loot).
static func loot(g, ev: Dictionary, out: Dictionary) -> Dictionary:
	if not ev.has("age"):
		return out
	var k := float(ev.get("loot_k", 1.0))
	if k != 1.0:
		for r in out:
			if r != "dominion":
				out[r] = int(int(out[r]) * k)
	var lv := maxi(1, g.level("sanctum"))
	for r in ev.get("extra", {}):
		var n := int(ev["extra"][r]) * (lv if r in ["grain", "timber", "stone", "ore", "faith"] else 1)
		out[r] = int(out.get(r, 0)) + n
	return out


# ------------------------------------------------------------------------------------------------ deeper oaths
## Once a champion has kept its oath it swears a deeper one: another kind (two along OATH_ORDER), half as much again.
## Kept: +3% health and damage more for good (Champions.OATH2_POWER).
const OATH2_TEXT := {
	"lead": "%s swore a deeper oath: to lead %d more victories.",
	"high": "%s swore a deeper oath: to beat %d more lairs of level 8 or more, or Behemoths.",
	"ruin": "%s swore a deeper oath: to search %d more ruins.",
	"land": "%s swore a deeper oath: to take %d more Passes, shrines or Gates.",
	"lord": "%s swore a deeper oath: to beat %d more rival lords.",
}
const OATH2_SWORN := {
	"lead": "“I kept my word, Keeper, and found it was too small for me. Give me %d more victories to lead, and I will grow into a bigger one.”",
	"high": "“Lairs are easy now. I want the deep ones, the old ones, the ones the Behemoths sleep in. %d of them, Keeper.”",
	"ruin": "“The ruins talk to me now. There are %d more that have not finished their story. Let me hear the ends.”",
	"land": "“Land is the only thing on this island that stays where you leave it. Let me take %d more places for you.”",
	"lord": "“The lords still laugh at us in their halls. %d more of them, Keeper, and the laughing stops.”",
}
const OATH2_KEPT := "“Two oaths kept, Keeper. I have nothing left to swear. Only to fight, and to come home.”"
const OATH2_REWARD := {"sigils": 15, "relics": 15, "ichor": 20}


static func oath2_kind(id: String) -> String:
	var i := UnitDefs.CHAMPIONS.keys().find(id)
	return Saga.OATH_ORDER[(i + 2) % Saga.OATH_ORDER.size()]


static func oath2_goal(id: String) -> int:
	return int(ceil(int(Saga.OATHS[oath2_kind(id)]["n"]) * 1.5))


## The champion's own deeper-oath letter (SagaText.OATH2_LETTERS), "start" (%d: the goal) or "kept"; the shared one by
## kind if it has none.
static func oath2_letter(id: String, part: String) -> String:
	var own: String = SagaText.OATH2_LETTERS.get(id, {}).get(part, "")
	if own != "":
		return own
	return OATH2_SWORN[oath2_kind(id)] if part == "start" else OATH2_KEPT


## A won battle counts for the deeper oath of a champion whose first is kept (Saga.battle_won).
static func count_oath2(c: Dictionary, id: String, kind: String, lv: int) -> void:
	if c.get("oath2", false):
		return
	var ok := false
	match oath2_kind(id):
		"lead":
			ok = true
		"high":
			ok = kind == "behemoth" or (kind == "lair" and lv >= 8)
		"ruin":
			ok = kind == "ruin"
		"land":
			ok = kind in ["pass", "shrine", "gate", "heart"]
		"lord":
			ok = kind == "city"
	if ok:
		c["oath2_n"] = mini(int(c.get("oath2_n", 0)) + 1, oath2_goal(id))


## The deeper oath is sworn as the first is kept (Saga.claim "oath").
static func swear_oath2(g, id: String) -> void:
	var said := oath2_letter(id, "start")
	g.send_mail(Lang.k("A deeper oath: %s", UnitDefs.CHAMPIONS[id]["name"]), Lang.k(said, oath2_goal(id)) + "\n" +
			Lang.k(OATH2_TEXT[oath2_kind(id)], [UnitDefs.CHAMPIONS[id]["name"], oath2_goal(id)]))


static func oath_rows(g) -> Array:
	var out: Array = []
	for id in g.champs:
		var c: Dictionary = g.champs[id]
		if not c.get("oath", false):
			continue
		out.append({"key": "oath2:" + id, "text": Lang.f(OATH2_TEXT[oath2_kind(id)], [UnitDefs.CHAMPIONS[id]["name"], oath2_goal(id)]) + " " +
				Lang.t("Kept: +3% health and damage more, for good."), "n": int(c.get("oath2_n", 0)), "goal": oath2_goal(id),
				"claimed": c.get("oath2", false), "reward": OATH2_REWARD})
	return out


static func claim_oath2(g, id: String) -> Dictionary:
	var c: Dictionary = g.champs.get(id, {})
	if c.is_empty() or not c.get("oath", false) or c.get("oath2", false) or int(c.get("oath2_n", 0)) < oath2_goal(id):
		return {}
	c["oath2"] = true
	Saga._stat(g, "oaths2")
	Saga._cue(g, "oath_kept")
	var said := oath2_letter(id, "kept")
	g.send_mail(Lang.k("A deeper oath kept: %s", UnitDefs.CHAMPIONS[id]["name"]), Lang.k(said))
	return OATH2_REWARD.duplicate()


static func oaths_ready(g) -> int:
	var k := 0
	for id in g.champs:
		var c: Dictionary = g.champs[id]
		if c.get("oath", false) and not c.get("oath2", false) and int(c.get("oath2_n", 0)) >= oath2_goal(id):
			k += 1
	return k


# ------------------------------------------------------------------------------------------------ the gods' vows
## Two vows per god, sworn in every Age you raise it until kept. "ev" counts events this Age (Game.note); "st" reads
## the realm ("stage", "sanctum") and must be met by day "by". Kept: a title and a gift in every Age after; both of a
## god's vows kept: its vow banner.
const VOWS := {
	"ember": [
		{"id": "ember_hunt", "name": "The Vow of the Open Forge", "text": "Burn %d Hollow lairs in one Age", "ev": "hunt", "n": 250,
			"title": "Forge-sworn", "gift": {"loot": 1.03}, "gift_text": "+3% loot from the Hollow",
			"say": "“Swear it with me, Keeper: every lair on this island, burned, and burned again. I will keep the count.”"},
		{"id": "ember_fast", "name": "The Vow of the Short Fuse", "text": "Raise your god to Ascendant by day %d", "st": "stage", "n": 4, "by": 33,
			"title": "Kindled", "gift": {"attack": 1.02}, "gift_text": "+2% attack",
			"say": "“A slow fire is a cold fire. Make me Ascendant before the Gates even open, and I will remember it in every Age.”"}],
	"tide": [
		{"id": "tide_caravans", "name": "The Vow of the Open Roads", "text": "Raid or save %d caravans in one Age", "ev": "caravan", "n": 22,
			"title": "Roadwarden", "gift": {"march": 1.03}, "gift_text": "+3% march speed",
			"say": "“Everything on this island that moves belongs to me a little, darling. Swear to meet every caravan on the road.”"},
		{"id": "tide_sieges", "name": "The Vow of the Unbroken Shore", "text": "Break %d sieges in one Age", "ev": "siege", "n": 28,
			"title": "Shorekeeper", "gift": {"defence": 0.98}, "gift_text": "troops take 2% less damage",
			"say": "“I drowned my own court rather than lose a shore, darling. Find a drier way: swear that no siege of theirs stands this Age.”"}],
	"verdant": [
		{"id": "verdant_gather", "name": "The Vow of the Full Basket", "text": "Bring %d in from the fields in one Age", "ev": "gather", "n": 220000,
			"title": "Harvest-sworn", "gift": {"gather": 1.03}, "gift_text": "+3% gathering",
			"say": "“Little one, swear me a harvest. Not a good one: the biggest this island has ever carried home.”"},
		{"id": "verdant_heal", "name": "The Vow of the Mended", "text": "Heal %d wounded in one Age", "ev": "heal", "n": 2000,
			"title": "Mender of Sylvara", "gift": {"production": 1.02}, "gift_text": "+2% city production",
			"say": "“Every one of them grew from something, little one. Swear to me that you will mend them, not bury them.”"}],
	"umbra": [
		{"id": "umbra_lords", "name": "The Vow of the Quiet Halls", "text": "Beat %d rival lords in one Age", "ev": "lord_win", "n": 200,
			"title": "Hall-breaker", "gift": {"faith": 1.03}, "gift_text": "+3% Faith",
			"say": "“The lords sleep badly when I am near, Keeper. Swear to visit every hall on the island, and to leave it quieter.”"},
		{"id": "umbra_tidings", "name": "The Vow of the Listening Dark", "text": "Answer %d of the day's tidings in one Age", "ev": "tiding", "n": 55,
			"title": "Listener in the Dark", "gift": {"build_speed": 1.02}, "gift_text": "+2% building speed",
			"say": "“Everything the island says is a secret to someone. Swear to answer all of it, and I will tell you which ones matter.”"}],
	"aurum": [
		{"id": "aurum_sanctum", "name": "The Vow of the Early Law", "text": "Raise the Sanctum to level %d by day %d", "st": "sanctum", "n": 25, "by": 52,
			"title": "Lawgiver", "gift": {"build_speed": 1.03}, "gift_text": "+3% building speed",
			"say": "“A law that comes late is a law nobody keeps. Swear to finish the Sanctum before the Age is old, Keeper.”"},
		{"id": "aurum_build", "name": "The Vow of the Square Stone", "text": "Start %d builds in one Age", "ev": "build", "n": 180,
			"title": "Mason of Solenne", "gift": {"train_speed": 1.02}, "gift_text": "+2% training speed",
			"say": "“Square and true, Keeper, every stone. Swear me a city that never stops growing this Age.”"}],
}
const VOW_REWARD := {"ichor": 40, "sigils": 10}
const BANNERS := [["vow_ember", "Kharzul's vow"], ["vow_tide", "Merrowen's vow"], ["vow_verdant", "Sylvara's vow"],
		["vow_umbra", "Nocthis's vow"], ["vow_aurum", "Solenne's vow"]]
const BANNER_COL := {"vow_ember": Color(0.85, 0.32, 0.12), "vow_tide": Color(0.2, 0.55, 0.62), "vow_verdant": Color(0.42, 0.62, 0.25),
		"vow_umbra": Color(0.36, 0.26, 0.52), "vow_aurum": Color(0.95, 0.78, 0.3)}


## The god who swears with you (its name is the same in every language).
static func _god(g) -> String:
	return String(UnitDefs.DOMAINS.get(String(g.domain), {}).get("god", "")).get_slice(",", 0)


static func vows_of(dm: String) -> Array:
	return VOWS.get(dm, [])


static func kept(g, id: String) -> bool:
	return g.saga["vows"].has(id)


## The vow's goal in words; `keep` for a letter (Lang.k, put into words when read).
static func _goal_text(v: Dictionary, keep := false) -> String:
	var a: Array = ([int(v["n"]), int(v["by"])] if v["st"] == "sanctum" else [int(v["by"])]) if v.has("by") else [int(v["n"])]
	return Lang.k(v["text"], a) if keep else Lang.f(v["text"], a)


## Progress of a vow this Age.
static func progress(g, v: Dictionary) -> int:
	if v.has("st"):
		match v["st"]:
			"stage":
				return g.stage()
			"sanctum":
				return g.level("sanctum")
	return int(g.saga["vow_n"].get(v["id"], 0))


## A vow with a day to meet it is broken for this Age once that day is over.
static func broken(g, v: Dictionary) -> bool:
	return v.has("by") and int(g.day) > int(v["by"]) and not kept(g, v["id"])


static func note(g, event: String, n: int) -> void:
	for v in vows_of(String(g.domain)):
		if v.get("ev", "") == event and not kept(g, v["id"]):
			g.saga["vow_n"][v["id"]] = int(g.saga["vow_n"].get(v["id"], 0)) + n


static var _broke_heard := {}


static func _tick_vows(g) -> void:
	var s: Dictionary = g.saga
	if not Saga.open(g):
		return
	var vs := vows_of(String(g.domain))
	if vs.is_empty():
		return
	if not s["vow_told"] and vs.any(func(v): return not kept(g, v["id"])):
		s["vow_told"] = true
		var lines := PackedStringArray()
		for v in vs:
			if not kept(g, v["id"]):
				lines.append(Lang.k(v["say"]) + "\n" + Lang.k("%s: %s", [v["name"], _goal_text(v, true)]))
		g.send_mail(Lang.k("%s's vows", _god(g)), "\n\n".join(lines) + "\n" +
				Lang.k("Keep a vow and its title and gift stay with you in every Age. Keep both, and fly the god's vow banner."))
		Saga._cue(g, "vow_told")
	for v in vs:   # a vow with a day just broken: its sound on the day after (once a session; nothing saved)
		var bk := "%d:%s" % [int(g.season), v["id"]]
		if broken(g, v) and int(g.day) == int(v["by"]) + 1 and not _broke_heard.has(bk):
			_broke_heard[bk] = true
			Saga._cue(g, "vow_broken")
	for v in vs:
		if kept(g, v["id"]) or broken(g, v):
			continue
		if progress(g, v) >= int(v["n"]):
			s["vows"].append(v["id"])
			if not g.titles.has(v["title"]):
				g.titles.append(v["title"])
			Saga._stat(g, "vows")
			Saga._cue(g, "vow_kept")
			var both := vs.all(func(w): return kept(g, w["id"]))
			g.send_mail(Lang.k("A vow kept: %s", v["name"]), Lang.k("%s. A new title, %s, and a gift in every Age to come: %s.",
					[_goal_text(v, true), v["title"], v["gift_text"]]) + ("\n" + Lang.k("Both of %s's vows are kept: the vow banner is yours to fly.", _god(g)) if both else ""),
					VOW_REWARD.duplicate())


## A multiplier from kept vows (Saga.bonus).
static func bonus(g, key: String) -> float:
	var k := 1.0
	for dm in VOWS:
		for v in VOWS[dm]:
			if g.saga["vows"].has(v["id"]):
				k *= float(v["gift"].get(key, 1.0))
	return k


static func powers(g) -> PackedStringArray:
	var out := PackedStringArray()
	for dm in VOWS:
		for v in VOWS[dm]:
			if g.saga["vows"].has(v["id"]):
				out.append(Lang.f("%s: %s", [Lang.t(v["title"]), Lang.t(v["gift_text"])]))
	return out


static func banner_won(g, id: String) -> bool:
	var dm := id.trim_prefix("vow_")
	return VOWS.has(dm) and VOWS[dm].all(func(v): return g.saga["vows"].has(v["id"]))


## The vows in the Season panel.
static func season_lines(g) -> Array:
	var out: Array = []
	var vs := vows_of(String(g.domain))
	if vs.is_empty() or not Saga.open(g):
		return out
	var rows := PackedStringArray()
	for v in vs:
		var st := ""
		if kept(g, v["id"]):
			st = Lang.t("kept")
		elif broken(g, v):
			st = Lang.t("broken this Age")
		elif v.get("st", "") == "stage":   # a stage by its name, not its number ("0 of 4")
			st = Lang.f("now: %s", UnitDefs.STAGES[g.stage()])
		else:
			st = Lang.f("%d of %d", [mini(progress(g, v), int(v["n"])), int(v["n"])])
		rows.append(Lang.f("%s (%s): %s", [Lang.t(v["name"]), _goal_text(v), st]))
	out.append(Lang.f("%s's vows:  %s", [_god(g), "   ·   ".join(rows)]))
	var n := 0
	var all := 0
	for dm in VOWS:
		for v in VOWS[dm]:
			all += 1
			n += 1 if g.saga["vows"].has(v["id"]) else 0
	if n > 0:
		out.append(Lang.f("Vows kept over every Age: %d of %d.", [n, all]))
	return out


static func tick(g) -> void:
	_tick_age_events(g)
	_tick_vows(g)
