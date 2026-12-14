class_name Season
## The season calendar for one player against computer rivals (GDD "Seasons and endgame"): an Age of 56 days,
## the same calendar every time; Passes and shrines open by day, the Hollow Tide in week 6, the race for the
## Godwell in Ascension (against three rival alliances run by the game), then the Interregnum: results, rewards,
## the Pantheon record and the next Age. Game holds the state (season, age, dominion, pantheon).

const LENGTH := 56
const PHASES := [
	{"id": "awakening", "name": "Awakening", "from": 1, "to": 14,
			"text": "Expand, grow your seed and meet your neighbours. The Outer Passes open on day 5."},
	{"id": "shrinewars", "name": "Shrine Wars", "from": 15, "to": 35,
			"text": "The inner Passes and the shrines open. Take land and hold it."},
	{"id": "tide", "name": "The Hollow Tide", "from": 36, "to": 42,
			"text": "The Hollow swarm every ring: lairs come back stronger and faster, and they try to take back " +
			"the Passes and shrines you hold."},
	{"id": "ascension", "name": "Ascension", "from": 43, "to": 54,
			"text": "The Godwell's Gates open. Each Gate earns 1 Dominion a minute; the Heart 6, for whoever also " +
			"holds 2 Gates. The most Dominion at the end wins the Age."},
	{"id": "interregnum", "name": "Interregnum", "from": 55, "to": 56,
			"text": "The winners ascend, rewards go out and the next Age is announced."},
]
const OUTER_PASS_DAY := 5
const INNER_DAY := 15            # inner Passes and shrines
const GATE_LEVEL := 14
const HEART_LEVEL := 18
const TIDE_LEVEL_UP := 2          # lair levels during the Tide
const TIDE_RESPAWN := 0.4         # lair respawn time during the Tide
const TIDE_RAID_EVERY := 8 * 3600.0
const GATE_RAID_EVERY := 6 * 3600.0
const GATE_RAID_CHANCE := 0.3

## The rival alliances (computer): a name and their share of the Gates you don't hold.
const RIVALS := [
	{"name": "The Iron Covenant", "share": 0.45},
	{"name": "House of the Drowned Moon", "share": 0.33},
	{"name": "The Thornbound", "share": 0.22},
]

## Each Age has one rule twist (GDD "Ages").
const AGES := {
	"plenty": {"name": "Age of Plenty", "text": "+20% gathering speed", "gather": 1.2},
	"ash": {"name": "Age of Ash", "text": "+10% Faith from every source", "faith": 1.1},
	"storms": {"name": "Age of Storms", "text": "divine powers recharge 20% faster", "recharge": 0.8},
	"iron": {"name": "Age of Iron", "text": "your troops take 10% less damage", "defence": 0.9},
	"hunt": {"name": "Age of the Hunt", "text": "Hollow lairs come back 30% faster", "respawn": 0.7},
}
const AGE_ORDER := ["plenty", "ash", "storms", "iron", "hunt"]

## Rewards by final rank (1 = first of the four).
const REWARDS := [
	{"title": "Ascended", "ichor": 1000},
	{"title": "Exalted", "ichor": 500},
	{"title": "Exalted", "ichor": 400},
	{"title": "Steadfast", "ichor": 200},
]


static func day_in_season(day: int) -> int:
	return clampi(day, 1, LENGTH)


static func phase(day: int) -> Dictionary:
	var d := day_in_season(day)
	for p in PHASES:
		if d >= int(p["from"]) and d <= int(p["to"]):
			return p
	return PHASES[PHASES.size() - 1]


static func is_phase(day: int, id: String) -> bool:
	return phase(day)["id"] == id


static func age_for(season: int) -> String:
	return AGE_ORDER[(season - 1) % AGE_ORDER.size()]


## Why a site can't be attacked yet ("" = it can).
static func site_block(kind: String, tier: int, day: int) -> String:
	match kind:
		"pass":
			var open_day := OUTER_PASS_DAY if tier == 1 else INNER_DAY
			if day < open_day:
				return "This Pass opens on day %d of the Age." % open_day
		"shrine":
			if day < INNER_DAY:
				return "The shrines open on day %d (Shrine Wars)." % INNER_DAY
		"gate", "heart":
			if not is_phase(day, "ascension"):
				return "Opens in Ascension (days 43-54)."
	return ""
