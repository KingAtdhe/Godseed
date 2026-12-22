class_name Champions
## How champions grow (GDD "Armies and combat" and Content, "How champions grow"), for one player:
## - you own the champions you have recruited (the tutorial gives the first); others are recruited with Sigils;
## - levels 1-60 from battle XP (every level +2% to the champion's health and damage);
## - stars 1-5 from Sigils (every star +10%; stars 2, 3 and 5 unlock the three passives);
## - gear in three slots, forged at the Forge from Relics and Ore, tiers 1-5;
## - Kinship: a champion of your god's domain fights 10% harder.
## - talents: one point a level from level 10, spent in the Field, Garrison or Gathering path.
## Game.champs holds {id: {lv, xp, stars, gear: {weapon, armor, charm}, talents: {id: rank}}}; Game.sigils and
## Game.relics the materials. Field talents work when the champion leads a march; Garrison and Gathering talents
## work for your city while the champion is your lead champion.

const MAX_LV := 60
const MAX_STARS := 5
const RECRUIT := {"Rare": 10, "Epic": 20, "Legendary": 40}       # Sigils to recruit
const STAR_COST := [0, 10, 20, 40, 80]                           # Sigils from star n to n + 1 (index n)
const PASSIVES := {
	2: {"name": "Battle-hardened", "text": "+5% attack for the whole march", "attack": 0.05},
	3: {"name": "Iron Will", "text": "+5% defence for the whole march", "defence": 0.05},
	5: {"name": "Legend", "text": "the skill fires twice as often", "skill_rate": 2.0},
}
const SET_POWER := 0.02           # a full gear set: health and damage a tier of its lowest piece
const OATH_POWER := 0.05          # a champion's oath kept (Saga.OATHS)
const OATH2_POWER := 0.03         # ...and its deeper oath (SagaMore)
const KINSHIP := 0.1              # a champion of your god's domain: health and damage
const SLOTS := ["weapon", "armor", "charm"]
const SLOT_NAME := {"weapon": "Weapon", "armor": "Armour", "charm": "Charm"}
const SLOT_TEXT := {"weapon": "+8% champion damage a tier", "armor": "+10% champion health a tier",
		"charm": "+2% attack for the whole march a tier"}
const TIER_NAME := ["", "Iron", "Steel", "Emberforged", "Godsteel", "Divine"]


const TALENT_FROM := 10
const TALENT_MAX := 5             # ranks per talent
const PATHS := ["field", "garrison", "gathering"]
const PATH_NAME := {"field": "Field", "garrison": "Garrison", "gathering": "Gathering"}
## id -> path, name, what one rank gives (text), the key and amount per rank
const TALENTS := {
	"vanguard": {"path": "field", "name": "Vanguard", "text": "+1% march attack", "key": "attack", "per": 0.01},
	"bulwark": {"path": "field", "name": "Bulwark", "text": "+1% march defence", "key": "defence", "per": 0.01},
	"warlord": {"path": "field", "name": "Warlord", "text": "+4% champion damage", "key": "dmg", "per": 0.04},
	"swiftblade": {"path": "field", "name": "Swift Blade", "text": "skill comes 4% sooner", "key": "skill", "per": 0.04},
	"stalwart": {"path": "garrison", "name": "Stalwart", "text": "defenders take 2% less damage at home", "key": "home_def", "per": 0.02},
	"mender": {"path": "garrison", "name": "Mender", "text": "+10% Hospital room", "key": "hospital", "per": 0.1},
	"sentinel": {"path": "garrison", "name": "Sentinel", "text": "+2 minutes of attack warning", "key": "warning", "per": 120.0},
	"quartermaster": {"path": "garrison", "name": "Quartermaster", "text": "+8% Storehouse protection", "key": "protect", "per": 0.08},
	"forager": {"path": "gathering", "name": "Forager", "text": "+2% gathering speed", "key": "gather", "per": 0.02},
	"packmaster": {"path": "gathering", "name": "Packmaster", "text": "+4% carried by gatherers", "key": "carry", "per": 0.04},
	"pathfinder": {"path": "gathering", "name": "Pathfinder", "text": "+2% march speed", "key": "march", "per": 0.02},
	"steward": {"path": "gathering", "name": "Steward", "text": "+2% city production", "key": "production", "per": 0.02},
}


static func new_entry() -> Dictionary:
	return {"lv": 1, "xp": 0, "stars": 1, "gear": {"weapon": 0, "armor": 0, "charm": 0}, "talents": {}}


static func talent_points(c: Dictionary) -> int:
	var total := maxi(0, int(c["lv"]) - TALENT_FROM + 1)
	for t in c.get("talents", {}):
		total -= int(c["talents"][t])
	return total


## The sum of a talent key for a champion (0 when it has none).
static func talent(c: Dictionary, key: String) -> float:
	var v := 0.0
	var tl: Dictionary = c.get("talents", {})
	for t in tl:
		if TALENTS[t]["key"] == key:
			v += float(TALENTS[t]["per"]) * int(tl[t])
	return v


static func xp_need(lv: int) -> int:
	return 40 + 20 * lv


## Gear tier `t`: Relics and Ore, and the Forge level it needs.
static func gear_cost(t: int) -> Dictionary:
	return {"relics": 6 * t * t, "ore": 250 * t}


static func forge_needed(t: int) -> int:
	return 1 + 3 * (t - 1)


## Health and damage multipliers for the champion unit.
static func power(c: Dictionary, kin: bool) -> Dictionary:
	var base := (1.0 + 0.02 * (int(c["lv"]) - 1)) * (1.0 + 0.1 * (int(c["stars"]) - 1)) * (1.0 + KINSHIP if kin else 1.0)
	base *= (1.0 + SET_POWER * set_tier(c)) * (1.0 + OATH_POWER if c.get("oath", false) else 1.0) * \
			(1.0 + OATH2_POWER if c.get("oath2", false) else 1.0)
	return {"hp": base * (1.0 + 0.1 * int(c["gear"]["armor"])),
			"dmg": base * (1.0 + 0.08 * int(c["gear"]["weapon"])) * (1.0 + talent(c, "dmg"))}


## A gear set: weapon, armour and charm all of tier 2 or more give the lowest tier's set bonus (SET_POWER a tier).
static func set_tier(c: Dictionary) -> int:
	var t := 99
	for sl in SLOTS:
		t = mini(t, int(c.get("gear", {}).get(sl, 0)))
	return t if t >= 2 else 0


## What the champion adds to the whole march: {attack, defence} fractions.
static func march_bonus(c: Dictionary) -> Dictionary:
	var a := 0.02 * int(c["gear"]["charm"]) + talent(c, "attack")
	var d := talent(c, "defence")
	for s in PASSIVES:
		if int(c["stars"]) >= s:
			a += float(PASSIVES[s].get("attack", 0.0))
			d += float(PASSIVES[s].get("defence", 0.0))
	return {"attack": a, "defence": d}


static func skill_rate(c: Dictionary) -> float:
	return (2.0 if int(c["stars"]) >= 5 else 1.0) / maxf(0.5, 1.0 - talent(c, "skill"))


## Battle XP for the champion who led it.
static func battle_xp(level: int, won: bool) -> int:
	return (15 if won else 5) * maxi(1, level)
