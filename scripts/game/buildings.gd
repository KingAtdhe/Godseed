class_name Buildings
extends RefCounted
## City buildings and Academy research (GDD Content "Buildings", Design "City and economy", Balance "Building
## timers"). Levels 1-25; the Sanctum caps every other building and is capped by the god's stage (5 levels a stage);
## each new stage also needs the Sanctum at the current stage's top level. Times are the GDD's (TIME_SCALE 1: real
## time since 15 Dec 2026, checked against the GDD pacing with tests/probes/pacing_sim.gd).

const TIME_SCALE := 1.0
const MAX_LEVEL := 25
const C := "res://art/city/"
## Grand models (art direction "three looks by level"): from level GRAND_AT these buildings use their grand
## version, art/city/<dir>/SM_City<Name>Grand.glb, when it exists (city_view falls back to the normal one).
const GRAND_AT := 20


## The model a building shows at a level (path under C, or "" for none).
static func model_at(id: String, lv: int) -> String:
	var m: String = DEFS[id]["model"]
	if m == "" or lv < GRAND_AT:
		return m
	var g := m.replace(".glb", "Grand.glb")
	return g if ResourceLoader.exists(C + g) else m

## group, stage (unlock), model, time (share of the Sanctum's time), cost base for level 2, what it does.
## out: produced resource; rate: per minute at level 1 (x OUT_GROWTH a level); cap_min: minutes of output stored.
const DEFS := {
	"sanctum": {"name": "Sanctum", "group": "Core", "stage": 0, "model": "sanctum/SM_CitySanctum.glb", "time": 1.0,
			"cost": {"timber": 300, "stone": 220}, "text": "The god's home. No building can rise above it, and your god needs it at level 5, 10, 15 and 20 to reach the next stage."},
	"walls": {"name": "Walls", "group": "Core", "stage": 0, "model": "", "time": 0.6, "cost": {"stone": 260},
			"text": "Behind them your defenders take 2% less damage a level (up to 50%)."},
	"watchtower": {"name": "Watchtower", "group": "Core", "stage": 0, "model": "watchtower/SM_CityWatchtower.glb",
			"time": 0.5, "cost": {"timber": 160, "stone": 80}, "text": "Sees an attack 10 minutes before it arrives, plus 5 a level. Scouts ride 5% faster a level."},
	"farm": {"name": "Farm", "group": "Economy", "stage": 0, "model": "farm/SM_CityFarm.glb", "time": 0.5,
			"cost": {"timber": 120, "stone": 40}, "out": "grain", "rate": 40.0, "cap_min": 120.0, "text": "Produces Grain."},
	"lumbercamp": {"name": "Lumber Camp", "group": "Economy", "stage": 0, "model": "lumbercamp/SM_CityLumberCamp.glb",
			"time": 0.5, "cost": {"grain": 120, "stone": 40}, "out": "timber", "rate": 20.0, "cap_min": 120.0,
			"text": "Produces Timber."},
	"storehouse": {"name": "Storehouse", "group": "Economy", "stage": 0, "model": "storehouse/SM_CityStorehouse.glb",
			"time": 0.55, "cost": {"timber": 180, "stone": 120}, "text": "Protects resources from plunder: 1000 of each, plus 1500 a level."},
	"temple": {"name": "Temple", "group": "Economy", "stage": 0, "model": "temple/SM_CityTemple.glb", "time": 0.7,
			"cost": {"timber": 200, "stone": 160}, "out": "faith", "rate": 1.0, "grow": 1.19, "cap_min": 720.0,
			"text": "Produces Faith; stores up to 12 hours."},
	"quarry": {"name": "Quarry", "group": "Economy", "stage": 1, "model": "quarry/SM_CityQuarry.glb", "time": 0.55,
			"cost": {"grain": 160, "timber": 160}, "out": "stone", "rate": 12.0, "cap_min": 120.0, "text": "Produces Stone."},
	"market": {"name": "Market", "group": "Economy", "stage": 1, "model": "market/SM_CityMarket.glb", "time": 0.55,
			"cost": {"timber": 220, "stone": 120}, "text": "Trade with allies. It does nothing yet: it waits for alliances."},
	"mine": {"name": "Mine", "group": "Economy", "stage": 2, "model": "mine/SM_CityMine.glb", "time": 0.6,
			"cost": {"timber": 300, "stone": 300}, "out": "ore", "rate": 13.0, "cap_min": 120.0, "text": "Produces Ore."},
	"barracks": {"name": "Barracks", "group": "Military", "stage": 0, "model": "barracks/SM_CityBarracks.glb",
			"time": 0.6, "cost": {"timber": 180, "stone": 100}, "cls": "infantry", "text": "Trains infantry, 4% faster with each level after the first."},
	"archeryrange": {"name": "Archery Range", "group": "Military", "stage": 0, "model": "archeryrange/SM_CityArcheryRange.glb",
			"time": 0.6, "cost": {"timber": 200, "stone": 80}, "cls": "archers", "text": "Trains archers, 4% faster with each level after the first."},
	"hospital": {"name": "Hospital", "group": "Military", "stage": 0, "model": "hospital/SM_CityHospital.glb",
			"time": 0.6, "cost": {"grain": 120, "timber": 160}, "text": "Beds for the wounded (15 a level). It heals them one by one for a quarter of their training cost, faster with each level."},
	"warcamp": {"name": "War Camp", "group": "Military", "stage": 0, "model": "warcamp/SM_CityWarCamp.glb",
			"time": 0.6, "cost": {"grain": 160, "timber": 160}, "text": "Sets march size: 30 troops + 10 a level."},
	"stables": {"name": "Stables", "group": "Military", "stage": 1, "model": "stables/SM_CityStables.glb", "time": 0.6,
			"cost": {"grain": 200, "stone": 140}, "cls": "cavalry", "text": "Trains cavalry, 4% faster with each level after the first."},
	"rallyhall": {"name": "Rally Hall", "group": "Military", "stage": 1, "model": "rallyhall/SM_CityRallyHall.glb",
			"time": 0.6, "cost": {"timber": 220, "stone": 180}, "text": "Marches together with allies. It does nothing yet: it waits for alliances."},
	"siegeworkshop": {"name": "Siege Workshop", "group": "Military", "stage": 2, "model": "siegeworkshop/SM_CitySiegeWorkshop.glb",
			"time": 0.65, "cost": {"timber": 320, "stone": 200}, "cls": "siege", "text": "Trains siege, 4% faster with each level after the first. A march with a tenth of its strength in siege breaks the walls of Passes, Gates and rival cities."},
	"forge": {"name": "Forge", "group": "Military", "stage": 2, "model": "forge/SM_CityForge.glb", "time": 0.65,
			"cost": {"timber": 260, "stone": 260}, "text": "Forges champion gear from Relics and Ore. A higher tier of gear every third level."},
	"academy": {"name": "Academy", "group": "Knowledge", "stage": 0, "model": "academy/SM_CityAcademy.glb", "time": 0.7,
			"cost": {"grain": 160, "timber": 200}, "text": "Research. A research can rise to half the Academy's level, rounded up, and no higher than your god's stage allows."},
	"embassy": {"name": "Embassy", "group": "Allies", "stage": 1, "model": "embassy/SM_CityEmbassy.glb", "time": 0.55,
			"cost": {"timber": 200, "stone": 160}, "text": "Room for the troops of allies. It does nothing yet: it waits for alliances."},
	"greatforge": {"name": "Great Forge", "group": "Domain", "stage": 2, "domain": "ember",
			"model": "greatforge/SM_CityGreatForge.glb", "time": 0.7, "cost": {"timber": 360, "stone": 300},
			"text": "Ember only. Your siege deals 5% more damage and breaks walls with fewer engines."},
	"stormharbor": {"name": "Storm Harbor", "group": "Domain", "stage": 2, "domain": "tide",
			"model": "stormharbor/SM_CityStormHarbor.glb", "time": 0.7, "cost": {"timber": 360, "stone": 300},
			"text": "Tide only. All your marches move 10% faster."},
	"groveofbeasts": {"name": "Grove of Beasts", "group": "Domain", "stage": 2, "domain": "verdant",
			"model": "groveofbeasts/SM_CityGroveOfBeasts.glb", "time": 0.7, "cost": {"timber": 360, "stone": 300},
			"text": "Verdant only. Your wounded heal free of charge and twice as fast."},
	"ossuary": {"name": "Ossuary", "group": "Domain", "stage": 2, "domain": "umbra", "model": "ossuary/SM_CityOssuary.glb",
			"time": 0.7, "cost": {"timber": 360, "stone": 300},
			"text": "Umbra only. Hides your numbers from scouts. It does nothing yet: no rival scouts you."},
	"hall_of_law": {"name": "Hall of Law", "group": "Domain", "stage": 2, "domain": "aurum",
			"model": "hall_of_law/SM_CityHallOfLaw.glb", "time": 0.7, "cost": {"timber": 360, "stone": 300},
			"text": "Aurum only. Makes your help to allies worth more. It does nothing yet: it waits for alliances."},
}
## Starting city of a new realm.
const START := {"sanctum": 1, "walls": 1, "farm": 1, "lumbercamp": 1, "barracks": 1, "archeryrange": 1, "warcamp": 1,
		"temple": 1}
const TUTORIAL_START := {"sanctum": 1, "walls": 1, "lumbercamp": 1, "archeryrange": 1, "warcamp": 1, "temple": 1}
const COST_GROWTH := 1.39
const OUT_GROWTH := 1.10
const CLASS_BUILDING := {"infantry": "barracks", "archers": "archeryrange", "cavalry": "stables", "siege": "siegeworkshop"}

## GDD Sanctum time bands (seconds per level): levels 1-5 10 s to 15 min, 6-10 30 min to 3 h, 11-15 4 to 10 h,
## 16-20 12 to 20 h, 21-25 24 to 36 h.
const BANDS := [[10.0, 900.0], [1800.0, 10800.0], [14400.0, 36000.0], [43200.0, 72000.0], [86400.0, 129600.0]]


## Seconds to raise the Sanctum to `level` (prototype time).
static func sanctum_time(level: int) -> float:
	var b: Array = BANDS[clampi((level - 1) / 5, 0, 4)]
	var k := float((level - 1) % 5) / 4.0
	return float(b[0]) * pow(float(b[1]) / float(b[0]), k) * TIME_SCALE


static func build_time(id: String, level: int) -> float:
	return sanctum_time(level) * float(DEFS[id]["time"])


## Resources to raise `id` to `level` (from level 11 a fifth is paid in Ore).
static func build_cost(id: String, level: int) -> Dictionary:
	var out := {}
	var m := pow(COST_GROWTH, level - 2)
	var total := 0
	for r in DEFS[id]["cost"]:
		out[r] = int(round(DEFS[id]["cost"][r] * m / 10.0) * 10)
		total += out[r]
	if level >= 11:
		for r in out:
			out[r] = int(out[r] * 0.8)
		out["ore"] = int(round(total * 0.2 / 10.0) * 10)
	return out


## Output per minute of a production building at `level`.
static func rate(id: String, level: int) -> float:
	if level <= 0 or not DEFS[id].has("out"):
		return 0.0
	return float(DEFS[id]["rate"]) * pow(float(DEFS[id].get("grow", OUT_GROWTH)), level - 1)


static func storage(id: String, level: int) -> float:
	return rate(id, level) * float(DEFS[id].get("cap_min", 0.0))


## Research (Academy): four trees; levels 1-5, each level capped by the stage (Seed 1 ... Ascendant 5) and by the
## Academy (half its level, rounded up). per = the effect per level.
const RESEARCH := {
	"harvest": {"name": "Harvest Lore", "tree": "Economy", "per": 0.05, "text": "+5% gathering a level"},
	"masonry": {"name": "Masonry", "tree": "Economy", "per": 0.05, "text": "+5% building and research speed a level"},
	"husbandry": {"name": "Husbandry", "tree": "Economy", "per": 0.05, "text": "+5% city production a level"},
	"drill": {"name": "Drill", "tree": "Military", "per": 0.03, "text": "+3% troop attack a level"},
	"plate": {"name": "Plate Armour", "tree": "Military", "per": 0.03, "text": "3% less damage taken a level"},
	"logistics": {"name": "Logistics", "tree": "Military", "per": 5.0, "text": "+5 troops per march a level"},
	"roads": {"name": "Roads", "tree": "Military", "per": 0.04, "text": "+4% march speed a level"},
	"devotion": {"name": "Devotion", "tree": "Divinity", "per": 0.04, "text": "+4% Faith a level"},
	"litany": {"name": "Litany", "tree": "Divinity", "per": 0.04, "text": "Divine powers recharge 4% faster a level"},
	"emberforged": {"name": "Emberforged", "tree": "Domain", "domain": "ember", "per": 0.02, "text": "+2% troop attack a level"},
	"currents": {"name": "Currents", "tree": "Domain", "domain": "tide", "per": 0.04, "text": "+4% march speed a level"},
	"deeproots": {"name": "Deep Roots", "tree": "Domain", "domain": "verdant", "per": 0.04, "text": "+4% city production a level"},
	"shroud": {"name": "Shroud", "tree": "Domain", "domain": "umbra", "per": 0.03, "text": "3% less damage taken a level"},
	"gildedlaw": {"name": "Gilded Law", "tree": "Domain", "domain": "aurum", "per": 0.04, "text": "+4% building speed a level"},
}
const RESEARCH_ORDER := ["harvest", "masonry", "husbandry", "drill", "plate", "logistics", "roads", "devotion", "litany",
		"emberforged", "currents", "deeproots", "shroud", "gildedlaw"]


static func research_time(level: int) -> float:
	return sanctum_time(level * 5 - 2) * 0.7


static func research_cost(level: int) -> Dictionary:
	var m := pow(3.0, level - 1)
	var c := {"grain": int(300 * m), "timber": int(300 * m)}
	if level >= 3:
		c["ore"] = int(150 * m / 3.0)
	return c
