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
			"text": "The inner Passes and the shrines open. Take land and hold it: the rival alliances try for your " +
			"shrines twice a day."},
	{"id": "tide", "name": "The Hollow Tide", "from": 36, "to": 42,
			"text": "The Hollow swarm every ring: lairs come back stronger and faster, they take back Passes and " +
			"shrines, and every day a bigger horde marches on your city."},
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
## Shrine Wars: the rival alliances come for the shrines you hold; half their tries succeed, so there is land to
## win back until the Tide.
const SHRINE_RAID_EVERY := 12 * 3600.0
const SHRINE_RAID_CHANCE := 0.5
## The Hollow Tide marches on your city too: one horde about every day, stronger each day of the week.
const HORDE := "The Hollow Tide"
const HORDE_GAP := [16 * 3600.0, 24 * 3600.0]
const HORDE_SHARE := [0.8, 2.0]      # of your whole army's strength, first day .. last day
const HORDE_LEVEL := 10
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


## The horde of a Tide day: every kind of the Hollow; on the last day today's Behemoth walks with them.
static func horde_share(day: int) -> float:
	return lerpf(HORDE_SHARE[0], HORDE_SHARE[1], clampf((day_in_season(day) - 36) / 6.0, 0.0, 1.0))


static func horde_reward(day: int) -> Dictionary:
	var d := clampi(day_in_season(day) - 35, 1, 7)
	return {"faith": 1000 + 250 * d, "relics": 10 + 2 * d, "sigils": 6 + d, "ichor": 20, "h1": 1}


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

## Each Age's story chapter (GDD "Seasonal chapters"): a short beat as each phase begins.
const CHAPTERS := {
	"plenty": {
		"awakening": "The Age of Plenty. The fields of Vael wake heavy with grain, and every seed on the island stirs at once. The Keepers who feed their people best will be the ones still standing when the Godwell opens.",
		"shrinewars": "The inner Passes crack open. Old shrines glow in the Heartlands, and the rival lords race for them with full granaries behind them.",
		"tide": "The Hollow smell the harvest. They pour out of the earth to take back what the living have grown. Hold what you have.",
		"ascension": "The Godwell's Gates stand open. The Maker's heart beats under the island, and it will answer the god best fed.",
		"interregnum": "The Age of Plenty ends. The winners' gods drink from the Godwell, and the fields fall quiet, waiting for the next Age."},
	"ash": {
		"awakening": "The Age of Ash. A grey rain falls from the old battlefields, and the seeds drink it like wine. Faith runs hotter this Age.",
		"shrinewars": "Through the ash the shrines burn bright, beacons for every Keeper. The rival lords march by their light.",
		"tide": "The ash wakes the Hollow too. They rise from the cinders in their thousands.",
		"ascension": "The Gates open through a curtain of smoke. Whoever holds the Heart will decide whether the next Age is fire or flower.",
		"interregnum": "The ash settles. The Godwell has chosen, and the island breathes again."},
	"storms": {
		"awakening": "The Age of Storms. Lightning walks the coasts, and the gods' powers come back faster in the charged air.",
		"shrinewars": "Storms batter the mountain walls until the inner Passes give way. The shrines hum with thunder.",
		"tide": "The Hollow ride the storm surge inland. Every ring floods with them.",
		"ascension": "The eye of the storm sits over the Godwell. Six Gates, one Heart, and every rival alliance on the march.",
		"interregnum": "The storms break. In the quiet, the winners' gods are raised over the island."},
	"iron": {
		"awakening": "The Age of Iron. The island's mines run deep and its smiths work day and night. Armies this Age stand harder than before.",
		"shrinewars": "Iron columns march through the opened Passes. The shrines will go to whoever holds the line.",
		"tide": "The Hollow break on iron walls, again and again. Some walls will not hold.",
		"ascension": "Shield to shield, the alliances close on the Godwell. This Age will be won by the last army standing.",
		"interregnum": "The iron cools. The Pantheon remembers who held."},
	"hunt": {
		"awakening": "The Age of the Hunt. The Hollow breed fast this Age, and every lair fills again before the blood is dry. Good hunting means fast-growing gods.",
		"shrinewars": "The Heartlands teem with Hollow. The shrines lie behind them, and the bravest hunters reach them first.",
		"tide": "The hunters become the hunted. The Hollow Tide comes early and comes hungry.",
		"ascension": "The Godwell calls the greatest hunt of all: six Gates and the Heart, against every rival on the island.",
		"interregnum": "The hunt is over. The trophies are counted, and the winners ascend."},
}
