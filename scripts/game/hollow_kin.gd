class_name HollowKin
## The Hollow's broods and chiefs (21 Dec 2026, design), so a lair is not always the same fight. Each day a lair of
## level 3 or more may hold a brood with a trait (Frenzied, Stone-shelled, Starving, Gilded, Swift, Dreaming: its
## Hollow's health, damage, speed or toughness and its loot change), and a lair of level 6 or more may be led by a
## named chief: one of its Hollow, bigger, as strong as CHIEF_ADD of its kind more, with loot of its own. Both are
## read from the site, the Age and the day (saved is only which chiefs fell today, saga.chief_down); start_battle puts them into the battle (foe_mods and
## "chief"), the world map's lair panel says what waits, the battlefield makes the chief and names it.
## This script must not name the autoload: rules take the game state as `g`.

const BROOD_CHANCE := 35           # in 100, a lair of level BROOD_FROM or more, each day
const BROOD_FROM := 3
const BROODS := {
	"frenzied": {"name": "Frenzied", "text": "they strike a fifth harder and have a tenth less health; loot +5%", "dmg": 1.2, "hp": 0.9, "loot": 1.05},
	"stoneshell": {"name": "Stone-shelled", "text": "a quarter more health and slower feet; loot +15%", "hp": 1.25, "speed": 0.85, "loot": 1.15},
	"starving": {"name": "Starving", "text": "a fifth less health and a tenth less damage; loot -20%", "hp": 0.8, "dmg": 0.9, "loot": 0.8},
	"gilded": {"name": "Gilded", "text": "a tenth more health; loot +30%", "hp": 1.1, "loot": 1.3},
	"swift": {"name": "Swift", "text": "30% faster on their feet and a tenth harder; loot +5%", "speed": 1.3, "dmg": 1.1, "loot": 1.05},
	"dreaming": {"name": "Dreaming", "text": "half asleep: they take 15% more damage; loot -10%", "def": 0.85, "loot": 0.9},
}
const BROOD_ORDER := ["frenzied", "stoneshell", "starving", "gilded", "swift", "dreaming"]

const CHIEF_CHANCE := 20           # in 100, a lair of level CHIEF_FROM or more, each day
const CHIEF_FROM := 6
const CHIEF_ADD := 4               # a chief is as strong as this many more of its kind
const CHIEF_SCALE := 1.35
const CHIEF_LOOT := {"sigils": 2, "relics": 4, "ichor": 5}
## Two named chiefs for each kind of the Hollow that holds lairs.
const CHIEFS := {
	"Husk": [["Old Gristle", "mother of a thousand Husks"], ["Hollow Tom", "who still wears his farmer's hat"]],
	"Stonegrub": [["Grindmaw", "who ate a quarry"], ["the Pale Queen", "who sleeps under the fields"]],
	"Rotwing": [["Skreel", "first of the ash wings"], ["Mother Carrion", "who never lands"]],
	"HollowKnight": [["Ser Vantor", "who keeps an oath to nobody"], ["the Black Warden", "who once guarded a god"]],
	"Dreamweaver": [["the Sleepless One", "who weaves your worst night"], ["Lady Murmur", "who sings in empty houses"]],
}


static func _roll(g, id: String, salt: String) -> int:
	return absi(hash("%s|%s|%d|%d" % [salt, id, int(g.season), int(g.day)]))


## Today's brood at a lair ("" = plain Hollow).
static func brood(g, id: String, level: int, kind: String = "lair") -> String:
	if kind != "lair" or level < BROOD_FROM:
		return ""
	var h := _roll(g, id, "brood")
	if h % 100 >= BROOD_CHANCE:
		return ""
	return BROOD_ORDER[(h / 100) % BROOD_ORDER.size()]


## Today's chief at a lair: {kind, name, epithet} or {}.
static func chief(g, id: String, level: int, gar: Dictionary, kind: String = "lair") -> Dictionary:
	if kind != "lair" or level < CHIEF_FROM or fallen(g, id):
		return {}
	var h := _roll(g, id, "chief")
	if h % 100 >= CHIEF_CHANCE:
		return {}
	var kinds: Array = []
	for t in ["HollowKnight", "Dreamweaver", "Stonegrub", "Rotwing", "Husk"]:
		if int(gar.get(t, 0)) > 0:
			kinds.append(t)
	if kinds.is_empty():
		return {}
	var t2: String = kinds[(h / 100) % kinds.size()]
	var nm: Array = CHIEFS[t2][(h / 1000) % 2]
	return {"kind": t2, "name": nm[0], "epithet": nm[1]}


## A chief beaten today does not stand up again before tomorrow: its lair fills up again every few minutes, and an hour
## of beating the same chief over and over paid more Ichor than a day of Rites (22 Dec 2026).
static func fallen(g, id: String) -> bool:
	return int(g.saga.get("chief_down", {}).get(id, -1)) == int(g.day)


## Puts today's brood and chief into a lair battle (Game.start_battle; not for map events). `kept`: the brood and chief
## of a battle the app was closed in ({brood, chief}, saved with the march), which fight on whatever the day.
static func apply(g, pb: Dictionary, kept: Dictionary = {}) -> void:
	if pb.has("event") or pb.get("site_kind", "") != "lair":
		return
	var id: String = pb["camp"]
	var b: String = String(kept["brood"]) if kept.has("brood") else brood(g, id, int(pb["level"]))
	if b != "":
		pb["brood"] = b
		var fm: Dictionary = pb["foe_mods"]
		for k in ["hp", "dmg", "speed", "def"]:
			if BROODS[b].has(k):
				fm[k] = float(fm.get(k, 1.0)) * float(BROODS[b][k])
	var c: Dictionary = kept["chief"] if kept.has("chief") else chief(g, id, int(pb["level"]), pb["enemy"])
	if not c.is_empty():
		pb["chief"] = c


## The strength a chief adds to its host (as Game.strength weighs it).
static func chief_strength(pb: Dictionary) -> float:
	var c: Dictionary = pb.get("chief", {})
	if c.is_empty():
		return 0.0
	return CHIEF_ADD * UnitDefs.weight(c["kind"]) * UnitDefs.level_worth(int(pb.get("level", 1)))


## Loot of a won lair with its brood and chief (Game.finish_battle).
static func loot(g, pb: Dictionary, out: Dictionary) -> Dictionary:
	var b: String = pb.get("brood", "")
	if b != "":
		for r in out:
			out[r] = int(int(out[r]) * float(BROODS[b]["loot"]))
	if not pb.get("chief", {}).is_empty():
		for r in CHIEF_LOOT:
			out[r] = int(out.get(r, 0)) + int(CHIEF_LOOT[r])
		var down: Dictionary = g.saga.get("chief_down", {})
		for id in down.keys():   # only today's are kept
			if int(down[id]) != int(g.day):
				down.erase(id)
		down[String(pb["camp"])] = int(g.day)
		g.saga["chief_down"] = down
		Saga._stat(g, "chiefs")
		g.note("chief")
	return out


## What waits at a lair today, for its panel ("" = plain Hollow).
static func panel_line(g, id: String, level: int) -> String:
	var parts := PackedStringArray()
	var b := brood(g, id, level)
	if b != "":
		parts.append(Lang.f("A %s brood today: %s.", [Lang.t(BROODS[b]["name"]), Lang.t(BROODS[b]["text"])]))
	var c := chief(g, id, level, g.guards(level))
	if not c.is_empty():
		parts.append(Lang.f("Led by %s, %s: one of the %s, as strong as %d more of them. Beat it for Sigils, Relics and Ichor.",
				[Lang.t(c["name"]), Lang.t(c["epithet"]), UnitDefs.HOLLOW[c["kind"]]["name"], CHIEF_ADD]))
	return "\n".join(parts)


## The battle's line about them.
static func battle_line(pb: Dictionary) -> String:
	var parts := PackedStringArray()
	var b: String = pb.get("brood", "")
	if b != "":
		parts.append(Lang.f("A %s brood: %s.", [Lang.t(BROODS[b]["name"]), Lang.t(BROODS[b]["text"])]))
	var c: Dictionary = pb.get("chief", {})
	if not c.is_empty():
		var lead := Lang.f("%s leads them.", Lang.t(c["name"]))
		parts.append(lead.left(1).to_upper() + lead.substr(1))   # "the Black Warden" starts the sentence
	return "  ".join(parts)
