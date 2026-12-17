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
const TILE := 6.0               # m on the world map per GDD tile (area powers)

## Places the Hollow hold: what the powers with target "hollow" can be cast on.
const HOLLOW_KINDS := ["lair", "pass", "shrine", "behemoth", "ruin", "gate", "heart"]

## target: "" (self), "hollow" (HOLLOW_KINDS), "node" (a resource field).
## mins = GDD duration in minutes (0 = instant / until used), hours = GDD recharge.
const POWERS := {
	"meteorbrand": {"name": "Meteor Brand", "domain": "ember", "stage": 1, "hours": 8, "mins": 15, "target": "hollow",
			"text": "Brands a Hollow site: its garrison takes 15% more damage.",
			"gdd": "A target city's walls lose 20% defence for 15 minutes"},
	"warfire": {"name": "Warfire", "domain": "ember", "stage": 3, "hours": 12, "mins": 30, "target": "",
			"text": "Your troops get +15% attack.", "gdd": "Allied marches within 5 tiles get +10% attack for 30 minutes"},
	"cataclysm": {"name": "Cataclysm", "domain": "ember", "stage": 4, "hours": 24, "mins": 30, "target": "hollow",
			"area": 2, "text": "A meteor storm: the Hollow in a 2-tile radius lose 18% health.",
			"gdd": "A meteor storm on a 2-tile radius: each enemy march inside loses 5% of its troops"},
	"stormroad": {"name": "Stormroad", "domain": "tide", "stage": 1, "hours": 6, "mins": 10, "target": "",
			"text": "Your marches move twice as fast.",
			"gdd": "Your and allied marches on one route move twice as fast for 10 minutes"},
	"fogbank": {"name": "Fogbank", "domain": "tide", "stage": 3, "hours": 12, "mins": 20, "target": "",
			"text": "Your armies arrive unseen: for the first 8 s of the fight the Hollow cannot strike back.",
			"gdd": "Your marches are hidden from enemies for 20 minutes"},
	"tidalsurge": {"name": "Tidal Surge", "domain": "tide", "stage": 4, "hours": 24, "mins": 20, "target": "hollow",
			"area": 1.5, "text": "Floods an area: the Hollow inside move at half speed and deal 10% less damage.",
			"gdd": "Floods a 3 x 3-tile area: enemy marches inside move at half speed for 20 minutes"},
	"overgrowth": {"name": "Overgrowth", "domain": "verdant", "stage": 1, "hours": 8, "mins": 60, "target": "node",
			"text": "Refills a resource field and doubles gathering there.",
			"gdd": "Refills a resource node and doubles gathering there for 1 hour"},
	"thornwall": {"name": "Thornwall", "domain": "verdant", "stage": 3, "hours": 12, "mins": 30, "target": "",
			"text": "Your troops regain 0.8% of their health a second in battle.",
			"gdd": "Your city's walls regain 2% a minute for 30 minutes"},
	"worldtree": {"name": "World-Tree", "domain": "verdant", "stage": 4, "hours": 48, "mins": 1440, "target": "",
			"text": "+10% Faith from everything, and your troops regain 0.5% health a second in battle.",
			"gdd": "A great tree for 24 hours: troops nearby heal 10% of their wounded an hour, +10% Faith"},
	"veilstep": {"name": "Veilstep", "domain": "umbra", "stage": 1, "hours": 6, "mins": 15, "target": "",
			"text": "Your next march slips through Hollow-held Passes, and for 3 min your marches strike from the dark: the Hollow cannot strike back for 5 s.", "gdd": "Hides one march for 15 minutes"},
	"gravecall": {"name": "Grave Call", "domain": "umbra", "stage": 3, "hours": 12, "mins": 0, "target": "",
			"text": "Raises 20% of the troops you lost in your last battle (if it ended within the last 12 min).",
			"gdd": "Raises 10% of the troops you lost in your last battle, if it ended within the hour"},
	"eclipse": {"name": "Eclipse", "domain": "umbra", "stage": 4, "hours": 24, "mins": 120, "target": "hollow",
			"area": 4, "text": "Darkness over an area: the Hollow there deal 15% less damage.",
			"gdd": "Darkness over a 10-tile radius for 2 hours: enemy scouting fails, enemy Faith income halves"},
	"sunwardshield": {"name": "Sunward Shield", "domain": "aurum", "stage": 1, "hours": 24, "mins": 60, "target": "",
			"text": "Your troops take 20% less damage.",
			"gdd": "An allied city can't be attacked for 1 hour"},
	"edict": {"name": "Edict", "domain": "aurum", "stage": 3, "hours": 24, "mins": 240, "target": "",
			"text": "+10% gathering, training and building speed.", "gdd": "Alliance members get +5% gathering and building speed for 4 hours"},
	"judgment": {"name": "Judgment", "domain": "aurum", "stage": 4, "hours": 24, "mins": 30, "target": "hollow",
			"text": "A sun-lance on a Hollow site: knocks out 10% of its garrison.",
			"gdd": "A sun-lance on a fortress, shrine or Gate: strips enemy bonuses and knocks out 10% of the garrison"},
}
const ORDER := {"ember": ["meteorbrand", "warfire", "cataclysm"], "tide": ["stormroad", "fogbank", "tidalsurge"],
		"verdant": ["overgrowth", "thornwall", "worldtree"], "umbra": ["veilstep", "gravecall", "eclipse"],
		"aurum": ["sunwardshield", "edict", "judgment"]}

## Aspect trees: stage -> [A, B]. Awakened (stage 2) is the god's body (UnitDefs.DOMAINS bodies, same order).
## "fx" names what the game reads (Game.bonus keys or power tweaks).
const ASPECTS := {
	"ember": {
		1: [{"id": "warbrand", "name": "Warbrand", "text": "+8% troop attack in battle"},
			{"id": "forgeheart", "name": "Forgeheart", "text": "your army eats 15% less Grain, and troops cost 10% less Ore"}],
		2: [{"id": "flameborn", "name": "Flameborn", "text": "a burning-knight body; your god deals +15% damage"},
			{"id": "kilnwalker", "name": "Kilnwalker", "text": "a forge-giant body with 30% more health; where your god fights, half of any walls fall"}],
		3: [{"id": "pyrelord", "name": "Pyrelord", "text": "Meteor Brand also burns the garrison: -10% health"},
			{"id": "ashcaller", "name": "Ashcaller", "text": "+25% Faith from battles"}],
		4: [{"id": "suneater", "name": "Sun-Eater", "text": "Cataclysm reaches 3 tiles instead of 2 and burns a quarter of their health"},
			{"id": "worldsmith", "name": "Worldsmith", "text": "after Cataclysm, your troops get +10% defence"}]},
	"tide": {
		1: [{"id": "wavecaller", "name": "Wavecaller", "text": "+15% march speed, and your archers deal 10% more damage"},
			{"id": "pearlkeeper", "name": "Pearlkeeper", "text": "+15% gathering"}],
		2: [{"id": "leviathan", "name": "Leviathan", "text": "a sea-serpent body with 25% more health; your god's march moves 20% faster"},
			{"id": "tempest", "name": "Tempest", "text": "a storm-spirit body; divine powers recharge 15% faster"}],
		3: [{"id": "undertow", "name": "Undertow", "text": "under Stormroad the Hollow you march on deal 10% less damage and move 30% slower"},
			{"id": "maelstrom", "name": "Maelstrom", "text": "Fogbank lasts twice as long, and hides your armies for the first 12 s of the fight"}],
		4: [{"id": "deepcrown", "name": "Deepcrown", "text": "Tidal Surge covers 5 x 5 tiles instead of 3 x 3 and drowns a tenth of their health"},
			{"id": "skyrender", "name": "Skyrender", "text": "Tidal Surge also makes the Hollow there deal 15% less damage"}]},
	"verdant": {
		1: [{"id": "harvestheart", "name": "Harvestheart", "text": "+10% resources gathered, +5% city production"},
			{"id": "beastfriend", "name": "Beastfriend", "text": "+20% cavalry health"}],
		2: [{"id": "elderwood", "name": "Elderwood", "text": "a great-tree body; your god takes 20% less damage"},
			{"id": "huntmother", "name": "Huntmother", "text": "a stag-beast body; your god deals +15% damage to the Hollow"}],
		3: [{"id": "bloomward", "name": "Bloomward", "text": "Thornwall heals twice as fast"},
			{"id": "wildbloom", "name": "Wildbloom", "text": "Overgrowth also speeds all your gathering by 20%"}],
		4: [{"id": "worldroot", "name": "World-Root", "text": "the World-Tree lasts twice as long"},
			{"id": "greencrown", "name": "Green Crown", "text": "while the World-Tree stands, your troops deal +8% damage"}]},
	"umbra": {
		1: [{"id": "gravekeeper", "name": "Gravekeeper", "text": "15% of the troops you lose come back home"},
			{"id": "whisperer", "name": "Whisperer", "text": "the Hollow notice your armies late: unaware for 3 s"}],
		2: [{"id": "reaper", "name": "Reaper", "text": "a hooded reaper body; your god deals +15% damage"},
			{"id": "wraithlord", "name": "Wraithlord", "text": "a ghost-king body; at the first blow your god fades, and for 6 s nothing can harm him"}],
		3: [{"id": "soulbinder", "name": "Soulbinder", "text": "Grave Call raises 30% instead of 20%"},
			{"id": "nightveil", "name": "Nightveil", "text": "Veilstep covers two marches, and the Hollow cannot strike back for 8 s"}],
		4: [{"id": "endlessnight", "name": "Endless Night", "text": "Eclipse lasts half as long again, and the Hollow in it deal 20% less damage"},
			{"id": "deathless", "name": "Deathless", "text": "during Eclipse, 20% of your losses come back home"}]},
	"aurum": {
		1: [{"id": "magistrate", "name": "Magistrate", "text": "+10% training speed, +4% building speed"},
			{"id": "shieldbearer", "name": "Shieldbearer", "text": "+8% infantry defence"}],
		2: [{"id": "sunknight", "name": "Sunknight", "text": "a golden-knight body; your god takes 15% less damage"},
			{"id": "radiant", "name": "Radiant", "text": "a winged sun-spirit body; your troops get +5% attack"}],
		3: [{"id": "arbiter", "name": "Arbiter", "text": "Edict also gives +8% Faith"},
			{"id": "bulwark", "name": "Bulwark", "text": "Sunward Shield lasts half as long again and keeps off 25%"}],
		4: [{"id": "dawnbringer", "name": "Dawnbringer", "text": "Judgment also heals your troops 20% in that battle, once they are hurt"},
			{"id": "highsun", "name": "Highsun", "text": "Judgment knocks out 20% instead of 10%"}]},
}


static func recharge_secs(id: String, tempest: bool) -> float:
	return float(POWERS[id]["hours"]) * 3600.0 * RECHARGE_SCALE * (0.85 if tempest else 1.0)


static func duration_secs(id: String) -> float:
	return float(POWERS[id]["mins"]) * 60.0 * DURATION_SCALE


static func aspect(domain: String, stage: int, pick: int) -> Dictionary:
	return ASPECTS[domain][stage][pick]
