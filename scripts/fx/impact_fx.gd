class_name ImpactFX
extends Node3D
## One-shot effects of blows, built in code from FxLayer's pieces and freed when done:
##   "hit"   - weapon blow on a troop: a star of light, hot streaks, a breath of dust at the feet
##   "dust"  - blow on a structure, Ram impact, a body or a part hitting the ground: brown dust that is torn to wisps, grit
##   "stone" - sling stone landing: small dust puff with grit
##   "fire"  - Flameborn's Fire Burst (size = radius): FxLayer.fire
##   "fall"  - somebody falls: dust round him; "hollow": his light goes out in cold motes; "great": a Behemoth or a god falls
## ImpactFX.spawn(parent, world_position, kind, size)

## The battlefield's land, which keeps the marks of the blows (BattleGround sets itself; no class name here: the Game
## autoload compiles this script).
static var ground: Node
static var dim := 1.0        # how light the air is (Battlefield: a night, a cave): dust shines no brighter than the land
static var _n := 0            # counts blows: turns the stars without the shared random numbers (they are the rules')
static var _busy := 0         # stars alight now: in a crush only the streaks show

const DUST := {"grass": Color(0.40, 0.33, 0.24), "steppe": Color(0.62, 0.50, 0.35), "snow": Color(0.80, 0.85, 0.92), "marsh": Color(0.30, 0.29, 0.20),
		"ember": Color(0.36, 0.31, 0.30), "cave": Color(0.30, 0.33, 0.40)}


static func spawn(parent: Node, pos: Vector3, k: String, s: float = 1.0) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	_n += 1
	if is_instance_valid(ground):
		ground.call("scar", pos, s, k)
	var hq := GameSettings.quality == "high"
	var earth: Color = DUST.get(ground.get("land"), DUST["grass"]) if is_instance_valid(ground) else DUST["grass"]
	earth = Color(earth.r * dim, earth.g * dim, earth.b * dim)
	match k:
		"hit":
			FxLayer.sparks(parent, pos, Color(1.0, 0.56, 0.16), int(12 + 5 * s), 4.5 + 2.0 * s, 0.26 + 0.12 * s, 0.38)
			if hq and _busy < 7:
				_star(parent, pos, Color(1.0, 0.84, 0.56), 0.75 * s)
				if s > 1.2 or _n % 3 == 0:
					_dust(parent, Vector3(pos.x, 0.1 if pos.y < 3.0 else pos.y - 0.4, pos.z), earth, 0.55 * s, 5)
			if s > 1.2:
				FxLayer.lamp(parent, pos, Color(1.0, 0.6, 0.25), 1.6 * s, 2.6 * s, 0.3)
		"dust", "stone":
			var small := k == "stone"
			_dust(parent, pos, earth, s * (0.55 if small else 1.0), 6 if small else 12)
			if hq and not small:
				FxLayer.sparks(parent, pos, earth.darkened(0.45), 10, 4.0 + s, 0.12, 0.7, 60.0, 0.3 * s)
		"fire":
			FxLayer.fire(parent, Vector3(pos.x, 0.05 if pos.y < 1.0 else pos.y - 0.3, pos.z), s)      # (on the map the ground is higher)
			if s > 2.5 and is_instance_valid(ground):
				FxLayer.shake(parent, 0.22)
		"fall":
			_dust(parent, pos, earth, s, 8)
		"hollow":
			_dust(parent, pos, earth.darkened(0.3), s * 0.9, 5)
			if hq:
				FxLayer.puff(parent, pos + Vector3.UP * 0.6 * s, {"sprite": "ember", "n": int(14 * s), "life": 1.8, "size": 0.20, "r": 0.5 * s, "up": 1.7, "fall": -0.3, "drag": 0.5, "swirl": 1.6, "add": true,
						"erode": 0.2, "boost": 2.2, "burst": 0.4, "grow": [1.0, 0.2], "cols": [Color(0.8, 1.0, 1.0), Color(0.25, 0.80, 1.0), Color(0.1, 0.35, 0.8, 0.0)], "offs": [0.0, 0.5, 1.0]})
		"great":
			_dust(parent, pos, earth, 2.4 * s, 22)
			FxLayer.shock(parent, pos, earth.lightened(0.25), 5.5 * s, 1.2, 0.0)
			FxLayer.sparks(parent, pos, earth.darkened(0.4), 26, 9.0, 0.24, 1.0, 65.0, 1.4 * s)
			FxLayer.shake(parent, 0.35)


static func _dust(parent: Node, pos: Vector3, c: Color, s: float, n: int) -> void:
	FxLayer.puff(parent, pos, {"sprite": "smoke", "n": n, "life": 1.25, "size": 0.95 * s, "r": 0.32 * s, "up": 0.9 * s, "out": 1.5 * s, "fall": 0.35, "drag": 1.8, "spin": 30.0, "lit": 0.85, "grow": [0.55, 1.75],
			"cols": [Color(c, 0.85), Color(c.lightened(0.08), 0.6), Color(c.lightened(0.15), 0.0)], "offs": [0.0, 0.45, 1.0]})


## The painted star at the heart of a blow: it opens in two frames and is gone in six.
static func _star(parent: Node, pos: Vector3, c: Color, size: float) -> void:
	_busy += 1
	var s := Sprite3D.new()
	s.texture = UiSkin.fx("sparks" if _n % 2 == 0 else "sparkle")
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.shaded = false
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.pixel_size = 1.5 * size / maxf(1.0, s.texture.get_width())
	s.modulate = Color(c.r * 1.5, c.g * 1.4, c.b * 1.3, 1.0)
	parent.add_child(s)
	s.global_position = pos
	s.scale = Vector3.ONE * 0.45
	s.tree_exited.connect(func() -> void: ImpactFX._busy = maxi(0, ImpactFX._busy - 1), CONNECT_ONE_SHOT)
	var tw := s.create_tween()
	tw.tween_property(s, "scale", Vector3.ONE, 0.07).set_ease(Tween.EASE_OUT)
	tw.tween_property(s, "modulate:a", 0.0, 0.15)
	tw.parallel().tween_property(s, "scale", Vector3.ONE * 1.25, 0.15)
	tw.tween_callback(s.queue_free)
