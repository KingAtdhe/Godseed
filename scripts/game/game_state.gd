extends Node
## Autoload "Game": everything that outlives a scene. Resources, the army at home, training, marches on the world
## map (they keep walking while a battle is open), camps and fields, and the hand-off to and from battles.
## Pure data + timers: the world map only draws it.

signal changed                       # resources / army / training changed (HUD refresh)
signal march_arrived(march: Dictionary)
signal march_home(march: Dictionary)
signal battle_ready(march: Dictionary)

const RES := ["food", "wood", "stone", "ember"]
const RES_COL := {"food": Color(0.95, 0.78, 0.25), "wood": Color(0.55, 0.38, 0.2),
		"stone": Color(0.7, 0.7, 0.72), "ember": Color(1.0, 0.45, 0.1)}
const TROOPS := ["Militia", "Slinger", "Outrider", "Ram", "EmberSapling"]
const TROOP_NAME := {"Militia": "Militia", "Slinger": "Slinger", "Outrider": "Outrider", "Ram": "Ram",
		"EmberSapling": "Ember Sapling"}
## Training cost and time (s) per unit.
const COST := {
	"Militia": {"food": 60, "wood": 30, "time": 4.0},
	"Slinger": {"food": 50, "wood": 60, "time": 5.0},
	"Outrider": {"food": 140, "stone": 40, "ember": 10, "time": 8.0},
	"Ram": {"wood": 220, "stone": 120, "time": 12.0},
	"EmberSapling": {"food": 40, "ember": 70, "time": 9.0},
}
## Load each unit carries home from a field.
const CARRY := {"Militia": 120, "Slinger": 90, "Outrider": 180, "Ram": 320, "EmberSapling": 140, "Flameborn": 0}
## Camp garrisons and loot by level.
const CAMP_GARRISON := {
	1: {"Militia": 3, "Slinger": 1},
	2: {"Militia": 4, "Slinger": 2, "Outrider": 1},
	3: {"Militia": 5, "Slinger": 3, "Outrider": 2},
	4: {"Militia": 7, "Slinger": 4, "Outrider": 3},
}
const CAMP_LOOT := {
	1: {"food": 300, "wood": 200},
	2: {"food": 500, "wood": 400, "stone": 150},
	3: {"food": 700, "wood": 600, "stone": 300, "ember": 80},
	4: {"food": 1000, "wood": 900, "stone": 500, "ember": 200},
}
const MARCH_SPEED := 6.0        # m/s on the world map (time is compressed)
const CAMP_RESPAWN := 150.0     # s
const FIELD_RESPAWN := 120.0
const HERO_RECOVERY := 60.0
const MAX_MARCHES := 3

var resources := {"food": 1500, "wood": 1500, "stone": 600, "ember": 150}
var army := {"Militia": 6, "Slinger": 4, "Outrider": 1, "Ram": 1, "EmberSapling": 1}
var hero_home := true
var hero_recover := 0.0
var training: Array = []         # [{type, left}], first one is in progress
var marches: Array = []          # see send_march()
var sites := {}                  # id -> {alive, respawn, amount} for camps and fields
var pending_battle := {}         # set while a camp battle is open
var _next_id := 1


func _process(delta: float) -> void:
	_tick_training(delta)
	_tick_marches(delta)
	_tick_sites(delta)
	if not hero_home and hero_recover > 0.0:
		hero_recover -= delta
		if hero_recover <= 0.0:
			hero_home = true
			changed.emit()


# ------------------------------------------------------------------------------------------------- resources

func can_afford(cost: Dictionary, n: int = 1) -> bool:
	for r in RES:
		if resources[r] < int(cost.get(r, 0)) * n:
			return false
	return true


func spend(cost: Dictionary, n: int = 1) -> bool:
	if not can_afford(cost, n):
		return false
	for r in RES:
		resources[r] -= int(cost.get(r, 0)) * n
	changed.emit()
	return true


func add(loot: Dictionary) -> void:
	for r in RES:
		resources[r] += int(loot.get(r, 0))
	changed.emit()


# ------------------------------------------------------------------------------------------------- training

func train(type: String, n: int = 1) -> int:
	var done := 0
	for i in n:
		if not spend(COST[type]):
			break
		training.append({"type": type, "left": float(COST[type]["time"])})
		done += 1
	changed.emit()
	return done


func _tick_training(delta: float) -> void:
	if training.is_empty():
		return
	training[0]["left"] -= delta
	if training[0]["left"] <= 0.0:
		var t: String = training.pop_front()["type"]
		army[t] += 1
		changed.emit()


func army_size() -> int:
	var n := 0
	for t in TROOPS:
		n += army[t]
	return n


# ------------------------------------------------------------------------------------------------- sites

func site_state(id: String) -> Dictionary:
	if not sites.has(id):
		sites[id] = {"alive": true, "respawn": 0.0, "amount": 0}
	return sites[id]


## Fills a field to its size when it is new or has just respawned.
func init_site(id: String, amount: int) -> void:
	var s := site_state(id)
	if s["alive"] and int(s["amount"]) <= 0:
		s["amount"] = amount


func _tick_sites(delta: float) -> void:
	for id in sites:
		var s: Dictionary = sites[id]
		if not s["alive"]:
			s["respawn"] -= delta
			if s["respawn"] <= 0.0:
				s["alive"] = true
				s["amount"] = 0  # the world map refills fields to their size
				changed.emit()


# ------------------------------------------------------------------------------------------------- marches

## Sends troops (and optionally the hero) from home along `path` (world XZ points, home first).
## kind: "gather" (target field) or "attack" (target camp).
func send_march(kind: String, target: String, units: Dictionary, with_hero: bool, path: PackedVector2Array,
		info: Dictionary = {}) -> Dictionary:
	if marches.size() >= MAX_MARCHES or path.size() < 2:
		return {}
	var total := 0
	for t in units:
		total += int(units[t])
		if army.get(t, 0) < int(units[t]):
			return {}
	if total == 0 and not with_hero:
		return {}
	if with_hero and not hero_home:
		return {}
	for t in units:
		army[t] -= int(units[t])
	if with_hero:
		hero_home = false
	var length := 0.0
	for i in path.size() - 1:
		length += path[i].distance_to(path[i + 1])
	var m := {
		"id": _next_id, "kind": kind, "target": target, "units": units.duplicate(), "hero": with_hero,
		"path": path, "length": length, "dist": 0.0, "phase": "out", "work": 0.0, "work_total": 0.0,
		"loot": {}, "info": info.duplicate(),
	}
	_next_id += 1
	marches.append(m)
	changed.emit()
	return m


## Calls a march home early (from wherever it is).
func recall(m: Dictionary) -> void:
	if m["phase"] in ["out", "work"]:
		m["phase"] = "back"
		changed.emit()


## World position of a march on its path.
func march_pos(m: Dictionary) -> Vector2:
	var d: float = clampf(m["dist"], 0.0, m["length"])
	var p: PackedVector2Array = m["path"]
	for i in p.size() - 1:
		var seg := p[i].distance_to(p[i + 1])
		if d <= seg or i == p.size() - 2:
			return p[i].lerp(p[i + 1], 0.0 if seg < 0.001 else clampf(d / seg, 0.0, 1.0))
		d -= seg
	return p[p.size() - 1]


## Direction of travel (for facing the squad).
func march_dir(m: Dictionary) -> Vector2:
	var a := march_pos(m)
	var step := 1.0 if m["phase"] == "out" else -1.0
	var saved: float = m["dist"]
	m["dist"] = saved + step
	var b := march_pos(m)
	m["dist"] = saved
	return (b - a).normalized() if a.distance_to(b) > 0.001 else Vector2(0, -1)


func march_units(m: Dictionary) -> int:
	var n := 0
	for t in m["units"]:
		n += int(m["units"][t])
	return n + (1 if m["hero"] else 0)


func _tick_marches(delta: float) -> void:
	for m in marches.duplicate():
		match m["phase"]:
			"out":
				m["dist"] += MARCH_SPEED * delta
				if m["dist"] >= m["length"]:
					m["dist"] = m["length"]
					_arrive(m)
			"work":
				m["work"] -= delta
				if m["work"] <= 0.0:
					m["phase"] = "back"
			"back":
				m["dist"] -= MARCH_SPEED * delta
				if m["dist"] <= 0.0:
					_home(m)


func _arrive(m: Dictionary) -> void:
	var s := site_state(m["target"])
	if not s["alive"]:
		m["phase"] = "back"  # somebody else got there first / it respawns later
		march_arrived.emit(m)
		return
	if m["kind"] == "gather":
		var cap := 0
		for t in m["units"]:
			cap += CARRY.get(t, 0) * int(m["units"][t])
		var take: int = mini(cap, int(s["amount"]))
		var res: String = m["info"].get("res", "food")
		m["loot"] = {res: take}
		s["amount"] -= take
		m["work_total"] = 8.0 + take / 60.0
		m["work"] = m["work_total"]
		m["phase"] = "work"
		if s["amount"] <= 0:
			s["alive"] = false
			s["respawn"] = FIELD_RESPAWN
	else:
		m["phase"] = "battle"
		battle_ready.emit(m)
	march_arrived.emit(m)


func _home(m: Dictionary) -> void:
	for t in m["units"]:
		army[t] += int(m["units"][t])
	if m["hero"]:
		if m.get("hero_down", false):
			hero_recover = HERO_RECOVERY
		else:
			hero_home = true
	add(m["loot"])
	marches.erase(m)
	march_home.emit(m)
	changed.emit()


func march_by_id(id: int) -> Dictionary:
	for m in marches:
		if m["id"] == id:
			return m
	return {}


# ------------------------------------------------------------------------------------------------- battles

## Opens the battle for a march that reached its camp.
func start_battle(m: Dictionary) -> void:
	var level: int = m["info"].get("level", 1)
	pending_battle = {
		"march_id": m["id"], "camp": m["target"], "level": level, "biome": m["info"].get("biome", "grass"),
		"player": m["units"].duplicate(), "hero": m["hero"], "enemy": CAMP_GARRISON[level].duplicate(),
	}


## Called by the battle when it ends. survivors: troops of ours still alive by type.
func finish_battle(victory: bool, survivors: Dictionary, hero_alive: bool) -> void:
	var m := march_by_id(pending_battle.get("march_id", -1))
	if not m.is_empty():
		var kept := {}
		for t in m["units"]:
			kept[t] = mini(int(m["units"][t]), int(survivors.get(t, 0)))
		m["units"] = kept
		if m["hero"] and not hero_alive:
			m["hero_down"] = true
		if victory:
			var s := site_state(m["target"])
			s["alive"] = false
			s["respawn"] = CAMP_RESPAWN
			m["loot"] = CAMP_LOOT[pending_battle["level"]].duplicate()
		m["phase"] = "back"
	pending_battle = {}
	changed.emit()
