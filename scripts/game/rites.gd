class_name Rites
## Daily Rites (GDD "Core loops", the Day loop): five quests a day, drawn from the pool below by the day number, so
## a day's Rites stay the same when the game is reloaded. Each pays Faith and resources; finishing all five pays the
## Rite of the Day on top. Game counts the events (Game.note) and holds the day's list (Game.rites).

## id -> text (%d = goal), the event Game.note() counts, the goal at Seed and its growth per stage, the minimum stage
const POOL := {
	"hunt": {"text": "Defeat %d Hollow lairs", "event": "hunt", "goal": 3, "grow": 0.5},   # 3 to 5 lairs
	"gather": {"text": "Bring home %d resources from fields", "event": "gather", "goal": 1500, "grow": 1500},
	"train": {"text": "Train %d troops", "event": "train", "goal": 10, "grow": 10},
	"build": {"text": "Start %d builds or upgrades", "event": "build", "goal": 2, "grow": 0},
	"collect": {"text": "Collect your city's output %d times", "event": "collect", "goal": 3, "grow": 0},
	"power": {"text": "Cast a divine power %d times", "one": "Cast a divine power", "event": "power", "goal": 1, "grow": 0, "stage": 1},
	"research": {"text": "Start %d research", "one": "Start a research", "event": "research", "goal": 1, "grow": 0, "needs": "academy"},
	"heal": {"text": "Heal %d wounded troops", "event": "heal", "goal": 5, "grow": 5, "needs": "hospital"},
	"capture": {"text": "Take %d Passes or shrines", "one": "Take a Pass or shrine", "event": "capture", "goal": 1, "grow": 0, "stage": 2},
	"champion": {"text": "Win %d battles led by your champion", "event": "champion_win", "goal": 2, "grow": 1},
}
const PER_DAY := 5


## The day's five Rites for a realm at `stage` (0-4) with `built` = Game.buildings.
static func roll(day: int, stage: int, built: Dictionary) -> Array:
	var ids: Array = []
	for id in POOL:
		var d: Dictionary = POOL[id]
		if int(d.get("stage", 0)) > stage:
			continue
		if d.has("needs") and int(built.get(d["needs"], 0)) <= 0:
			continue
		ids.append(id)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("rites%d" % day)
	# a fixed shuffle for the day; hunting is always one of them (the heart of the loop)
	for i in range(ids.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = ids[i]
		ids[i] = ids[j]
		ids[j] = t
	ids.erase("hunt")
	ids.push_front("hunt")
	var out: Array = []
	for id in ids.slice(0, PER_DAY):
		out.append({"id": id, "n": 0, "goal": goal(id, stage), "claimed": false})
	return out


static func goal(id: String, stage: int) -> int:
	return int(float(POOL[id]["goal"]) + float(POOL[id]["grow"]) * stage)


static func text(r: Dictionary) -> String:
	var d: Dictionary = POOL[r["id"]]
	if int(r["goal"]) == 1 and d.has("one"):
		return Lang.t(d["one"])
	return Lang.f(d["text"], int(r["goal"]))


## What one Rite pays at `stage`: Faith grows with the god, resources with the city.
static func reward(stage: int, sanctum: int) -> Dictionary:
	var k := 1.0 + 0.35 * maxf(0.0, sanctum - 1)
	return {"faith": 30 * (stage + 1), "grain": int(400 * k), "timber": int(400 * k), "stone": int(150 * k),
			"ichor": 5, "m5": 1}


## The Rite of the Day: all five done.
static func bonus(stage: int, sanctum: int) -> Dictionary:
	var r := reward(stage, sanctum)
	for k in ["faith", "grain", "timber", "stone"]:
		r[k] = int(r[k]) * 3
	r["ore"] = 100 * (stage + 1)
	r["ichor"] = 25
	r["m5"] = 0
	r["h1"] = 1
	return r
