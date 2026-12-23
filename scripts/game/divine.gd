class_name Divine
extends RefCounted
## Divine powers and Aspects (GDD Design "Aspects" / "Divine powers", Content "Aspect trees" / "Divine powers").
## The prototype has no other players yet, so powers aimed at enemy cities or marches act on the Hollow and on your
## own marches instead (each entry keeps the GDD effect in `gdd`). Time runs compressed: recharges are the GDD hours
## x RECHARGE_SCALE, effect durations the GDD minutes x DURATION_SCALE.
##
## Effects live in Game.effects as {id, until, site, pos, r}: Game.bonus() and Game.site_mod() read them, the
## battlefield applies them to both armies, marches and gathering read their own.

const RECHARGE_SCALE := 0.1     # 8 h -> 48 min
const DURATION_SCALE := 0.2     # 30 min -> 6 min
const GRAVE_MINS := 60.0        # GDD minutes after a battle that Grave Call still reaches
const WORLDSMITH_MINS := 60.0   # GDD minutes the Worldsmith's guard lasts
const TILE := 6.0               # m on the world map per GDD tile (area powers)

## Places the Hollow hold: what the powers with target "hollow" can be cast on.
const HOLLOW_KINDS := ["lair", "pass", "shrine", "behemoth", "ruin", "gate", "heart"]

## target: "" (self), "hollow" (HOLLOW_KINDS), "node" (a resource field).
## mins = GDD duration in minutes (0 = instant / until used), hours = GDD recharge.
## amt = the numbers of the effect: Game reads them (Game.pv) and the text shows them, so the two can't disagree.
## In a text {0} is amt[0] as it is, {0%} in percent, {0x} as a multiple (1 + it); {area}, {mins}, {window} too.
## Read texts with power_text() (grows with the rank) and aspect(), never from the table.
const POWERS := {
	"meteorbrand": {"name": "Meteor Brand", "domain": "ember", "stage": 1, "hours": 8, "mins": 15, "target": "hollow",
			"amt": [0.15], "text": "Brands a Hollow site: its garrison takes {0%}% more damage.",
			"gdd": "A target city's walls lose 20% defence for 15 minutes"},
	"warfire": {"name": "Warfire", "domain": "ember", "stage": 3, "hours": 12, "mins": 30, "target": "",
			"amt": [0.15], "text": "Your troops get +{0%}% attack.", "gdd": "Allied marches within 5 tiles get +10% attack for 30 minutes"},
	"cataclysm": {"name": "Cataclysm", "domain": "ember", "stage": 4, "hours": 24, "mins": 30, "target": "hollow",
			"area": 2, "amt": [0.18], "text": "A meteor storm: the Hollow in a {area}-tile radius lose {0%}% of their health.",
			"gdd": "A meteor storm on a 2-tile radius: each enemy march inside loses 5% of its troops"},
	"stormroad": {"name": "Stormroad", "domain": "tide", "stage": 1, "hours": 6, "mins": 10, "target": "",
			"amt": [1.0], "text": "Your marches move {0x} times as fast.",
			"gdd": "Your and allied marches on one route move twice as fast for 10 minutes"},
	"fogbank": {"name": "Fogbank", "domain": "tide", "stage": 3, "hours": 12, "mins": 20, "target": "",
			"amt": [8.0], "text": "Your armies arrive unseen: for the first {0} s of a fight nobody can strike back.",
			"gdd": "Your marches are hidden from enemies for 20 minutes"},
	"tidalsurge": {"name": "Tidal Surge", "domain": "tide", "stage": 4, "hours": 24, "mins": 20, "target": "hollow",
			"area": 1.5, "amt": [0.5, 0.1], "text": "Floods an area: the Hollow inside move {0%}% slower and deal {1%}% less damage.",
			"gdd": "Floods a 3 x 3-tile area: enemy marches inside move at half speed for 20 minutes"},
	"overgrowth": {"name": "Overgrowth", "domain": "verdant", "stage": 1, "hours": 8, "mins": 60, "target": "node",
			"amt": [1.0], "text": "Refills a resource field; your gatherers carry {0x} times as much from it.",
			"gdd": "Refills a resource node and doubles gathering there for 1 hour"},
	"thornwall": {"name": "Thornwall", "domain": "verdant", "stage": 3, "hours": 12, "mins": 30, "target": "",
			"amt": [0.008], "text": "Your troops regain {0%}% of their health a second in battle.",
			"gdd": "Your city's walls regain 2% a minute for 30 minutes"},
	"worldtree": {"name": "World-Tree", "domain": "verdant", "stage": 4, "hours": 48, "mins": 1440, "target": "",
			"amt": [0.1, 0.005], "text": "+{0%}% Faith from everything, and your troops regain {1%}% of their health a second in battle.",
			"gdd": "A great tree for 24 hours: troops nearby heal 10% of their wounded an hour, +10% Faith"},
	"veilstep": {"name": "Veilstep", "domain": "umbra", "stage": 1, "hours": 6, "mins": 15, "target": "",
			"amt": [5.0], "text": "Your next march slips through Hollow-held Passes, and for {mins} min your armies strike from the dark: for the first {0} s of a fight nobody can strike back.", "gdd": "Hides one march for 15 minutes"},
	"gravecall": {"name": "Grave Call", "domain": "umbra", "stage": 3, "hours": 12, "mins": 0, "target": "",
			"amt": [0.2], "text": "Raises {0%}% of the troops you lost in your last battle (if it ended within the last {window} min).",
			"gdd": "Raises 10% of the troops you lost in your last battle, if it ended within the hour"},
	"eclipse": {"name": "Eclipse", "domain": "umbra", "stage": 4, "hours": 24, "mins": 120, "target": "hollow",
			"area": 4, "amt": [0.15], "text": "Darkness over a {area}-tile radius: the Hollow there deal {0%}% less damage.",
			"gdd": "Darkness over a 10-tile radius for 2 hours: enemy scouting fails, enemy Faith income halves"},
	"sunwardshield": {"name": "Sunward Shield", "domain": "aurum", "stage": 1, "hours": 24, "mins": 60, "target": "",
			"amt": [0.2], "text": "Your troops take {0%}% less damage.",
			"gdd": "An allied city can't be attacked for 1 hour"},
	"edict": {"name": "Edict", "domain": "aurum", "stage": 3, "hours": 24, "mins": 240, "target": "",
			"amt": [0.1], "text": "+{0%}% resources gathered, +{0%}% training and building speed.", "gdd": "Alliance members get +5% gathering and building speed for 4 hours"},
	"judgment": {"name": "Judgment", "domain": "aurum", "stage": 4, "hours": 24, "mins": 30, "target": "hollow",
			"amt": [0.1], "text": "A sun-lance on a Hollow site: knocks out {0%}% of its garrison (never its Guardian or Behemoth).",
			"gdd": "A sun-lance on a fortress, shrine or Gate: strips enemy bonuses and knocks out 10% of the garrison"},
}
const ORDER := {"ember": ["meteorbrand", "warfire", "cataclysm"], "tide": ["stormroad", "fogbank", "tidalsurge"],
		"verdant": ["overgrowth", "thornwall", "worldtree"], "umbra": ["veilstep", "gravecall", "eclipse"],
		"aurum": ["sunwardshield", "edict", "judgment"]}

## Aspect trees: stage -> [A, B]. Awakened (stage 2) is the god's body (UnitDefs.DOMAINS bodies, same order).
## "fx" names what the game reads (Game.bonus keys or power tweaks).
const ASPECTS := {
	"ember": {
		1: [{"id": "warbrand", "name": "Warbrand", "amt": [0.08], "text": "+{0%}% troop attack in battle"},
			{"id": "forgeheart", "name": "Forgeheart", "amt": [0.15, 0.1], "text": "your army eats {0%}% less Grain, and troops cost {1%}% less Ore"}],
		2: [{"id": "flameborn", "name": "Flameborn", "amt": [0.15], "text": "a burning-knight body; your god deals +{0%}% damage"},
			{"id": "kilnwalker", "name": "Kilnwalker", "amt": [0.5], "text": "a forge-giant body with the most health of all; where your god fights, {0%}% of any walls fall"}],
		3: [{"id": "pyrelord", "name": "Pyrelord", "amt": [0.1], "text": "Meteor Brand also burns the garrison: -{0%}% health"},
			{"id": "ashcaller", "name": "Ashcaller", "amt": [0.25], "text": "+{0%}% Faith from lairs, Behemoths and every place you take"}],
		4: [{"id": "suneater", "name": "Sun-Eater", "amt": [0.25], "text": "Cataclysm reaches 3 tiles instead of 2 and burns {0%}% of their health"},
			{"id": "worldsmith", "name": "Worldsmith", "amt": [0.1], "text": "for {mins} min after Cataclysm, your troops take {0%}% less damage"}]},
	"tide": {
		1: [{"id": "wavecaller", "name": "Wavecaller", "amt": [0.15, 0.1, 0.2], "text": "+{0%}% march speed, your archers deal {1%}% more damage, and a siege you break pays {2%}% more Dominion"},
			{"id": "pearlkeeper", "name": "Pearlkeeper", "amt": [0.15, 0.05], "text": "+{0%}% gathering, +{1%}% city production"}],
		2: [{"id": "leviathan", "name": "Leviathan", "amt": [0.2], "text": "a sea-serpent body with more health than most; your god's march moves {0%}% faster"},
			{"id": "tempest", "name": "Tempest", "amt": [0.15], "text": "a storm-spirit body that fights from afar; divine powers recharge {0%}% faster"}],
		3: [{"id": "undertow", "name": "Undertow", "amt": [0.3, 0.1], "text": "under Stormroad the enemies you fight deal {1%}% less damage and move {0%}% slower"},
			{"id": "maelstrom", "name": "Maelstrom", "amt": [12.0], "text": "Fogbank lasts twice as long, and hides your armies for the first {0} s of a fight"}],
		4: [{"id": "deepcrown", "name": "Deepcrown", "amt": [0.1], "text": "Tidal Surge covers 5 x 5 tiles instead of 3 x 3 and drowns {0%}% of their health"},
			{"id": "skyrender", "name": "Skyrender", "amt": [0.15], "text": "Tidal Surge also makes the Hollow there deal {0%}% less damage on top"}]},
	"verdant": {
		1: [{"id": "harvestheart", "name": "Harvestheart", "amt": [0.1, 0.05], "text": "+{0%}% resources gathered, +{1%}% city production"},
			{"id": "beastfriend", "name": "Beastfriend", "amt": [0.2], "text": "+{0%}% cavalry health"}],
		2: [{"id": "elderwood", "name": "Elderwood", "amt": [0.2], "text": "a great-tree body; your god takes {0%}% less damage"},
			{"id": "huntmother", "name": "Huntmother", "amt": [0.15], "text": "a stag-beast body; your god deals +{0%}% damage to the Hollow"}],
		3: [{"id": "bloomward", "name": "Bloomward", "amt": [], "text": "Thornwall heals twice as fast"},
			{"id": "wildbloom", "name": "Wildbloom", "amt": [0.2], "text": "while Overgrowth lasts, +{0%}% resources gathered from every field"}],
		4: [{"id": "worldroot", "name": "World-Root", "amt": [], "text": "the World-Tree lasts twice as long"},
			{"id": "greencrown", "name": "Green Crown", "amt": [0.08], "text": "while the World-Tree stands, your troops deal +{0%}% damage"}]},
	"umbra": {
		1: [{"id": "gravekeeper", "name": "Gravekeeper", "amt": [0.15], "text": "{0%}% of the troops you lose on a march walk home with it"},
			{"id": "whisperer", "name": "Whisperer", "amt": [3.0], "text": "your enemies notice you late: they stand unaware for {0} s"}],
		2: [{"id": "reaper", "name": "Reaper", "amt": [0.15], "text": "a hooded reaper body; your god deals +{0%}% damage"},
			{"id": "wraithlord", "name": "Wraithlord", "amt": [6.0], "text": "a ghost-king body; at the first blow your god fades, and for {0} s nothing can harm him"}],
		3: [{"id": "soulbinder", "name": "Soulbinder", "amt": [0.3], "text": "Grave Call raises {0%}% instead of 20%"},
			{"id": "nightveil", "name": "Nightveil", "amt": [8.0], "text": "Veilstep covers two marches, and nobody can strike back for {0} s"}],
		4: [{"id": "endlessnight", "name": "Endless Night", "amt": [0.2], "text": "Eclipse lasts half as long again, and the Hollow in it deal {0%}% less damage"},
			{"id": "deathless", "name": "Deathless", "amt": [0.2], "text": "during Eclipse, {0%}% of the troops you lose on a march walk home with it"}]},
	"aurum": {
		1: [{"id": "magistrate", "name": "Magistrate", "amt": [0.1, 0.04], "text": "+{0%}% training speed, +{1%}% building speed"},
			{"id": "shieldbearer", "name": "Shieldbearer", "amt": [0.08], "text": "+{0%}% infantry defence"}],
		2: [{"id": "sunknight", "name": "Sunknight", "amt": [0.15], "text": "a golden-knight body; your god takes {0%}% less damage"},
			{"id": "radiant", "name": "Radiant", "amt": [0.05], "text": "a winged sun-spirit body that fights from afar; your troops get +{0%}% attack"}],
		3: [{"id": "arbiter", "name": "Arbiter", "amt": [0.08], "text": "Edict also gives +{0%}% Faith"},
			{"id": "bulwark", "name": "Bulwark", "amt": [0.25], "text": "Sunward Shield lasts half as long again and keeps off {0%}%"}],
		4: [{"id": "dawnbringer", "name": "Dawnbringer", "amt": [0.2], "text": "while Judgment lasts, your army heals {0%}% in each battle, once it is hurt"},
			{"id": "highsun", "name": "Highsun", "amt": [0.2], "text": "Judgment knocks out {0%}% instead of 10%"}]},
}


static func recharge_secs(id: String, tempest: bool) -> float:
	return float(POWERS[id]["hours"]) * 3600.0 * RECHARGE_SCALE * (1.0 - float(amounts("tempest")[0]) if tempest else 1.0)


static func duration_secs(id: String) -> float:
	return float(POWERS[id]["mins"]) * 60.0 * DURATION_SCALE


static func aspect(domain: String, stage: int, pick: int) -> Dictionary:
	var a: Dictionary = ASPECTS[domain][stage][pick].duplicate()
	a["text"] = _fill(Lang.t(a["text"]), a["amt"], 1.0).replace("{mins}", _n(WORLDSMITH_MINS * DURATION_SCALE))
	return a


## The numbers of an Aspect by id.
static func amounts(id: String) -> Array:
	if _amt.is_empty():
		for dm in ASPECTS:
			for st in ASPECTS[dm]:
				for a in ASPECTS[dm][st]:
					_amt[a["id"]] = a["amt"]
	return _amt[id]

static var _amt := {}


## What a power does, in words, at an effect scale `k` (Game.pw: 1.0 at rank 1, 1.4 at rank 5).
static func power_text(id: String, k: float = 1.0) -> String:
	var p: Dictionary = POWERS[id]
	return _fill(Lang.t(p["text"]), p["amt"], k).replace("{area}", Lang.num(_n(float(p.get("area", 0))))).replace("{mins}",
			_n(float(p["mins"]) * DURATION_SCALE)).replace("{window}", _n(GRAVE_MINS * DURATION_SCALE))


static func _fill(t: String, amt: Array, k: float) -> String:
	for i in amt.size():
		var v: float = float(amt[i]) * k
		t = t.replace("{%d%%}" % i, Lang.num(_n(v * 100.0))).replace("{%dx}" % i, Lang.num(_n(1.0 + v))).replace("{%d}" % i, Lang.num(_n(v)))
	return t


## A number without needless decimals: 15, 0.8, 5.5.
static func _n(v: float) -> String:
	return str(snappedf(v, 0.1)).trim_suffix(".0")
