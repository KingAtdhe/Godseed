class_name Season
## The season calendar for one player against computer rivals (GDD "Seasons and endgame"): an Age of 56 days,
## the same calendar every time; Passes and shrines open by day, the Hollow Tide in week 6, the race for the
## Godwell in Ascension (against three rival alliances run by the game), then the Interregnum: results, rewards,
## the Pantheon record and the next Age. Game holds the state (season, age, dominion, pantheon).

const LENGTH := 56
const PHASES := [
	{"id": "awakening", "name": "Awakening", "from": 1, "to": 14,
			"text": "Raise your city, grow your seed and hunt the Hollow. The Outer Passes open on day {pass_day}."},
	{"id": "shrinewars", "name": "Shrine Wars", "from": 15, "to": 35,
			"text": "The inner Passes and the shrines open. A shrine pays Faith while you hold it, and every {shrine_h} hours a " +
			"rival alliance may come and take one from you."},
	{"id": "tide", "name": "The Hollow Tide", "from": 36, "to": 42,
			"text": "Lairs grow {up} levels stronger and fill up faster. Every {tide_h} hours the Hollow take back a Pass or a " +
			"shrine. About once a day a horde marches on your city, bigger each time, the last one with a Behemoth."},
	{"id": "ascension", "name": "Ascension", "from": 43, "to": 54,
			"text": "The Godwell's Gates open. Each Gate earns 1 Dominion a minute, the Heart 6 for whoever also holds 2 " +
			"Gates. Rivals storm what you hold. The most Dominion at the end wins the Age, and that can be a rival."},
	{"id": "interregnum", "name": "Interregnum", "from": 55, "to": 56,
			"text": "The Age is decided. The winner's god ascends, rewards go out and the next Age waits for you."},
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
const HORDE_SHARE := [0.8, 1.5]      # of your whole army's strength, first day .. last day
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
	"plenty": {"name": "Age of Plenty", "text": "+20% resources gathered", "gather": 1.2},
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


## A length of time in words: "3d 04h", "5h 12m", "2:30" (WorldOverlay._clock, and scripts that must not name Game).
static func clock(t: float) -> String:
	var s := maxi(0, ceili(t))
	if s >= 86400:
		return Lang.f("%dd %02dh", [s / 86400, (s % 86400) / 3600])
	if s >= 3600:
		return Lang.f("%dh %02dm", [s / 3600, (s % 3600) / 60])
	return "%d:%02d" % [s / 60, s % 60]


static func phase(day: int) -> Dictionary:
	var d := day_in_season(day)
	for p in PHASES:
		if d >= int(p["from"]) and d <= int(p["to"]):
			return p
	return PHASES[PHASES.size() - 1]


## A phase in words (its numbers come from the constants above).
static func phase_text(p: Dictionary) -> String:
	return Lang.f(p["text"], {"pass_day": OUTER_PASS_DAY, "up": TIDE_LEVEL_UP, "shrine_h": int(SHRINE_RAID_EVERY / 3600.0),
			"tide_h": int(TIDE_RAID_EVERY / 3600.0)})


static func is_phase(day: int, id: String) -> bool:
	return phase(day)["id"] == id


## How the Age ended, for you: won, or lost to the rival with the most Dominion.
const VERDICT := ["", "The Godwell is yours. Your god drinks from it, and its statue will stand on the rim in the Ages to come.",
		"Second of four. The Godwell went to: %s.", "Third of four. The Godwell went to: %s.",
		"Last of four. The Godwell went to: %s."]


static func verdict(winner: String, rank: int) -> String:
	return Lang.f(VERDICT[rank], winner)


static func age_for(season: int) -> String:
	return AGE_ORDER[(season - 1) % AGE_ORDER.size()]


## Why a site can't be attacked yet ("" = it can).
static func site_block(kind: String, tier: int, day: int) -> String:
	match kind:
		"pass":
			var open_day := OUTER_PASS_DAY if tier == 1 else INNER_DAY
			if day < open_day:
				return Lang.f("This Pass opens on day %d of the Age.", open_day)
		"shrine":
			if day < INNER_DAY:
				return Lang.f("The shrines open on day %d (Shrine Wars).", INNER_DAY)
		"gate", "heart":
			if not is_phase(day, "ascension"):
				return "Opens in Ascension (days 43-54)."
	return ""

## Each Age's story chapter (GDD "Seasonal chapters"): a short beat as each phase begins.
const CHAPTERS := {
	"plenty": {
		"awakening": "The Age of Plenty. The fields of Vael wake heavy with grain, and every seed on the island stirs at once. Fill your granaries, Keeper. A hungry army never reached the Godwell.",
		"shrinewars": "The inner Passes crack open. Beyond them the old shrines are glowing, and the rival alliances race for them with full granaries behind them.",
		"tide": "The Hollow smell the harvest. They pour out of the earth to take back what the living have grown. Hold what you have.",
		"ascension": "The Godwell's Gates stand open. The Maker's heart beats under the island, and it will answer the god who holds its Gates the longest.",
		"interregnum": "The Age of Plenty ends. The winner's god drinks from the Godwell, and the fields fall quiet until the next sowing."},
	"ash": {
		"awakening": "The Age of Ash. Grey rain falls on the old battlefields, and the seeds drink it like wine. Faith runs hotter this Age.",
		"shrinewars": "The shrines burn through the ash like beacons. Every Keeper on the island can see them, and so can every rival.",
		"tide": "The ash wakes the Hollow too. They rise from the cinders in their thousands.",
		"ascension": "The Gates open through a curtain of smoke. Whoever holds the Heart will decide whether the next Age is fire or flower.",
		"interregnum": "The ash settles. The Godwell has its Maker, and the island breathes again."},
	"storms": {
		"awakening": "The Age of Storms. Lightning walks the coasts, and the gods' powers come back faster in the charged air.",
		"shrinewars": "Storms batter the mountain walls until the inner Passes give way. The shrines hum with thunder.",
		"tide": "The Hollow ride the storm surge inland. Every ring floods with them.",
		"ascension": "The eye of the storm sits over the Godwell. Six Gates, one Heart, and every rival alliance on the march.",
		"interregnum": "The storms break. In the quiet one god rises over the Godwell, taller than the last of the clouds."},
	"iron": {
		"awakening": "The Age of Iron. The mines run deep, the smiths work day and night, and a soldier in this Age is hard to kill.",
		"shrinewars": "Iron columns march through the inner Passes. Taking a shrine is the easy part this Age. Keep it.",
		"tide": "The Hollow break on iron walls, and come again, and break again. Some walls will not hold.",
		"ascension": "Shield to shield, the alliances close on the Godwell. Nobody here knows how to step back.",
		"interregnum": "The iron cools. The Pantheon remembers who held."},
	"hunt": {
		"awakening": "The Age of the Hunt. The Hollow breed fast this Age, and every lair fills again before the blood is dry. Good hunting means fast-growing gods.",
		"shrinewars": "The Heartlands teem with Hollow, and the shrines lie behind them. The best hunters will get there first.",
		"tide": "All Age you have hunted the Hollow. Now they have learned the way to your city.",
		"ascension": "The Godwell calls the greatest hunt of all: six Gates and the Heart, against every rival on the island.",
		"interregnum": "The hunt is over. The trophies are counted, the fires burn low, and one god goes up to the Godwell to drink."},
}
