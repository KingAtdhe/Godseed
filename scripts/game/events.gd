class_name Events
## The weekly event cycle (GDD "Live operations", the weekly cycle), for one player: the same events on the same
## weekdays every week (real calendar days): Builder's Rite Monday-Tuesday, Hunter's Rite Wednesday-Thursday, the
## Faith Festival on Friday, the War Rite Saturday-Sunday (with the Behemoth Raid: the Behemoth pays half as much
## again). The events Game.note() counts score points; five milestones pay speed-ups, Relics, Sigils and Ichor.
## Also the Return Gift for a player back after 3 days or more (GDD "Comebacks").

const EVENTS := {
	"builders": {"name": "Builder's Rite", "text": "{build} points for every build or upgrade you start, {research} for a research.",
			"points": {"build": 15, "research": 20}},
	"hunters": {"name": "Hunter's Rite", "text": "{battle} points for every battle you win on the world map, {capture} for a Pass or shrine.",
			"points": {"battle": 12, "capture": 25}},
	"festival": {"name": "Faith Festival", "text": "1 point for every 10 Faith you earn today.",
			"points": {"faith": 0.1}},
	"war": {"name": "War Rite", "text": "{defend} points for a city defended, {capture} for a Pass or shrine, {battle} for any other battle won " +
			"on the world map. A rival lord adds {lord_win}, a champion in the lead {champion_win}. The Behemoth, beaten once a day, pays half as much loot again.", "points": {"battle": 4, "capture": 30, "lord_win": 25, "defend": 40,
			"champion_win": 6}},
}
## weekday (0 = Sunday .. 6 = Saturday) -> [event, days since the event started]
const WEEKDAY := {1: ["builders", 0], 2: ["builders", 1], 3: ["hunters", 0], 4: ["hunters", 1], 5: ["festival", 0],
		6: ["war", 0], 0: ["war", 1]}
const LENGTH := {"builders": 2, "hunters": 2, "festival": 1, "war": 2}
const MILESTONES := [
	{"points": 50, "reward": {"m5": 2, "relics": 5}},
	{"points": 150, "reward": {"sigils": 5, "ichor": 20}},
	{"points": 300, "reward": {"h1": 1, "relics": 15}},
	{"points": 500, "reward": {"sigils": 12, "ichor": 50}},
	{"points": 800, "reward": {"h8": 1, "sigils": 20, "relics": 30}},
]
const BEHEMOTH_RAID := 1.5        # Behemoth loot on the weekend
const RETURN_AFTER := 3 * 86400.0
const RETURN_GIFT := {"h1": 3, "h8": 1, "ichor": 50, "grain": 3000, "timber": 3000, "stone": 1000}


## The event running at `unix` (local calendar): {id, key (its start date), ends (unix time it ends)}.
static func window(unix: float) -> Dictionary:
	var bias: float = float(Time.get_time_zone_from_system()["bias"]) * 60.0
	var local: float = unix + bias
	var day := int(floor(local / 86400.0))
	var wd := (day + 4) % 7           # 1 Jan 1970 was a Thursday
	var w: Array = WEEKDAY[wd]
	var start: int = day - int(w[1])
	var ends: float = (start + int(LENGTH[w[0]])) * 86400.0 - bias
	return {"id": w[0], "key": "%s@%d" % [w[0], start], "ends": ends}


## The event in words, with its points.
static func text(id: String) -> String:
	return Lang.f(EVENTS[id]["text"], EVENTS[id]["points"])


static func behemoth_raid(unix: float) -> bool:
	return window(unix)["id"] == "war"
