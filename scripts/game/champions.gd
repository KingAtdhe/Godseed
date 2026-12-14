class_name Champions
## How champions grow (GDD "Armies and combat" and Content, "How champions grow"), for one player:
## - you own the champions you have recruited (the tutorial gives the first); others are recruited with Sigils;
## - levels 1-60 from battle XP (every level +2% to the champion's health and damage);
## - stars 1-5 from Sigils (every star +10%; stars 2, 3 and 5 unlock the three passives);
## - gear in three slots, forged at the Forge from Relics and Ore, tiers 1-5;
## - Kinship: a champion of your god's domain fights 10% harder.
## Game.champs holds {id: {lv, xp, stars, gear: {weapon, armor, charm}}}; Game.sigils and Game.relics the materials.

const MAX_LV := 60
const MAX_STARS := 5
const RECRUIT := {"Rare": 10, "Epic": 20, "Legendary": 40}       # Sigils to recruit
const STAR_COST := [0, 10, 20, 40, 80]                           # Sigils from star n to n + 1 (index n)
const PASSIVES := {
	2: {"name": "Battle-hardened", "text": "+5% attack for the whole march", "attack": 0.05},
	3: {"name": "Iron Will", "text": "+5% defence for the whole march", "defence": 0.05},
	5: {"name": "Legend", "text": "the skill fires twice as often", "skill_rate": 2.0},
}
const SLOTS := ["weapon", "armor", "charm"]
const SLOT_NAME := {"weapon": "Weapon", "armor": "Armour", "charm": "Charm"}
const SLOT_TEXT := {"weapon": "+8% champion damage a tier", "armor": "+10% champion health a tier",
		"charm": "+2% attack for the whole march a tier"}
const TIER_NAME := ["", "Iron", "Steel", "Emberforged", "Godsteel", "Divine"]


static func new_entry() -> Dictionary:
	return {"lv": 1, "xp": 0, "stars": 1, "gear": {"weapon": 0, "armor": 0, "charm": 0}}


static func xp_need(lv: int) -> int:
	return 40 + 20 * lv


## Gear tier `t`: Relics and Ore, and the Forge level it needs.
static func gear_cost(t: int) -> Dictionary:
	return {"relics": 6 * t * t, "ore": 250 * t}


static func forge_needed(t: int) -> int:
	return 1 + 3 * (t - 1)


## Health and damage multipliers for the champion unit.
static func power(c: Dictionary, kin: bool) -> Dictionary:
	var base := (1.0 + 0.02 * (int(c["lv"]) - 1)) * (1.0 + 0.1 * (int(c["stars"]) - 1)) * (1.1 if kin else 1.0)
	return {"hp": base * (1.0 + 0.1 * int(c["gear"]["armor"])), "dmg": base * (1.0 + 0.08 * int(c["gear"]["weapon"]))}


## What the champion adds to the whole march: {attack, defence} fractions.
static func march_bonus(c: Dictionary) -> Dictionary:
	var a := 0.02 * int(c["gear"]["charm"])
	var d := 0.0
	for s in PASSIVES:
		if int(c["stars"]) >= s:
			a += float(PASSIVES[s].get("attack", 0.0))
			d += float(PASSIVES[s].get("defence", 0.0))
	return {"attack": a, "defence": d}


static func skill_rate(c: Dictionary) -> float:
	return 2.0 if int(c["stars"]) >= 5 else 1.0


## Battle XP for the champion who led it.
static func battle_xp(level: int, won: bool) -> int:
	return (15 if won else 5) * maxi(1, level)
