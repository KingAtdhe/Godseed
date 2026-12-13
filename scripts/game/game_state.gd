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
## Divine powers and Aspects (see Divine). clock = game seconds since the realm began (time away included).
var clock := 0.0
var aspects := {}                 # stage (1, 3, 4) -> 0 (Aspect A) or 1 (B); stage 2 is the god's body
var power_ready := {}             # power id -> clock when it can be cast again
var effects: Array = []           # [{id, until, site, pos, r}] active power effects
var last_battle := {}             # {lost: {type: n}, at: clock} for Grave Call
var veil_marches := 0             # marches Veilstep still lets through closed Passes

## The city (see Buildings): levels, the build queue (one builder, a second for the first 7 days), research,
## output waiting in production buildings, wounded troops in the Hospital.
var buildings := {}
var build_queue: Array = []       # [{id, to, left, total}]
var research := {}
var research_job := {}            # {id, to, left, total}
var stored := {}                  # building id -> output waiting to be collected
var wounded := {}
var _heal_t := 0.0
signal built(id: String)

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
		"hero_recover", "training", "marches", "sites", "_faith_t", "_next_id", "day", "_day_t", "clock", "aspects",
		"power_ready", "effects", "last_battle", "veil_marches", "buildings", "build_queue", "research", "research_job",
		"stored", "wounded", "_heal_t"]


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
	clock = 0.0
	aspects = {}
	power_ready = {}
	effects = []
	last_battle = {}
	veil_marches = 0
	buildings = Buildings.START.duplicate()
	build_queue = []
	research = {}
	research_job = {}
	stored = {}
	wounded = {}
	_heal_t = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameSettings.load_and_apply(get_tree())


func _process(delta: float) -> void:
	clock += delta
	if not effects.is_empty() and int(clock) != int(clock - delta):
		var n := effects.size()
		effects = effects.filter(func(e): return float(e["until"]) > clock)
		if effects.size() != n:
			changed.emit()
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
	_tick_city(delta)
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
	loot = loot.duplicate()
	if int(loot.get("faith", 0)) > 0:
		loot["faith"] = int(round(int(loot["faith"]) * bonus("faith")))
	for r in RES:
		resources[r] += int(loot.get(r, 0))
	faith_total += maxi(0, int(loot.get("faith", 0)))
	changed.emit()
	if stage() > before:
		stage_up.emit(stage())


# ------------------------------------------------------------------------------------------------- god, stage

## Godseed stage 0..4 (Seed, Sapling, Awakened, Exalted, Ascendant) from the lifetime Faith.
func stage() -> int:
	var s := UnitDefs.stage_of(faith_total)
	while s > 0 and level("sanctum") < 5 * s:  # each stage needs the Sanctum at the previous stage's top level
		s -= 1
	return s


func stage_name() -> String:
	return UnitDefs.STAGES[stage()]


## Troop tiers open with the stage (T1 at Seed .. T5 at Ascendant); an elite needs Ascendant and its own domain.
func unlocked(t: String) -> bool:
	var d: Dictionary = UnitDefs.TROOPS[t]
	if d.has("elite"):
		return d["elite"] == domain and stage() >= 4
	if d.get("special", false):
		return domain == "ember"
	return int(d["tier"]) <= stage() + 1 and level(Buildings.CLASS_BUILDING[d["cls"]]) > 0


func set_domain(dm: String) -> void:
	if dm != domain:
		aspects = {}
		power_ready = {}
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
		if not spend(cost_of(type)):
			break
		training.append({"type": type, "left": float(COST[type]["time"])})
		done += 1
	changed.emit()
	return done


func _tick_training(delta: float) -> void:
	if training.is_empty():
		return
	training[0]["left"] -= delta * bonus("train_speed") * class_speed(training[0]["type"])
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
				m["dist"] += MARCH_SPEED * delta * march_speed(m)
				if m["dist"] >= m["length"]:
					m["dist"] = m["length"]
					_arrive(m)
			"work":
				m["work"] -= delta
				if m["work"] <= 0.0:
					m["phase"] = "back"
			"back":
				m["dist"] -= MARCH_SPEED * delta * march_speed(m)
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
		cap = int(cap * bonus("gather") * (2.0 if has_effect("overgrowth", m["target"]) else 1.0))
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
		"foe_mods": site_mod(m["target"]), "army_mods": army_mods(),
	}
	# Judgment knocks out part of the garrison (never the boss)
	var ko: float = pending_battle["foe_mods"].get("knockout", 0.0)
	if ko > 0.0:
		var e: Dictionary = pending_battle["enemy"]
		for t in e:
			if not UnitDefs.HOLLOW.get(t, {}).get("boss", false):
				e[t] = maxi(0, int(e[t]) - int(round(int(e[t]) * ko)))


## Called by the battle when it ends. survivors: troops of ours still alive by type.
func finish_battle(victory: bool, survivors: Dictionary, hero_alive: bool) -> void:
	var m := march_by_id(pending_battle.get("march_id", -1))
	if not m.is_empty():
		var kept := {}
		var lost := {}
		for t in m["units"]:
			kept[t] = mini(int(m["units"][t]), int(survivors.get(t, 0)))
			if int(m["units"][t]) > kept[t]:
				lost[t] = int(m["units"][t]) - kept[t]
		m["units"] = kept
		last_battle = {"lost": lost, "at": clock}
		# most losses are wounded while the Hospital has room; they heal back into the army
		var room := hospital_room()
		for t in lost:
			var w := mini(room, int(round(lost[t] * 0.7)))
			if w > 0:
				wounded[t] = int(wounded.get(t, 0)) + w
				room -= w
		# Gravekeeper (and Deathless under Eclipse): part of the fallen walk home with the march
		var back := (0.05 if has_aspect("gravekeeper") else 0.0) + \
				(0.2 if has_aspect("deathless") and has_effect("eclipse") else 0.0)
		if back > 0.0:
			for t in lost:
				m["units"][t] += int(round(lost[t] * back))
		if m["hero"] and not hero_alive:
			m["hero_down"] = true
		if victory:
			var s := site_state(m["target"])
			match pending_battle.get("site_kind", "lair"):
				"pass", "shrine":
					s["held"] = true  # held for your alliance: a Pass lets marches through, a shrine pays Faith
					pending_fx.append([m["target"], pending_battle.get("site_kind", "pass")])
					m["loot"] = {"faith": 20 + 5 * int(pending_battle["level"])}
					if has_aspect("ashcaller"):
						m["loot"]["faith"] = int(m["loot"]["faith"] * 1.25)
				_:
					s["alive"] = false
					s["respawn"] = LAIR_RESPAWN * (3.0 if pending_battle.get("site_kind") == "behemoth" else 1.0)
					m["loot"] = loot(pending_battle["level"], pending_battle.get("site_kind", "lair"))
					if has_aspect("ashcaller"):
						m["loot"]["faith"] = int(m["loot"]["faith"] * 1.25)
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
	var waiting := {}
	for id in stored:
		var n := ready_output(id)
		if n > 0:
			var r: String = Buildings.DEFS[id]["out"]
			waiting[r] = int(waiting.get(r, 0)) + n
	away_report = {"secs": secs, "resources": gained, "troops": trained, "faith": faith_total - faith0,
			"waiting": waiting}


func _notification(what: int) -> void:
	if not playing:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST \
			or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		save_game()


# ------------------------------------------------------------------------------------------- divine powers

func has_aspect(id: String) -> bool:
	for st in aspects:
		if Divine.ASPECTS[domain][int(st)][int(aspects[st])]["id"] == id:
			return true
	# the Awakened Aspect is the body
	var bodies: Array = UnitDefs.DOMAINS[domain]["bodies"]
	return stage() >= 2 and Divine.ASPECTS[domain][2][maxi(0, bodies.find(god_body))]["id"] == id


## Picks Aspect `pick` (0 or 1) for `st` (1, 3 or 4; the body is picked with set_god_body). Picks hold.
func pick_aspect(st: int, pick: int) -> bool:
	if stage() < st or aspects.has(st):
		return false
	aspects[st] = pick
	changed.emit()
	return true


func has_effect(id: String, site_id: String = "") -> bool:
	for e in effects:
		if e["id"] == id and float(e["until"]) > clock and (site_id == "" or e.get("site", "") == site_id \
				or e.get("sites", []).has(site_id)):
			return true
	return false


func effect_left(id: String) -> float:
	var left := 0.0
	for e in effects:
		if e["id"] == id:
			left = maxf(left, float(e["until"]) - clock)
	return left


## Multipliers from Aspects and active powers. keys: attack, defence (damage taken, < 1 is better), regen (health
## share a second in battle), march, gather, train_speed, faith.
func bonus(key: String) -> float:
	match key:
		"attack":
			return (1.0 + tech("drill") + tech("emberforged")) * (1.08 if has_aspect("warbrand") else 1.0) * (1.1 if has_effect("warfire") else 1.0) * \
					(1.05 if has_aspect("radiant") else 1.0) * \
					(1.05 if has_aspect("greencrown") and has_effect("worldtree") else 1.0)
		"defence":
			return (1.0 - tech("plate") - tech("shroud")) * (0.8 if has_effect("sunwardshield") else 1.0) * (0.9 if has_effect("worldsmith") else 1.0)
		"regen":
			return (0.01 * (2.0 if has_aspect("bloomward") else 1.0) if has_effect("thornwall") else 0.0) + \
					(0.005 if has_effect("worldtree") else 0.0)
		"march":
			return (1.0 + tech("roads") + tech("currents")) * (1.1 if level("stormharbor") > 0 else 1.0) * \
					(1.1 if has_aspect("wavecaller") else 1.0) * (2.0 if has_effect("stormroad") else 1.0)
		"gather":
			return (1.0 + tech("harvest")) * (1.12 if has_aspect("pearlkeeper") else 1.0) * (1.1 if has_aspect("harvestheart") else 1.0) * \
					(1.05 if has_effect("edict") else 1.0) * \
					(1.2 if has_aspect("wildbloom") and has_effect("overgrowth") else 1.0)
		"train_speed":
			return (1.08 if has_aspect("magistrate") else 1.0) * (1.05 if has_effect("edict") else 1.0)
		"build_speed":
			return 1.0 + tech("masonry") + tech("gildedlaw")
		"production":
			return 1.0 + tech("husbandry") + tech("deeproots")
		"faith":
			return (1.0 + tech("devotion")) * (1.1 if has_effect("worldtree") else 1.0) * (1.05 if has_aspect("arbiter") and has_effect("edict") else 1.0)
	return 1.0


func march_speed(m: Dictionary) -> float:
	var k := bonus("march")
	if m.get("hero", false) and has_aspect("leviathan"):
		k *= 1.2
	return k


## Training cost with Aspect discounts (Forgeheart: 10% less Ore).
func cost_of(t: String) -> Dictionary:
	var c: Dictionary = COST[t]
	if has_aspect("forgeheart") and c.has("ore"):
		c = c.duplicate()
		c["ore"] = int(round(int(c["ore"]) * 0.9))
	return c


## What the powers do to the Hollow of a site in its next battle: def (defence x), hp (health x), dmg (damage x),
## speed (movement x), unaware (s standing still), knockout (share removed before the battle).
func site_mod(site_id: String) -> Dictionary:
	var m := {"def": 1.0, "hp": 1.0, "dmg": 1.0, "speed": 1.0, "unaware": 0.0, "knockout": 0.0}
	if has_effect("meteorbrand", site_id):
		m["def"] *= 0.8
		if has_aspect("pyrelord"):
			m["hp"] *= 0.9
	if has_effect("cataclysm", site_id):
		m["hp"] *= 0.85
	if has_effect("tidalsurge", site_id):
		m["speed"] *= 0.5
		if has_aspect("skyrender"):
			m["dmg"] *= 0.85
	if has_effect("eclipse", site_id):
		m["dmg"] *= 0.85
	if has_effect("stormroad") and has_aspect("undertow"):
		m["speed"] *= 0.7
	if has_effect("judgment", site_id):
		m["knockout"] = 0.13 if has_aspect("highsun") else 0.1
	if has_effect("fogbank"):
		m["unaware"] = 8.0
	if has_aspect("whisperer"):
		m["unaware"] = maxf(m["unaware"], 3.0)
	return m


## Bonuses for your army in a battle (read by the battlefield at its start).
func army_mods() -> Dictionary:
	return {"attack": bonus("attack"), "defence": bonus("defence"), "regen": bonus("regen"),
			"heal_now": 0.2 if has_aspect("dawnbringer") and not effects.filter(func(e): return e["id"] == "judgment").is_empty() else 0.0,
			"cav_hp": 1.08 if has_aspect("beastfriend") else 1.0, "inf_def": 1.08 if has_aspect("shieldbearer") else 1.0,
			"god_dmg": (1.15 if has_aspect("flameborn") or has_aspect("reaper") else 1.0),
			"god_dmg_hollow": 1.15 if has_aspect("huntmother") else 1.0,
			"god_def": 0.8 if has_aspect("elderwood") else (0.85 if has_aspect("sunknight") else 1.0),
			"god_hidden": 6.0 if has_aspect("wraithlord") else 0.0,
			"siege_dmg": 1.05 if level("greatforge") > 0 else 1.0}


## "locked" (stage too low), "ready" or "wait" (recharging).
func power_state(id: String) -> String:
	if stage() < int(Divine.POWERS[id]["stage"]):
		return "locked"
	return "ready" if clock >= float(power_ready.get(id, 0.0)) else "wait"


func power_wait(id: String) -> float:
	return maxf(0.0, float(power_ready.get(id, 0.0)) - clock)


## Casts a power. target: the site dictionary for targeted powers (with "id" and "pos"), `area_sites` the ids of
## the Hollow sites inside its area. Returns "" when cast, else why not.
func cast_power(id: String, target: Dictionary = {}, area_sites: Array = []) -> String:
	var p: Dictionary = Divine.POWERS[id]
	match power_state(id):
		"locked":
			return "%s wakes at %s." % [p["name"], UnitDefs.STAGES[int(p["stage"])]]
		"wait":
			return "%s is recharging." % p["name"]
	var secs := Divine.duration_secs(id)
	if id == "fogbank" and has_aspect("maelstrom"):
		secs *= 2.0
	elif id == "worldtree" and has_aspect("worldroot"):
		secs *= 2.0
	elif id == "eclipse" and has_aspect("endlessnight"):
		secs *= 1.5
	elif id == "sunwardshield" and has_aspect("bulwark"):
		secs *= 1.5
	match id:
		"overgrowth":
			var s := site_state(target["id"])
			s["alive"] = true
			s["respawn"] = 0.0
			s["amount"] = int(target.get("size", 0))
		"gravecall":
			if last_battle.is_empty() or clock - float(last_battle["at"]) > 60.0 * 60.0 * Divine.DURATION_SCALE:
				return "No battle ended in the last %d minutes." % int(60.0 * Divine.DURATION_SCALE)
			var share := 0.15 if has_aspect("soulbinder") else 0.1
			var n := 0
			for t in last_battle["lost"]:
				var k := int(ceil(int(last_battle["lost"][t]) * share))
				army[t] += k
				n += k
			if n == 0:
				return "Nobody fell in your last battle."
			last_battle = {}
		"veilstep":
			veil_marches = 2 if has_aspect("nightveil") else 1
	if secs > 0.0:
		var e := {"id": id, "until": clock + secs}
		if not target.is_empty():
			e["site"] = target["id"]
			e["sites"] = area_sites
		effects.append(e)
	if id == "cataclysm" and has_aspect("worldsmith"):
		effects.append({"id": "worldsmith", "until": clock + 60.0 * 60.0 * Divine.DURATION_SCALE})
	power_ready[id] = clock + Divine.recharge_secs(id, has_aspect("tempest")) * (1.0 - tech("litany"))
	changed.emit()
	return ""


# ------------------------------------------------------------------------------------------------- the city

func level(id: String) -> int:
	return int(buildings.get(id, 0))


## Research bonus of a tech (its level x its per-level effect; a domain tech only counts for its own domain).
func tech(id: String) -> float:
	var d: Dictionary = Buildings.RESEARCH[id]
	if d.has("domain") and d["domain"] != domain:
		return 0.0
	return int(research.get(id, 0)) * float(d["per"])


func sanctum_cap() -> int:
	return mini(Buildings.MAX_LEVEL, 5 * (stage() + 1))


func builders() -> int:
	return 2 if day <= 7 else 1


func class_speed(t: String) -> float:
	var d: Dictionary = UnitDefs.TROOPS.get(t, {})
	var b: String = Buildings.CLASS_BUILDING.get(d.get("cls", ""), "")
	return 1.0 + 0.04 * maxi(0, level(b) - 1) if b != "" else 1.0


func march_cap() -> int:
	return 30 + 10 * level("warcamp") + int(tech("logistics"))


func hospital_room() -> int:
	var n := 0
	for t in wounded:
		n += int(wounded[t])
	return maxi(0, 15 * level("hospital") - n)


func in_queue(id: String) -> bool:
	for j in build_queue:
		if j["id"] == id:
			return true
	return false


## Why `id` can't be raised a level now ("" = it can).
func build_block(id: String) -> String:
	var d: Dictionary = Buildings.DEFS[id]
	if d.has("domain") and d["domain"] != domain:
		return "%s only" % UnitDefs.DOMAINS[d["domain"]]["name"]
	if stage() < int(d["stage"]):
		return "Opens at %s" % UnitDefs.STAGES[int(d["stage"])]
	var to := level(id) + 1
	if to > Buildings.MAX_LEVEL:
		return "Highest level"
	if id == "sanctum" and to > sanctum_cap():
		return "Next stage first (%s)" % UnitDefs.STAGES[mini(4, stage() + 1)]
	if id != "sanctum" and to > level("sanctum"):
		return "Raise the Sanctum first"
	if in_queue(id):
		return "Building"
	if build_queue.size() >= builders():
		return "All builders busy"
	if not can_afford(Buildings.build_cost(id, to)):
		return "Not enough resources"
	return ""


func start_build(id: String) -> String:
	var why := build_block(id)
	if why != "":
		return why
	var to := level(id) + 1
	spend(Buildings.build_cost(id, to))
	var t := Buildings.build_time(id, to)
	build_queue.append({"id": id, "to": to, "left": t, "total": t})
	changed.emit()
	return ""


func research_cap(id: String) -> int:
	return mini(stage() + 1, (level("academy") + 1) / 2)


func research_block(id: String) -> String:
	var d: Dictionary = Buildings.RESEARCH[id]
	if d.has("domain") and d["domain"] != domain:
		return "%s only" % UnitDefs.DOMAINS[d["domain"]]["name"]
	if level("academy") <= 0:
		return "Build the Academy"
	var to := int(research.get(id, 0)) + 1
	if to > 5:
		return "Highest level"
	if to > research_cap(id):
		return "Needs Academy %d and %s" % [to * 2 - 1, UnitDefs.STAGES[mini(4, to - 1)]]
	if not research_job.is_empty():
		return "Researching"
	if not can_afford(Buildings.research_cost(to)):
		return "Not enough resources"
	return ""


func start_research(id: String) -> String:
	var why := research_block(id)
	if why != "":
		return why
	var to := int(research.get(id, 0)) + 1
	spend(Buildings.research_cost(to))
	var t := Buildings.research_time(to)
	research_job = {"id": id, "to": to, "left": t, "total": t}
	changed.emit()
	return ""


func _tick_city(delta: float) -> void:
	var sp := bonus("build_speed")
	for j in build_queue.duplicate():
		j["left"] -= delta * sp
		if j["left"] <= 0.0:
			var before := stage()
			buildings[j["id"]] = int(j["to"])
			build_queue.erase(j)
			built.emit(j["id"])
			changed.emit()
			if stage() > before:
				stage_up.emit(stage())
	if not research_job.is_empty():
		research_job["left"] -= delta * sp
		if research_job["left"] <= 0.0:
			research[research_job["id"]] = int(research_job["to"])
			research_job = {}
			changed.emit()
	var pr := bonus("production")
	for id in buildings:
		var cap := Buildings.storage(id, int(buildings[id]))
		if cap > 0.0:
			stored[id] = minf(cap, float(stored.get(id, 0.0)) + Buildings.rate(id, int(buildings[id])) * pr * delta / 60.0)
	_tick_healing(delta)


## Output ready in a building (whole units).
func ready_output(id: String) -> int:
	return int(stored.get(id, 0.0))


func collect(id: String) -> Dictionary:
	var n := ready_output(id)
	if n <= 0:
		return {}
	stored[id] = float(stored[id]) - n
	var got := {Buildings.DEFS[id]["out"]: n}
	add(got)
	return got


func collect_all() -> Dictionary:
	var total := {}
	for id in buildings.keys():
		var g := collect(id)
		for r in g:
			total[r] = int(total.get(r, 0)) + int(g[r])
	return total


## Heals one wounded troop at a time (faster with a bigger Hospital); each costs 30% of its Grain price, free with
## the Grove of Beasts, which also heals twice as fast.
func _tick_healing(delta: float) -> void:
	if wounded.is_empty():
		return
	var grove := level("groveofbeasts") > 0
	_heal_t += delta * (1.0 + 0.1 * level("hospital")) * (2.0 if grove else 1.0)
	while _heal_t >= 3.0 and not wounded.is_empty():
		var t: String = wounded.keys()[0]
		var c := {"grain": 0 if grove else int(int(COST[t].get("grain", 0)) * 0.3)}
		if not can_afford(c):
			_heal_t = 0.0
			return
		_heal_t -= 3.0
		spend(c)
		army[t] += 1
		wounded[t] -= 1
		if wounded[t] <= 0:
			wounded.erase(t)
		changed.emit()
