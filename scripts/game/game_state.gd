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
const SHRINE_FAITH := 48        # Faith an hour for each shrine you hold (GDD: shrines pay Faith every day)
const FAITH_TICK := 3600.0


const GATE_HOST := 17           # a Gate's and the Heart's guards: a Pass's, times this
const HEART_HOST := 14           # the Heart: 1.1 x a Gate, a full march with god and champion takes it (20 was 1.55 x)
## The Behemoth's lair is this many lairs strong, by your god's stage: a raid for a whole march all Age long.
const BEHEMOTH_HOST := [1.0, 1.0, 3.0, 6.0, 10.0]
const BEHEMOTH_PRIZE := 3.0       # its one kill a day pays what about three of a day's kills did before (pacing_sim)
const BEHEMOTH := "behemoth"      # its lair's site id; beaten once a day (site state "down_day", see behemoth_down)


## What guards a place of the map now.
func guards(level: int, kind: String = "lair") -> Dictionary:
	return Saga.age_garrison(age, garrison(level, kind, BEHEMOTH_HOST[stage()] if kind == "behemoth" else 1.0))


## The Hollow defending a lair, Pass, shrine or the Behemoth's lair (GDD Content): Husks at Lv 1-2, Stonegrubs
## join at 3, Hollow Knights and Rotwings from 5, Dreamweavers from 9. Passes and Gates add a Pass Guardian, shrines a
## Tidelord, the Behemoth lair is today's Behemoth with its Husk swarm. At most 10 of a kind appear.
static func garrison(level: int, kind: String = "lair", host: float = 1.0) -> Dictionary:
	var g := {"Husk": mini(10, 2 + level)}
	if level >= 3:
		g["Stonegrub"] = mini(6, (level - 1) / 2)
	if level >= 5:
		g["HollowKnight"] = mini(6, (level - 3) / 2)
		g["Rotwing"] = mini(8, (level - 2) / 2)
	if level >= 9:
		g["Dreamweaver"] = mini(6, (level - 7) / 2)
		g["Husk"] = mini(10, level - 3)
	if kind in ["pass", "shrine", "gate", "heart"]:  # fewer Hollow around a boss
		for t in g:
			g[t] = (int(g[t]) + 1) / 2
	if kind in ["pass", "gate", "heart"] and level >= Season.GATE_LEVEL:   # a host holds the Godwell
		for t in g:
			g[t] = int(g[t]) * (GATE_HOST if level < Season.HEART_LEVEL else HEART_HOST)
	match kind:
		"pass", "gate", "heart":
			g["PassGuardian"] = 1
		"shrine":
			g["Tidelord"] = 1
		"behemoth":
			g = {UnitDefs.behemoth_today(): 1, "Husk": int(10 * host), "Rotwing": int(4 * host), "HollowKnight": int(3 * host)}
	return g


## Loot from a lair of this level. Stonegrubs carry the stone they burrow through.
static func loot(level: int, kind: String = "lair", host: float = 1.0) -> Dictionary:
	var l := {"grain": 140 + 80 * level, "timber": 120 + 45 * level, "stone": 25 * level,
			"ore": 15 * maxi(0, level - 3), "faith": 15 + 10 * level}
	if level >= 3:
		l["stone"] += 40 * mini(6, (level - 1) / 2)
	l["relics"] = 1 + level / 2       # Hollow drop gear materials, and from level 3 champion Sigils
	l["sigils"] = level / 3
	if kind == "behemoth":
		for r in l:
			l[r] *= 3
		l["faith"] += 200
		l["sigils"] += 5
		l["faith"] = int(l["faith"] * pow(host, 0.5))   # a bigger raid, a bigger prize
	return l


## What the Behemoth in its lair pays now (before the weekend's Raid, the Age's bonuses and Ashcaller).
func behemoth_loot(level: int) -> Dictionary:
	var l := loot(level, "behemoth", BEHEMOTH_HOST[stage()])
	for r in l:
		l[r] = int(int(l[r]) * BEHEMOTH_PRIZE)
	return l


## A rival lord's army (computer): a mix of every class at the tiers its level allows.
static func lord_army(level: int) -> Dictionary:
	var tiers := [["Militia", "Outrider", "Slinger", "Ram"], ["Spearmen", "Lancers", "Bowmen", "Catapult"],
			["Shieldwardens", "Knights", "Longbows", "Trebuchet"], ["Templars", "DreadRiders", "Arbalests", "SiegeTower"],
			["Godguard", "Paragons", "Starshot", "TitanEngine"]]
	var top := clampi(1 + level / 4, 1, 5)
	var a := {}
	for t in range(maxi(0, top - 2), top):
		var k := 2 + level / 2 - (top - 1 - t) * 2
		var row: Array = tiers[t]
		a[row[0]] = maxi(1, k)
		a[row[2]] = maxi(1, k * 2 / 3)
		a[row[1]] = maxi(0, k / 3)
		a[row[3]] = 1 if level >= 4 and t == top - 1 else 0
	for t in a:
		a[t] = int(round(int(a[t]) * lord_host(level)))
	return a


## Late in the Age a lord leads a real army: from level 4 on it grows faster than its level (level 10: x3.3).
static func lord_host(level: int) -> float:
	return 1.0 + pow(maxf(0.0, level - 4) / 3.4, 1.5)


## Plunder from a rival lord: resources and a little Faith; a bigger army guards a richer city.
## A lord's plunder is worth about two lairs of the day: more made lords the only target worth a march (pacing_sim
## with lords fought at good odds: 1.0 gave Sanctum 25 on day 48).
const LORD_LOOT := 0.25


static func lord_loot(level: int) -> Dictionary:
	var k := sqrt(lord_host(level)) * LORD_LOOT
	return {"grain": int((600 + 300 * level) * k), "timber": int((500 + 250 * level) * k),
			"stone": int((200 + 120 * level) * k), "ore": int(60 * level * k), "faith": int((10 + 4 * level) * k)}


## Ruins (cleared by a champion's march): Sigils and Relics first, a little Faith.
static func ruin_loot(level: int) -> Dictionary:
	return {"faith": 10 * level, "sigils": 3 + level / 2, "relics": 5 + level, "ore": 60 * level}


const MARCH_SPEED := 6.0        # m/s on the world map (time is compressed)
const HERO_RECOVERY := 60.0
const MAX_MARCHES := 5           # the most march slots (Ascendant); march_slots() is what you have now

var resources := {"grain": 1500, "timber": 2500, "stone": 600, "ore": 0, "faith": 100}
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
var ranks := {}                   # power id -> rank 2-5 (bought with Faith after Ascendant; 1 when absent)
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
signal researched(id: String)
signal training_done(units: Dictionary) # the training queue has run out: {type: n} that came out of it since it last did
var god_wounded := 0.0            # clock until which the god is Wounded (the city was sacked)
const WOUND_SECS := 8 * 3600.0
var rebirths := 1                 # Rites of Rebirth left this season: each swaps one Aspect pick
var body_picked := false          # the Awakened body was chosen (it holds, like every pick)
var presets: Array = [{}, {}, {}] # saved marches: {units: {type: n}, hero: bool}
var long_build_done := false       # a build of Notify.LONG_BUILD or more has finished: offer notifications (once)

## Season day (the GDD season is 60 days): one real day of play or time away.
var day := 1
var _day_t := 0.0
const DAY_LENGTH := 86400.0
var tut := -1                     # first-session tutorial step (Tutorial.STEPS); -1 = done or never started
signal tut_changed(step: int)
var tut_faith := 0
var rites: Array = []             # the day's Daily Rites: [{id, n, goal, claimed}] (Rites)
var rites_day := 0                # the day they were drawn for
var rites_bonus := false          # the Rite of the Day (all five) claimed
# Ichor and speed-ups (GDD Economy): Ichor is earned from Rites and events and spent on finishing timers; speed-up
# items cut a timer by a fixed time. Finishing with Ichor is capped at 48 hours a week (the GDD's weekly cap).
const SPEEDUPS := {"m5": 300.0, "h1": 3600.0, "h8": 28800.0}
const SPEEDUP_NAME := {"m5": "5 min", "h1": "1 hour", "h8": "8 hours"}
const ICHOR_WEEK_MINS := 48 * 60
var ichor := 0
var speedups := {"m5": 0, "h1": 0, "h8": 0}
var ichor_week := 0               # the week (day / 7) ichor_week_mins counts for
var ichor_week_mins := 0
var pass_points := 0              # the Season Pass (SeasonPass): climbed by Rites and the weekly event, new every Age
var pass_got := []                # its gifts taken: "f3" for everyone, "p3" with the Pass
var champs := {}                  # owned champions: id -> Champions.new_entry() (level, XP, stars, gear)
var sigils := 0                   # recruit champions and raise their stars
var relics := 0                   # forge champion gear
const RUIN_RESPAWN := 900.0
# the season (Season): which Age, the Godwell race, the Pantheon and titles (these two carry over)
signal site_lost(site_id: String, why: String)
signal saga_cue(cue: String)          # a Saga moment with a sound of its own (Sfx.CUES)
var season := 1
var age := "plenty"
var dominion := {"you": 0.0, "r0": 0.0, "r1": 0.0, "r2": 0.0}
var _tide_t := 0.0
var _gate_t := 0.0
var season_result := {}           # set at the Interregnum: {ranks, rank, reward}
var pantheon: Array = []          # every god grown: {season, age, domain, god, stage, faith, rank, dominion}
var titles: Array = []
const CITY_RESPAWN := 43200.0     # a beaten rival lord rebuilds for half a day (was 30 min: farmed 7 a day, Sanctum 25 on day 45)
# the weekly event (Events)
var event_week := ""              # the running event's window key (Events.window)
var event_clock := -1.0           # tests: a fixed unix time for the event calendar (-1 = the real clock)
var event_points := 0.0
var event_claimed: Array = []     # milestone indexes claimed
var return_gift := {}             # set by load_game after 3+ days away (the world map shows it once)
# rival lords attack your city (after the 72-hour newcomer shield)
signal raid_coming(raid: Dictionary)
signal raid_arrived(raid: Dictionary)
const SHIELD_SECS := 72 * 3600.0
const RAID_GAP := [18 * 3600.0, 30 * 3600.0]
var raid := {}                    # {lord, name, level, army, arrive} while an attack is on its way
var _raid_next := 0.0
var defence_ui := false           # the world map is open and fights the battle itself
var defence_result := {}
var scouted := {}                 # site id -> clock until which its scout report is fresh
var _upkeep_t := 0.0
var keeper_xp := 0                # Keeper level (titles and cosmetics only; carries over between Ages)
var banner := ""                  # chosen banner colour ("" = your domain's)
var ascended: Array = []
# in-game mail (GDD Live ops tools): reports, rewards and story; it carries over between Ages
signal mail_came(m: Dictionary)
const MAIL_KEEP := 40
var mail: Array = []              # [{id, at (unix), day, title, text, loot, read, claimed}], newest first
var _mail_id := 1
var story_seen: Array = []        # "<season>:<phase>" chapter beats already told          # god bodies that won an Age (they wear the Ascended look)
var second := ""                  # the second champion of a march (GDD: a lead and a second champion)
var second_home := true
var codex: Array = []             # unlocked Lore pages (carries over between Ages)
var missions := {}                # the mission chain (Missions.fresh(); the banner and the count of Ages carry over)
var saga := {}                    # Saga: the late war, quests, map events, Deeds (Saga.fresh(); part carries over)
signal codex_unlocked(id: String)          # the last defence fought without you: {won, lord, lost, plunder}                # the first hunt's Faith, for the FAITH step's line

# ------------------------------------------------------------------------------------------------- saving
## The game is saved to SAVE_PATH every AUTOSAVE_EVERY s while `playing` (set by the title screen), and whenever
## the app goes to the background or closes. Time away keeps counting when the save is loaded (up to MAX_AWAY):
## training finishes, marches walk, lairs come back, shrines pay Faith.
const SAVE_PATH := "user://save.dat"
const SAVE_VERSION := 1
const AUTOSAVE_EVERY := 20.0
const AWAY_STEPS := 7200        # time away is played in at most this many steps (a phone must not freeze on Continue)
const MAX_AWAY := 3 * 86400.0
var playing := false
var new_realm := false            # the world map shows the welcome panel once
var away_report := {}             # {secs, resources: gained, troops: trained, faith} after load_game()
var _autosave_t := 0.0
var away_owed := 0.0              # seconds the app slept in the background, still to be played (settle_away)
var _paused_at := 0.0             # unix time the app went to the background (0 = it is in front)
const SAVED := ["resources", "army", "faith_total", "domain", "god_body", "champion", "champion_home", "hero_home",
		"hero_recover", "training", "marches", "sites", "_faith_t", "_next_id", "day", "_day_t", "clock", "aspects", "ranks",
		"power_ready", "effects", "last_battle", "veil_marches", "buildings", "build_queue", "research", "research_job",
		"stored", "wounded", "_heal_t", "tut", "rites", "rites_day", "rites_bonus", "ichor", "speedups",
		"ichor_week", "ichor_week_mins", "champs", "sigils", "relics", "season", "age",
		"dominion", "_tide_t", "_gate_t", "season_result", "pantheon", "titles",
		"event_week", "event_points", "event_claimed",
		"raid", "_raid_next", "defence_result", "codex",
		"second", "second_home", "scouted", "_upkeep_t", "keeper_xp", "banner", "ascended", "mail", "_mail_id",
		"story_seen", "away_owed", "long_build_done", "god_wounded", "rebirths",
		"body_picked", "presets", "saga", "missions", "pass_points", "pass_got"]


func _init() -> void:
	for t in TROOPS:
		TROOP_NAME[t] = UnitDefs.TROOPS[t]["name"]
		COST[t] = UnitDefs.cost(t)
		CARRY[t] = UnitDefs.carry(t)
	_reset()


## A fresh realm: the starting resources and army, nothing captured, no marches.
func _reset() -> void:
	_trained = {}
	resources = {"grain": 1500, "timber": 2500, "stone": 600, "ore": 0, "faith": 100}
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
	ranks = {}
	power_ready = {}
	effects = []
	last_battle = {}
	veil_marches = 0
	buildings = Buildings.START.duplicate()
	build_queue = []
	long_build_done = false
	god_wounded = 0.0
	rebirths = 1
	body_picked = false
	presets = [{}, {}, {}]
	research = {}
	research_job = {}
	stored = {}
	wounded = {}
	_heal_t = 0.0
	tut = -1
	rites = []
	rites_day = 0
	rites_bonus = false
	ichor = 0
	speedups = {"m5": 0, "h1": 0, "h8": 0}
	ichor_week = 0
	ichor_week_mins = 0
	pass_points = 0
	pass_got = []
	champs = {champion: Champions.new_entry()}
	sigils = 0
	relics = 0
	season = 1
	age = Season.age_for(1)
	dominion = {"you": 0.0, "r0": 0.0, "r1": 0.0, "r2": 0.0}
	_tide_t = 0.0
	_gate_t = 0.0
	season_result = {}
	pantheon = []
	titles = []
	event_week = ""
	event_points = 0.0
	event_claimed = []
	return_gift = {}
	away_owed = 0.0
	_paused_at = 0.0
	raid = {}
	_raid_next = 0.0
	defence_result = {}
	codex = Lore.START.duplicate()
	codex.append("god_" + domain)
	second = ""
	second_home = true
	scouted = {}
	_upkeep_t = 0.0
	keeper_xp = 0
	banner = ""
	ascended = []
	mail = []
	_mail_id = 1
	story_seen = []
	saga = Saga.fresh()
	missions = Missions.fresh()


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
	_tick_season(delta)
	_tick_raids(delta)
	_tick_upkeep(delta)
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


## Where resources came from and went this session, by source (not saved; read by tests/probes/pacing_sim.gd).
var ledger := {}


func _book(src: String, r: String, n: int) -> void:
	if n == 0:
		return
	var row: Dictionary = ledger.get(src, {})
	row[r] = int(row.get(r, 0)) + n
	ledger[src] = row


func spend(cost: Dictionary, n: int = 1, sink: String = "spent other") -> bool:
	if not can_afford(cost, n):
		return false
	for r in RES:
		resources[r] -= int(cost.get(r, 0)) * n
		_book(sink, r, int(cost.get(r, 0)) * n)
	changed.emit()
	return true


func add(loot: Dictionary, src: String = "other") -> void:
	var before := stage()
	loot = loot.duplicate()
	if int(loot.get("faith", 0)) > 0:
		var k := bonus("faith") * (0.5 if is_wounded() and src not in ["mail", "gift"] else 1.0)
		loot["faith"] = int(round(int(loot["faith"]) * k))
	for r in RES:
		resources[r] += int(loot.get(r, 0))
		_book(src, r, int(loot.get(r, 0)))
	ichor += int(loot.get("ichor", 0))
	sigils += int(loot.get("sigils", 0))
	relics += int(loot.get("relics", 0))
	for k in ["sigils", "relics", "ichor"]:
		_book(src, k, int(loot.get(k, 0)))
	for k in SPEEDUPS:
		speedups[k] = int(speedups.get(k, 0)) + int(loot.get(k, 0))
	faith_total += maxi(0, int(loot.get("faith", 0)))
	keeper_xp += maxi(0, int(loot.get("faith", 0)))
	if int(loot.get("faith", 0)) > 0:
		note("faith", int(loot["faith"]))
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


## First-day timers (GDD "Rules for the first day"): none over 1 minute in the realm's first 30 minutes, none over
## 30 minutes on day 1. `clock` is the realm's age.
func timer_cap(t: float) -> float:
	if clock < 1800.0:
		return minf(t, 60.0)
	if clock < DAY_LENGTH:
		return minf(t, 1800.0)
	return t


## The domain can be changed for free until the seed becomes a Sapling (GDD First session).
func can_change_domain() -> bool:
	return stage() == 0


# ------------------------------------------------------------------------------------------------- daily rites

## The day's Rites (drawn when the day changes).
func rites_today() -> Array:
	if rites_day != day or rites.is_empty():
		rites = Rites.roll(day, stage(), buildings)
		rites_day = day
		rites_bonus = false
	return rites


## Counts an event towards the day's Rites.
func note(event: String, n: int = 1) -> void:
	var ev := event_today()
	var pts: float = float(Events.EVENTS[ev]["points"].get(event, 0.0)) * n
	if pts > 0.0:
		event_points += pts
	var hit := pts > 0.0
	for r in rites_today():
		if not r["claimed"] and Rites.POOL[r["id"]]["event"] == event and int(r["n"]) < int(r["goal"]):
			r["n"] = mini(int(r["goal"]), int(r["n"]) + n)
			hit = true
	Saga.note(self, event, n)
	Missions.note(self, event, n)
	if hit:
		changed.emit()


## This week's event id (a new week resets the points).
func event_today() -> String:
	var w := event_window()
	if w["key"] != event_week:
		if event_week != "":   # rewards reached but not claimed come by mail
			var left := {}
			for i in Events.MILESTONES.size():
				if not event_claimed.has(i) and event_points >= float(Events.MILESTONES[i]["points"]):
					for k in Events.MILESTONES[i]["reward"]:
						left[k] = int(left.get(k, 0)) + int(Events.MILESTONES[i]["reward"][k])
			if not left.is_empty():
				event_week = w["key"]
				send_mail(Lang.k("Event rewards"), Lang.k("You reached these rewards in the last event and did not claim them."), left)
		event_week = w["key"]
		event_points = 0.0
		event_claimed = []
	return w["id"]


func event_window() -> Dictionary:
	return Events.window(event_clock if event_clock >= 0.0 else Time.get_unix_time_from_system())


func event_ready() -> int:
	event_today()
	var k := 0
	for i in Events.MILESTONES.size():
		if not event_claimed.has(i) and event_points >= float(Events.MILESTONES[i]["points"]):
			k += 1
	return k


func claim_event(i: int) -> Dictionary:
	event_today()
	if event_claimed.has(i) or event_points < float(Events.MILESTONES[i]["points"]):
		return {}
	event_claimed.append(i)
	pass_points += SeasonPass.EVENT
	var got: Dictionary = Events.MILESTONES[i]["reward"]
	add(got, "events")
	return got


## The Season Pass gifts that wait: [[step, bought side], ...].
func pass_open() -> Array:
	return SeasonPass.open(pass_points, pass_got, not Store.season_pass.is_empty())


## Takes one. What it gave ({} when it was not open).
func take_pass(n: int, paid: bool) -> Dictionary:
	if not pass_open().has([n, paid]):
		return {}
	pass_got.append(SeasonPass.key(n, paid))
	var g := SeasonPass.gift(n, paid)
	if g.has("own"):
		Store.own(g["own"])
	if g.has("title") and not titles.has(g["title"]):
		titles.append(g["title"])
	add(g, "season pass")
	return g


func rites_ready() -> int:
	var k := 0
	for r in rites_today():
		if not r["claimed"] and int(r["n"]) >= int(r["goal"]):
			k += 1
	if not rites_bonus and rites_today().all(func(r): return r["claimed"]):
		k += 1
	return k


func claim_rite(i: int) -> Dictionary:
	var r: Dictionary = rites_today()[i]
	if r["claimed"] or int(r["n"]) < int(r["goal"]):
		return {}
	r["claimed"] = true
	pass_points += SeasonPass.RITE
	var got := Rites.reward(stage(), level("sanctum"))
	add(got, "rites")
	note("rite")
	return got


func claim_rites_bonus() -> Dictionary:
	if rites_bonus or not rites_today().all(func(r): return r["claimed"]):
		return {}
	rites_bonus = true
	pass_points += SeasonPass.RITES
	var got := Rites.bonus(stage(), level("sanctum"))
	add(got, "rites")
	return got


# ------------------------------------------------------------------------------------------------- mail, story

func send_mail(title: String, text: String, loot: Dictionary = {}) -> Dictionary:
	var m := {"id": _mail_id, "at": Time.get_unix_time_from_system(), "day": day, "title": title, "text": text,
			"loot": loot.duplicate(), "read": false, "claimed": loot.is_empty()}
	_mail_id += 1
	mail.push_front(m)
	while mail.size() > MAIL_KEEP:   # the oldest read ones go first
		var drop := -1
		for i in range(mail.size() - 1, -1, -1):
			if mail[i]["read"] and mail[i]["claimed"] and int(mail[i].get("tiding", {}).get("answer", 0)) >= 0:   # not a tiding still open
				drop = i
				break
		mail.remove_at(drop if drop >= 0 else mail.size() - 1)
	mail_came.emit(m)
	changed.emit()
	return m


func mail_unread() -> int:
	return mail.filter(func(m): return not m["read"] or not m["claimed"]).size()


func claim_mail(id: int) -> Dictionary:
	for m in mail:
		if int(m["id"]) == id:
			m["read"] = true
			if not m["claimed"]:
				m["claimed"] = true
				add(m["loot"], "mail")
				return m["loot"]
	return {}


## The Age's story beat for the phase now running, once ("" when there is none new).
func story_beat() -> String:
	var ph: String = Season.phase(day)["id"]
	var key := "%d:%s" % [season, ph]
	if tut >= 0 or story_seen.has(key) or not Season.CHAPTERS.has(age):
		return ""
	story_seen.append(key)
	var t: String = Season.CHAPTERS[age].get(ph, "")
	if t != "":
		send_mail(Lang.k("%s: %s", [Season.AGES[age]["name"], Season.phase(day)["name"]]), Lang.k(t))
	return t


# ------------------------------------------------------------------------------------------------- upkeep, slots, scouting

const SCOUT_FRESH := 3600.0
const SCOUT_COST := {"grain": 50}


## March slots: 2 at Seed, 3 at Sapling and Awakened, 4 at Exalted, 5 at Ascendant (GDD Marches).
func march_slots() -> int:
	return [2, 3, 3, 4, 5][stage()]


## Grain an hour the army eats (troops at home, on marches and wounded).
func upkeep() -> int:
	var n := 0
	for t in TROOPS:
		n += int(army[t]) * UnitDefs.upkeep(t)
	for m in marches:
		for t in m["units"]:
			n += int(m["units"][t]) * UnitDefs.upkeep(t)
	for t in wounded:
		n += int(wounded[t]) * UnitDefs.upkeep(t)
	return int(n * (1.0 - av("forgeheart")))


## Out of Grain: training and healing stop; troops never desert.
func starving() -> bool:
	return int(resources["grain"]) <= 0 and upkeep() > 0


func _tick_upkeep(delta: float) -> void:
	_upkeep_t += upkeep() * delta / 3600.0
	if _upkeep_t >= 1.0:
		var eat := int(_upkeep_t)
		_upkeep_t -= eat
		_book("spent upkeep", "grain", mini(eat, int(resources["grain"])))
		resources["grain"] = maxi(0, int(resources["grain"]) - eat)


## Is a fresh scout report in hand for this site? (Without one, strong camps show only an estimate.)
func scouted_now(id: String) -> bool:
	return float(scouted.get(id, -1.0)) > clock


## Keeper level from all the Faith you have ever earned (titles and banners only).
func keeper_level() -> int:
	return clampi(1 + int(sqrt(keeper_xp / 150.0)), 1, 50)


const BANNERS := [["", 1, "Your domain's colour"], ["crimson", 5, "Crimson"], ["azure", 10, "Azure"],
		["emerald", 15, "Emerald"], ["violet", 20, "Violet"], ["gold", 30, "Ascended gold"]]
const BANNER_COL := {"crimson": Color(0.75, 0.1, 0.12), "azure": Color(0.15, 0.4, 0.85), "emerald": Color(0.1, 0.6, 0.3),
		"violet": Color(0.5, 0.2, 0.75), "gold": Color(0.95, 0.75, 0.2)}


func banner_colour() -> Color:
	if Saga.BANNER_COL.has(banner):
		return Saga.BANNER_COL[banner]
	if SagaTwo.BANNER_COL.has(banner):
		return SagaTwo.BANNER_COL[banner]
	if SagaMore.BANNER_COL.has(banner):
		return SagaMore.BANNER_COL[banner]
	if Store.BANNER_COL.has(banner):
		return Store.BANNER_COL[banner]
	if Missions.BANNER_COL.has(banner):
		return Missions.BANNER_COL[banner]
	return BANNER_COL.get(banner, Look.DOMAIN_MAIN.get(domain, Look.DOMAIN_MAIN["ember"]))


# ------------------------------------------------------------------------------------------------- city defence

func warning_secs() -> float:
	return 600.0 + 300.0 * level("watchtower") + lead_talent("warning")


## Defenders take less damage behind the Walls (a defence multiplier: lower is better).
func wall_guard() -> float:
	return maxf(0.5, 1.0 - 0.02 * level("walls") - (lead_talent("home_def") if champion_home else 0.0))


## What the Storehouse keeps safe of each resource.
func protected_res() -> int:
	return int((1000 + 1500 * level("storehouse")) * (1.0 + lead_talent("protect")))


func _tick_raids(_delta: float) -> void:
	if tut >= 0 or clock < SHIELD_SECS or not pending_battle.is_empty():
		return
	if raid.is_empty():
		var tide := Season.is_phase(day, "tide")
		var gap: Array = Season.HORDE_GAP if tide else RAID_GAP
		if _raid_next <= 0.0:
			_raid_next = clock + randf_range(gap[0], gap[1])
		elif clock >= _raid_next and tide:
			_raid_next = clock + randf_range(gap[0], gap[1])
			raid = {"lord": "hollow", "name": Season.HORDE, "level": Season.HORDE_LEVEL, "army": horde(Season.horde_share(day)),
					"arrive": clock + warning_secs()}
			raid_coming.emit(raid)
			changed.emit()
		elif clock >= _raid_next:
			_raid_next = clock + randf_range(gap[0], gap[1])
			var pool := ["lord0", "lord1", "lord2", "lord3", "lord4", "lord5", "lord6"]
			if day >= Season.INNER_DAY:
				pool += ["lord7", "lord8", "lord9"]
			var lord: String = pool[randi() % pool.size()]
			var lv := lord_level("heart" if lord in ["lord7", "lord8", "lord9"] else "outer")
			# most attacks are weaker than all your troops together, one in five is a match for them
			var roll := randf_range(0.9, 1.4) if day >= 7 and randf() < 0.2 else randf_range(0.35, 0.8)
			raid = {"lord": lord, "name": WorldGen.RIVAL_NAMES[int(lord.trim_prefix("lord"))], "level": lv, "army": raid_army(lv, roll),
					"arrive": clock + warning_secs()}
			raid_coming.emit(raid)
			changed.emit()
	elif clock >= float(raid["arrive"]):
		if defence_ui:
			raid_arrived.emit(raid)   # the world map opens the battle (start_defence)
		else:
			_auto_defend()


## An army's strength as the battlefield has it: troops weighed (UnitDefs.weight), the Hollow at their level, a boss
## with what the size of its host adds. Two armies of one strength are an even fight.
static func strength(units: Dictionary, lv: int = 9) -> float:
	var s := 0.0
	for t in units:
		var w := int(units[t]) * UnitDefs.weight(t)
		if UnitDefs.HOLLOW.has(t):
			w *= UnitDefs.level_worth(lv) * (UnitDefs.lead_carry(units) if UnitDefs.is_boss(t) else 1.0)
		s += w
	return s


## What stands at home, with your god, your champion, your bonuses and the Walls.
func defence_strength(units: Dictionary = army) -> float:
	var led := champion if champion_home and champion != "" else ""
	var am := army_mods(led)
	return strength(units) * (1.0 + (GOD_WORTH[stage()] if hero_home else 0.0) + (CHAMPION_WORTH if led != "" else 0.0)) * \
			sqrt(float(am["attack"]) / (float(am["defence"]) * wall_guard()))


## What your god (by stage) and your champion add to the army they fight with, as a share of it (truth_probe.gd).
const GOD_WORTH := [0.15, 0.15, 0.15, 0.15, 0.15]
const CHAMPION_WORTH := 0.15


## A rival's attack: lord_army(level), grown to `share` of your whole army (at home and marching) when that is more.
func raid_army(lv: int, share: float) -> Dictionary:
	var a := lord_army(lv)
	var ours := strength(army)
	for m in marches:
		ours += strength(m["units"])
	var k := ours * share / maxf(1.0, strength(a))
	if k > 1.0:
		for t in a:
			a[t] = int(round(int(a[t]) * k))
	return a


## The Hollow Tide's horde against your city: `share` of your whole army's strength, at least a lair's worth.
func horde(share: float) -> Dictionary:
	var a := garrison(Season.HORDE_LEVEL)
	var ours := strength(army)
	for m in marches:
		ours += strength(m["units"])
	if Season.day_in_season(day) == 42:   # the Behemoth is part of that strength, not on top of it
		a[UnitDefs.behemoth_today()] = 1
		for t in a:   # its own strength grows with the host: weigh it in a host of full size
			if not UnitDefs.is_boss(t):
				a[t] = int(a[t]) * 2
	var k := maxf(1.0, ours * share / strength(a, Season.HORDE_LEVEL))
	for t in a:
		if not UnitDefs.is_boss(t):
			a[t] = int(round(int(a[t]) * k))
	return a


## The attackers against the army at home now: 0 far weaker, 1 weaker, 2 a match, 3 stronger (marches out leave the
## city open). The interface has a whole sentence for each.
func raid_odds_level() -> int:
	var r := strength(raid.get("army", {}), int(raid.get("level", 9))) / maxf(1.0, defence_strength())
	return 0 if r < 0.5 else (1 if r < 0.85 else (2 if r < 1.1 else 3))


func is_wounded() -> bool:
	return clock < god_wounded


## The city was sacked (GDD "When things go wrong"): for 8 hours Faith income halves and powers are locked, and a
## tenth of the Faith earned toward the next stage is gone. A stage is never lost.
func _wound_god() -> int:
	god_wounded = clock + WOUND_SECS
	var st := stage()
	var lost := 0
	if st < 4:
		lost = int((faith_total - UnitDefs.STAGE_FAITH[st]) * 0.1)
		faith_total -= lost
	return lost


## The defence battle (fought on the battlefield): your whole army at home, your god and champion if home,
## behind your Walls, against the raid.
func start_defence() -> void:
	var r := raid
	raid = {}
	var home := {}
	for t in TROOPS:
		if int(army[t]) > 0:
			home[t] = int(army[t])
			army[t] = 0
	var champ := champion if champion_home and champion != "" else ""
	var mods := army_mods(champ)
	mods["defence"] = float(mods["defence"]) * wall_guard()
	pending_battle = {"defend": true, "march_id": -1, "camp": r["lord"], "level": r["level"], "biome": "grass",
			"site_kind": "defend", "name": Lang.k("%s attacks your city", r["name"]), "tier": 0, "player": home,
			"hero": hero_home, "enemy": r["army"], "champion": champ, "foe_mods": site_mod(""), "army_mods": mods,
			"lord_name": r["name"], "left": _left_of(r.get("fought", {}), home)}
	changed.emit()


func _finish_defence(victory: bool, survivors: Dictionary, hero_alive: bool) -> void:
	var sent: Dictionary = pending_battle["player"]
	var lost := {}
	for t in sent:
		var kept := mini(int(sent[t]), int(survivors.get(t, 0)))
		army[t] = int(army[t]) + kept
		if int(sent[t]) > kept:
			lost[t] = int(sent[t]) - kept
	_settle_losses(lost, "defend")
	if pending_battle["hero"] and not hero_alive:
		hero_home = false
		hero_recover = HERO_RECOVERY
	var led: String = pending_battle.get("champion", "")
	if led != "":
		add_champion_xp(led, Champions.battle_xp(int(pending_battle["level"]), victory))
	var res := {"won": victory, "lord": pending_battle["lord_name"], "lost": lost, "plunder": {}}
	if victory:
		var reward := defence_reward(pending_battle["camp"], int(pending_battle["level"]))
		add(reward, "defence")
		res["reward"] = reward
		note("defend")
	else:
		res["plunder"] = _plunder()
		res["faith_lost"] = _wound_god()
	pending_battle = {}
	defence_result = res
	_defence_mail(res)
	changed.emit()


## A battle the app was closed in, seen from the army as it is now: who had fallen stays fallen.
func _left_of(fought: Dictionary, units: Dictionary) -> Dictionary:
	if fought.is_empty():
		return {}
	var out := fought.duplicate(true)
	for t in units:
		var was: Array = fought["mine"].get(t, [0, 1.0])
		out["mine"][t] = [maxi(0, int(units[t]) - maxi(0, int(fought["sent"].get(t, 0)) - int(was[0]))), was[1]]
	return out


## Takes the fallen out of `units` and returns the health of the rest as a factor of their strength.
func _wear_down(units: Dictionary, left: Dictionary) -> float:
	var all := 0.0
	var hurt := 0.0
	for t in units:
		units[t] = mini(int(units[t]), int(left.get(t, [0, 0.0])[0]))
		var w := int(units[t]) * UnitDefs.weight(t)
		all += w
		hurt += w * float(left.get(t, [0, 1.0])[1])
	return sqrt(hurt / all) if all > 0.0 else 0.0


func _defence_mail(res: Dictionary) -> void:
	var away: bool = res.get("away", false)
	var t: String
	if res["won"]:
		t = "%s came while you were away. Your city held." if away else "%s came to your walls. Your city held."
	else:
		t = "%s came while you were away and broke through." if away else "%s came to your walls and broke through."
	var lines := PackedStringArray([Lang.k(t, res["lord"])])
	var fell := 0
	for k in res.get("lost", {}):
		fell += int(res["lost"][k])
	if fell > 0:
		lines.append(Lang.k("Troops struck down: %d. The Hospital took in as many as it had beds for.", fell))
	if not res["won"]:
		lines.append(Lang.k("They took what the Storehouse could not hide. Your god is Wounded for %d hours: half the Faith, no powers.", int(WOUND_SECS / 3600.0)))
	send_mail(Lang.k("Defence report: %s", res["lord"]), "\n".join(lines))


## What a held city earns: half a lord's plunder; a horde of the Tide leaves Faith, Relics and Sigils.
func defence_reward(lord: String, lv: int) -> Dictionary:
	if lord == "hollow":
		return Season.horde_reward(day)
	var reward := lord_loot(lv)
	for k in reward:
		reward[k] = int(reward[k]) / 2
	return reward


## A lost defence: a quarter of everything above what the Storehouse protects.
func _plunder() -> Dictionary:
	var p := {}
	for r in ["grain", "timber", "stone", "ore"]:
		var take := int(maxi(0, int(resources[r]) - protected_res()) * 0.25)
		if take > 0:
			resources[r] = int(resources[r]) - take
			p[r] = take
	return p


## A raid that arrives while you are elsewhere is fought without you: army strength (tier-weighted, your Walls,
## your god at home) against theirs.
func _auto_defend() -> void:
	var r := raid
	raid = {}
	var left := _left_of(r.get("fought", {}), army)   # the app was closed during it: from the strengths left then
	var mine := army.duplicate()
	var foes: Dictionary = r["army"].duplicate()
	var worn := [1.0, 1.0]
	if not left.is_empty():
		worn = [_wear_down(mine, left["mine"]), _wear_down(foes, left["foes"])]
	var theirs := strength(foes, int(r["level"])) * float(worn[1])
	var ours := defence_strength(mine) * float(worn[0])
	var won := ours >= theirs
	var share := clampf((theirs / maxf(ours, 1.0)) * (0.15 if won else 0.3), 0.0, 0.45)
	var lost := {}
	for t in TROOPS:
		var n := int(army[t]) - int(mine[t]) + int(round(int(mine[t]) * share))
		if n > 0:
			army[t] = int(army[t]) - n
			lost[t] = n
	_settle_losses(lost, "defend")
	defence_result = {"won": won, "lord": r["name"], "lost": lost, "plunder": {} if won else _plunder(), "away": true}
	if not won:
		defence_result["faith_lost"] = _wound_god()
	elif r["lord"] == "hollow":
		defence_result["reward"] = defence_reward("hollow", int(r["level"]))
		add(defence_result["reward"], "defence")
		note("defend")
	_defence_mail(defence_result)
	changed.emit()


# ------------------------------------------------------------------------------------------------- the season

func season_phase() -> Dictionary:
	return Season.phase(day)


## How strong a rival lord is today: the outer lords grow through the Age, the Heartlands lords start stronger.
func lord_level(ring: String) -> int:
	return (2 + day / 6) if ring == "outer" else (6 + day / 5)


func gates_held() -> int:
	var n := 0
	for id in sites:
		if String(id).begins_with("gate") and sites[id].get("held", false):
			n += 1
	return n


func _tick_season(delta: float) -> void:
	Saga.tick(self, delta)
	if int(clock) != int(clock - delta):
		Missions.tick(self)   # a waiting mission starts when its need is met
	var ph := Season.phase(day)
	if ph["id"] == "shrinewars":
		_tide_t += delta
		if _tide_t >= Season.SHRINE_RAID_EVERY:
			_tide_t = 0.0
			if randf() < Season.SHRINE_RAID_CHANCE and Saga.raider(self) >= 0:
				var mine: Array = sites.keys().filter(func(id): return String(id).begins_with("shrine") and sites[id].get("held", false))
				if not mine.is_empty():
					var gone: String = mine[randi() % mine.size()]
					sites[gone]["held"] = false
					_lost(gone, Season.RIVALS[Saga.raider(self)]["name"])
	elif ph["id"] == "tide":
		_tide_t += delta
		if _tide_t >= Season.TIDE_RAID_EVERY:
			_tide_t = 0.0
			var held_ids: Array = []
			for id in sites:
				if sites[id].get("held", false) and (String(id).begins_with("pass") or String(id).begins_with("shrine")):
					held_ids.append(id)
			if not held_ids.is_empty():
				var lost: String = held_ids[randi() % held_ids.size()]
				sites[lost]["held"] = false
				_lost(lost, Season.HORDE)
	elif ph["id"] == "ascension":
		var g := gates_held()
		var heart: bool = sites.get("heart", {}).get("held", false) and g >= 2
		if sites.has("heart") and sites["heart"].get("held", false) and g < 2:
			sites["heart"]["held"] = false   # the Heart is held only with 2 Gates
		dominion["you"] = float(dominion["you"]) + (g + (6.0 if heart else 0.0)) * delta / 60.0
		var free := 6 - g
		for i in Season.RIVALS.size():
			var k := "r%d" % i
			dominion[k] = float(dominion[k]) + (free * float(Season.RIVALS[i]["share"]) + \
					(6.0 if i == 0 and not heart and free >= 2 else 0.0)) * delta / 60.0
		_gate_t += delta
		if _gate_t >= Season.GATE_RAID_EVERY:
			_gate_t = 0.0
			for id in sites.keys():
				var ri := Saga.raider(self)   # an alliance in truce does not come; one at war comes more often
				if ri >= 0 and (String(id).begins_with("gate") or id == "heart") and sites[id].get("held", false) \
						and randf() < Season.GATE_RAID_CHANCE and Saga.event_at(self, id) != "siege":
					sites[id]["held"] = false
					_lost(id, Season.RIVALS[ri]["name"])
	elif ph["id"] == "interregnum" and season_result.is_empty():
		Saga.crown(self)   # the Godwell Crown goes to whoever holds the Heart as Ascension ends
		_end_season()


const SITE_WORD := {"pass1": "An Outer Pass", "pass2": "An Inner Pass", "shrine": "A shrine", "gate": "A Gate", "heart": "The Heart"}

## A place you held was taken: the world map's toast, and a line in the day's "Land lost" letter (one a day, so a busy
## Ascension does not push the story out of the mail).
func _lost(id: String, who: String) -> void:
	site_lost.emit(id, Lang.f("Taken by: %s.", who))
	var line := "Lost"
	for k in SITE_WORD:
		if id.begins_with(k):
			line = SITE_WORD[k]
	line = Lang.k("%s  -  taken by: %s", [line, who])
	for m in mail:
		if m.get("kind", "") == "lost" and int(m["day"]) == day:
			m["text"] = "%s\n%s" % [m["text"], line]
			m["read"] = false
			changed.emit()
			return
	send_mail(Lang.k("Land lost"), Lang.k("What was taken from you today. March back and take it again.") + "\n" + line)["kind"] = "lost"


## The Interregnum: ranks by Dominion, rewards, and the Pantheon record.
func _end_season() -> void:
	var standing: Array = [["You", float(dominion["you"])]]
	for i in Season.RIVALS.size():
		standing.append([Season.RIVALS[i]["name"], float(dominion["r%d" % i])])
	standing.sort_custom(func(a, b): return a[1] > b[1])
	var rank := 1
	for i in standing.size():
		if standing[i][0] == "You":
			rank = i + 1
	var rw: Dictionary = Season.REWARDS[rank - 1]
	season_result = {"ranks": standing, "rank": rank, "reward": rw, "crown": saga.get("crown", "")}
	Saga.age_end(self, rank)
	if rank == 1 and not ascended.has(god_body):
		ascended.append(god_body)   # the Ascended look for this god, and a statue on the next Age's map
	var title := "%s of the %s" % [rw["title"], Season.AGES[age]["name"]]   # kept in English; shown through Lang
	send_mail(Lang.k("The %s ends", Season.AGES[age]["name"]), Lang.k(Season.VERDICT[rank], standing[0][0]) + "\n" + Lang.k("Your title: %s.", title),
			{"ichor": int(rw["ichor"])})
	titles.append(title)
	pantheon.append({"season": season, "age": age, "domain": domain, "god": god_body, "stage": stage(),
			"faith": faith_total, "rank": rank, "dominion": int(dominion["you"]), "title": title,
			"aspects": aspects.duplicate()})
	changed.emit()


## The next Age (GDD "What carries over"): champions, Ichor, speed-ups, titles and the Pantheon stay; the city,
## troops, research and the Godseed start again. The player chooses a god again.
func new_season() -> void:
	while not pass_open().is_empty():      # gifts climbed to and not taken
		take_pass(pass_open()[0][0], pass_open()[0][1])
	Store.end_pass()
	Missions.settle(self)   # a mission done and not claimed is paid with the old Age (Ichor, a champion, the banner)
	var keep := {"champs": champs, "ichor": ichor, "speedups": speedups, "pantheon": pantheon, "titles": titles,
			"champion": champion, "season": season + 1, "codex": codex, "keeper_xp": keeper_xp, "banner": banner,
			"ascended": ascended, "mail": mail, "_mail_id": _mail_id, "saga": Saga.carry(saga),
			"missions": Missions.carry(missions)}
	_reset()
	for k in keep:
		set(k, keep[k])
	age = Season.age_for(season)
	tut = -1
	playing = true
	save_game()


# ------------------------------------------------------------------------------------------------- champions

func champ(id: String) -> Dictionary:
	return champs.get(id, {})


## A talent of your lead champion (Garrison and Gathering talents work for the city).
func lead_talent(key: String) -> float:
	if not champs.has(champion):
		return 0.0
	return Champions.talent(champs[champion], key)


## Sets (or clears, with "") the second champion; it can't be the lead.
func set_second(id: String) -> String:
	if id == "" and second_home:
		second = ""
		changed.emit()
		return ""
	if id != "" and (not champs.has(id) or id == champion):
		return "Choose another champion than your lead."
	if not second_home:
		return "Your second champion is away with a march."
	second = id
	changed.emit()
	return ""


func learn_talent(id: String, t: String) -> String:
	var c := champ(id)
	if c.is_empty():
		return "Recruit first."
	if not c.has("talents"):
		c["talents"] = {}
	if Champions.talent_points(c) <= 0:
		return Lang.f("No talent points (one a level from level %d).", Champions.TALENT_FROM)
	if int(c["talents"].get(t, 0)) >= Champions.TALENT_MAX:
		return "Highest rank."
	c["talents"][t] = int(c["talents"].get(t, 0)) + 1
	changed.emit()
	return ""


func reset_talents(id: String, cost := 50) -> String:
	var c := champ(id)
	if c.is_empty() or c.get("talents", {}).is_empty():
		return "Nothing to reset."
	if ichor < cost:
		return Lang.f("Needs %d Ichor.", cost)
	ichor -= cost
	Store.spent()
	c["talents"] = {}
	changed.emit()
	return ""


## The champion unit's health and damage multipliers (level, stars, gear, Kinship).
func champ_power(id: String) -> Dictionary:
	if not champs.has(id):
		return {"hp": 1.0, "dmg": 1.0}
	return Champions.power(champs[id], UnitDefs.CHAMPIONS[id]["domain"] == domain)


func add_champion_xp(id: String, xp: int) -> void:
	if not champs.has(id):
		return
	var c: Dictionary = champs[id]
	c["xp"] = int(c["xp"]) + xp
	while int(c["lv"]) < Champions.MAX_LV and int(c["xp"]) >= Champions.xp_need(int(c["lv"])):
		c["xp"] = int(c["xp"]) - Champions.xp_need(int(c["lv"]))
		c["lv"] = int(c["lv"]) + 1
	changed.emit()


## "" when done, else why not.
func recruit(id: String) -> String:
	if champs.has(id):
		return "Already in your service."
	var cost: int = Champions.RECRUIT[UnitDefs.CHAMPIONS[id]["rarity"]]
	if sigils < cost:
		return Lang.f("Needs %d [Sigil|Sigils].", cost)
	sigils -= cost
	champs[id] = Champions.new_entry()
	unlock_lore("god_" + UnitDefs.CHAMPIONS[id]["domain"])
	changed.emit()
	return ""


func star_up(id: String) -> String:
	var c := champ(id)
	if c.is_empty():
		return "Recruit first."
	if int(c["stars"]) >= Champions.MAX_STARS:
		return "Five stars."
	var cost: int = Champions.STAR_COST[int(c["stars"])]
	if sigils < cost:
		return Lang.f("Needs %d [Sigil|Sigils].", cost)
	sigils -= cost
	c["stars"] = int(c["stars"]) + 1
	changed.emit()
	return ""


func forge_gear(id: String, slot: String) -> String:
	var c := champ(id)
	if c.is_empty():
		return "Recruit first."
	var t := int(c["gear"][slot]) + 1
	if t > 5:
		return "Highest tier."
	if level("forge") < Champions.forge_needed(t):
		return Lang.f("Needs Forge level %d.", Champions.forge_needed(t))
	var cost := Champions.gear_cost(t)
	if relics < int(cost["relics"]) or int(resources["ore"]) < int(cost["ore"]):
		return Lang.f("Needs %d Relics and %d Ore.", [cost["relics"], cost["ore"]])
	relics -= int(cost["relics"])
	resources["ore"] = int(resources["ore"]) - int(cost["ore"])
	c["gear"][slot] = t
	changed.emit()
	return ""


# ------------------------------------------------------------------------------------------- ichor, speed-ups

## Seconds left on a timer: "build:<id>", "research" or "training" (the whole queue).
func timer_left(target: String) -> float:
	if target == "research":
		return float(research_job.get("left", 0.0)) / bonus("build_speed") if not research_job.is_empty() else 0.0
	if target == "training":
		var t := 0.0
		for q in training:
			t += float(q["left"]) / (bonus("train_speed") * class_speed(q["type"]))
		return t
	var id := target.trim_prefix("build:")
	for j in build_queue:
		if j["id"] == id:
			return float(j["left"]) / bonus("build_speed")
	return 0.0


## Takes `secs` off a timer (the next tick finishes what reaches zero).
func _cut(target: String, secs: float) -> void:
	if target == "research" and not research_job.is_empty():
		research_job["left"] = float(research_job["left"]) - secs * bonus("build_speed")
	elif target == "training":
		training[0]["left"] -= secs * bonus("train_speed") * class_speed(training[0]["type"])
	else:
		var id := target.trim_prefix("build:")
		for j in build_queue:
			if j["id"] == id:
				j["left"] = float(j["left"]) - secs * bonus("build_speed")
	_tick_city(0.0)
	_tick_training(0.0)
	changed.emit()


func use_speedup(target: String, item: String) -> bool:
	if int(speedups.get(item, 0)) <= 0 or timer_left(target) <= 0.0:
		return false
	speedups[item] = int(speedups[item]) - 1
	_cut(target, SPEEDUPS[item])
	return true


## Ichor to finish a timer now: 1 a minute (at least 1).
func ichor_cost(target: String) -> int:
	return maxi(1, ceili(timer_left(target) / 60.0))


func ichor_week_left() -> int:
	if ichor_week != day / 7:
		return ICHOR_WEEK_MINS
	return maxi(0, ICHOR_WEEK_MINS - ichor_week_mins)


## "" when done, else why not.
func finish_with_ichor(target: String) -> String:
	var left := timer_left(target)
	if left <= 0.0:
		return "Nothing to finish."
	var cost := ichor_cost(target)
	if cost > ichor:
		return Lang.f("Not enough Ichor (%d needed).", cost)
	if cost > ichor_week_left():
		return "The weekly limit of 48 hours of finishing with Ichor is reached."
	if ichor_week != day / 7:
		ichor_week = day / 7
		ichor_week_mins = 0
	ichor -= cost
	Store.spent()
	ichor_week_mins += cost
	_cut(target, left + 1.0)
	return ""


func set_tut(step: int) -> void:
	tut = step
	tut_changed.emit(step)
	changed.emit()
	if playing:
		save_game()


## Adds a Codex page once (a toast on the world map says so).
func unlock_lore(id: String) -> void:
	if Lore.PAGES.has(id) and not codex.has(id):
		codex.append(id)
		codex_unlocked.emit(id)


func set_domain(dm: String) -> void:
	unlock_lore("god_" + dm)
	if dm != domain:
		aspects = {}
		ranks = {}
		power_ready = {}
	domain = dm
	god_body = UnitDefs.DOMAINS[dm]["bodies"][0]
	changed.emit()


## Before Awakened the body is only a wish and changes freely; then the first choice holds (a Rite of Rebirth
## swaps it). Returns false when it holds.
func set_god_body(b: String) -> bool:
	if stage() >= 2:
		if body_picked:
			return false
		body_picked = true
	god_body = b
	changed.emit()
	return true


## Rite of Rebirth (GDD: one free a season): swaps one pick for the other of its pair. Stage 2 is the body.
func rebirth(st: int) -> bool:
	if rebirths <= 0 or stage() < st:
		return false
	if st == 2:
		if not body_picked:
			return false
		var bodies: Array = UnitDefs.DOMAINS[domain]["bodies"]
		god_body = bodies[1 - maxi(0, bodies.find(god_body))]
	elif aspects.has(st):
		aspects[st] = 1 - int(aspects[st])
	else:
		return false
	rebirths -= 1
	changed.emit()
	return true


## Whose voice lines to play: the god's body once it is Awakened (a Seed or Sapling has none yet).
func voice_body() -> String:
	return god_body if stage() >= 2 else ""


func god_name() -> String:
	return UnitDefs.GODS[god_body]["name"]


# ------------------------------------------------------------------------------------------------- training

func train(type: String, n: int = 1) -> int:
	if not unlocked(type):
		return 0
	var done := 0
	for i in n:
		if not spend(cost_of(type), 1, "spent training"):
			break
		training.append({"type": type, "left": 0.3 if tut >= 0 and Tutorial.instant_train(tut) \
				else timer_cap(float(COST[type]["time"]))})
		done += 1
	changed.emit()
	if done > 0:
		note("train", done)
	return done


func _tick_training(delta: float) -> void:
	if training.is_empty() or (starving() and delta > 0.0):
		return
	training[0]["left"] -= delta * bonus("train_speed") * class_speed(training[0]["type"])
	while not training.is_empty() and training[0]["left"] <= 0.0:
		var over: float = -float(training[0]["left"]) / (bonus("train_speed") * class_speed(training[0]["type"]))
		var t: String = training.pop_front()["type"]
		army[t] += 1
		_trained[t] = int(_trained.get(t, 0)) + 1
		if not training.is_empty():  # a speed-up's leftover time carries on to the next troop
			training[0]["left"] -= over * bonus("train_speed") * class_speed(training[0]["type"])
		changed.emit()
	if training.is_empty():   # one message for the whole queue, however many batches it was
		var units := _trained
		_trained = {}
		training_done.emit(units)


var _trained := {}   # troops out of the running queue (not saved: what was trained while you were away is on the welcome-back card)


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
		add({"faith": n * SHRINE_FAITH}, "shrines")


## Fills a field to its size when it is new or has just respawned.
func init_site(id: String, amount: int) -> void:
	var s := site_state(id)
	if s["alive"] and int(s["amount"]) <= 0:
		s["amount"] = amount


## Seconds until the game's next day.
func to_tomorrow() -> float:
	return maxf(1.0, DAY_LENGTH - _day_t)


## Has the Behemoth of the Heartlands been beaten today? It stays down until the next day (23 Dec 2026; it stood up
## again every 7.5 minutes, 21 Relics and 17 Sigils a time). Wandering Behemoths (Saga) and the one that walks with the
## Tide's last horde are apart from it: they neither wait for it nor put it down.
func behemoth_down() -> bool:
	return not site_state(BEHEMOTH)["alive"]


func _tick_sites(delta: float) -> void:
	for id in sites:
		var s: Dictionary = sites[id]
		if not s["alive"]:
			if s.has("down_day"):   # the Behemoth: down until tomorrow, whatever the clock did
				s["respawn"] = 0.0 if int(s["down_day"]) != day else to_tomorrow()
			else:
				s["respawn"] -= delta
			if s["respawn"] <= 0.0:
				s["alive"] = true
				s.erase("down_day")
				# a field grows back whole at once: the world map fills fields only as it opens, so one that grew back
				# under an open map (or while you were away) stood there with 0 and sent gatherers home empty-handed
				s["amount"] = int(WorldGen.island().site(id).get("size", 0)) if "_node" in String(id) else 0
				changed.emit()


# ------------------------------------------------------------------------------------------------- marches

## Sends troops (and optionally the hero) from home along `path` (world XZ points, home first).
## kind: "gather" (target field) or "attack" (target camp).
func send_march(kind: String, target: String, units: Dictionary, with_hero: bool, path: PackedVector2Array,
		info: Dictionary = {}) -> Dictionary:
	if marches.size() >= march_slots() or path.size() < 2:
		return {}
	var total := 0
	for t in units:
		total += int(units[t])
		if army.get(t, 0) < int(units[t]):
			return {}
	if total == 0 and not with_hero and kind != "scout":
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
	if champ != "" and second != "" and second != champ and second_home and champs.has(second):
		second_home = false
		m["second"] = second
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
	# a wandering Behemoth or a caravan rests there whether the lair is cleared or the field empty (the march turned back
	# from it when an earlier one had just beaten the lair; QA 23 Dec 2026)
	if not s["alive"] and not m.get("info", {}).get("event", "") in ["wander", "caravan"]:
		m["phase"] = "back"  # somebody else got there first / it respawns later
		march_arrived.emit(m)
		return
	if fight_over(m):
		m["phase"] = "back"  # another march of yours took it
		march_arrived.emit(m)
		return
	if m["kind"] == "scout":
		scouted[m["target"]] = clock + SCOUT_FRESH
		m["phase"] = "back"
		march_arrived.emit(m)
		return
	if m["kind"] == "gather":
		var cap := 0
		for t in m["units"]:
			cap += CARRY.get(t, 0) * int(m["units"][t])
		cap = int(cap * bonus("gather") * (1.0 + pv("overgrowth") if has_effect("overgrowth", m["target"]) else 1.0) * \
				(1.0 + lead_talent("carry")))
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


## Is there nothing left to fight where this march stands? (Another march of yours cleared or took the place first:
## two that arrive while you are away both wait for their battle.)
func fight_over(m: Dictionary) -> bool:
	var s := site_state(m["target"])
	var ev: String = m.get("info", {}).get("event", "")
	if ev in ["siege", "wander", "caravan"]:   # a siege is broken at a place you hold; a wanderer or caravan that left
		return Saga.event_at(self, m["target"]) != ev   # (or was beaten by your first march) is not fought again
	return m["kind"] == "attack" and (not s["alive"] or s.get("held", false))


func _home(m: Dictionary) -> void:
	for t in m["units"]:
		army[t] += int(m["units"][t])
	if m.get("champion", "") != "":
		champion_home = true
	if m.get("second", "") != "":
		second_home = true
	if m["hero"]:
		if m.get("hero_down", false):
			hero_recover = HERO_RECOVERY
		else:
			hero_home = true
	add(m["loot"], "march " + String(m["kind"]))
	if m["kind"] == "gather":
		var got := 0
		for r in RES:
			got += maxi(0, int(m["loot"].get(r, 0)))
		if got > 0:
			note("gather", got)
	marches.erase(m)
	if tut == Tutorial.MARCHING and m["kind"] == "attack" and int(m["loot"].get("faith", 0)) > 0:
		tut_faith = int(m["loot"]["faith"])
		set_tut(Tutorial.FAITH)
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
	if m["info"].get("site_kind", "lair") == "lair":
		level = Saga.lair_level(self, m["target"], level)   # the Tide, a Hollow wave over its sector
	pending_battle = {
		"march_id": m["id"], "camp": m["target"], "level": level, "biome": m["info"].get("biome", "grass"),
		"site_kind": m["info"].get("site_kind", "lair"), "name": m["info"].get("name", ""),
		"tier": m["info"].get("tier", 1),
		"player": m["units"].duplicate(), "hero": m["hero"],
		"enemy": lord_army(level) if m["info"].get("site_kind", "") == "city" else guards(level, m["info"].get("site_kind", "lair")),
		"champion": m.get("champion", ""), "second": m.get("second", ""),
		"foe_mods": site_mod(m["target"]), "army_mods": army_mods(m.get("champion", "")),
		"left": _left_of(m.get("fought", {}), m["units"]),
	}
	var ev: String = m["info"].get("event", "")
	if ev != "":   # a map event: a wandering Behemoth, a caravan, a siege, a ruin's deep vault (Saga)
		var eb := Saga.event_battle(self, ev, m["target"], int(m["info"].get("level", 1)))
		if not eb.is_empty():
			pending_battle["event"] = ev
			for k in eb:
				pending_battle[k] = eb[k]
	if m.has("fought") and pending_battle["site_kind"] == "behemoth" and ev == "":
		# closed in the middle and opened on another day: it goes on against the Behemoth it began with (another one
		# was not among those left standing, so the fight was won with nobody in it)
		var foe: Dictionary = pending_battle["enemy"]
		for b in UnitDefs.BEHEMOTHS:
			if m["fought"].get("foes", {}).has(b) and not foe.has(b):
				foe.erase(UnitDefs.behemoth_today())
				foe[b] = 1
	HollowKin.apply(self, pending_battle, m.get("kin", {}) if m.has("fought") else {})   # today's brood and chief at a lair
	var am: Dictionary = pending_battle["army_mods"]
	am["breach"] = breach(m["units"], m["hero"])
	# Judgment knocks out part of the garrison (never the boss)
	var ko: float = pending_battle["foe_mods"].get("knockout", 0.0)
	if ko > 0.0:
		var e: Dictionary = pending_battle["enemy"]
		for t in e:
			if not UnitDefs.HOLLOW.get(t, {}).get("boss", false):
				e[t] = maxi(0, int(e[t]) - int(round(int(e[t]) * ko)))


## How much of a place's walls a march breaks (0..1): its siege, and half of them where the Kilnwalker fights.
func breach(units: Dictionary, with_god: bool) -> float:
	return minf(1.0, UnitDefs.breach(units, 1.05 if level("greatforge") > 0 else 1.0) + (av("kilnwalker") if with_god else 0.0))


## Where the fallen of a battle go. Each of them goes to one place only, so no battle gives back more than was sent:
## first those who walk home with the march (Gravekeeper, and Deathless under Eclipse; returned, the caller adds them),
## then the Hospital, and the rest are dead. GDD "Losses and healing": in Hollow hunts every loss is wounded; defending
## your city, every loss while the Hospital has room; in field battles (Passes, shrines, the Godwell, rival lords) 60%,
## while it has room.
func _settle_losses(lost: Dictionary, kind: String) -> Dictionary:
	var back := 0.0 if kind == "defend" else av("gravekeeper") + (av("deathless") if has_effect("eclipse") else 0.0)
	var walk := {}
	var dead := {}
	var room := hospital_room()
	for t in lost:
		var n := int(lost[t])
		var up := mini(n, int(round(n * back)))
		if up > 0:
			walk[t] = up
		var w := n - up
		if kind not in ["lair", "ruin", "behemoth"]:
			w = mini(w, mini(room, n if kind == "defend" else int(round(n * 0.6))))
		if w > 0:
			wounded[t] = int(wounded.get(t, 0)) + w
			room = maxi(0, room - w)
		if n - up - w > 0:
			dead[t] = n - up - w
	last_battle = {"lost": lost, "dead": dead, "at": clock}
	return walk


## Called by the battle when it ends. survivors: troops of ours still alive by type.
## What a won battle pays, for the victory card: the same numbers finish_battle gives (it changes nothing). {} where the
## prize is settled elsewhere (a defence, the Saga's events).
func spoils(pb: Dictionary) -> Dictionary:
	if pb.get("defend", false) or pb.has("event"):
		return {}
	var kind: String = pb.get("site_kind", "lair")
	var lv := int(pb.get("level", 1))
	var out := {}
	match kind:
		"pass", "shrine", "gate", "heart":
			out = {"faith": 20 + 5 * lv, "sigils": 2 + lv / 4, "relics": 4}
		"ruin":
			return ruin_loot(lv)
		"city":
			return lord_loot(lv)
		_:
			out = behemoth_loot(lv) if kind == "behemoth" else loot(lv, kind)
			if kind == "behemoth" and Events.behemoth_raid(event_clock if event_clock >= 0.0 else Time.get_unix_time_from_system()):
				for r in out:
					out[r] = int(int(out[r]) * Events.BEHEMOTH_RAID)
	if has_aspect("ashcaller"):
		out["faith"] = int(out["faith"] * (1.0 + av("ashcaller")))
	if kind in ["pass", "shrine", "gate", "heart"]:
		return out
	if pb.get("brood", "") != "":
		for r in out:
			out[r] = int(int(out[r]) * float(HollowKin.BROODS[pb["brood"]]["loot"]))
	if not pb.get("chief", {}).is_empty():
		for r in HollowKin.CHIEF_LOOT:
			out[r] = int(out.get(r, 0)) + int(HollowKin.CHIEF_LOOT[r])
	var m := march_by_id(pb.get("march_id", -1))
	var lk := Saga.bonus(self, "loot") * (Saga.wave_loot(self, m["target"]) if not m.is_empty() else 1.0)
	if lk != 1.0:
		for r in out:
			out[r] = int(int(out[r]) * lk)
	return out


func finish_battle(victory: bool, survivors: Dictionary, hero_alive: bool) -> void:
	if pending_battle.get("defend", false):
		_finish_defence(victory, survivors, hero_alive)
		return
	var m := march_by_id(pending_battle.get("march_id", -1))
	if not m.is_empty():
		var kept := {}
		var lost := {}
		for t in m["units"]:
			kept[t] = mini(int(m["units"][t]), int(survivors.get(t, 0)))
			if int(m["units"][t]) > kept[t]:
				lost[t] = int(m["units"][t]) - kept[t]
		m["units"] = kept
		m.erase("fought")
		m.erase("kin")
		var walk := _settle_losses(lost, pending_battle.get("site_kind", "lair"))
		for t in walk:
			m["units"][t] += walk[t]
		if m["hero"] and not hero_alive:
			m["hero_down"] = true
		if victory:
			var kind_won: String = pending_battle.get("site_kind", "lair")
			for e in pending_battle.get("enemy", {}):
				unlock_lore(e)   # each kind of Hollow the first time you beat it
			if kind_won == "pass":
				unlock_lore("godwell")
			elif kind_won == "ruin":
				for tb in Lore.TABLETS:
					if not codex.has(tb):
						unlock_lore(tb)
						break
			note("capture" if kind_won in ["pass", "shrine"] else "battle")   # (the weekly events count every battle)
			if Saga.is_lair(pending_battle):
				note("hunt")   # Rites, missions, Labours, Orders, sagas and vows that ask for Hollow lairs
			if pending_battle.get("champion", "") != "":
				note("champion_win")
			var s := site_state(m["target"])
			Saga.battle_won(self, pending_battle)
			match "event" if pending_battle.has("event") else pending_battle.get("site_kind", "lair"):
				"event":
					m["loot"] = Saga.event_loot(self, pending_battle)
				"pass", "shrine", "gate", "heart":
					s["held"] = true  # held for your alliance: a Pass lets marches through, a shrine pays Faith
					pending_fx.append([m["target"], pending_battle.get("site_kind", "pass")])
					m["loot"] = {"faith": 20 + 5 * int(pending_battle["level"]), "sigils": 2 + int(pending_battle["level"]) / 4,
							"relics": 4}
					if has_aspect("ashcaller"):
						m["loot"]["faith"] = int(m["loot"]["faith"] * (1.0 + av("ashcaller")))
				"ruin":
					s["alive"] = false
					s["respawn"] = RUIN_RESPAWN
					m["loot"] = ruin_loot(int(pending_battle["level"]))
				"city":
					s["alive"] = false
					s["respawn"] = CITY_RESPAWN
					m["loot"] = lord_loot(int(pending_battle["level"]))
					note("lord_win")
				_:
					s["alive"] = false
					if pending_battle.get("site_kind") == "behemoth":
						s["down_day"] = day
						s["respawn"] = to_tomorrow()
					else:
						s["respawn"] = LAIR_RESPAWN * float(Season.AGES[age].get("respawn", 1.0)) * \
								(Season.TIDE_RESPAWN if Season.is_phase(day, "tide") else 1.0)
					m["loot"] = behemoth_loot(int(pending_battle["level"])) if pending_battle.get("site_kind") == "behemoth" \
							else loot(pending_battle["level"], pending_battle.get("site_kind", "lair"))
					if pending_battle.get("site_kind") == "behemoth" and Events.behemoth_raid(
							event_clock if event_clock >= 0.0 else Time.get_unix_time_from_system()):
						for r in m["loot"]:   # the weekend's Behemoth Raid
							m["loot"][r] = int(int(m["loot"][r]) * Events.BEHEMOTH_RAID)
					if has_aspect("ashcaller"):
						m["loot"]["faith"] = int(m["loot"]["faith"] * (1.0 + av("ashcaller")))
					m["loot"] = HollowKin.loot(self, pending_battle, m["loot"])
					var lk := Saga.bonus(self, "loot") * Saga.wave_loot(self, m["target"])
					if lk != 1.0:   # the Age's events, titles, shrine blessings, a Hollow wave
						for r in m["loot"]:
							m["loot"][r] = int(int(m["loot"][r]) * lk)
		var led: String = pending_battle.get("champion", "")
		if led != "":
			add_champion_xp(led, Champions.battle_xp(int(pending_battle.get("level", 1)), victory))
		var sec: String = pending_battle.get("second", "")
		if sec != "":  # the second learns at half the rate
			add_champion_xp(sec, Champions.battle_xp(int(pending_battle.get("level", 1)), victory) / 2)
		m["phase"] = "back"
		if tut == Tutorial.MARCHING and not victory:
			set_tut(Tutorial.HUNT)   # try again (the lair is still there)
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
	return Lang.f("Day %d  \u00b7  %s  \u00b7  %d [troop|troops] at home", [int(d.get("day", 1)), UnitDefs.STAGES[st], n])


func save_game() -> void:
	var d := {"version": SAVE_VERSION, "time": Time.get_unix_time_from_system()}
	for k in SAVED:
		d[k] = get(k)
	var fought := _fought_now()
	if not fought.is_empty() and not pending_battle.get("defend", false):
		d["marches"] = marches.duplicate(true)
		for m in d["marches"]:
			if m["id"] == pending_battle["march_id"]:
				m["fought"] = fought
				# the brood and chief it was fighting, not the ones a lair holds on the day it is opened again
				m["kin"] = {"brood": pending_battle.get("brood", ""), "chief": pending_battle.get("chief", {}).duplicate()}
	if pending_battle.get("defend", false):
		# A defence is being fought: the whole home army stands in pending_battle, which is not saved. Save it back at
		# home with the attackers at the gates: back within BATTLE_WAITS you fight on from where it stood, later your
		# garrison has fought it out.
		d["army"] = army.duplicate()
		for t in pending_battle["player"]:
			d["army"][t] = int(d["army"].get(t, 0)) + int(pending_battle["player"][t])
		d["raid"] = {"lord": pending_battle["camp"], "name": pending_battle["lord_name"],
				"level": pending_battle["level"], "army": pending_battle["enemy"].duplicate(), "arrive": clock + BATTLE_WAITS}
		if not fought.is_empty():
			d["raid"]["fought"] = fought
	var f := FileAccess.open(SAVE_PATH + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("save failed: %s" % FileAccess.get_open_error())
		return
	f.store_buffer(var_to_bytes(d))   # not var_to_str: it keeps 6 digits of a float, over an hour off in a unix time
	f.close()
	DirAccess.rename_absolute(SAVE_PATH + ".tmp", SAVE_PATH)


## How long a defence waits for you when the app is closed in the middle of it (a phone call), s.
const BATTLE_WAITS := 600.0
## The battlefield's account of the battle on screen (Battlefield._state); not valid when none is open.
var battle_state := Callable()


## The battle on screen as it stands, {} when there is none: {mine, foes: {type: [how many, share of health]}, hero,
## champ, second: share of health, sent}. A battle the app is closed in goes on from here.
func _fought_now() -> Dictionary:
	if pending_battle.is_empty():
		return {}
	var f: Dictionary = battle_state.call() if battle_state.is_valid() else pending_battle.get("left", {}).duplicate(true)
	if not f.is_empty():
		f["sent"] = pending_battle["player"].duplicate()
	return f


func _read_save() -> Dictionary:
	if not has_save():
		return {}
	var b := FileAccess.get_file_as_bytes(SAVE_PATH)
	if b.size() < 8:
		return {}
	# saves from before 16 Dec 2026 are text
	var v: Variant = str_to_var(b.get_string_from_utf8()) if b[0] == 0x7B else bytes_to_var(b)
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
	if not d.has("codex"):
		codex = Lore.START.duplicate()
		codex.append("god_" + domain)
	if not d.has("champs"):  # saves from before champions grew: keep the champion they had
		champs = {champion: Champions.new_entry()}
	saga = Saga.fix(saga)    # saves from before 18 Dec 2026 have none
	missions = Missions.fix(d.get("missions", {}), self)   # saves from before 22 Dec 2026: the chapter reached
	Saga.ease_hunts(self)
	var bh: Dictionary = sites.get(BEHEMOTH, {})
	if not bh.is_empty() and not bh["alive"] and not bh.has("down_day"):   # beaten before 23 Dec 2026, when it was back
		bh["alive"] = true                                                # within 7.5 minutes: it is back now
		bh["respawn"] = 0.0
	if tut == Tutorial.DONE:   # closed on "Your realm is yours" (its gift is paid): the tutorial is over (QA 21 Dec 2026)
		tut = -1
	pending_battle = {}
	var raw_away := Time.get_unix_time_from_system() - float(d.get("time", 0.0))
	return_gift = {}
	away_owed = maxf(0.0, away_owed) + maxf(0.0, raw_away)
	settle_away()
	if raid.has("fought"):   # back in time: the battle goes on at once
		raid["arrive"] = clock
	playing = true
	new_realm = false
	Notify.cancel()
	return true


## Plays the time the realm is owed (since the save, or while the app slept in the background). The world map and
## the city call it as they open, so a battle that was on screen when the app slept is finished first.
func settle_away() -> void:
	if away_owed <= 0.0:
		return
	var raw := away_owed
	away_owed = 0.0
	if raw >= Events.RETURN_AFTER:  # GDD Comebacks: a Return Gift after 3 days or more away
		return_gift = Events.RETURN_GIFT.duplicate()
		add(return_gift, "gift")
	_play_away(minf(raw, MAX_AWAY))


func new_game() -> void:
	_reset()
	ichor = Store.bought_ichor      # what was paid for and not spent yet is not lost with the old realm
	buildings = Buildings.TUTORIAL_START.duplicate()   # the tutorial builds the Farm and Barracks
	champion = Tutorial.first_champion(domain)
	champs = {champion: Champions.new_entry()}
	tut = 0
	playing = true
	new_realm = false
	away_report = {}
	Notify.cancel()
	save_game()


## Advances everything by `secs` of time away, in 1 s steps up to 2 hours and longer ones after that
## (at most AWAY_STEPS; 36 s for 3 days), day by day so the season's phases and gates keep the calendar. Quiet: no
## autosaves, and no signals to a scene that is open (it is rebuilt afterwards); raids are fought by the garrison.
func _play_away(secs: float) -> void:
	if secs >= 60.0:
		away_report = {}
	var res0 := resources.duplicate()
	var army0 := army.duplicate()
	var faith0 := faith_total
	var was_playing := playing
	var was_ui := defence_ui
	var was_blocked := is_blocking_signals()
	playing = false
	defence_ui = false
	set_block_signals(true)
	var left := secs
	var step := maxf(1.0, secs / AWAY_STEPS)
	while left > 0.0:
		var dt := minf(left, step)
		left -= dt
		_process(dt)
		_day_t += dt
		if _day_t >= DAY_LENGTH:
			_day_t -= DAY_LENGTH
			day += 1
	_trained = {}
	set_block_signals(was_blocked)
	defence_ui = was_ui
	playing = was_playing
	if secs < 60.0:
		return   # a glance at another app: no "Welcome back"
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
		if what == NOTIFICATION_APPLICATION_PAUSED and _paused_at <= 0.0:
			_paused_at = Time.get_unix_time_from_system()
		save_game()
		Notify.deliver(self)
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		Notify.cancel()
		if what == NOTIFICATION_APPLICATION_RESUMED and _paused_at > 0.0:
			_resume(Time.get_unix_time_from_system() - _paused_at)
			_paused_at = 0.0


## The app is back in front without having been closed. Godot does not run in the background and does not count
## that time in _process, so it is played here; in a battle it waits until the world map or the city opens.
func _resume(slept: float) -> void:
	away_owed += maxf(0.0, slept)
	var sc := get_tree().current_scene
	if sc == null or not sc.name in ["WorldMap", "City"] or not pending_battle.is_empty():
		return
	var show := away_owed >= 60.0
	settle_away()
	save_game()
	if show:
		get_tree().reload_current_scene()   # shows "Welcome back" and what has changed
	else:
		changed.emit()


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
	return _bonus(key) * (Saga.bonus(self, key) if key != "regen" else 1.0)


func _bonus(key: String) -> float:
	match key:
		"attack":
			return (1.0 + tech("drill") + tech("emberforged")) * (1.0 + av("warbrand")) * (1.0 + pv("warfire") if has_effect("warfire") else 1.0) * \
					(1.0 + av("radiant")) * \
					(1.0 + av("greencrown") if has_effect("worldtree") else 1.0)
		"defence":
			return float(Season.AGES[age].get("defence", 1.0)) * (1.0 - tech("plate") - tech("shroud")) * (1.0 - av_or("bulwark", "sunwardshield") if has_effect("sunwardshield") else 1.0) * (1.0 - float(Divine.amounts("worldsmith")[0]) if has_effect("worldsmith") else 1.0)
		"regen":
			return (pv("thornwall") * (2.0 if has_aspect("bloomward") else 1.0) if has_effect("thornwall") else 0.0) + \
					(pv("worldtree", 1) if has_effect("worldtree") else 0.0)
		"march":
			return (1.0 + lead_talent("march")) * (1.0 + tech("roads") + tech("currents")) * (1.1 if level("stormharbor") > 0 else 1.0) * \
					(1.0 + av("wavecaller")) * (1.0 + pv("stormroad") if has_effect("stormroad") else 1.0)
		"gather":
			return float(Season.AGES[age].get("gather", 1.0)) * (1.0 + lead_talent("gather")) * (1.0 + tech("harvest")) * (1.0 + av("pearlkeeper")) * (1.0 + av("harvestheart")) * \
					(1.0 + pv("edict") if has_effect("edict") else 1.0) * \
					(1.0 + av("wildbloom") if has_effect("overgrowth") else 1.0)
		"train_speed":
			return (1.0 + av("magistrate")) * (1.0 + pv("edict") if has_effect("edict") else 1.0)
		"build_speed":
			return (1.0 + tech("masonry") + tech("gildedlaw")) * (1.0 + av("magistrate", 1)) * \
					(1.0 + pv("edict") if has_effect("edict") else 1.0)
		"production":
			return (1.0 + lead_talent("production")) * (1.0 + tech("husbandry") + tech("deeproots")) * (1.0 + av("harvestheart", 1) + av("pearlkeeper", 1))
		"faith":
			return float(Season.AGES[age].get("faith", 1.0)) * (1.0 + tech("devotion")) * (1.0 + pv("worldtree") if has_effect("worldtree") else 1.0) * (1.0 + av("arbiter") if has_effect("edict") else 1.0)
	return 1.0


func march_speed(m: Dictionary) -> float:
	if m["kind"] == "scout":
		return 2.5 * (1.0 + 0.05 * level("watchtower")) * bonus("march")
	var k := bonus("march")
	if m.get("hero", false):
		k *= 1.0 + av("leviathan")
	return k


## Training cost with Aspect discounts (Forgeheart: 10% less Ore).
func cost_of(t: String) -> Dictionary:
	var c: Dictionary = COST[t]
	if has_aspect("forgeheart") and c.has("ore"):
		c = c.duplicate()
		c["ore"] = int(round(int(c["ore"]) * (1.0 - av("forgeheart", 1))))
	return c


## What the powers do to the Hollow of a site in its next battle: def (0.85 = they take 15% more damage), hp (health x), dmg (damage x),
## speed (movement x), unaware (s standing still), knockout (share removed before the battle).
func site_mod(site_id: String) -> Dictionary:
	var m := {"def": 1.0, "hp": 1.0, "dmg": 1.0, "speed": 1.0, "unaware": 0.0, "knockout": 0.0}
	if has_effect("meteorbrand", site_id):
		m["def"] *= 1.0 - pv("meteorbrand")
		m["hp"] *= 1.0 - av("pyrelord")
	if has_effect("cataclysm", site_id):
		m["hp"] *= 1.0 - av_or("suneater", "cataclysm")
	if has_effect("tidalsurge", site_id):
		m["speed"] *= 1.0 - pv("tidalsurge")
		m["dmg"] *= 1.0 - pv("tidalsurge", 1)
		m["hp"] *= 1.0 - av("deepcrown")
		m["dmg"] *= 1.0 - av("skyrender")
	if has_effect("eclipse", site_id):
		m["dmg"] *= 1.0 - av_or("endlessnight", "eclipse")
	if has_effect("stormroad"):
		m["speed"] *= 1.0 - av("undertow")
		m["dmg"] *= 1.0 - av("undertow", 1)
	if has_effect("judgment", site_id):
		m["knockout"] = av_or("highsun", "judgment")
	if has_effect("fogbank"):
		m["unaware"] = av_or("maelstrom", "fogbank")
	if has_effect("veilstep"):
		m["unaware"] = av_or("nightveil", "veilstep")
	m["unaware"] = maxf(m["unaware"], av("whisperer"))
	return m


## Bonuses for your army in a battle (read by the battlefield at its start).
func army_mods(led_by: String = "") -> Dictionary:
	var cb := Champions.march_bonus(champs[led_by]) if champs.has(led_by) else {"attack": 0.0, "defence": 0.0}
	return {"attack": bonus("attack") * (1.0 + cb["attack"]), "defence": bonus("defence") * (1.0 - cb["defence"]),
			"regen": bonus("regen"),
			"heal_now": av("dawnbringer") if not effects.filter(func(e): return e["id"] == "judgment").is_empty() else 0.0,
			"arc_dmg": 1.0 + av("wavecaller", 1),
			"cav_hp": 1.0 + av("beastfriend"), "inf_def": 1.0 + av("shieldbearer"),
			"god_dmg": 1.0 + av("flameborn") + av("reaper"),
			"god_dmg_hollow": 1.0 + av("huntmother"),
			"god_def": 1.0 - av("elderwood") - av("sunknight"),
			"god_hidden": av("wraithlord"),
			"siege_dmg": 1.05 if level("greatforge") > 0 else 1.0}


## "locked" (stage too low), "ready" or "wait" (recharging).
func power_state(id: String) -> String:
	if stage() < int(Divine.POWERS[id]["stage"]):
		return "locked"
	if is_wounded():
		return "wounded"
	return "ready" if clock >= float(power_ready.get(id, 0.0)) else "wait"


func power_wait(id: String) -> float:
	return maxf(0.0, float(power_ready.get(id, 0.0)) - clock)


## Casts a power. target: the site dictionary for targeted powers (with "id" and "pos"), `area_sites` the ids of
## the Hollow sites inside its area. Returns "" when cast, else why not.
## Power ranks 2-5, bought with Faith after Ascendant (GDD Balance: 100,000 / 200,000 / 350,000 / 550,000 Faith;
## each rank +10% effect and -10% recharge).
const RANK_COST := [0, 0, 100000, 200000, 350000, 550000]


func power_rank(id: String) -> int:
	return int(ranks.get(id, 1))


## The effect scale of a power at its rank (1.0 at rank 1, 1.4 at rank 5).
func pw(id: String) -> float:
	return 1.0 + 0.1 * (power_rank(id) - 1)


## Number `i` of a power's effect at its rank (Divine.POWERS "amt").
func pv(id: String, i := 0) -> float:
	return float(Divine.POWERS[id]["amt"][i]) * pw(id)


## Number `i` of an Aspect you have, else 0 (Divine.ASPECTS "amt").
func av(id: String, i := 0) -> float:
	return float(Divine.amounts(id)[i]) if has_aspect(id) else 0.0


## A power's effect, with the number of the Aspect that replaces it when you have that.
func av_or(aspect_id: String, power_id: String) -> float:
	return av(aspect_id) * pw(power_id) if has_aspect(aspect_id) else pv(power_id)


## How long a power lasts for you (s), with the Aspects that stretch it.
func power_secs(id: String) -> float:
	var longer: Array = {"fogbank": ["maelstrom", 2.0], "worldtree": ["worldroot", 2.0], "eclipse": ["endlessnight", 1.5],
			"sunwardshield": ["bulwark", 1.5]}.get(id, ["", 1.0])
	return Divine.duration_secs(id) * (float(longer[1]) if longer[0] != "" and has_aspect(longer[0]) else 1.0)


## How long a power recharges for you (s): Aspect, research, rank and the Age's rule.
func power_recharge(id: String) -> float:
	return Divine.recharge_secs(id, has_aspect("tempest")) * (1.0 - tech("litany")) * (1.0 - 0.1 * (power_rank(id) - 1)) * \
			float(Season.AGES[age].get("recharge", 1.0))


## Why the next rank can't be bought ("" = it can).
func rank_block(id: String) -> String:
	var r := power_rank(id)
	if r >= 5:
		return "Highest rank."
	if stage() < 4:
		return "Ranks open at Ascendant."
	if not Divine.POWERS.has(id) or Divine.POWERS[id]["domain"] != domain:
		return "Not your god's power."
	if int(resources["faith"]) < RANK_COST[r + 1]:
		return Lang.f("Needs %d Faith.", RANK_COST[r + 1])
	return ""


func buy_rank(id: String) -> String:
	var why := rank_block(id)
	if why != "":
		return why
	var r := power_rank(id)
	spend({"faith": RANK_COST[r + 1]}, 1, "spent power ranks")
	ranks[id] = r + 1
	changed.emit()
	return ""


func cast_power(id: String, target: Dictionary = {}, area_sites: Array = []) -> String:
	var p: Dictionary = Divine.POWERS[id]
	match power_state(id):
		"locked":
			return Lang.f("%s wakes at %s.", [p["name"], UnitDefs.STAGES[int(p["stage"])]])
		"wounded":
			return "Your god is Wounded and cannot cast."
		"wait":
			return Lang.f("%s is recharging.", p["name"])
	var secs := power_secs(id)
	match id:
		"overgrowth":
			var s := site_state(target["id"])
			s["alive"] = true
			s["respawn"] = 0.0
			s["amount"] = int(target.get("size", 0))
		"gravecall":
			if last_battle.is_empty() or clock - float(last_battle["at"]) > 60.0 * Divine.GRAVE_MINS * Divine.DURATION_SCALE:
				return Lang.f("No battle ended in the last %d minutes.", int(Divine.GRAVE_MINS * Divine.DURATION_SCALE))
			var share := av_or("soulbinder", "gravecall")
			var n := 0
			for t in last_battle["lost"]:
				# the dead rise first; where too few died, the wounded get up from their beds
				var k := int(ceil(int(last_battle["lost"][t]) * share))
				var up := mini(k, int(last_battle.get("dead", last_battle["lost"]).get(t, 0)))
				var beds := mini(k - up, int(wounded.get(t, 0)))
				if beds > 0:
					wounded[t] -= beds
					if wounded[t] <= 0:
						wounded.erase(t)
				k = up + beds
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
		effects.append({"id": "worldsmith", "until": clock + 60.0 * Divine.WORLDSMITH_MINS * Divine.DURATION_SCALE})
	power_ready[id] = clock + power_recharge(id)
	note("power")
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


## A third builder for the realm's first hour (NOVICE_SECS of game time): the new player's waits while two builders
## were busy were 2-3.5 minutes (pacing_sim FIRST_HOUR=1 CITY=1).
const NOVICE_SECS := 3600.0


func builders() -> int:
	if clock < NOVICE_SECS and int(season) <= 1:
		return 3
	return 2 if day <= 7 or Store.extra_builder() else 1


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
	return maxi(0, int(15 * level("hospital") * (1.0 + lead_talent("hospital"))) - n)


func in_queue(id: String) -> bool:
	for j in build_queue:
		if j["id"] == id:
			return true
	return false


## Why `id` can't be raised a level now ("" = it can).
func build_block(id: String) -> String:
	var d: Dictionary = Buildings.DEFS[id]
	if d.has("domain") and d["domain"] != domain:
		return Lang.f("%s only", UnitDefs.DOMAINS[d["domain"]]["name"])
	if stage() < int(d["stage"]):
		return Lang.f("Opens at %s", UnitDefs.STAGES[int(d["stage"])])
	var to := level(id) + 1
	if to > Buildings.MAX_LEVEL:
		return "Highest level"
	if id == "sanctum" and to > sanctum_cap():
		return Lang.f("Next stage first (%s)", UnitDefs.STAGES[mini(4, stage() + 1)])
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
	spend(Buildings.build_cost(id, to), 1, "spent building")
	var t := timer_cap(Buildings.build_time(id, to))
	if tut >= 0 and Tutorial.instant_build(tut, id):
		t = 0.5
	build_queue.append({"id": id, "to": to, "left": t, "total": t})
	note("build")
	changed.emit()
	return ""


func research_cap(id: String) -> int:
	return mini(stage() + 1, (level("academy") + 1) / 2)


func research_block(id: String) -> String:
	var d: Dictionary = Buildings.RESEARCH[id]
	if d.has("domain") and d["domain"] != domain:
		return Lang.f("%s only", UnitDefs.DOMAINS[d["domain"]]["name"])
	if level("academy") <= 0:
		return "Build the Academy"
	var to := int(research.get(id, 0)) + 1
	if to > 5:
		return "Highest level"
	if to > research_cap(id):
		return Lang.f("Needs Academy %d and %s", [to * 2 - 1, UnitDefs.STAGES[mini(4, to - 1)]])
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
	spend(Buildings.research_cost(to), 1, "spent research")
	var t := timer_cap(Buildings.research_time(to))
	research_job = {"id": id, "to": to, "left": t, "total": t}
	note("research")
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
			if float(j.get("total", 0.0)) >= Notify.LONG_BUILD:
				long_build_done = true
			built.emit(j["id"])
			changed.emit()
			if stage() > before:
				stage_up.emit(stage())
	if not research_job.is_empty():
		research_job["left"] -= delta * sp
		if research_job["left"] <= 0.0:
			var rid := String(research_job["id"])
			research[rid] = int(research_job["to"])
			research_job = {}
			researched.emit(rid)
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


func collect(id: String, count := true) -> Dictionary:
	var n := ready_output(id)
	if n <= 0:
		return {}
	stored[id] = float(stored[id]) - n
	var got := {Buildings.DEFS[id]["out"]: n}
	add(got, "city production")
	if count:
		note("collect")
	return got


func collect_all() -> Dictionary:
	var total := {}
	for id in buildings.keys():
		var g := collect(id, false)
		for r in g:
			total[r] = int(total.get(r, 0)) + int(g[r])
	if not total.is_empty():
		note("collect")
	return total


## Heals one wounded troop at a time (GDD: 25% of its training cost, half its training time); a bigger Hospital
## heals faster, the Grove of Beasts heals free and twice as fast. Healing stops while Grain is out.
func _tick_healing(delta: float) -> void:
	if wounded.is_empty() or starving():
		return
	var grove := level("groveofbeasts") > 0
	_heal_t += delta * (1.0 + 0.1 * level("hospital")) * (2.0 if grove else 1.0)
	while not wounded.is_empty():
		var t: String = wounded.keys()[0]
		var need := maxf(1.0, float(COST[t]["time"]) * 0.5)
		if _heal_t < need:
			return
		var c := {}
		if not grove:
			for r in RES:
				if int(COST[t].get(r, 0)) > 0:
					c[r] = int(ceil(int(COST[t][r]) * 0.25))
		if not can_afford(c):
			_heal_t = 0.0
			return
		_heal_t -= need
		spend(c, 1, "spent healing")
		army[t] += 1
		note("heal")
		wounded[t] -= 1
		if wounded[t] <= 0:
			wounded.erase(t)
		changed.emit()
