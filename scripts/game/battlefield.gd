extends Node3D
## GODSEED battle sandbox (the main scene). The Ember host (blue) holds the south, a rival warband (red) the north;
## each side guards its own Ember Seed on an altar. Destroy the enemy Seed, or every enemy troop, to win.
##
## Touch (phone):  tap your unit = select it (tap it again = select every unit of that type)
##                 tap ground = move the selection there in formation     tap an enemy = attack it
##                 one-finger drag = pan                                   pinch = zoom
## Mouse/keys:     left click = tap, right click = command without changing the selection, wheel = zoom,
##                 Shift+click = add to the selection, A = select all, Esc = clear, F = Fire Burst, R = restart,
##                 Tab = unit showcase.
## The red warband holds its ground (engaging anything that comes close) and marches on you after `enemy_attack_at`.

const TAP_PX := 18.0       # a touch that moves less than this (base 1080p pixels) is a tap
const TAP_TIME := 0.45
const PICK_PX := 52.0      # how close a tap must be to a unit to pick it
const SHOWCASE := "res://scenes/test/UnitShowcase.tscn"
const WORLD := "res://scenes/world/WorldMap.tscn"

## Seconds before the red warband marches on the player's army.
@export var enemy_attack_at: float = 35.0

var cam: RTSCamera
var selection: Array[Unit] = []
var hero: Unit
var champ: Unit
var player_seed: Unit
var enemy_seed: Unit
var over := false
var time := 0.0

var _touches := {}           # finger index -> screen position
var _tap_ok := false
var _tap_start := Vector2.ZERO
var _tap_time := 0.0
var _pinch_d := 0.0

var _info: Label
var _sel_label: Label
var _banner: Label
var _cast_btn: Button
var _buttons: Array[Button] = []
## Camp battle from the world map (Game.pending_battle); empty = the sandbox.
var camp := {}
var _sent := {}       # troops of each type the march brought
var _spawned := {}    # how many of them are on the field
var _won := false
var _return_btn: Button
## Fire Burst aiming: after the button, a drag (or a tap) on the ground picks where it lands.
var _aiming := false
var _aim_ring: MeshInstance3D
var _aim_point := Vector3.ZERO
## Training at your Seed (the sandbox): tap the Seed to open the bar.
var _seed_bar: HFlowContainer
var _seed_spawned := 0


func _ready() -> void:
	camp = Game.pending_battle.duplicate(true)
	if not camp.is_empty():
		enemy_attack_at = 4.0
	_build_world()
	_build_hud()
	if camp.is_empty():
		_spawn_armies()
	else:
		_spawn_camp_battle()
	SfxBus.music("battle")
	# a battle the app was closed in goes on: a rally horn, not the opening drums
	SfxBus.play("battle_start" if _left.is_empty() else "skill_rally")
	SfxBus.ambient(camp.get("biome", "steppe"))
	var floor_is := "vault" if SagaScene.kind(camp) == "vault" else String(camp.get("biome", "steppe"))
	add_child(Footsteps.new().setup(get_tree().get_nodes_in_group.bind("units"), func(_p): return floor_is))
	# a Behemoth with a host of 3 lairs or more (BEHEMOTH_HOST, Exalted on), and the Tide's horde, come with the Hollow's horn
	var host: bool = camp.get("camp", "") == "hollow"
	if camp.get("site_kind", "") == "behemoth":
		var one := Game.garrison(int(camp.get("level", 1)), "behemoth", 1.0)
		host = _heads_in(camp.get("enemy", {})) >= 2.5 * _heads_in(one)
	if host:
		get_tree().create_timer(0.5).timeout.connect(_sound.bind("hollow_horn"))
	for u in _units(1):
		if u.max_hp >= 1000.0 and not u.is_structure and UnitDefs.HOLLOW.has(u.get_meta("type", "")):
			get_tree().create_timer(3.0 if host else 1.4).timeout.connect(_sound.bind("roar"))
			break
	# walls the march's siege broke: the stone gives way as the battle opens
	if UnitDefs.walls(camp.get("site_kind", ""), int(camp.get("level", 1))) > 0.0 and float(camp.get("army_mods", {}).get("breach", 0.0)) > 0.0:
		get_tree().create_timer(1.0).timeout.connect(_sound.bind("collapse"))
	# the siege row stands 12 m back: further out when there is one, or it starts under the buttons
	var siege := _units(0).any(func(u): return u.unit_class == "siege")
	var far := 35.0 if siege else 30.0
	cam.distance = far
	cam.zoom_by(far / 22.0)
	cam.look_at_point(Vector3(0, 0, 4.5 if siege else 2.5))


## The late sounds of a battle, as methods: a timer of a battle that was left finds nobody (a lambda without `self` still
## played, a Behemoth's roar over the map, or the win line on top of the defence report's own).
func _sound(n: String) -> void:
	SfxBus.play(n)


func _god_word(key: String) -> void:
	SfxBus.god(Game.domain, key, Game.voice_body())


func _exit_tree() -> void:
	SfxBus.leave_battle()


# ------------------------------------------------------------------------------------------------------ the world

func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.42, 0.5, 0.56)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.6, 0.6, 0.65)
	e.ambient_light_energy = 0.55
	Look.sky_ambient(e, 0.7)
	Look.grade(e, 1.1, 1.0)  # contrast, saturation, glow on lava cracks / fire crown / fire burst
	e.fog_enabled = true
	# each land has its own air; thin, so the troops keep their colours (a grey 0.006 washed out every field)
	e.fog_light_color = {"snow": Color(0.66, 0.74, 0.86), "marsh": Color(0.42, 0.5, 0.42), "ember": Color(0.42, 0.24, 0.17),
			"steppe": Color(0.74, 0.66, 0.5)}.get(camp.get("biome", "steppe"), Color(0.56, 0.66, 0.66))
	e.fog_density = 0.0028
	env.environment = e
	add_child(env)
	Look.vignette(self)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 30, 0)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS  # two passes instead of four
	add_child(sun)

	# ground: three of the biome's tiles blended by large noise patches (GroundMat, shaders/ground.gdshader)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(160, 160)
	var biome: String = camp.get("biome", "steppe")
	pm.material = GroundMat.make(biome)
	Unit.ring_deep = biome == "snow" and SagaScene.kind(camp) != "vault"   # rings paled into the snow
	ground.mesh = pm
	add_child(ground)
	Life.weather(self, biome, Vector3(0, 0, 2), 60.0)   # pollen, dust, snow, mist or embers drifting over the field
	var cave := SagaScene.kind(camp) == "vault"   # underground: stone all round, nothing that grows
	_edges("cave" if cave else biome)

	_dress("cave" if cave else biome)
	SagaScene.mood(camp, self, e, sun)

	cam = RTSCamera.new()
	cam.bounds = Rect2(-25, -28, 50, 52)
	add_child(cam)


## Rocks for scale and a sense of motion while panning, and tufts, reeds and flowers thickening toward the edges; the
## battle lane stays clear. A few MultiMeshes (MapProps.dressing).
func _dress(biome: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var lists := [[[], []], [[], []], [[], []]]
	var rock: Color = {"ember": Color(0.11, 0.09, 0.085), "snow": Color(1.25, 1.32, 1.45), "steppe": Color(1.0, 0.9, 0.74),
			"cave": Color(0.34, 0.36, 0.42)}.get(biome, Color(0.82, 0.84, 0.78))
	var blade: Color = {"steppe": Color(0.5, 0.37, 0.13), "marsh": Color(0.24, 0.27, 0.1)}.get(biome, Color(0.14, 0.26, 0.06))
	for i in 620:
		var p := Vector3(rng.randf_range(-48, 48), 0, rng.randf_range(-48, 48))
		# 0 on the lane, 1 at the edge
		var out := clampf(maxf((absf(p.x) - 13.0) / 12.0, (absf(p.z) - 22.0) / 10.0), 0.0, 1.0)
		if out <= 0.0 or rng.randf() > 0.25 + out * 0.75:
			continue
		if i < 110:   # an outcrop: one big stone and its chips
			var big := rng.randf_range(0.4, 1.5) * (0.6 + 0.6 * out)
			for q in rng.randi_range(1, 4):
				var r := big * (1.0 if q == 0 else rng.randf_range(0.2, 0.45))
				var at := p + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * big * (0.0 if q == 0 else 1.5)
				lists[2][0].append(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.25, 0.25), rng.randf() * TAU, 0)).scaled(
						Vector3(r, r * rng.randf_range(0.5, 0.85), r * rng.randf_range(0.7, 1.3))), at))
				lists[2][1].append(rock * rng.randf_range(0.8, 1.1))
		elif not biome in ["snow", "ember", "cave"]:
			var bloom := biome == "grass" and rng.randf() < 0.16
			var petal: Color = [Color(0.85, 0.82, 0.7), Color(0.85, 0.62, 0.12), Color(0.5, 0.35, 0.75)][rng.randi() % 3]
			for q in rng.randi_range(2, 6):
				var s := rng.randf_range(0.7, 1.15)
				var at := p + Vector3(rng.randf_range(-1.5, 1.5), 0, rng.randf_range(-1.5, 1.5))
				var k := 1 if bloom else 0
				lists[k][0].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(
						Vector3(s, s * (1.5 if biome == "marsh" else 1.0), s)), at))
				lists[k][1].append(petal if bloom else blade * rng.randf_range(0.8, 1.3))
	add_child(MapProps.dressing(lists))


## Dressed field edges (art direction step 5): trees by biome round the battlefield, the fighting area left clear.
## Snow gets snow-capped pines, ember black basalt spires, grass and marsh mixed woods, steppe a few oaks; a deep
## vault ("cave") grey cave spires.
func _edges(biome: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var xf: Array[Transform3D] = []
	var cols := PackedColorArray()
	var kinds := PackedByteArray()
	var snow := PackedFloat32Array()
	var count: int = {"steppe": 26, "ember": 34, "cave": 40}.get(biome, 60)
	var tries := 0
	while xf.size() < count and tries < 3000:
		tries += 1
		var p := Vector3(rng.randf_range(-62, 62), 0, rng.randf_range(-62, 66))
		if absf(p.x) < 22.0 and absf(p.z - 2.0) < 30.0:
			continue  # the field
		xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(2.4, 3.6)), p))
		match biome:
			"snow":
				kinds.append(0); snow.append(0.8); cols.append(Color(0.62, 0.7, 0.66))
			"steppe":
				kinds.append(1); snow.append(0.0); cols.append(Color(0.7, 0.66, 0.42))
			"marsh":
				kinds.append(0 if rng.randf() < 0.6 else 1); snow.append(0.0); cols.append(Color(0.5, 0.58, 0.44))
			_:
				kinds.append(0 if rng.randf() < 0.35 else 1); snow.append(0.0); cols.append(Color(0.5, 0.58, 0.42))
	if biome in ["ember", "cave"]:
		for i in xf.size():
			xf[i] = Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(rng.randf_range(0.8, 1.6),
					rng.randf_range(0.9, 2.2), rng.randf_range(0.8, 1.6))), xf[i].origin)
		add_child(MapProps.spires(xf, Color(0.42, 0.36, 0.34) if biome == "ember" else Color(0.32, 0.34, 0.4), 0.15 if biome == "ember" else 0.02,
				"T_Obsidian" if biome == "ember" else "T_Rock"))
	else:
		add_child(MapProps.forest(xf, cols, kinds, snow))


# ------------------------------------------------------------------------------------------------------ the armies

func _spawn_armies() -> void:
	# the player's host (team 0, faces -Z toward the enemy): the god, a champion and a mixed army
	player_seed = _spawn_unit(UnitDefs.make_seed(Game.domain), 0, Vector3(0, 0, 17))
	hero = _spawn(Game.god_body, 0, Vector3(0, 0, 6.5))
	_grow_god(hero)
	if Game.champion != "":
		champ = _spawn(Game.champion, 0, Vector3(2.4, 0, 7.0))
	_row(0, "Militia", 2, 5.5, 1.9, -2.9)
	_row(0, "Spearmen", 2, 5.5, 1.9, 2.9)
	_row(0, "Slinger", 2, 9.5, 2.0, -3.0)
	_row(0, "Bowmen", 2, 9.5, 2.0, 3.0)
	_spawn("Outrider", 0, Vector3(-8.0, 0, 7.5))
	_spawn("Knights", 0, Vector3(8.0, 0, 7.5))
	if Game.domain == "ember":
		_spawn("EmberSapling", 0, Vector3(0.0, 0, 10.0))
	else:
		_spawn(UnitDefs.DOMAINS[Game.domain]["sapling"], 0, Vector3(0.0, 0, 10.0))
	_spawn("Catapult", 0, Vector3(6.0, 0, 12.5))
	_spawn("Ram", 0, Vector3(-6.0, 0, 12.0))

	# rival warband (team 1, faces +Z)
	enemy_seed = _spawn_unit(UnitDefs.make_seed("ember"), 1, Vector3(0, 0, -21))
	_row(1, "Militia", 3, -9.0, 2.0, -3.0)
	_row(1, "Shieldwardens", 2, -9.0, 2.0, 3.5)
	_row(1, "Slinger", 2, -12.5, 2.4, -2.5)
	_row(1, "Longbows", 1, -12.5, 2.4, 2.5)
	_spawn("Outrider", 1, Vector3(-7.5, 0, -10.5))
	_spawn("Lancers", 1, Vector3(7.5, 0, -10.5))
	_spawn("Militia", 1, Vector3(-1.5, 0, -18.0))  # seed guards
	_spawn("Spearmen", 1, Vector3(1.5, 0, -18.0))


## The god grows at Exalted and Ascendant, wears its Aspect parts, and the Ascended look (a golden glow) once it
## won an Age (GodLook).
func _grow_god(u: Unit) -> void:
	if u == null:
		return
	var k: float = UnitDefs.GOD_GROWTH[Game.stage()]
	u.max_hp *= k
	u.hp = u.max_hp
	u.damage *= k
	if u.get("cast_damage") != null:
		u.set("cast_damage", float(u.get("cast_damage")) * k)
	u.scale *= GodLook.battle_scale(Game.stage())
	u.bar_height = u.bar_height * GodLook.battle_scale(Game.stage()) + 0.25   # clear of hoods and crowns
	GodLook.dress(u, Game.domain, Game.stage(), Game.aspects)
	if Game.ascended.has(Game.god_body):
		GodLook.gild(u)


func _spawn(id: String, team: int, pos: Vector3) -> Unit:
	var u := UnitDefs.make(id)
	if u == null:
		push_error("missing unit " + id)
		return null
	if UnitDefs.HOLLOW.has(id) and not camp.is_empty():
		UnitDefs.scale_hollow(u, int(camp.get("level", 1)))
	if team >= 0:
		var k: float = _crowd[team].get(id, 1.0)
		u.max_hp *= k
		u.hp = u.max_hp
		u.damage *= k
	return _spawn_unit(u, team, pos)


func _spawn_unit(u: Unit, team: int, pos: Vector3) -> Unit:
	u.position = pos
	if team == 1:
		u.rotation.y = PI
	add_child(u)
	u.setup_battle(team)
	u.died.connect(_on_unit_died)
	u.damaged.connect(_on_unit_damaged)
	return u


## Camp battle: the march's troops (south) against the camp's warband (north), the camp itself behind them.
func _spawn_camp_battle() -> void:
	var decor: Node3D = SagaScene.decor(camp)   # a caravan, a deep vault, a siege, the Last Night
	if decor == null:
		match camp.get("site_kind", "lair"):
			"pass":
				decor = MapProps.pass_fortress(int(camp.get("tier", 1)))
				decor.position = Vector3(0, 0, -24)
			"shrine":
				decor = MapProps.shrine()
				decor.position = Vector3(0, 0, -21)
			"defend":   # your own city, behind your army
				decor = MapProps.city(0, hash("home"))
				decor.position = Vector3(0, 0, 32)
			"city":
				decor = MapProps.city(1, hash(camp.get("camp", "lord")))
				decor.position = Vector3(0, 0, -30)
			"ruin":
				decor = MapProps.ruin(hash(camp.get("camp", "ruin")))
				decor.scale = Vector3.ONE * 2.2
				decor.position = Vector3(0, 0, -22)
			"behemoth":
				decor = MapProps.lair(12, 7)
				decor.scale = Vector3.ONE * 1.4
				decor.position = Vector3(0, 0, -25)
			_:
				decor = MapProps.lair(int(camp["level"]), 3)
				decor.position = Vector3(0, 0, -21)
	add_child(decor)
	var mine: Dictionary = camp["player"].duplicate()
	var foes: Dictionary = camp["enemy"].duplicate()
	for t in Game.TROOPS:
		_sent[t] = int(mine.get(t, 0))
	_left = camp.get("left", {})
	var lead0 := UnitDefs.lead_carry(mine)     # leaders stay as strong as the battle began
	var lead1 := UnitDefs.lead_carry(foes)
	if not _left.is_empty():   # the app was closed in the middle of this battle: those still standing fight on
		mine = _standing(_left["mine"], mine)
		foes = _standing(_left["foes"], foes)
	_spawned = UnitDefs.lineup(mine, UnitDefs.room_for(mine, foes))
	var show := UnitDefs.lineup(foes, UnitDefs.room_for(foes, mine))
	_crowd = [_crowd_of(mine, _spawned, lead0), _crowd_of(foes, show, lead1)]
	foes = show
	if camp["hero"] and _stands("hero"):
		hero = _spawn(Game.god_body, 0, Vector3(0, 0, 6.5))
		_grow_god(hero)
		_lead(hero, lead0)
	if camp.get("champion", "") != "" and _stands("champ"):
		champ = _spawn(camp["champion"], 0, Vector3(2.4, 0, 7.0))
		if champ:  # level, stars, gear and Kinship (Champions)
			var pw: Dictionary = Game.champ_power(camp["champion"])
			_lead(champ, lead0, pw)
			if Game.champs.has(camp["champion"]):
				champ.skill_every = 10.0 / Champions.skill_rate(Game.champs[camp["champion"]])
	if camp.get("second", "") != "" and _stands("second"):   # the second champion: its own strength, no march bonus
		var c2 := _spawn(camp["second"], 0, Vector3(-2.4, 0, 7.0))
		if c2:
			var pw2: Dictionary = Game.champ_power(camp["second"])
			_lead(c2, lead0, pw2)
			champ2 = c2
			c2.skill_every = 10.0 / Champions.skill_rate(Game.champs[camp["second"]])
	_army(0, _spawned)
	_army(1, foes)
	for u in _units(0) + _units(1):   # nothing to ram on the field: Rams fight with the rest
		u.siege_only = false
	_apply_divine()
	_make_chief()
	if not _left.is_empty():
		_wear(hero, "hero")
		_wear(champ, "champ")
		_wear(champ2, "second")
		for u in _units(0, true) + _units(1, true):
			var was: Array = _left["mine" if u.team == 0 else "foes"].get(u.get_meta("type", ""), [1, 1.0])
			if u != hero and u != champ and u != champ2:
				u.hp = maxf(1.0, u.max_hp * float(was[1]))
		_check_end.call_deferred()   # it may have been decided already
	Game.battle_state = _state


var champ2: Unit
var _chief: Unit                   # the lair's named chief, if it has one


## A lair's named chief (HollowKin): one of its kind, bigger, carrying CHIEF_ADD more of them (health and damage of
## one of its kind as the battle shows them, before the crowd it stands for), with its name over its head.
func _make_chief() -> void:
	var c: Dictionary = camp.get("chief", {})
	var line := HollowKin.battle_line(camp)
	if not c.is_empty() and not _left.get("chief_down", false):   # (a chief that fell before the app closed stays down)
		for u in _units(1):
			if String(u.get_meta("type", "")) != c["kind"]:
				continue
			var k: float = maxf(1.0, float(_crowd[1].get(c["kind"], 1.0)))
			var add := float(HollowKin.CHIEF_ADD)
			u.max_hp += add * u.max_hp / k   # as much health and damage as `add` more of its kind together
			u.hp = u.max_hp
			u.damage += add * u.damage / k
			u.scale *= HollowKin.CHIEF_SCALE
			u.bar_height = u.bar_height * HollowKin.CHIEF_SCALE + 0.2
			u.display_name = Lang.t(c["name"])
			u.set_meta("chief", true)
			_chief = u
			ChiefLook.wear(u)   # a violet rim, a circle under it, a crown of crystals
			SfxBus.chief(u)     # its call after the opening drums, its fall
			break
	if line != "":
		_banner_note(line)


## Troops in an army list, its boss left out.
static func _heads_in(army: Dictionary) -> int:
	var n := 0
	for t in army:
		if not UnitDefs.is_boss(t):
			n += int(army[t])
	return n

var _left := {}                # what was left of a battle the app was closed in (_state)
var _crowd: Array = [{}, {}]   # team -> {type: health and damage x this; how many each one shown stands for}


static func _crowd_of(sent: Dictionary, shown: Dictionary, lead: float) -> Dictionary:
	var out := {}
	for t in sent:
		if int(shown.get(t, 0)) > 0:
			out[t] = lead if UnitDefs.is_boss(t) else float(sent[t]) / int(shown[t])
	return out


## A leader's own strength (a champion's level, stars and gear) and what the size of the army adds.
func _lead(u: Unit, carry: float, power := {"hp": 1.0, "dmg": 1.0}) -> void:
	u.max_hp *= float(power["hp"]) * carry
	u.hp = u.max_hp
	u.damage *= float(power["dmg"]) * carry
	if u.get("cast_damage") != null:
		u.set("cast_damage", float(u.get("cast_damage")) * carry)


## Who still stands of `all` ({type: [how many, their share of health]}).
static func _standing(left: Dictionary, all: Dictionary) -> Dictionary:
	var out := {}
	for t in all:
		out[t] = mini(int(all[t]), int(left.get(t, [0, 0.0])[0]))
	return out


func _stands(who: String) -> bool:
	return _left.is_empty() or float(_left.get(who, 1.0)) > 0.0


func _wear(u: Unit, who: String) -> void:
	if is_instance_valid(u):
		u.hp = maxf(1.0, u.max_hp * float(_left.get(who, 1.0)))


## The battle as it stands, for the save: how many of each type still fight and their share of health.
func _state() -> Dictionary:
	var out := {"mine": {}, "foes": {}}
	var sum := [{}, {}]
	for u in _units(0, true) + _units(1, true):
		if u == hero or u == champ or u == champ2:
			continue
		var t: String = u.get_meta("type", "")
		var s: Array = sum[u.team].get(t, [0, 0.0])
		sum[u.team][t] = [s[0] + 1, s[1] + u.hp / u.max_hp]
	for team in 2:
		for t in sum[team]:
			var n: int = sum[team][t][0]
			var each: float = 1.0 if UnitDefs.is_boss(t) else float(_crowd[team].get(t, 1.0))
			out["mine" if team == 0 else "foes"][t] = [maxi(1, int(round(n * each))), float(sum[team][t][1]) / n]
	for k in [["hero", hero], ["champ", champ], ["second", champ2]]:
		out[k[0]] = k[1].hp / k[1].max_hp if is_instance_valid(k[1]) and k[1].alive else 0.0
	if not camp.get("chief", {}).is_empty() and (_left.get("chief_down", false) or not (is_instance_valid(_chief) and _chief.alive)):
		out["chief_down"] = true
	return out


## Troops still fighting on a side, with those the ones shown stand for.
func _heads(team: int) -> int:
	var n := 0.0
	for u in _units(team, true):
		var t: String = u.get_meta("type", "")
		n += 1.0 if UnitDefs.is_boss(t) or camp.is_empty() else float(_crowd[team].get(t, 1.0))
	return int(round(n))


## Lays out an army by class: infantry in front, archers behind, cavalry on the flanks, siege at the back.
func _army(team: int, counts: Dictionary) -> void:
	var s := 1.0 if team == 0 else -1.0
	var by_cls := {"infantry": [], "archers": [], "cavalry": [], "siege": [], "hero": []}
	var order: Array = Game.TROOPS.duplicate()
	for t in counts:  # the Hollow: same classes; bosses ("hero") stand at the back centre
		if UnitDefs.HOLLOW.has(t):
			order.append(t)
	for t in order:
		var n := int(counts.get(t, 0))
		if n <= 0:
			continue
		var cls: String = UnitDefs.TROOPS[t]["cls"] if UnitDefs.TROOPS.has(t) else UnitDefs.HOLLOW[t]["cls"]
		for i in n:
			by_cls[cls].append(t)
	_block(team, by_cls["infantry"], 5.0 * s if team == 0 else -9.0, 1.9)
	_block(team, by_cls["archers"], 9.5 * s if team == 0 else -12.5, 2.0)
	_block(team, by_cls["siege"], 12.5 * s if team == 0 else -15.5, 3.4)
	_block(team, by_cls["hero"], 12.0 * s if team == 0 else -15.5, 6.0)
	var cav: Array = by_cls["cavalry"]
	for i in cav.size():
		var side := -1.0 if i % 2 == 0 else 1.0
		_spawn(cav[i], team, Vector3(side * (7.5 + (i / 2) * 2.4), 0, (7.5 if team == 0 else -10.5) + (i / 2) * 1.6 * s))


func _block(team: int, ids: Array, z: float, gap: float) -> void:
	var s := 1.0 if team == 0 else -1.0
	for i in ids.size():
		var r := i / 8
		var k := i % 8
		var in_row := mini(8, ids.size() - r * 8)
		_spawn(ids[i], team, Vector3((k - (in_row - 1) * 0.5) * gap, 0, z + r * gap * s))


func _row(team: int, id: String, n: int, z: float, gap: float, x0: float = 0.0) -> void:
	for i in n:
		var r := i / 8  # wrap long rows behind
		var k := i % 8
		var in_row := mini(8, n - r * 8)
		var x := x0 + (k - (in_row - 1) * 0.5) * gap
		_spawn(id, team, Vector3(x, 0, z + r * gap * (1.0 if team == 0 else -1.0)))


## Ends a camp battle and walks the survivors back onto the world map.
func _return_to_map() -> void:
	if camp.is_empty():
		get_tree().change_scene_to_file(WORLD)
		return
	var survivors := {}
	var st := _state()
	for t in st["mine"]:
		survivors[t] = mini(int(_sent.get(t, 0)), int(st["mine"][t][0]))
	var hero_alive := is_instance_valid(hero) and hero.alive
	Game.finish_battle(_won, survivors, hero_alive)
	get_tree().change_scene_to_file(WORLD)


func _units(team: int, troops_only: bool = false) -> Array[Unit]:
	var out: Array[Unit] = []
	for n in get_tree().get_nodes_in_group("units"):
		var u := n as Unit
		if u and u.alive and u.team == team and not (troops_only and u.is_structure):
			out.append(u)
	return out


func _on_unit_died(u: Unit) -> void:
	selection.erase(u)
	if u.is_structure or u.display_name == "Ram":
		ImpactFX.spawn(self, u.global_position + Vector3.UP * 0.3, "dust", 2.2)
	_update_sel_label()
	_check_end()


func _check_end() -> void:
	if over:
		return
	var enemy_seed_lost := enemy_seed != null and not enemy_seed.alive
	var my_seed_lost := player_seed != null and not player_seed.alive
	if enemy_seed_lost or _units(1, true).is_empty():
		_end(true)
	elif my_seed_lost or _units(0, true).is_empty():
		_end(false)


func _end(won: bool) -> void:
	over = true
	_won = won
	if _return_btn:
		_return_btn.text = "Return to map"
		_return_btn.custom_minimum_size = Vector2(320, 96)
	_banner.text = "Victory" if won else "Defeat"   # (shown in capitals: the banner is uppercase)
	_end_art(won)
	SfxBus.music("")
	SfxBus.crowd(0.0)
	SfxBus.play("victory" if won else "defeat")
	get_tree().create_timer(1.6).timeout.connect(_god_word.bind("win" if won else "loss"))
	if won:
		for u in _units(0, true):
			if u.has_state("Cheer"):
				u.play("Cheer")
	_banner.add_theme_color_override("font_color", Color(1.0, 0.8, 0.3) if won else Color(1.0, 0.35, 0.3))
	_banner.visible = true


## A painted band across the middle of the screen behind the VICTORY / DEFEAT lettering, with a gold rail above and
## below; it unrolls from the centre line.
func _end_art(won: bool) -> void:
	var pic := UiSkin.scene("head_victory" if won else "head_defeat")
	if pic == null:
		return
	var band := TextureRect.new()
	band.texture = pic
	band.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	band.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	band.anchor_right = 1.0
	band.anchor_top = 0.5
	band.anchor_bottom = 0.5
	band.offset_top = -150
	band.offset_bottom = 150
	band.modulate = Color(0.85, 0.85, 0.85, 0.0)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.get_parent().add_child(band)
	_banner.get_parent().move_child(band, _banner.get_index())
	for edge in [0.0, 1.0]:
		var rail := NinePatchRect.new()
		rail.texture = UiSkin.tex("bar_gold")
		rail.patch_margin_left = 20
		rail.patch_margin_right = 20
		rail.anchor_right = 1.0
		rail.anchor_top = edge
		rail.anchor_bottom = edge
		rail.offset_left = -30
		rail.offset_right = 30
		rail.offset_top = -7
		rail.offset_bottom = 7
		rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
		band.add_child(rail)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(band, "modulate:a", 1.0, 0.4)
	if not GameSettings.reduce_motion:
		band.offset_top = -8
		band.offset_bottom = 8
		tw.tween_property(band, "offset_top", -150.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(band, "offset_bottom", 150.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


# ------------------------------------------------------------------------------------------------------ game loop

func _process(delta: float) -> void:
	time += delta
	_divine_tick(delta)
	if camp.is_empty():
		_info.text = Lang.f("Ember host %d   |   Rival warband %d   |   %s", [
			_units(0, true).size(), _units(1, true).size(),
			Lang.t("They march!") if time >= enemy_attack_at else Lang.f("They march in %ds", ceili(enemy_attack_at - time))])
	else:
		_info.text = Lang.f("%s   |   Your army %d   |   %s %d" if camp.get("site_kind", "") == "defend" else "%s   |   Your march %d   |   %s %d", [camp.get("name", "Hollow"),
				_heads(0), {"city": "Defenders", "defend": "Attackers", "siege": "Besiegers", "caravan": "Guards"}.get(camp.get("site_kind", ""), "Hollow"),
				_heads(1)])
	if is_instance_valid(hero) and hero.alive and hero.has_method("can_cast"):
		var left: float = hero.get("cast_ready_in")
		_cast_btn.disabled = not hero.call("can_cast")
		_cast_btn.text = ("Aim: drag" if _aiming else "Fire Burst") if left <= 0.0 else Lang.f("Fire Burst %ds", ceili(left))
	elif is_instance_valid(hero) and hero.alive and hero.skill != "":
		var left2: float = maxf(0.0, hero._skill_t)
		_cast_btn.disabled = left2 > 0.0
		_cast_btn.text = hero.skill_name if left2 <= 0.0 else Lang.f("%s %ds", [hero.skill_name, ceili(left2)])
	else:
		_cast_btn.disabled = true
		_cast_btn.text = "Fire Burst"
	if _seed_bar and _seed_bar.visible:
		for b in _seed_bar.get_children():
			if b is Button:
				b.disabled = not Game.can_afford(Game.COST[b.get_meta("t")]) or player_seed == null or not player_seed.alive


var _ai_tick := 0.0


## The roar under the blows grows with the number of units in the fight.
func _hear_crowd() -> void:
	var n := 0
	for u in _units(0, true) + _units(1, true):
		if u.order == Unit.Order.ATTACK:
			n += 1
	SfxBus.crowd(clampf(n / 30.0, 0.0, 1.0))


func _physics_process(delta: float) -> void:
	# the rival warband marches: idle troops go for the nearest of ours
	if over or time < enemy_attack_at or _dazed and _unaware > 0.0:
		return
	_ai_tick -= delta
	if _ai_tick > 0.0:
		return
	_ai_tick = 2.0
	_hear_crowd()
	var mine := _units(0)
	if mine.is_empty():
		return
	_charge(_units(1, true), mine)


## Every idle troop of `who` goes for the nearest of `mine`.
func _charge(who: Array[Unit], mine: Array[Unit]) -> void:
	for u in who:
		if u.order != Unit.Order.NONE or u.busy() or not u.ai_enabled:
			continue
		var best: Unit = null
		var best_d := INF
		for m in mine:
			var d := u.edge_distance(m) + (30.0 if m.is_structure else 0.0)
			if d < best_d:
				best_d = d
				best = m
		u.order_attack(best)


# ------------------------------------------------------------------------------------------------------ input

## Android back: lets go of an aimed power, and leaves a battle that is over. It never retreats by itself.
func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST:
		return
	if _aiming:
		_stop_aim()
	elif over:
		_return_to_map()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_on_touch(event)
	elif event is InputEventScreenDrag:
		_on_drag(event)
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				cam.zoom_by(0.9)
			MOUSE_BUTTON_WHEEL_DOWN:
				cam.zoom_by(1.1)
			MOUSE_BUTTON_RIGHT:
				_command(event.position)
	elif event is InputEventMouseMotion and _aiming:
		_aim_at(event.position)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_A:
				_select_all()
			KEY_ESCAPE:
				_clear_selection()
			KEY_F:
				_cast()
			KEY_R:
				get_tree().reload_current_scene()
			KEY_TAB:
				get_tree().change_scene_to_file(SHOWCASE)


func _on_touch(e: InputEventScreenTouch) -> void:
	if _aiming:
		if _over_hud(e.position):
			return
		_aim_at(e.position)
		if not e.pressed:
			_release_aim()
		return
	if e.pressed:
		if _over_hud(e.position):
			return  # buttons handle it
		_touches[e.index] = e.position
		if _touches.size() == 1:
			_tap_ok = true
			_tap_start = e.position
			_tap_time = Time.get_ticks_msec() / 1000.0
		else:
			_tap_ok = false
			_pinch_d = _pinch_distance()
	else:
		if not _touches.has(e.index):
			return
		var was_single := _touches.size() == 1
		_touches.erase(e.index)
		var quick := Time.get_ticks_msec() / 1000.0 - _tap_time < TAP_TIME
		if was_single and _tap_ok and quick and not e.canceled and e.position.distance_to(_tap_start) < TAP_PX:
			_tap(e.position, Input.is_key_pressed(KEY_SHIFT))
		_pinch_d = _pinch_distance() if _touches.size() >= 2 else 0.0


func _on_drag(e: InputEventScreenDrag) -> void:
	if _aiming:
		_aim_at(e.position)
		return
	if not _touches.has(e.index):
		return
	var prev: Vector2 = _touches[e.index]
	_touches[e.index] = e.position
	if _touches.size() == 1:
		if _tap_ok:
			if e.position.distance_to(_tap_start) < TAP_PX:
				return  # finger jitter during a tap
			_tap_ok = false
			prev = _tap_start  # catch up the dead zone so the ground stays under the finger
		cam.pan_screen(prev, e.position)
	else:
		var d := _pinch_distance()
		if _pinch_d > 0.0 and d > 0.0:
			cam.zoom_by(_pinch_d / d)
		_pinch_d = d


func _pinch_distance() -> float:
	var pts: Array = _touches.values()
	if pts.size() < 2:
		return 0.0
	return (pts[0] as Vector2).distance_to(pts[1] as Vector2)


func _over_hud(p: Vector2) -> bool:
	for b in _buttons:
		if b.visible and b.get_global_rect().grow(6.0).has_point(p):
			return true
	return false


## The hold card of a unit on the field (HoldCard asks when no control is under the finger): its live numbers.
func hold_details(p: Vector2) -> Variant:
	var u := _pick_unit(p)
	if u == null or u.is_structure:
		return null
	var stats := [["Health", "%d / %d" % [int(ceilf(u.hp)), int(u.max_hp)]], ["Damage", Details.num(u.damage)]]
	if u.defence > 0.0:
		stats.append(["Defence", Details.num(u.defence)])
	stats.append(["Range", Lang.t("ranged") if u.ranged else Lang.t("melee")])
	var lines := []
	if u.skill_name != "":
		lines.append(Lang.f("Skill: %s.", u.skill_name))
	if u.elite_trait != "":
		lines.append(Details.trait_text(u.elite_trait))
	var tex: Texture2D = Icons.troop(u.display_name) if UnitDefs.TROOPS.has(u.display_name) else \
			(Icons.portrait(u.display_name) if UnitDefs.CHAMPIONS.has(u.display_name) else null)
	return {"title": u.display_name, "sub": Lang.t("Yours") if u.team == 0 else Lang.t("Enemy"), "icon": tex,
			"stats": stats, "lines": lines}


func _tap(p: Vector2, additive: bool) -> void:
	if HoldCard.current != null and HoldCard.current.held:
		return   # the finger was held for a card
	var u := _pick_unit(p)
	if u != null and u == player_seed and camp.is_empty() and _seed_bar:
		_seed_bar.visible = not _seed_bar.visible
		SfxBus.play("click")
		return
	if u != null and u.team == 0:
		SfxBus.play("select")
		if additive:
			_set_selected(u, not u.selected)
		elif selection.size() == 1 and selection[0] == u:
			_select_type(u)  # second tap on the same unit: all of its kind
		else:
			_clear_selection()
			_set_selected(u, true)
		_update_sel_label()
		return
	_command(p)


## Orders the selection: attack the enemy under p, or move to the ground under p.
func _command(p: Vector2) -> void:
	if over or selection.is_empty():
		return
	var u := _pick_unit(p)
	if u != null and u.team != 0:
		for s in selection:
			s.order_attack(u)
		SfxBus.play("order_attack")
		_marker(u.global_position, Color(1.0, 0.3, 0.2), u.radius + 0.4)
		return
	var hit: Variant = cam.ground_at(p)
	if hit == null:
		return
	var to := _on_field(hit as Vector3)   # a tap near the horizon lands far outside
	_formation_move(to)
	SfxBus.play("order_move")
	_marker(to, Color(0.45, 1.0, 0.45), 1.0)


func _pick_unit(p: Vector2) -> Unit:
	var best: Unit = null
	var best_d := PICK_PX
	for n in get_tree().get_nodes_in_group("units"):
		var u := n as Unit
		if u == null or not u.alive:
			continue
		var foot := u.global_position
		var head := foot + Vector3.UP * u.bar_height * 0.85
		if cam.is_position_behind(foot):
			continue
		var d := _dist_to_segment(p, cam.unproject_position(foot), cam.unproject_position(head))
		if d < best_d:
			best_d = d
			best = u
	return best


static func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := 0.0
	if ab.length_squared() > 0.0001:
		t = clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)


## The nearest spot on the battlefield (a little more than the camera can be moved over).
static func _on_field(p: Vector3) -> Vector3:
	return Vector3(clampf(p.x, -27.0, 27.0), 0.0, clampf(p.z, -30.0, 27.0))


func _formation_move(point: Vector3) -> void:
	var movers: Array[Unit] = []
	for s in selection:
		if s.can_move():
			movers.append(s)
	if movers.is_empty():
		return
	var centre := Vector3.ZERO
	var spacing := 0.0
	for s in movers:
		centre += s.global_position
		spacing = maxf(spacing, s.radius * 2.0 + 0.6)
	centre /= movers.size()
	var dir := point - centre
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.5 else Vector3(0, 0, -1)
	var right := dir.cross(Vector3.UP).normalized()
	# melee and big units in front, slingers behind
	movers.sort_custom(func(a: Unit, b: Unit) -> bool:
		if a.ranged != b.ranged:
			return b.ranged
		return a.radius > b.radius)
	var cols := ceili(sqrt(float(movers.size())))
	for i in movers.size():
		@warning_ignore("integer_division")
		var row := i / cols
		var col := i % cols
		var in_row := mini(cols, movers.size() - row * cols)
		var off := right * (col - (in_row - 1) * 0.5) * spacing - dir * row * spacing
		movers[i].order_move(_on_field(point + off))


func _marker(p: Vector3, c: Color, r: float) -> void:
	var m := UiSkin.decal("ring_move", c)
	var mat: StandardMaterial3D = m.material_override
	add_child(m)
	m.global_position = Vector3(p.x, 0.05, p.z)
	m.scale = Vector3(r, 1, r) * 1.8
	var tw := create_tween().set_parallel(true)
	tw.tween_property(m, "scale", Vector3(r, 1, r) * 0.8, 0.45)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.45)
	tw.chain().tween_callback(m.queue_free)


# ------------------------------------------------------------------------------------------------------ selection

func _set_selected(u: Unit, on: bool) -> void:
	if not u.can_move() and not u.can_attack():
		return  # the Seed cannot take orders
	u.selected = on
	if on and not selection.has(u):
		selection.append(u)
	elif not on:
		selection.erase(u)


func _clear_selection() -> void:
	for s in selection:
		if is_instance_valid(s):
			s.selected = false
	selection.clear()
	_update_sel_label()


func _select_all() -> void:
	_clear_selection()
	for u in _units(0, true):
		_set_selected(u, true)
	_update_sel_label()


func _select_type(u: Unit) -> void:
	_clear_selection()
	for o in _units(0, true):
		if o.display_name == u.display_name:
			_set_selected(o, true)


func _cast() -> void:
	if not is_instance_valid(hero) or not hero.alive:
		return
	if hero.has_method("cast_fire_at"):
		if _aiming:
			_release_aim()
		elif hero.call("can_cast"):
			_start_aim()
		return
	if hero.skill != "" and hero._skill_t <= 0.0:
		var e := hero.find_enemy(12.0)
		if e != null:
			hero.order_attack(e)   # he goes for it and strikes as soon as he is in reach (Unit._use_skill)
			SkillFX.ring(self, hero.global_position, Color(1.0, 0.75, 0.3), 2.0)


func _start_aim() -> void:
	_aiming = true
	_touches.clear()
	if _aim_ring == null:
		# the god's own circle on the ground where the burst will land
		var r: float = hero.get("cast_radius") if hero.get("cast_radius") != null else 4.5
		_aim_ring = UiSkin.decal(SkillFX.circle_of(Game.domain), Color(1.0, 0.38, 0.08, 0.95))
		_aim_ring.scale = Vector3(r, 1, r)
		add_child(_aim_ring)
	_aim_point = hero.global_position - hero.global_transform.basis.z * 5.0
	_aim_ring.global_position = Vector3(_aim_point.x, 0.06, _aim_point.z)
	_aim_ring.visible = true


## Moves the aim ring under the finger, held within the burst's reach of the hero.
func _aim_at(sp: Vector2) -> void:
	var hit: Variant = cam.ground_at(sp)
	if hit == null or not is_instance_valid(hero):
		return
	var p: Vector3 = hit
	var d := p - hero.global_position
	d.y = 0.0
	var reach: float = hero.get("CAST_REACH") if hero.get("CAST_REACH") != null else 9.0
	if d.length() > reach:
		p = hero.global_position + d.normalized() * reach
	_aim_point = p
	_aim_ring.global_position = Vector3(p.x, 0.06, p.z)


func _release_aim() -> void:
	if is_instance_valid(hero) and hero.alive:
		hero.call("cast_fire_at", _aim_point)
	_stop_aim()


func _stop_aim() -> void:
	_aiming = false
	if _aim_ring:
		_aim_ring.visible = false


## Trains one troop at your Seed: paid from the city's resources, it walks out to the front line.
func _seed_train(t: String) -> void:
	if player_seed == null or not player_seed.alive or not Game.spend(Game.COST[t]):
		SfxBus.play("error")
		return
	var a := TAU * (_seed_spawned % 8) / 8.0
	_seed_spawned += 1
	var u := _spawn(t, 0, player_seed.global_position + Vector3(cos(a) * 2.2, 0, sin(a) * 2.2 - 1.0))
	if u:
		u.order_move(Vector3(u.global_position.x, 0, 8.0))
		SkillFX.burst(self, u.global_position, Color(1.0, 0.7, 0.3), 0.6)
		SfxBus.play_at("train", u.global_position)


func _on_unit_damaged(u: Unit, amount: float) -> void:
	if amount <= 0.0:
		return
	if u == hero and _god_hidden > 0.0:
		hero.hide_for(_god_hidden)
		_god_hidden = 0.0
	if u.is_structure:
		SfxBus.play_at("hit_structure", u.global_position)
	else:
		SfxBus.play_at("hit", u.global_position, -4.0)


func _update_sel_label() -> void:
	if _sel_label == null:
		return
	if selection.is_empty():
		_sel_label.text = "Tap a unit to select it"
		return
	var counts := {}
	for s in selection:
		counts[s.display_name] = counts.get(s.display_name, 0) + 1
	var parts := PackedStringArray()
	for k in counts:
		parts.append(Lang.count(counts[k], k))
	_sel_label.text = Lang.f("Selected: %s", ", ".join(parts))


# ------------------------------------------------------------------------------------------------------ HUD

func _build_hud() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)

	var bars := HPOverlay.new()
	bars.cam = cam
	ui.add_child(bars)

	_info = Label.new()
	_info.position = Vector2(24, 16)
	_info.add_theme_font_size_override("font_size", 28)
	_info.add_theme_color_override("font_outline_color", Color.BLACK)
	_info.add_theme_constant_override("outline_size", 6)
	UiSkin.backed(_info, 30.0, 8.0)
	ui.add_child(_info)

	_sel_label = Label.new()
	_sel_label.position = Vector2(24, 74)
	_sel_label.add_theme_font_size_override("font_size", 26)
	_sel_label.add_theme_color_override("font_color", Color(0.7, 1.0, 0.7))
	_sel_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_sel_label.add_theme_constant_override("outline_size", 6)
	UiSkin.backed(_sel_label, 30.0, 8.0)
	ui.add_child(_sel_label)
	_update_sel_label()

	var bar := HBoxContainer.new()
	bar.anchor_left = 0.0
	bar.anchor_right = 1.0
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.offset_left = 24
	bar.offset_right = -24
	bar.offset_top = -124
	bar.offset_bottom = -24
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 18)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(bar)
	_add_button(bar, "Select all", _select_all)
	_add_button(bar, "Clear", _clear_selection)
	_cast_btn = _add_button(bar, "Fire Burst", _cast)
	_cast_btn.add_theme_color_override("font_color", Color(1.0, 0.65, 0.25))
	HoldCard.on(_cast_btn, _power_card)
	_sel_label.mouse_filter = Control.MOUSE_FILTER_STOP
	HoldCard.on(_sel_label, _selection_card)
	if camp.is_empty():
		_add_button(bar, "Restart", func(): get_tree().reload_current_scene())
		_add_button(bar, "World map", func(): get_tree().change_scene_to_file(WORLD))
	else:
		_return_btn = _add_button(bar, "Retreat", _return_to_map)
		if Game.tut == Tutorial.MARCHING:   # the first battle: a word from your god, nothing to do
			var g := Guide.new()
			ui.add_child(g)
			g.show_line("Your army fights on its own. Your god's power button helps when it is ready.")

	if camp.is_empty():
		_seed_bar = HFlowContainer.new()   # every unlocked troop: wraps to as many rows as it needs
		_seed_bar.anchor_right = 1.0
		_seed_bar.anchor_top = 1.0
		_seed_bar.anchor_bottom = 1.0
		_seed_bar.offset_left = 24
		_seed_bar.offset_right = -24
		_seed_bar.offset_bottom = -140
		_seed_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_seed_bar.alignment = FlowContainer.ALIGNMENT_CENTER
		_seed_bar.add_theme_constant_override("h_separation", 10)
		_seed_bar.add_theme_constant_override("v_separation", 8)
		_seed_bar.visible = false
		ui.add_child(_seed_bar)
		for t in Game.TROOPS:
			if not Game.unlocked(t):
				continue
			var b := Button.new()
			b.set_meta("t", t)
			b.custom_minimum_size = Vector2(150, 100)
			b.focus_mode = Control.FOCUS_NONE
			b.add_theme_font_size_override("font_size", 18)
			b.text = Lang.t(Game.TROOP_NAME[t]) + "\n" + _short_cost(Game.COST[t])
			var ic := Icons.troop(t)
			if ic:
				b.icon = ic
				b.expand_icon = true
				b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
				b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			b.pressed.connect(_seed_train.bind(t))
			HoldCard.on(b, Details.troop.bind(t))
			_seed_bar.add_child(b)
			_buttons.append(b)

	_banner = Label.new()
	_banner.set_anchors_preset(Control.PRESET_FULL_RECT)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner.add_theme_font_size_override("font_size", 120)
	_banner.add_theme_color_override("font_outline_color", Color.BLACK)
	_banner.add_theme_constant_override("outline_size", 18)
	_banner.add_theme_font_override("font", UiKit.display_font(900))
	UiSkin.gild(_banner)
	_banner.uppercase = true
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.visible = false
	ui.add_child(_banner)


static func _short_cost(c: Dictionary) -> String:
	var parts := PackedStringArray()
	for r in Game.RES:
		if int(c.get(r, 0)) > 0:
			parts.append("%d%s" % [c[r], Lang.cap(r).left(1)])
	return " ".join(parts)


## Long press on the god's button: what it does, from the god on the field.
func _power_card() -> Dictionary:
	if not is_instance_valid(hero):
		return {"title": Lang.t("Your god"), "lines": [Lang.t("Your god is not in this battle.")]}
	var out := {"title": hero.skill_name if hero.skill != "" else Lang.t("Fire Burst"), "sub": hero.display_name,
			"icon": Icons.portrait(String(hero.get_meta("type", Game.god_body))), "bad": "" if hero.alive else Lang.t("Your god has fallen.")}
	if hero.has_method("cast_fire_at"):
		out["stats"] = [["Damage", Details.num(float(hero.get("cast_damage")))], ["Width", Lang.f("%s m", Details.num(2.0 * float(hero.get("cast_radius"))))],
				["Reach", Lang.f("%s m", Details.num(float(hero.get("CAST_REACH"))))], ["Recharge", Lang.f("%s s", Details.num(float(hero.get("cast_cooldown"))))]]
		out["lines"] = [Lang.t("Burns every enemy inside the circle. Tap the button, drag the circle over them, let go.")]
	else:
		out["lines"] = [Details._first_up(Details.skill_text(hero.skill, hero.skill_power)), Lang.t("Your god also uses it alone when it is ready; the button fires it early.")]
	return out


## Long press on the selection line: the troop you picked, or what is in the selection.
func _selection_card() -> Dictionary:
	var kinds := {}
	for u in selection:
		if is_instance_valid(u):
			kinds[String(u.get_meta("type", ""))] = u
	for id in kinds:
		if kinds.size() == 1 and UnitDefs.TROOPS.has(id):
			return Details.troop(id)
		if kinds.size() == 1 and UnitDefs.CHAMPIONS.has(id):
			return Details.champion(id)
	return {"title": Lang.t("Orders"), "icon": Icons.res("ui_banner"), "lines": [Lang.t("Tap a unit to select it, again for all of its kind."),
			Lang.t("Then tap the ground to move there, or an enemy to attack it."), Lang.t("Without orders your troops fight on their own.")]}


func _add_button(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(200, 96)  # thumb-sized
	b.add_theme_font_size_override("font_size", 30 if Lang.code == "en" else 26)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func(): SfxBus.play("click"))
	b.pressed.connect(cb)
	parent.add_child(b)
	_buttons.append(b)
	return b



# ------------------------------------------------------------------------------------------- divine powers

var _regen := 0.0
var _unaware := 0.0
var _regen_t := 0.0


## Aspects and divine powers at the start of a camp battle (Game.army_mods / site_mod, set by start_battle).
func _apply_divine() -> void:
	var am: Dictionary = camp.get("army_mods", {})
	var fm: Dictionary = camp.get("foe_mods", {})
	_regen = float(am.get("regen", 0.0))
	_unaware = 0.0 if camp.get("defend", false) else float(fm.get("unaware", 0.0))
	for u in _units(0):
		u.damage *= float(am.get("attack", 1.0))
		_scale_taken(u, float(am.get("defence", 1.0)))
		if u.unit_class == "siege":
			u.damage *= float(am.get("siege_dmg", 1.0))
		if u.unit_class == "cavalry":
			u.max_hp *= float(am.get("cav_hp", 1.0))
			u.hp = u.max_hp
		elif u.unit_class == "infantry":
			_scale_taken(u, 1.0 / float(am.get("inf_def", 1.0)))
		elif u.unit_class == "archers":
			u.damage *= float(am.get("arc_dmg", 1.0))
		u.move_speed *= float(am.get("pace", 1.0))
	if is_instance_valid(hero):
		hero.damage *= float(am.get("god_dmg", 1.0)) * (float(am.get("god_dmg_hollow", 1.0)) if _foes_hollow() else 1.0)
		_scale_taken(hero, float(am.get("god_def", 1.0)))
		_god_hidden = float(am.get("god_hidden", 0.0))
	var wall := UnitDefs.walls(camp.get("site_kind", ""), int(camp.get("level", 1)))
	var broke := float(am.get("breach", 0.0))
	if wall > 0.0:
		for u in _units(1):
			_scale_taken(u, 1.0 - wall * (1.0 - broke))
	for u in _units(1):
		_scale_taken(u, 2.0 - float(fm.get("def", 1.0)))
		u.max_hp *= float(fm.get("hp", 1.0))
		u.hp = u.max_hp
		u.damage *= float(fm.get("dmg", 1.0))
		u.move_speed *= float(fm.get("speed", 1.0))
	if float(am.get("heal_now", 0.0)) > 0.0:
		_heal_once = float(am["heal_now"])
	var notes := PackedStringArray()
	for k in [["attack", "attack %+d%%"], ["defence", "damage taken %+d%%"]]:
		var v := float(am.get(k[0], 1.0))
		if absf(v - 1.0) > 0.001:
			notes.append(Lang.f(k[1], int(round((v - 1.0) * 100.0))))
	if _regen > 0.0:
		notes.append(Lang.f("%.1f%% health back a second", (_regen * 100.0)))
	if _unaware > 0.0:
		notes.append(Lang.f("nobody can strike back for the first %d s", int(_unaware)))
	var said := PackedStringArray()
	if not notes.is_empty():
		said.append(Lang.f("Your army: %s.", ", ".join(notes)))
	if wall > 0.0:
		said.append(Details.walls_line(camp["site_kind"], int(camp.get("level", 1)), broke))
	if not said.is_empty():
		_banner_note("  ".join(said))


var _heal_once := 0.0
var _god_hidden := 0.0    # Wraithlord: from the first blow he takes, this many seconds without harm
var _start_hp := [0.0, 0.0]
var _ambush_t := 0.0
var _contact_t := 0.0
var _dazed := false


func _foes_hollow() -> bool:
	for t in camp.get("enemy", {}):
		if UnitDefs.HOLLOW.has(t):
			return true
	return false


## The lines meet: a quarter of the enemy has somebody of yours in reach, or near enough to it.
func _in_contact() -> bool:
	_contact_t -= get_process_delta_time()
	if _contact_t > 0.0:
		return false
	_contact_t = 0.3
	var foes := _units(1, true)
	var at := 0
	for u in foes:
		if u.order == Unit.Order.ATTACK and is_instance_valid(u.target) and u.edge_distance(u.target) <= u.attack_range + 1.0:
			at += 1
	return at * 4 >= foes.size() and at > 0


func _health(team: int) -> float:
	var hp := 0.0
	for u in _units(team):
		hp += u.hp
	return hp


## Damage taken x k for a unit (through its defence: taken = 100 / (100 + defence)).
func _scale_taken(u: Unit, k: float) -> void:
	if absf(k - 1.0) < 0.001:
		return
	u.defence = maxf(-60.0, (100.0 + u.defence) / k - 100.0)


func _divine_tick(delta: float) -> void:
	if camp.is_empty() or over:
		return
	if _start_hp[0] <= 0.0:
		_start_hp = [_health(0), _health(1)]
	if _unaware > 0.0 and (_dazed or _in_contact()):
		# the Hollow come on blind: as the lines meet they stand lost for `_unaware` seconds and your army strikes first
		if not _dazed:
			_dazed = true
			for u in _units(1):
				u.ai_enabled = false
		_unaware -= delta
		_ambush_t -= delta
		if _ambush_t <= 0.0:
			_ambush_t = 1.0
			_charge(_units(0, true), _units(1))
		if _unaware <= 0.0:
			for u in _units(1):
				u.ai_enabled = true
	_regen_t += delta
	if _regen_t < 1.0:
		return
	_regen_t -= 1.0
	if _heal_once > 0.0 and _health(0) < float(_start_hp[0]) * 0.7:   # once the army is hurt
		for u in _units(0):
			u.heal(u.max_hp * _heal_once)
		_heal_once = 0.0
	if _regen > 0.0:
		for u in _units(0):
			if u.hp < u.max_hp:
				u.heal(u.max_hp * _regen)


func _banner_note(t: String) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 26)
	l.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 6)
	l.position = Vector2(24, 132)
	UiSkin.backed(l, 30.0, 8.0)
	_info.get_parent().add_child(l)
	var tw := create_tween()
	tw.tween_interval(6.0)
	tw.tween_property(l, "modulate:a", 0.0, 1.0)
	tw.tween_callback(l.queue_free)
