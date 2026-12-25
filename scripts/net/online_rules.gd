class_name OnlineRules
extends RefCounted
## The game's own rules read against the online state (`me`, the sections of PROTOCOL.md 5): what a level costs, how long it takes here,
## what is open, how much waits. For showing only: the server decides, and what it answers is what counts. The formulas are those of
## server/sim/city.go and march.go; tests/probes/online_probe.gd compares the times it says with the ones the server gives.
## Takes no game state and no connection: `me` and the world's time are handed in, so probes can use it with made-up ones.

const RES := ["grain", "timber", "stone", "ore", "faith"]
const PRIZE := ["ichor", "sigils", "relics"]
const TIMER_CAPS := [[1800.0, 60.0], [86400.0, 1800.0]]      # no timer over a minute in the first half hour, none over 30 on the first day
const SPOT := 1000.0           # ms a tile of open ground for a march at speed 1
const SCOUT := 2.5
const SCOUT_COST := 50
const TRAIN_MAX := 500
const TRAIN_QUEUE := 10
const GATHER_BASE := 8.0
const GATHER_RATE := 60.0
const STAGE_GAP := 2
const TELEPORT_DAYS := 5
const ALLIANCE_COST := {"grain": 500, "timber": 500}
const RANKS := ["Initiate", "Acolyte", "Templar", "Hierophant", "High Keeper"]


# ------------------------------------------------------------------------------------------------------ reading `me`

static func part(me: Dictionary, k: String) -> Dictionary:
	var v: Variant = me.get(k)
	return v if v is Dictionary else {}


static func rows(me: Dictionary, k: String) -> Array:
	var v: Variant = me.get(k)
	return v if v is Array else []


static func domain(me: Dictionary) -> String:
	var d := String(part(me, "who").get("domain", "ember"))
	return d if UnitDefs.DOMAINS.has(d) else "ember"


static func domain_of(i: int) -> String:
	return UnitDefs.DOMAIN_ORDER[clampi(i, 0, UnitDefs.DOMAIN_ORDER.size() - 1)]


static func stage(me: Dictionary) -> int:
	return clampi(int(part(me, "god").get("stage", 0)), 0, 4)


static func level(me: Dictionary, id: String) -> int:
	return int(part(me, "levels").get(id, 0))


static func tech(me: Dictionary, id: String) -> float:
	var r: Dictionary = Buildings.RESEARCH[id]
	if r.has("domain") and r["domain"] != domain(me):
		return 0.0
	return float(part(me, "tech").get(id, 0)) * float(r["per"])


## Goods at hand now; Grain goes down by what the troops eat.
static func have(me: Dictionary, r: String, now: int) -> int:
	var s := part(me, "stock")
	var n := float(part(s, "have").get(r, 0))
	if r == "grain":
		n = maxf(0.0, n - float(s.get("upkeep", 0)) * maxf(0.0, now - float(s.get("at", now))) / 3600000.0)
	return int(n)


static func can_pay(me: Dictionary, cost: Dictionary, now: int) -> bool:
	for r in cost:
		if r != "time" and have(me, r, now) < int(cost[r]):
			return false
	return true


## [what waits in a producing building, what it holds]; [0, 0] for the others.
static func waiting(me: Dictionary, id: String, now: int) -> Array:
	var p: Variant = part(me, "prod").get(id)
	if not p is Array or p.size() < 4:
		return [0.0, 0.0]
	return [minf(float(p[3]), float(p[0]) + float(p[2]) * maxf(0.0, now - float(p[1])) / 60000.0), float(p[3])]


## Troops at home: what the server said, and those the training yards have let go since.
static func army(me: Dictionary, now: int) -> Dictionary:
	var a := {}
	for t in part(me, "army"):
		a[t] = int(me["army"][t])
	for b in rows(me, "train"):
		a[b["type"]] = int(a.get(b["type"], 0)) + trained(b, now)
	return a


## How many of a batch are out already.
static func trained(b: Dictionary, now: int) -> int:
	if now < float(b["next"]):
		return 0
	return mini(int(b["n"]), 1 + int((now - float(b["next"])) / maxf(1.0, float(b["unit"]))))


static func count(units: Dictionary) -> int:
	var n := 0
	for t in units:
		n += int(units[t])
	return n


# ------------------------------------------------------------------------------------------------------ building, research, training

static func build_speed(me: Dictionary) -> float:
	return 1.0 + tech(me, "masonry") + tech(me, "gildedlaw")


static func production(me: Dictionary) -> float:
	return 1.0 + tech(me, "husbandry") + tech(me, "deeproots")


static func train_speed(me: Dictionary, cls: String) -> float:
	return 1.0 + 0.04 * maxi(0, level(me, Buildings.CLASS_BUILDING[cls]) - 1)


## Seconds a timer of that length takes for a player of that age.
static func capped(me: Dictionary, secs: float, now: int) -> float:
	var age := (now - float(part(me, "who").get("born", 0))) / 1000.0
	for c in TIMER_CAPS:
		if age < c[0]:
			return minf(secs, c[1])
	return secs


static func build_secs(me: Dictionary, id: String, to: int, now: int) -> float:
	return capped(me, Buildings.build_time(id, to), now) / build_speed(me)


static func research_secs(me: Dictionary, to: int, now: int) -> float:
	return capped(me, Buildings.research_time(to), now) / build_speed(me)


static func train_secs(me: Dictionary, t: String, now: int) -> float:
	return capped(me, float(UnitDefs.cost(t)["time"]), now) / train_speed(me, UnitDefs.TROOPS[t]["cls"])


static func job(me: Dictionary, id: String) -> Dictionary:
	for j in rows(me, "build"):
		if j["id"] == id:
			return j
	return {}


## Why a building cannot be raised now: "" when it can.
static func build_block(me: Dictionary, id: String, now: int) -> String:
	var d: Dictionary = Buildings.DEFS[id]
	if d.has("domain") and d["domain"] != domain(me):
		return Lang.f("%s only", UnitDefs.DOMAINS[d["domain"]]["name"])
	var st := stage(me)
	if st < int(d["stage"]):
		return Lang.f("Opens at %s", UnitDefs.STAGES[int(d["stage"])])
	var to := level(me, id) + 1
	if to > Buildings.MAX_LEVEL:
		return "Highest level"
	if id == "sanctum" and to > int(part(me, "limits").get("sanctum", 5)):
		return Lang.f("Next stage first (%s)", UnitDefs.STAGES[mini(4, st + 1)])
	if id != "sanctum" and to > level(me, "sanctum"):
		return "Raise the Sanctum first"
	if not job(me, id).is_empty():
		return "Building"
	if rows(me, "build").size() >= int(part(me, "limits").get("builders", 1)):
		return "All builders busy"
	if not can_pay(me, Buildings.build_cost(id, to), now):
		return "Not enough resources"
	return ""


static func research_block(me: Dictionary, id: String, now: int) -> String:
	var d: Dictionary = Buildings.RESEARCH[id]
	if d.has("domain") and d["domain"] != domain(me):
		return Lang.f("%s only", UnitDefs.DOMAINS[d["domain"]]["name"])
	var ac := level(me, "academy")
	if ac <= 0:
		return "Build the Academy"
	var to := int(part(me, "tech").get(id, 0)) + 1
	if to > 5:
		return "Highest level"
	if to > mini(stage(me) + 1, (ac + 1) / 2):
		return Lang.f("Needs Academy %d and %s", [to * 2 - 1, UnitDefs.STAGES[mini(4, to - 1)]])
	if me.get("study") is Dictionary:
		return "Researching"
	if not can_pay(me, Buildings.research_cost(to), now):
		return "Not enough resources"
	return ""


static func unlocked(me: Dictionary, t: String) -> bool:
	var d: Dictionary = UnitDefs.TROOPS[t]
	if d.has("elite"):
		return d["elite"] == domain(me) and stage(me) >= 4
	if d.get("special", false):
		return domain(me) == "ember"
	return int(d["tier"]) <= stage(me) + 1 and level(me, Buildings.CLASS_BUILDING[d["cls"]]) > 0


## Why a troop is closed, in a word or two for its card.
static func lock_text(me: Dictionary, t: String) -> String:
	var d: Dictionary = UnitDefs.TROOPS[t]
	var owner: String = d.get("elite", "ember" if d.get("special", false) else domain(me))
	if owner != domain(me):
		return Lang.f("%s only", UnitDefs.DOMAINS[owner]["name"])
	var st := 4 if d.has("elite") else int(d["tier"]) - 1
	if st > stage(me):
		return Lang.f("%s stage", UnitDefs.STAGES[st])
	return Lang.f("Build the %s", Buildings.DEFS[Buildings.CLASS_BUILDING[d["cls"]]]["name"])


## The most of a troop the stocks pay for, in one batch.
static func affordable(me: Dictionary, t: String, now: int) -> int:
	var n := TRAIN_MAX
	var c := UnitDefs.cost(t)
	for r in RES:
		if int(c.get(r, 0)) > 0:
			n = mini(n, have(me, r, now) / int(c[r]))
	return n


# ------------------------------------------------------------------------------------------------------ marches

static func march_speed(me: Dictionary) -> float:
	return (1.0 + tech(me, "roads") + tech(me, "currents")) * (1.1 if level(me, "stormharbor") > 0 else 1.0)


## Seconds for a way (in tiles of open ground, OnlineLand.way). The slowest troop sets the pace.
static func walk_secs(me: Dictionary, kind: String, units: Dictionary, way: float) -> float:
	var k := march_speed(me)
	if kind == "scout":
		k *= SCOUT * (1.0 + 0.05 * level(me, "watchtower"))
	else:
		var slow := INF
		for t in units:
			if int(units[t]) > 0:
				slow = minf(slow, float(UnitDefs.troop_stats(t)["speed"]))
		k *= slow if slow < INF else 1.0
	return way * SPOT / 1000.0 / k


static func carry(units: Dictionary) -> int:
	var n := 0
	for t in units:
		n += int(units[t]) * UnitDefs.carry(t)
	return n


static func gather_bonus(me: Dictionary, age: String) -> float:
	return float(Season.AGES.get(age, {}).get("gather", 1.0)) * (1.0 + tech(me, "harvest"))


## Free march slots.
static func slots(me: Dictionary) -> int:
	return maxi(0, int(part(me, "limits").get("slots", 0)) - rows(me, "marches").size())


static func god_free(me: Dictionary, now: int) -> bool:
	var g := part(me, "god")
	return stage(me) >= 2 and int(g.get("out", 0)) == 0 and float(g.get("rest", 0)) <= now


static func strength(units: Dictionary, lv := 9) -> float:
	var s := 0.0
	for t in units:
		s += int(units[t]) * UnitDefs.weight(t) * (UnitDefs.level_worth(lv) if UnitDefs.HOLLOW.has(t) else 1.0)
	return s


## A march's strength as the server weighs it on the attack (sim/battle.go), against a lair's.
static func march_strength(me: Dictionary, units: Dictionary, god: bool, age: String) -> float:
	var att := 1.0 + tech(me, "drill") + tech(me, "emberforged")
	var def := float(Season.AGES.get(age, {}).get("defence", 1.0)) * (1.0 - tech(me, "plate") - tech(me, "shroud"))
	return strength(units) * (1.15 if god else 1.0) * sqrt(att / def)


## 0 hopeless, 1 risky, 2 good, 3 safe.
static func odds(ours: float, theirs: float) -> int:
	var k := ours / maxf(0.1, theirs)
	return 0 if k < 0.7 else (1 if k < 1.0 else (2 if k < 1.6 else 3))


## Lairs grow in the week of the Hollow Tide.
static func lair_level(lv: int, phase: String) -> int:
	return mini(16, lv + (2 if phase == "tide" else 0))


## Is the newcomer's shield still up?
static func shielded(me: Dictionary, now: int) -> bool:
	return float(part(me, "who").get("shield", 0)) > now


static func may_move(me: Dictionary, now: int) -> bool:
	return stage(me) == 0 or now - float(part(me, "who").get("born", 0)) < TELEPORT_DAYS * 86400000.0


## The fields a player's own first march would like: nearest first. For "nothing to do" moments and probes.
static func nearest(land: OnlineLand, from: Vector2i, kind: String, n := 5) -> Array:
	var out := []
	for i in land.sites.size():
		var s: Array = land.sites[i]
		if String(land.kinds[int(s[0])]) == kind:
			out.append([OnlineLand.dist(from, Vector2i(int(s[3]), int(s[4]))), i])
	out.sort()
	return out.slice(0, n).map(func(x): return x[1])
