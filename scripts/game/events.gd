class_name Events
## The weekly event cycle (GDD "Core loops", the Week loop) for one player: each week of the Age has one event,
## in turn; the events Game.note() counts score points, and five milestones pay Sigils, Relics, Ichor and
## speed-ups. Also the Return Gift for a player back after 3 days or more (GDD "Comebacks").

const EVENTS := {
	"hunt": {"name": "The Great Hunt", "text": "Points for every Hollow lair, ruin and Behemoth beaten.",
			"points": {"hunt": 10, "capture": 25}},
	"build": {"name": "Builders' Week", "text": "Points for every build, upgrade and research started.",
			"points": {"build": 12, "research": 12}},
	"harvest": {"name": "The Harvest", "text": "Points for resources brought home from fields (1 per 100).",
			"points": {"gather": 0.01, "collect": 2}},
	"war": {"name": "Trial of Champions", "text": "Points for battles won with your champion leading, and troops trained.",
			"points": {"champion_win": 15, "train": 0.5}},
	"devotion": {"name": "Week of Devotion", "text": "Points for Daily Rites done, powers cast and troops healed.",
			"points": {"rite": 20, "power": 15, "heal": 0.5}},
}
const ORDER := ["hunt", "build", "harvest", "war", "devotion"]
const MILESTONES := [
	{"points": 50, "reward": {"m5": 2, "relics": 5}},
	{"points": 150, "reward": {"sigils": 5, "ichor": 20}},
	{"points": 300, "reward": {"h1": 1, "relics": 15}},
	{"points": 500, "reward": {"sigils": 12, "ichor": 50}},
	{"points": 800, "reward": {"h8": 1, "sigils": 20, "relics": 30}},
]
const RETURN_AFTER := 3 * 86400.0
const RETURN_GIFT := {"h1": 3, "h8": 1, "ichor": 50, "grain": 3000, "timber": 3000, "stone": 1000}


static func week_of(day: int) -> int:
	return (maxi(1, day) - 1) / 7


static func for_week(week: int) -> String:
	return ORDER[week % ORDER.size()]
