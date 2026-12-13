extends Node
## Autoload "Game": everything that outlives a scene. Resources, the army at home, training, marches on the world
## map (they keep walking while a battle is open), camps and fields, and the hand-off to and from battles.
## Pure data + timers: the world map only draws it. Resources follow the design document: Grain, Timber, Stone,
## Ore and Faith (Faith comes from shrines and Hollow hunts, never from gathering).

signal changed                       # resources / army / training changed (HUD refresh)
signal march_arrived(march: Dictionary)
signal march_home(march: Dictionary)
signal battle_ready(march: Dictionary)
signal stage_up(stage: int)

const RES := ["grain", "timber", "stone", "ore", "faith"]
const RES_COL := {"grain": Color(0.95, 0.78, 0.25), "timber": Color(0.55, 0.38, 0.2),
		"stone": Color(0.7, 0.7, 0.72), "ore": Color(0.5, 0.55, 0.62), "faith": Color(1.0, 0.86, 0.45)}
## Every troop type, in panel order (UnitDefs: 4 classes x 5 tiers, the Ember Sapling, the 5 domain elites).
const TROOPS := UnitDefs.TROOP_ORDER
var TROOP_NAME := {}
## Training cost and time (s) per unit (from the GDD class costs x tier multipliers, see UnitDefs.cost).
var COST := {}
## Load each unit carries home from a node.
var CARRY := {"Flameborn": 0}
const LAIR_RESPAWN := 150.0     # s
const NODE_RESPAWN := 120.0
const SHRINE_FAITH := 6         # Faith every FAITH_TICK seconds for each shrine you hold
const FAITH_TICK := 10.0


## The Hollow defending a lair, Pass, shrine or the Behemoth's lair (GDD Content): Husks at Lv 1-2, Stonegrubs
## join at 3, Hollow Knights and Rotwings from 5, Dreamweavers from 9. Passes add a Pass Guardian, shrines a
## Tidelord, the Behemoth lair is today's Behemoth with its Husk swarm. At most 10 of a kind appear.
static func garrison(level: int, kind: String = "lair") -> Dictionary:
	var g := {"Husk": mini(10, 2 + level)}
	if level >= 3:
		g["Stonegrub"] = mini(6, (level - 1) / 2)
	if level >= 5:
		g["HollowKnight"] = mini(6, (level - 3) / 2)
		g["Rotwing"] = mini(8, (level - 2) / 2)
	if level >= 9:
		g["Dreamweaver"] = mini(6, (level - 7) / 2)
		g["Husk"] = mini(10, level - 3)
	if kind in ["pass", "shrine"]:  # fewer Hollow around a boss
		for t in g:
			g[t] = (int(g[t]) + 1) / 2
	match kind:
		"pass":
			g["PassGuardian"] = 1
		"shrine":
			g["Tidelord"] = 1
		"behemoth":
			g = {UnitDefs.behemoth_today(): 1, "Husk": 10, "Rotwing": 4, "HollowKnight": 3}
	return g


## Loot from a lair of this level. Stonegrubs carry the stone they burrow through.
static func loot(level: int, kind: String = "lair") -> Dictionary:
	var l := {"grain": 200 + 120 * level, "timber": 150 + 100 * level, "stone": 50 * level,
			"ore": 20 * maxi(0, level - 3), "faith": 15 + 10 * level}
	if level >= 3:
		l["stone"] += 40 * mini(6, (level - 1) / 2)
	if kind == "behemoth":
		for r in l:
			l[r] *= 3
		l["faith"] += 200
	return l


const MARCH_SPEED := 6.0        # m/s on the world map (time is compressed)
const HERO_RECOVERY := 60.0
const MAX_MARCHES := 3

var resources := {"grain": 1500, "timber": 1500, "stone": 600, "ore": 0, "faith": 100}
var army := {}
## Lifetime Faith earned: sets the Godseed stage (Seed .. Ascendant), which unlocks troop tiers.
var faith_total := 0
## The player's god: domain (ember, tide, verdant, umbra, aurum) and its Awakened body (marches as the hero).
var domain := "ember"
var god_body := "Flameborn"
## The champion who leads attack marches with the god ("" = none).
var champion := "Kael"
var champion_home := true
var hero_home := true
var hero_recover := 0.0
var training: Array = []         # [{type, left}], first one is in progress
var marches: Array = []          # see send_march()
var sites := {}                  # id -> {alive, respawn, amount, held} for lairs, nodes, Passes and shrines
var _faith_t := 0.0
var pending_battle := {}         # set while a camp battle is open
## Sites won in a battle that the world map celebrates when it opens again: [[site id, kind], ...].
var pending_fx: Array = []
var _next_id := 1
## Season day (the GDD season is 60 days): one real day of play or time away.
var day := 1
var _day_t := 0.0
const DAY_LENGTH := 86400.0

# ------------------------------------------------------------------------------------------------- saving
## The game is saved to SAVE_PATH every AUTOSAVE_EVERY s while `playing` (set by the title screen), and whenever
## the app goes to the background or closes. Time away keeps counting when the save is loaded (up to MAX_AWAY):
## training finishes, marches walk, lairs come back, shrines pay Faith.
const SAVE_PATH := "user://save.dat"
const SAVE_VERSION := 1
const AUTOSAVE_EVERY := 20.0
const MAX_AWAY := 8 * 3600.0
var playing := false
var new_realm := false            # the world map shows the welcome panel once
var away_report := {}             # {secs, resources: gained, troops: trained, faith} after load_game()
var _autosave_t := 0.0
const SAVED := ["resources", "army", "faith_total", "domain", "god_body", "champion", "champion_home", "hero_home",
		"hero_recover", "training", "marches", "sites", "_faith_t", "_next_id", "day", "_day_t"]


func _init() -> void:
	for t in TROOPS:
		TROOP_NAME[t] = UnitDefs.TROOPS[t]["name"]
		COST[t] = UnitDefs.cost(t)
		CARRY[t] = UnitDefs.carry(t)
	_reset()


## A fresh realm: the starting resources and army, nothing captured, no marches.
func _reset() -> void:
	resources = {"grain": 1500, "timber": 1500, "stone": 600, "ore": 0, "faith": 100}
	army = {}
	for t in TROOPS:
		army[t] = 0
	army["Militia"] = 6
	army["Slinger"] = 4
	army["Outrider"] = 1
	army["Ram"] = 1
	army["EmberSapling"] = 1
	faith_total = 0
	domain = "ember"
	god_body = "Flameborn"
	champion = "Kael"
	champion_home = true
	hero_home = true
	hero_recover = 0.0
	training = []
	marches = []
	sites = {}
	_faith_t = 0.0
	pending_battle = {}
	pending_fx = []
	_next_id = 1
	day = 1
	_day_t = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameSettings.load_and_apply(get_tree())


func _process(delta: float) -> void:
	if playing:
		_day_t += delta
		if _day_t >= DAY_LENGTH:
			_day_t -= DAY_LENGTH
			day += 1
		_autosave_t += delta
		if _autosave_t >= AUTOSAVE_EVERY:
			_autosave_t = 0.0
			save_game()
	_tick_training(delta)
	_tick_marches(delta)
	_tick_sites(delta)
	_tick_faith(delta)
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
	var before := stage()
	for r in RES:
		resources[r] += int(loot.get(r, 0))
	faith_total += maxi(0, int(loot.get("faith", 0)))
	changed.emit()
	if stage() > before:
		stage_up.emit(stage())


# ------------------------------------------------------------------------------------------------- god, stage

## Godseed stage 0..4 (Seed, Sapling, Awakened, Exalted, Ascendant) from the lifetime Faith.
func stage() -> int:
	return UnitDefs.stage_of(faith_total)


func stage_name() -> String:
	return UnitDefs.STAGES[stage()]


## Troop tiers open with the stage (T1 at Seed .. T5 at Ascendant); an elite needs Ascendant and its own domain.
func unlocked(t: String) -> bool:
	var d: Dictionary = UnitDefs.TROOPS[t]
	if d.has("elite"):
		return d["elite"] == domain and stage() >= 4
	if d.get("special", false):
		return domain == "ember"
	return int(d["tier"]) <= stage() + 1


func set_domain(dm: String) -> void:
	domain = dm
	god_body = UnitDefs.DOMAINS[dm]["bodies"][0]
	changed.emit()


func set_god_body(b: String) -> void:
	god_body = b
	changed.emit()


func god_name() -> String:
	return UnitDefs.GODS[god_body]["name"]


# ------------------------------------------------------------------------------------------------- training

func train(type: String, n: int = 1) -> int:
	if not unlocked(type):
		return 0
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
		sites[id] = {"alive": true, "respawn": 0.0, "amount": 0, "held": false}
	return sites[id]


func held(id: String) -> bool:
	return sites.has(id) and sites[id]["held"]


func shrines_held() -> int:
	var n := 0
	for id in sites:
		if String(id).begins_with("shrine") and sites[id]["held"]:
			n += 1
	return n


func _tick_faith(delta: float) -> void:
	_faith_t += delta
	if _faith_t < FAITH_TICK:
		return
	_faith_t = 0.0
	var n := shrines_held()
	if n > 0:
		add({"faith": n * SHRINE_FAITH})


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
	var champ := ""
	if kind == "attack" and champion != "" and champion_home:
		champ = champion
		champion_home = false
	var length := 0.0
	for i in path.size() - 1:
		length += path[i].distance_to(path[i + 1])
	var m := {
		"id": _next_id, "kind": kind, "target": target, "units": units.duplicate(), "hero": with_hero,
		"path": path, "length": length, "dist": 0.0, "phase": "out", "work": 0.0, "work_total": 0.0,
		"loot": {}, "info": info.duplicate(), "champion": champ,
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
		var res: String = m["info"].get("res", "grain")
		m["loot"] = {res: take}
		s["amount"] -= take
		m["work_total"] = 8.0 + take / 60.0
		m["work"] = m["work_total"]
		m["phase"] = "work"
		if s["amount"] <= 0:
			s["alive"] = false
			s["respawn"] = NODE_RESPAWN
	else:
		m["phase"] = "battle"
		battle_ready.emit(m)
	march_arrived.emit(m)


func _home(m: Dictionary) -> void:
	for t in m["units"]:
		army[t] += int(m["units"][t])
	if m.get("champion", "") != "":
		champion_home = true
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
		"site_kind": m["info"].get("site_kind", "lair"), "name": m["info"].get("name", ""),
		"tier": m["info"].get("tier", 1),
		"player": m["units"].duplicate(), "hero": m["hero"],
		"enemy": garrison(level, m["info"].get("site_kind", "lair")),
		"champion": m.get("champion", ""),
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
			match pending_battle.get("site_kind", "lair"):
				"pass", "shrine":
					s["held"] = true  # held for your alliance: a Pass lets marches through, a shrine pays Faith
					pending_fx.append([m["target"], pending_battle.get("site_kind", "pass")])
					m["loot"] = {"faith": 20 + 5 * int(pending_battle["level"])}
				_:
					s["alive"] = false
					s["respawn"] = LAIR_RESPAWN * (3.0 if pending_battle.get("site_kind") == "behemoth" else 1.0)
					m["loot"] = loot(pending_battle["level"], pending_battle.get("site_kind", "lair"))
		m["phase"] = "back"
	pending_battle = {}
	changed.emit()


# ------------------------------------------------------------------------------------------------- saving

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


## Short line about the save for the title screen ("Day 3 · Sprout · 41 troops").
func save_summary() -> String:
	var d := _read_save()
	if d.is_empty():
		return ""
	var n := 0
	for t in d.get("army", {}):
		n += int(d["army"][t])
	var st := 0
	for k in UnitDefs.STAGE_FAITH.size():
		if int(d.get("faith_total", 0)) >= UnitDefs.STAGE_FAITH[k]:
			st = k
	return "Day %d  \u00b7  %s  \u00b7  %d troops at home" % [int(d.get("day", 1)), UnitDefs.STAGES[st], n]


func save_game() -> void:
	var d := {"version": SAVE_VERSION, "time": Time.get_unix_time_from_system()}
	for k in SAVED:
		d[k] = get(k)
	var f := FileAccess.open(SAVE_PATH + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("save failed: %s" % FileAccess.get_open_error())
		return
	f.store_string(var_to_str(d))
	f.close()
	DirAccess.rename_absolute(SAVE_PATH + ".tmp", SAVE_PATH)


func _read_save() -> Dictionary:
	if not has_save():
		return {}
	var v: Variant = str_to_var(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(v) != TYPE_DICTIONARY or int(v.get("version", 0)) != SAVE_VERSION:
		return {}
	return v


## Loads the save and plays the time since it was written. Returns false when there is no usable save.
func load_game() -> bool:
	var d := _read_save()
	if d.is_empty():
		return false
	_reset()
	for k in SAVED:
		if d.has(k):
			set(k, d[k])
	for t in TROOPS:  # troops added since the save was written
		if not army.has(t):
			army[t] = 0
	pending_battle = {}
	var away := clampf(Time.get_unix_time_from_system() - float(d.get("time", 0.0)), 0.0, MAX_AWAY)
	_play_away(away)
	playing = true
	new_realm = false
	return true


func new_game() -> void:
	_reset()
	playing = true
	new_realm = true
	away_report = {}
	save_game()


## Advances everything by `secs` of time away, in 1 s steps (cheap: a few timers per step).
func _play_away(secs: float) -> void:
	away_report = {}
	if secs < 60.0:
		return
	var res0 := resources.duplicate()
	var army0 := army.duplicate()
	var faith0 := faith_total
	for i in int(secs):
		_process(1.0)
	_day_t += secs
	day += int(_day_t / DAY_LENGTH)
	_day_t = fmod(_day_t, DAY_LENGTH)
	var gained := {}
	for r in RES:
		var g := int(resources[r]) - int(res0.get(r, 0))
		if g > 0:
			gained[r] = g
	var trained := {}
	for t in army:
		var g := int(army[t]) - int(army0.get(t, 0))
		if g > 0:
			trained[t] = g
	away_report = {"secs": secs, "resources": gained, "troops": trained, "faith": faith_total - faith0}


func _notification(what: int) -> void:
	if not playing:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST \
			or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		save_game()
