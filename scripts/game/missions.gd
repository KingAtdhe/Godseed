class_name Missions
## The mission chain (22 Dec 2026, design; Saba: "a mission tab: touched, it takes you to the next mission; done, it
## rewards you; then, if you have the requirements, the next one starts"). One linear chain of 86 missions in ten
## chapters that runs from the end of the tutorial to the end of the Age. One mission is open at a time. A goal is
## either a state of the realm (a building's level, the god's stage, an Aspect, a champion's level...) or a count of
## events (Game.note) made after the mission started, so old counts never finish a new mission. A mission may need
## a Sanctum level, a stage of the god or a day of the Age before it starts: it waits, says what it needs, and starts
## by itself when that is met (tick). Claiming pays the reward (and the chapter's reward after its last mission) and
## moves on. The next Age starts the chain again at chapter 1 (the city starts again too); the Keeper's banner, won
## at the chain's end, stays.
## State: Game.missions (fresh(), fix(), carry()). This script must not name the autoload: every rule takes `g`.
##
## API for the interface:
##   Missions.current(g) -> Dictionary, always the same keys:
##     id (String, "" when the chain of this Age is finished or the tutorial still runs), index (1-based), count (86),
##     chapter (1-based), chapters (10), chapter_title, chapter_text (the god's line for the chapter), chapter_end (bool:
##     claiming this one also pays the chapter's reward), title (the goal, one line), text (how to do it, one line),
##     have, need (ints, have <= need), done (bool), reward (Dictionary like the Rites': grain, timber, stone, ore,
##     faith, ichor, sigils, relics, m5, h1, h8, and "champion": id / "banner": id at some chapter ends),
##     reward_text, waiting (String: what is needed before it starts; "" when it is running),
##     go: where the Go button takes the player:
##       {"to": "city", "building": <Buildings.DEFS id>}           open the city on that building
##       {"to": "site", "site": <kind>, "level": n}                 the nearest such place on the world map; kind is a
##           WorldGen kind ("lair", "node", "pass", "shrine", "ruin", "behemoth", "gate", "heart", "city" = a rival lord)
##           or a Saga map event ("caravan", "siege", "vault": Saga.event_at / the ruin with a deep vault); level is the
##           lowest that counts (0: any). "pass" with level 10 = an Inner Pass.
##       {"to": "panel", "panel": "powers" | "heroes" | "mail" | "season" | "rites", "tab": <Rites panel tab, optional>}
##       {"to": "world"}                                            the world map (a defence: wait for the attack)
##   Missions.ready(g) -> bool         a mission waits to be claimed (the tab's badge)
##   Missions.claim(g) -> Array        [message, sound] after paying; ["", ""] when nothing was ready. sound is
##                                     "mission", "chapter" or "chain" (the last one of the Age)
##   Missions.settle(g) -> Array       the Age is over: pays what is done and not claimed; what each claim said
##   Missions.tick(g)                  starts a waiting mission when its need is met (Game calls it once a second)
##   Missions.note(g, event, n)        counts an event (Game.note calls it)

const CHAPTERS := [
	{"title": "The First Root", "text": "“A seed in the ash, Keeper. Small. Hungry. Yours. Build around me, and I will grow.”",
		"old": 1, "grain": 200, "end": {"sigils": 5, "relics": 5, "ichor": 25, "h1": 1}},
	{"title": "A Sapling Stirs", "text": "“I can feel the sun now. Give me a Sanctum worth growing in, and let me reach for it.”",
		"old": 3, "grain": 300, "end": {"sigils": 6, "relics": 8, "ichor": 30, "h1": 1}},
	{"title": "The Hunt Widens", "text": "“The Hollow nest wherever we are not. Go where they are, Keeper, and come home heavier than you left.”",
		"old": 5, "grain": 400, "end": {"sigils": 8, "relics": 10, "ichor": 30, "h1": 1}},
	{"title": "A Body for the God", "text": "“Roots, then hands. Raise me high enough, and I will walk with your marches.”",
		"old": 8, "grain": 500, "end": {"sigils": 10, "relics": 12, "ichor": 40, "h1": 1, "champion": "rare"}},
	{"title": "The Keeper's Roads", "text": "“Every road out of your city is a promise. Keep them open, and let the lords learn your banner.”",
		"old": 10, "grain": 600, "end": {"sigils": 12, "relics": 14, "ichor": 40, "h1": 2}},
	{"title": "The Shrine Wars", "text": "“The shrines are singing, Keeper, and not for me. Not yet. Take them, and let them learn my name.”",
		"old": 12, "grain": 700, "end": {"sigils": 14, "relics": 16, "ichor": 50, "h1": 2}},
	{"title": "Deep Places", "text": "“The old world is still down there, under the ruins. Go deep, and bring back what the Hollow guard.”",
		"old": 15, "grain": 800, "end": {"sigils": 16, "relics": 18, "ichor": 50, "h1": 2}},
	{"title": "The Hollow Tide", "text": "“Here it comes: the whole Hollow, all at once. Stand, Keeper. Stand, and I will stand with you.”",
		"old": 18, "grain": 900, "end": {"sigils": 18, "relics": 20, "ichor": 60, "h1": 2, "champion": "epic"}},
	{"title": "Ascension", "text": "“The Gates are open. Everything we built was for this. Walk to the Godwell, and take what is ours.”",
		"old": 20, "grain": 1000, "end": {"sigils": 20, "relics": 22, "ichor": 60, "h1": 3}},
	{"title": "The Godwell's Choice", "text": "“The Godwell will choose before the Age is out. Let it find us standing at its edge.”",
		"old": 22, "grain": 1000, "end": {"sigils": 25, "relics": 25, "ichor": 100, "h8": 1, "banner": "keeper"}},
]

## The chain, in order. k = what is measured:
##   lv      building b at level n (state)              stage   the god at stage n (state)
##   aspect  the Aspect of stage n chosen (state)       body    the Awakened body chosen (state)
##   champ   the lead champion at level n (state)       stars   a champion with n stars (state)
##   gear    the lead champion's gear, n tiers in all   champs  n champions in your service (state)
##   rank    a divine power at rank n (state)           gates   n Gates held at once (state)
##   saga    n steps of the god's sagas claimed (state) vow     events toward the god's counted vow (a twentieth)
##   hold    n places whose id starts with "site" held (state: a Pass or shrine taken before counts, so there is no
##           dead end when you hold them all)
##   end     the Age is over (state)                    ev      n Game.note(ev) events since the mission started;
##           "lv": only lairs of that level or more
## A goal once met stays met until it is claimed (a Pass lost again does not take the claim away).
## req: {"day": d, "stage": s, "sanctum": n} must be met before the mission starts.
const CHAIN := [
	# 1 The First Root: the first hour, right after the tutorial
	{"id": "r_sanctum2", "ch": 0, "k": "lv", "b": "sanctum", "n": 2},
	{"id": "r_collect", "ch": 0, "k": "ev", "ev": "collect", "n": 1},
	{"id": "r_train10", "ch": 0, "k": "ev", "ev": "train", "n": 10},
	{"id": "r_hunt2", "ch": 0, "k": "ev", "ev": "hunt", "n": 2},
	{"id": "r_farm2", "ch": 0, "k": "lv", "b": "farm", "n": 2},
	{"id": "r_gather", "ch": 0, "k": "ev", "ev": "gather", "n": 1000},
	{"id": "r_academy", "ch": 0, "k": "lv", "b": "academy", "n": 1},
	{"id": "r_research", "ch": 0, "k": "ev", "ev": "research", "n": 1},
	{"id": "r_sanctum3", "ch": 0, "k": "lv", "b": "sanctum", "n": 3},
	# 2 A Sapling Stirs: day 1-2
	{"id": "s_lumber3", "ch": 1, "k": "lv", "b": "lumbercamp", "n": 3},
	{"id": "s_tiding", "ch": 1, "k": "ev", "ev": "tiding", "n": 1},
	{"id": "s_hospital", "ch": 1, "k": "lv", "b": "hospital", "n": 1},
	{"id": "s_warcamp3", "ch": 1, "k": "lv", "b": "warcamp", "n": 3},
	{"id": "s_sanctum5", "ch": 1, "k": "lv", "b": "sanctum", "n": 5},
	{"id": "s_sapling", "ch": 1, "k": "stage", "n": 1},
	{"id": "s_aspect1", "ch": 1, "k": "aspect", "n": 1},
	{"id": "s_power", "ch": 1, "k": "ev", "ev": "power", "n": 1},
	{"id": "s_rites", "ch": 1, "k": "ev", "ev": "rite", "n": 3},
	# 3 The Hunt Widens: day 2-6
	{"id": "h_temple4", "ch": 2, "k": "lv", "b": "temple", "n": 4},
	{"id": "h_hunt3", "ch": 2, "k": "ev", "ev": "hunt", "n": 3, "lv": 3},
	{"id": "h_quarry3", "ch": 2, "k": "lv", "b": "quarry", "n": 3},
	{"id": "h_train50", "ch": 2, "k": "ev", "ev": "train", "n": 50},
	{"id": "h_champ5", "ch": 2, "k": "champ", "n": 5},
	{"id": "h_heal10", "ch": 2, "k": "ev", "ev": "heal", "n": 10},
	{"id": "h_pass", "ch": 2, "k": "hold", "site": "pass1", "n": 1, "req": {"day": 5}},
	{"id": "h_lord", "ch": 2, "k": "ev", "ev": "lord_win", "n": 1},
	{"id": "h_sanctum8", "ch": 2, "k": "lv", "b": "sanctum", "n": 8},
	{"id": "h_champwin5", "ch": 2, "k": "ev", "ev": "champion_win", "n": 5},
	# 4 A Body for the God: day 6-9
	{"id": "b_sanctum10", "ch": 3, "k": "lv", "b": "sanctum", "n": 10},
	{"id": "b_awakened", "ch": 3, "k": "stage", "n": 2},
	{"id": "b_body", "ch": 3, "k": "body"},
	{"id": "b_mine", "ch": 3, "k": "lv", "b": "mine", "n": 1},
	{"id": "b_forge", "ch": 3, "k": "lv", "b": "forge", "n": 1},
	{"id": "b_gear", "ch": 3, "k": "gear", "n": 1},
	{"id": "b_ruin", "ch": 3, "k": "ev", "ev": "ruin", "n": 1},
	{"id": "b_caravan", "ch": 3, "k": "ev", "ev": "caravan", "n": 1, "req": {"day": 6}},
	{"id": "b_star", "ch": 3, "k": "stars", "n": 2},
	# 5 The Keeper's Roads: day 9-15
	{"id": "k_barracks8", "ch": 4, "k": "lv", "b": "barracks", "n": 8},
	{"id": "k_research", "ch": 4, "k": "ev", "ev": "research", "n": 1},
	{"id": "k_hunt5", "ch": 4, "k": "ev", "ev": "hunt", "n": 5, "lv": 5},
	{"id": "k_walls8", "ch": 4, "k": "lv", "b": "walls", "n": 8},
	{"id": "k_store5", "ch": 4, "k": "lv", "b": "storehouse", "n": 5},
	{"id": "k_lords3", "ch": 4, "k": "ev", "ev": "lord_win", "n": 3},
	{"id": "k_vow", "ch": 4, "k": "vow"},
	{"id": "k_sanctum12", "ch": 4, "k": "lv", "b": "sanctum", "n": 12},
	{"id": "k_gather", "ch": 4, "k": "ev", "ev": "gather", "n": 10000},
	# 6 The Shrine Wars: day 15-21
	{"id": "w_inner", "ch": 5, "k": "hold", "site": "pass2", "n": 1, "req": {"day": 15}},   # (the shrines lie behind it)
	{"id": "w_shrine", "ch": 5, "k": "hold", "site": "shrine", "n": 1},
	{"id": "w_sanctum14", "ch": 5, "k": "lv", "b": "sanctum", "n": 14},
	{"id": "w_tidings", "ch": 5, "k": "ev", "ev": "tiding", "n": 2},
	{"id": "w_champ15", "ch": 5, "k": "champ", "n": 15},
	{"id": "w_sanctum15", "ch": 5, "k": "lv", "b": "sanctum", "n": 15},
	{"id": "w_exalted", "ch": 5, "k": "stage", "n": 3},
	{"id": "w_aspect3", "ch": 5, "k": "aspect", "n": 3},
	{"id": "w_champs", "ch": 5, "k": "champs", "n": 3},
	# 7 Deep Places: day 21-35
	{"id": "d_vault", "ch": 6, "k": "ev", "ev": "vault", "n": 1},
	{"id": "d_stars3", "ch": 6, "k": "stars", "n": 3},
	{"id": "d_hunt8", "ch": 6, "k": "ev", "ev": "hunt", "n": 5, "lv": 8},
	{"id": "d_academy12", "ch": 6, "k": "lv", "b": "academy", "n": 12},
	{"id": "d_saga", "ch": 6, "k": "saga", "n": 4},
	{"id": "d_behemoth", "ch": 6, "k": "ev", "ev": "behemoth", "n": 1},
	{"id": "d_ruins2", "ch": 6, "k": "ev", "ev": "ruin", "n": 2},
	{"id": "d_sanctum18", "ch": 6, "k": "lv", "b": "sanctum", "n": 18},
	{"id": "d_gear6", "ch": 6, "k": "gear", "n": 6},
	# 8 The Hollow Tide: day 36-42
	{"id": "t_walls14", "ch": 7, "k": "lv", "b": "walls", "n": 14, "req": {"day": 36}},
	{"id": "t_hunt9", "ch": 7, "k": "ev", "ev": "hunt", "n": 5, "lv": 9},
	{"id": "t_heal100", "ch": 7, "k": "ev", "ev": "heal", "n": 100},
	{"id": "t_sanctum19", "ch": 7, "k": "lv", "b": "sanctum", "n": 19},
	{"id": "t_stars4", "ch": 7, "k": "stars", "n": 4},
	{"id": "t_sanctum20", "ch": 7, "k": "lv", "b": "sanctum", "n": 20},
	{"id": "t_ascendant", "ch": 7, "k": "stage", "n": 4},
	{"id": "t_aspect4", "ch": 7, "k": "aspect", "n": 4},
	# 9 Ascension: day 40-50
	{"id": "a_rank2", "ch": 8, "k": "rank", "n": 2},
	{"id": "a_siege", "ch": 8, "k": "ev", "ev": "siege", "n": 1, "req": {"day": 40}},
	{"id": "a_lords3", "ch": 8, "k": "ev", "ev": "lord_win", "n": 3},
	{"id": "a_gate", "ch": 8, "k": "ev", "ev": "gate", "n": 1, "req": {"day": 43}},
	{"id": "a_hold2", "ch": 8, "k": "gates", "n": 2},
	{"id": "a_champwin10", "ch": 8, "k": "ev", "ev": "champion_win", "n": 10},
	{"id": "a_sanctum22", "ch": 8, "k": "lv", "b": "sanctum", "n": 22},
	{"id": "a_gates3", "ch": 8, "k": "ev", "ev": "gate", "n": 3},
	{"id": "a_hunt10", "ch": 8, "k": "ev", "ev": "hunt", "n": 3, "lv": 8},
	# 10 The Godwell's Choice: day 50 to the end
	{"id": "g_sanctum23", "ch": 9, "k": "lv", "b": "sanctum", "n": 23},
	{"id": "g_sieges2", "ch": 9, "k": "ev", "ev": "siege", "n": 2},
	{"id": "g_gates2", "ch": 9, "k": "ev", "ev": "gate", "n": 2, "req": {"day": 50}},
	{"id": "g_lords2", "ch": 9, "k": "ev", "ev": "lord_win", "n": 2},
	{"id": "g_end", "ch": 9, "k": "end", "req": {"day": 55}},
]

## The goal in words (title) and how to reach it (text), by kind or event. "one" is the title when the goal is 1.
const WORDS := {
	"lv": {"title": "Raise the %s to level %d", "one": "Build the %s", "text": "Tap it in your city, then Upgrade. No building can rise above the Sanctum.",
			"new": "Tap its empty plot in your city, then Build. You can raise it as high as the Sanctum.",
			"sanctum": "Tap the Sanctum in your city, then Upgrade. Your god's stage sets its limit: level %d now.",
			"walls": "Tap the wall around your city, or its name, then Upgrade. No building can rise above the Sanctum."},
	"stage": {"title": "Raise your god to %s", "text": "All the Faith you ever earn counts, spent or not: from lairs, missions, Daily Rites and the Temple. The Sanctum must be at level %d too."},
	"aspect": {"title": "Choose your god's Aspect at %s", "text": "Open Powers & Aspects and pick one of the two. The pick holds for the Age."},
	"body": {"title": "Choose your god's body", "text": "Open God & champion and tap one of the two bodies. Your god walks to war in it."},
	"champ": {"title": "Raise your champion to level %d", "text": "Your lead champion learns from every battle, more from a win and from a stronger enemy."},
	"stars": {"title": "Give a champion %d [star|stars]", "text": "Stars cost Sigils, from lairs of level 3 and up, ruins and Passes. Open God & champion, then Train champion."},
	"gear": {"title": "Forge your champion's gear: %d [tier|tiers] in all", "one": "Forge a piece of gear for your champion", "text": "Gear costs Relics and Ore, and higher tiers need a higher Forge. Open God & champion, then Train champion."},
	"champs": {"title": "Have %d champions in your service", "text": "Open God & champion and tap a champion to recruit them with Sigils."},
	"rank": {"title": "Raise a divine power to rank %d", "text": "Once your god is Ascendant, Faith buys power ranks in Powers & Aspects. Rank 2 costs {faith} Faith."},
	"gates": {"title": "Hold %d Gates at the same time", "text": "The alliances storm the Gates you hold. A Gate you lose can be taken again. The Heart does not count here."},
	"saga": {"title": "Finish %d steps of your god's saga", "text": "Open the Daily Rites, then the God's saga tab. Claim each step you have done: the next one opens then."},
	"vow": {"title": "Work toward your vow: %s", "text": "The vow: %s. A twentieth of it is enough here. The Season panel keeps the count."},
	"end": {"title": "See the Age to its end", "text": "When Ascension is over, the Godwell chooses. This mission is paid on the card with the Age's results."},
	"build": {"title": "Start %d builds or upgrades", "text": "Tap a building in your city."},
	"collect": {"title": "Collect your city's output %d times", "one": "Collect your city's output", "text": "Farms, camps and the Temple fill up over time. Tap Collect all in your city."},
	"train": {"title": "Train %d troops", "text": "Open the Barracks or the Archery Range in your city, then Train."},
	"hunt": {"title": "Defeat %d Hollow lairs", "text": "Tap a lair on the world map and attack it. A beaten lair fills up again within minutes."},
	"hunt_lv": {"title": "Defeat %d Hollow [lair|lairs] of level %d or more", "text": "Each lair shows its level on the map. Some in the Outer Wilds are strong enough, and a beaten lair fills up again within minutes.",
			"heart": "Lairs this strong lie in the Heartlands, beyond the Outer Passes. A beaten lair fills up again within minutes.",
			"high": "Few lairs are this strong, but a beaten one fills up again within minutes. Behemoths count too.",
			"tide": "The Hollow Tide makes every lair {up} levels stronger: the strongest in the Heartlands count now. Behemoths count too."},
	"gather": {"title": "Bring home %d resources from fields", "text": "Tap a field on the world map and send gatherers."},
	"research": {"title": "Start %d research", "one": "Start a research", "text": "Open the Academy in your city."},
	"tiding": {"title": "Answer %d [tiding|tidings]", "one": "Answer one of the day's tidings", "text": "The day's tidings come by Mail and wait one day. Choose one of the two answers."},
	"power": {"title": "Cast a divine power %d times", "one": "Cast a divine power", "text": "Open Powers & Aspects. Some powers are cast on a place of the map."},
	"rite": {"title": "Claim %d Daily Rites", "text": "Open the Daily Rites and claim the ones you have done. Five new ones come every day."},
	"heal": {"title": "Heal %d wounded troops", "text": "The Hospital heals the wounded one by one, also while you are away. Each costs a quarter of its training."},
	"capture": {"title": "Take %d Passes or shrines", "one": "Take a Pass or shrine", "text": "Tap a Pass or a shrine on the world map and attack its Hollow."},
	"pass1": {"title": "Take an Outer Pass", "text": "The Passes in the first wall open on day {day}. Bring siege against their walls. Holding one opens the way inward."},
	"pass2": {"title": "Take an Inner Pass", "text": "The Inner Passes stand in the second wall, at the far side of the Heartlands. They lead to the shrines and the Godwell."},
	"shrine": {"title": "Take a shrine", "text": "The shrines lie beyond the Inner Passes: take one of those first. A shrine pays Faith every hour you hold it, and gives a blessing."},
	"lord_win": {"title": "Beat %d rival lords", "one": "Beat a rival lord", "text": "Tap a rival lord's city on the world map and attack. A beaten lord rebuilds for {h} hours, so the next one is another."},
	"champion_win": {"title": "Win %d battles led by your champion", "text": "Your lead champion goes with any attack you send while at home."},
	"ruin": {"title": "Search %d ruins", "one": "Search a ruin", "text": "Ruins lie in the Heartlands. Only a march with your champion can search them."},
	"caravan": {"title": "Raid or save %d [caravan|caravans]", "text": "From day {day} a caravan stops at a field every day or so, for {h} hours. A letter tells you when. Tap the field and attack."},
	"defend": {"title": "Win %d defences of your city", "one": "Defend your city", "text": "Rival lords and the Hollow Tide march on your city. Win when they come."},
	"chief": {"title": "Beat %d named chiefs of the Hollow", "one": "Beat a named chief of the Hollow", "text": "Some days a lair is led by a named chief. Its panel says so."},
	"vault": {"title": "Break into %d deep vaults", "one": "Break into a deep vault", "text": "Tap a ruin while your champion is at home and pick The deep vault. Its Hollow are twice as many and {up} levels stronger."},
	"behemoth": {"title": "Slay %d Behemoths", "one": "Slay a Behemoth", "text": "Its lair stands in the Heartlands. It can be beaten once a day: send a full march with your god and your champion. A wandering Behemoth counts too.",
			"down": "Today's Behemoth is slain. The next one rises in its lair tomorrow, in {t}. A wandering Behemoth counts too."},
	"siege": {"title": "Break %d [siege|sieges]", "text": "From day {day} the alliances at war with you besiege places you hold. Tap the place and attack within {h} hours, or it falls."},
	"gate": {"title": "Take %d Gates (the Heart counts too)", "one": "Take a Gate of the Godwell", "text": "The Gates open in Ascension, on day {day}, beyond the Inner Passes. The Heart needs 2 Gates first."},
}

const BANNERS := [["keeper", "Keeper's road"]]
const BANNER_COL := {"keeper": Color(0.62, 0.42, 0.85)}
const RES := ["grain", "timber", "stone", "ore", "faith"]
const SPEEDUP_NAME := {"m5": "5 min", "h1": "1 hour", "h8": "8 hours"}
const ALL_OWNED := 20              # Sigils instead of a chapter's champion when you have every one of that kind
const FAITH := 15                  # Faith a mission pays, per chapter (chapter 1: 15, chapter 10: 150)


# ================================================================================================ state

static func fresh() -> Dictionary:
	return {"id": CHAIN[0]["id"], "n": 0, "on": false, "ok": false, "since": 0, "claimed": 0, "banner": false, "ages": 0,
			"old6": false}


## An old save (or one from before 22 Dec 2026): a realm in the middle of an Age starts at the chapter it has reached,
## with nothing paid for the ones before.
static func fix(m: Variant, g) -> Dictionary:
	var f := fresh()
	if typeof(m) != TYPE_DICTIONARY or m.is_empty():
		var at := 0
		if int(g.tut) < 0:
			for c in CHAPTERS.size():
				if int(g.level("sanctum")) >= int(CHAPTERS[c]["old"]) and _chapter_open(g, c):
					at = c
		f["id"] = CHAIN[_first_of(at)]["id"]
		return f
	# until 23 Dec 2026 the shrine came before the Inner Pass that leads to it. A shrine not yet taken: the Pass first now,
	# the shrine after it. A shrine taken (its reward is ready) or claimed: that realm keeps the old order (_next).
	if not m.has("old6"):
		m["old6"] = m.get("id", "") == "w_inner" or (m.get("id", "") == "w_shrine" and bool(m.get("ok", false)))
		if m.get("id", "") == "w_shrine" and not m["old6"]:
			m["id"] = "w_inner"
			m["on"] = false
	for k in f:
		if not m.has(k) or typeof(m[k]) != typeof(f[k]):
			m[k] = f[k]
	if m["id"] != "" and _index(m["id"]) < 0:   # a mission that no longer exists (the chain was changed): start again
		m["id"] = CHAIN[0]["id"]
		m["on"] = false
	return m


## The next Age: the chain starts again at chapter 1; the banner and the count of Ages stay.
static func carry(m: Dictionary) -> Dictionary:
	var f := fresh()
	f["banner"] = bool(m.get("banner", false))
	f["ages"] = int(m.get("ages", 0)) + 1
	return f


## The mission after CHAIN[i] ("" = the chain is done). A realm from the old order of chapter 6 (old6) goes shrine, Inner
## Pass, on: each paid once.
static func _next(m: Dictionary, i: int) -> String:
	if m.get("old6", false):
		if CHAIN[i]["id"] == "w_shrine":
			return "w_inner"
		m["old6"] = false
		if CHAIN[i]["id"] == "w_inner":
			i = _index("w_shrine")
	return CHAIN[i + 1]["id"] if i + 1 < CHAIN.size() else ""


static func _index(id: String) -> int:
	for i in CHAIN.size():
		if CHAIN[i]["id"] == id:
			return i
	return -1


static func _first_of(ch: int) -> int:
	for i in CHAIN.size():
		if int(CHAIN[i]["ch"]) == ch:
			return i
	return 0


## The day, stage and Sanctum level a chapter's first mission needs: met by the realm now?
static func _chapter_open(g, c: int) -> bool:
	return _need(g, CHAIN[_first_of(c)]) == ""


static func _def(g) -> Dictionary:
	var i := _index(String(g.missions.get("id", "")))
	return CHAIN[i] if i >= 0 else {}


# ================================================================================================ rules

## What a mission still needs before it starts ("" = nothing).
static func _need(g, d: Dictionary) -> String:
	var r: Dictionary = d.get("req", {})
	if int(g.tut) >= 0:
		return Lang.t("Finish the first lessons.")
	if int(r.get("day", 0)) > int(g.day):
		return Lang.f("Opens on day %d of the Age.", int(r["day"]))
	if int(r.get("stage", 0)) > int(g.stage()):
		return Lang.f("Needs your god at %s.", UnitDefs.STAGES[int(r["stage"])])
	if int(r.get("sanctum", 0)) > int(g.level("sanctum")):
		return Lang.f("Needs the Sanctum at level %d.", int(r["sanctum"]))
	return ""


## Starts the mission when its need is met (counts begin now).
static func tick(g) -> void:
	var m: Dictionary = g.missions
	if m.is_empty() or String(m["id"]) == "":
		return
	var d := _def(g)
	if d.is_empty():
		return
	if m["on"]:
		if not m["ok"] and _have(g, d) >= _goal(g, d):
			m["ok"] = true   # met once: it stays met until claimed
		return
	if _need(g, d) != "":
		return
	m["on"] = true
	m["ok"] = false
	m["n"] = 0
	m["since"] = int(g.clock)


## Counts an event toward the running mission (Game.note).
static func note(g, event: String, n: int) -> void:
	var m: Dictionary = g.missions
	if m.is_empty() or not m["on"]:
		return
	var d := _def(g)
	if d.is_empty():
		return
	var ev := String(d.get("ev", ""))
	if d["k"] == "vow":
		ev = String(_vow(g).get("ev", ""))
	elif d["k"] != "ev":
		return
	if ev != event:
		return
	if d.has("lv") and int(g.pending_battle.get("level", 0)) < _lair_lv(g, d):   # the battle being settled (Game.finish_battle notes before it clears)
		return
	m["n"] = mini(_goal(g, d), int(m["n"]) + n)


const MAP_LAIR := 8                # the strongest lairs of the map outside the Hollow Tide and Hollow waves
									# (an Age may have less: Saga.top_lair, 7 in the Age of Storms)


## The lowest lair level that counts: a mission of the Tide asks for level 9, which only the Tide and Hollow waves have.
## A player who comes to it later (or loads an older save on day 44) gets the map's strongest instead of a dead end.
static func _lair_lv(g, d: Dictionary) -> int:
	var lv := int(d["lv"])
	if lv <= int(WorldGen.LAIR_LEVELS["heart"][0]):   # (every Age has those: no need to look at the island)
		return lv
	return mini(lv, Saga.top_lair(String(g.age)) + (Season.TIDE_LEVEL_UP if Season.is_phase(int(g.day), "tide") else 0))


## The god's counted vow (the first with an event).
static func _vow(g) -> Dictionary:
	for v in SagaMore.vows_of(String(g.domain)):
		if v.has("ev"):
			return v
	return {}


static func _goal(g, d: Dictionary) -> int:
	match d["k"]:
		"body", "end":
			return 1
		"vow":
			return maxi(1, ceili(int(_vow(g).get("n", 20)) / 20.0))
	return int(d.get("n", 1))


## How far the realm is (have of _goal).
static func _have(g, d: Dictionary) -> int:
	var n := 0
	match d["k"]:
		"ev", "vow":
			n = int(g.missions["n"]) if g.missions["on"] else 0
			if d.get("ev", "") == "gate" and int(g.gates_held()) >= 6:   # none left to take: they are all yours
				n = _goal(g, d)
		"lv":
			n = int(g.level(d["b"]))
		"stage":
			n = int(g.stage())
		"aspect":
			n = int(d["n"]) if g.aspects.has(int(d["n"])) else 0
		"body":
			n = 1 if g.body_picked else 0
		"champ":
			n = int(g.champs.get(g.champion, {}).get("lv", 1))
		"stars":
			for c in g.champs:
				n = maxi(n, int(g.champs[c].get("stars", 0)))
		"gear":
			for s in g.champs.get(g.champion, {}).get("gear", {}).values():
				n += int(s)
		"champs":
			n = g.champs.size()
		"rank":
			for id in g.ranks:
				n = maxi(n, int(g.ranks[id]))
			n = maxi(n, 1)
		"gates":
			n = int(g.gates_held())
		"hold":
			for id in g.sites:
				if String(id).begins_with(d["site"]) and g.sites[id].get("held", false):
					n += 1
		"saga":
			n = mini(8, int(g.saga.get("chain", {}).get(String(g.domain), {}).get("step", 0))) + \
					int(g.saga.get("chain", {}).get(String(g.domain) + "_2", {}).get("step", 0))
		"end":
			n = 0 if g.season_result.is_empty() else 1
	return mini(n, _goal(g, d))


static func _title(g, d: Dictionary) -> String:
	var n := _goal(g, d)
	match d["k"]:
		"lv":
			var nm: String = Buildings.DEFS[d["b"]]["name"]
			return Lang.f(WORDS["lv"]["one"], nm) if n == 1 else Lang.f(WORDS["lv"]["title"], [nm, n])
		"stage", "aspect":
			return Lang.f(WORDS[d["k"]]["title"], UnitDefs.STAGES[int(d["n"])])
		"body", "end":
			return Lang.t(WORDS[d["k"]]["title"])
		"hold":
			return Lang.t(WORDS[d["site"]]["title"])
		"vow":
			return Lang.f(WORDS["vow"]["title"], String(_vow(g).get("name", "")))
		"ev":
			var w := _words(d)
			if d.has("lv") and d["ev"] == "hunt":
				return Lang.f(w["title"], [n, _lair_lv(g, d)])
			if n == 1 and w.has("one"):
				return Lang.t(w["one"])
			if not "%" in String(w["title"]):
				return Lang.t(w["title"])
			return Lang.f(w["title"], n)
	var t: Dictionary = WORDS[d["k"]]
	return Lang.t(t["one"]) if n == 1 and t.has("one") else Lang.f(t["title"], n)


## How to reach the goal, one or two sentences, with the numbers of the rules now.
static func _text(g, d: Dictionary) -> String:
	var w := _words(d)
	match String(d["k"]):
		"lv":
			if d["b"] == "sanctum":
				return Lang.f(w["sanctum"], int(g.sanctum_cap()))
			return Lang.t(w["walls"] if d["b"] == "walls" else (w["text"] if g.level(d["b"]) > 0 else w["new"]))
		"stage":
			return Lang.f(w["text"], 5 * int(d["n"]))
		"vow":
			return Lang.f(w["text"], SagaMore._goal_text(_vow(g)))
		"rank":
			return Lang.f(w["text"], {"faith": int(g.RANK_COST[2])})
	if d.get("ev", "") == "behemoth" and g.behemoth_down():
		return Lang.f(w["down"], {"t": Season.clock(g.to_tomorrow())})
	if d.has("lv") and d.get("ev", "") == "hunt":
		var lv := _lair_lv(g, d)   # the Outer Wilds have lairs of level 1-4, the Heartlands of 5-8 (WorldGen)
		if lv > MAP_LAIR:
			return Lang.f(w["tide"], {"up": Season.TIDE_LEVEL_UP})
		return Lang.t(w["text"] if lv <= 4 else (w["heart"] if lv < mini(MAP_LAIR, Saga.top_lair(String(g.age))) else w["high"]))
	var n: Dictionary = {"pass1": {"day": Season.OUTER_PASS_DAY}, "lord_win": {"h": int(g.CITY_RESPAWN / 3600.0)},
			"caravan": {"day": Saga.MAP_FROM, "h": Saga.CARAVAN_SECS / 3600}, "vault": {"up": Saga.VAULT_UP},
			"siege": {"day": Saga.WAR_DAY, "h": Saga.SIEGE_SECS / 3600}, "gate": {"day": int(Season.PHASES[3]["from"])},
			}.get(String(d.get("ev", d.get("site", ""))), {})
	return Lang.t(w["text"]) if n.is_empty() else Lang.f(w["text"], n)


static func _words(d: Dictionary) -> Dictionary:
	if d["k"] == "hold":
		return WORDS[d["site"]]
	if d["k"] != "ev":
		return WORDS[d["k"]]
	if d["ev"] == "hunt" and d.has("lv"):
		return WORDS["hunt_lv"]
	return WORDS[d["ev"]]


## Where the Go button takes the player.
static func _go(d: Dictionary) -> Dictionary:
	match d["k"]:
		"lv":
			return {"to": "city", "building": d["b"]}
		"stage":
			return {"to": "city", "building": "sanctum"}
		"aspect", "rank":
			return {"to": "panel", "panel": "powers"}
		"body", "champ", "stars", "gear", "champs":
			return {"to": "panel", "panel": "heroes"}
		"gates":
			return {"to": "site", "site": "gate", "level": 0}
		"hold":
			return {"to": "site", "site": "shrine" if d["site"] == "shrine" else "pass", "level": 10 if d["site"] == "pass2" else 0}
		"saga":
			return {"to": "panel", "panel": "rites", "tab": "saga"}
		"vow", "end":
			return {"to": "panel", "panel": "season"}
	match String(d.get("ev", "")):
		"build":
			return {"to": "city", "building": "sanctum"}
		"collect":
			return {"to": "city", "building": "farm"}
		"train":
			return {"to": "city", "building": "barracks"}
		"research":
			return {"to": "city", "building": "academy"}
		"heal":
			return {"to": "city", "building": "hospital"}
		"hunt", "chief":
			return {"to": "site", "site": "lair", "level": int(d.get("lv", 0))}
		"gather":
			return {"to": "site", "site": "node", "level": 0}
		"capture":
			return {"to": "site", "site": String(d.get("site", "pass")), "level": int(d.get("lv", 0))}
		"lord_win":
			return {"to": "site", "site": "city", "level": 0}
		"ruin", "behemoth", "caravan", "siege", "vault", "gate":
			return {"to": "site", "site": String(d["ev"]), "level": 0}
		"tiding":
			return {"to": "panel", "panel": "mail"}
		"power":
			return {"to": "panel", "panel": "powers"}
		"rite":
			return {"to": "panel", "panel": "rites", "tab": "rites"}
		"champion_win":
			return {"to": "site", "site": "lair", "level": 0}
	return {"to": "world"}


## What a mission pays: its chapter's Grain, a little Faith, Ichor and a 5-minute speed-up. No Timber, Stone or Ore:
## the Sanctum waits for those, and paying them brought Sanctum 25 up to half a day earlier (pacing_sim, 22 Dec 2026).
static func reward(i: int) -> Dictionary:
	var c: Dictionary = CHAPTERS[int(CHAIN[i]["ch"])]
	var k := int(c["grain"])
	return {"grain": k, "faith": FAITH * (int(CHAIN[i]["ch"]) + 1), "ichor": 5, "m5": 1}


## The chapter's reward, paid with its last mission: twice a mission's Grain and Faith, and the chapter's gifts.
static func chapter_reward(ch: int) -> Dictionary:
	var r := reward(_first_of(ch))
	for k in ["grain", "faith"]:
		r[k] = int(r[k]) * 2
	r.erase("m5")
	r.erase("ichor")
	for k in CHAPTERS[ch]["end"]:
		r[k] = CHAPTERS[ch]["end"][k]
	return r


static func _last_of_chapter(i: int) -> bool:
	return i == CHAIN.size() - 1 or int(CHAIN[i + 1]["ch"]) != int(CHAIN[i]["ch"])


## Both rewards of mission i, added up (what claim pays).
static func _pay(g, i: int) -> Dictionary:
	var r := reward(i)
	if _last_of_chapter(i):
		var e := chapter_reward(int(CHAIN[i]["ch"]))
		for k in e:
			if k in ["champion", "banner"]:
				r[k] = _gift(g, k, String(e[k]))
			else:
				r[k] = int(r.get(k, 0)) + int(e[k])
	return r


## A chapter's champion (the first of your god's domain of that rarity you don't have; Sigils when you have them
## all) or banner.
static func _gift(g, k: String, what: String) -> String:
	if k == "banner":
		return what
	for id in UnitDefs.CHAMPION_ORDER:
		var c: Dictionary = UnitDefs.CHAMPIONS[id]
		if c["domain"] == g.domain and String(c["rarity"]).to_lower() == what and not g.champs.has(id):
			return id
	return ""


static func reward_text(r: Dictionary) -> String:
	var parts := PackedStringArray()
	for k in RES:
		if int(r.get(k, 0)) > 0:
			parts.append(Lang.f("%d %s", [int(r[k]), k]))
	var sigils := int(r.get("sigils", 0)) + (ALL_OWNED if r.has("champion") and String(r["champion"]) == "" else 0)
	if sigils > 0:
		parts.append(Lang.f("%d [Sigil|Sigils]", sigils))
	if int(r.get("relics", 0)) > 0:
		parts.append(Lang.f("%d [Relic|Relics]", int(r["relics"])))
	if int(r.get("ichor", 0)) > 0:
		parts.append(Lang.f("%d Ichor", int(r["ichor"])))
	for k in SPEEDUP_NAME:
		if int(r.get(k, 0)) > 0:
			parts.append(Lang.f("%d [speed-up|speed-ups] (%s)", [int(r[k]), SPEEDUP_NAME[k]]))
	if String(r.get("champion", "")) != "":
		parts.append(Lang.f("a champion joins you: %s", UnitDefs.CHAMPIONS[r["champion"]]["name"]))
	if String(r.get("banner", "")) != "":
		parts.append(Lang.f("a banner: %s", BANNERS[0][1]))
	return ", ".join(parts)


# ================================================================================================ the API

static func current(g) -> Dictionary:
	var m: Dictionary = g.missions
	var i := _index(String(m.get("id", "")))
	var out := {"id": "", "index": 0, "count": CHAIN.size(), "chapter": 0, "chapters": CHAPTERS.size(), "chapter_title": "",
			"chapter_text": "", "chapter_end": false, "title": "", "text": "", "have": 0, "need": 0, "done": false,
			"reward": {}, "reward_text": "", "waiting": "", "go": {"to": "world"}}
	if i < 0:
		out["waiting"] = Lang.t("Every mission of this Age is done. They begin again with the next Age.")
		return out
	var d: Dictionary = CHAIN[i]
	var ch := int(d["ch"])
	var r := _pay(g, i)
	out["id"] = d["id"]
	out["index"] = i + 1
	out["chapter"] = ch + 1
	out["chapter_title"] = Lang.t(CHAPTERS[ch]["title"])
	out["chapter_text"] = Lang.t(CHAPTERS[ch]["text"])
	out["chapter_end"] = _last_of_chapter(i)
	out["title"] = _title(g, d)
	out["text"] = _text(g, d)
	out["need"] = _goal(g, d)
	out["waiting"] = "" if m["on"] else _need(g, d)
	if m["on"] or out["waiting"] == "":
		out["have"] = _have(g, d)
	out["done"] = bool(m["on"]) and (bool(m["ok"]) or int(out["have"]) >= int(out["need"]))
	if out["done"]:
		out["have"] = out["need"]
	out["reward"] = r
	out["reward_text"] = reward_text(r)
	out["go"] = _go(d)
	if d.has("lv"):
		out["go"]["level"] = _lair_lv(g, d)
	return out


static func ready(g) -> bool:
	return bool(current(g)["done"])


## Pays the running mission when it is done and moves to the next one (started at once when it can be).
static func claim(g) -> Array:
	var cur := current(g)
	if not cur["done"]:
		return ["", ""]
	var i := int(cur["index"]) - 1
	var r: Dictionary = cur["reward"]
	var loot := r.duplicate()
	loot.erase("champion")
	loot.erase("banner")
	g.add(loot, "missions")
	if String(r.get("champion", "")) != "":
		g.champs[r["champion"]] = Champions.new_entry()
		g.unlock_lore("god_" + UnitDefs.CHAMPIONS[r["champion"]]["domain"])
	elif r.has("champion"):   # every champion of that kind is yours already: Sigils instead
		g.add({"sigils": ALL_OWNED}, "missions")
	if String(r.get("banner", "")) != "":
		g.missions["banner"] = true
	var m: Dictionary = g.missions
	m["claimed"] = int(m["claimed"]) + 1
	m["n"] = 0
	m["on"] = false
	m["ok"] = false
	m["since"] = 0
	var sound := "mission"
	var msg := Lang.f("Mission done: %s", reward_text(r))
	if i + 1 >= CHAIN.size():
		m["id"] = ""
		sound = "chain"
		msg = Lang.f("Every mission of the Age is done: %s", reward_text(r))
	else:
		m["id"] = _next(m, i)
		if _last_of_chapter(i):
			sound = "chapter"
			msg = Lang.f("Chapter done: %s. %s", [Lang.t(CHAPTERS[int(CHAIN[i]["ch"])]["title"]), reward_text(r)])
		tick(g)
	g.changed.emit()
	return [msg, sound]


## The Age is over: a mission that is done and not claimed is paid now (Game.new_season starts the chain again, and the
## results card on the world map leaves no way to the Missions button). Returns what each claim said.
static func settle(g) -> Array:
	var out := []
	for i in CHAIN.size():
		tick(g)
		var got := claim(g)
		if got[0] == "":
			break
		out.append(got[0])
	return out


static func banner_won(g, id: String) -> bool:
	return id == "keeper" and bool(g.missions.get("banner", false))
