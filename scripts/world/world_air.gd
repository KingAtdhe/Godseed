class_name WorldAir
extends Node3D
## What moves in the air over the map: the weather of the land under the camera when it is near (snow, embers, mist, pollen:
## Life.weather), gulls over the coast and birds over the woods and the home city, and the light of the far view. High
## quality only, still with "reduce motion". A handful of draws, one check a quarter second.

const NEAR := 62.0        # camera distance from which the weather is seen
const FLOCKS := [[90.0, 152.0, 13.0, 15.0, 7], [62.0, 172.0, 11.0, 9.0, 6], [20.0, 170.0, 12.0, 10.0, 6], [182.0, 168.0, 12.0, 9.0, 6],
		[330.0, 120.0, 14.0, 16.0, 7], [285.0, 165.0, 12.0, 10.0, 6], [135.0, 60.0, 14.0, 17.0, 6]]   # angle, radius, circle, height, birds
var cam: RTSCamera
var gen: WorldGen
var env: Environment
var _biome := ""
var _air: GPUParticles3D
var _t := 0.0
var _fog := 0.0
var _sat := 1.0
var _con := 1.0
var _mine := Vector2.ZERO
## The hour of the Age as a tone laid over the whole picture (shadows, middle, lights): cold and green while the Hollow Tide
## runs, brown and smoky in the war, violet dusk with ember lights on the Last Night. No cost beyond the grade already there.
const MOODS := {"tide": [Color(0.0, 0.03, 0.05), Color(0.43, 0.51, 0.49), Color(0.92, 1.0, 0.98), 0.96],
		"war": [Color(0.035, 0.012, 0.0), Color(0.53, 0.48, 0.43), Color(1.0, 0.96, 0.88), 0.96],
		"last": [Color(0.035, 0.012, 0.09), Color(0.44, 0.40, 0.52), Color(1.0, 0.90, 0.80), 0.93]}
var _mood := ""


func setup(c: RTSCamera, g: WorldGen, e: Environment) -> WorldAir:
	cam = c
	gen = g
	env = e
	_fog = e.fog_density
	_sat = e.adjustment_saturation
	_con = e.adjustment_contrast
	return self


func _ready() -> void:
	for f in FLOCKS:
		var p := WorldGen.polar(f[0], f[1])
		var b := Life.birds(self, Vector3(p.x, 2.0, p.y), f[2], f[3], f[4])
		if b:
			b.visibility_range_end = 150.0


func _tone() -> void:
	var now := ""
	if Saga.at_war(Game):
		var siege: Dictionary = Game.saga.get("siege", {})
		now = "last" if not siege.is_empty() and bool(siege.get("last", false)) else "war"
	elif String(Game.season_phase()["id"]) == "tide":
		now = "tide"
	if now == _mood:
		return
	_mood = now
	if now == "":
		env.adjustment_color_correction = null
		env.adjustment_brightness = 1.0
		return
	var m: Array = MOODS[now]
	var g := Gradient.new()
	g.colors = PackedColorArray([m[0], m[1], m[2]])
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	var t := GradientTexture1D.new()
	t.gradient = g
	t.width = 64
	env.adjustment_color_correction = t
	env.adjustment_brightness = m[3]


func _process(delta: float) -> void:
	_t -= delta
	var tick := _t <= 0.0
	if tick:
		_t = 0.25
		_tone()
	# from high up the air is clearer and the colours fuller: the island as a map
	if not is_equal_approx(env.fog_density, _mine.x):   # the war's light (SagaLook) set it anew: work on from there
		_fog = env.fog_density
	if not is_equal_approx(env.adjustment_saturation, _mine.y):
		_sat = env.adjustment_saturation
	var k := smoothstep(150.0, 300.0, cam.distance)
	env.fog_density = _fog * (1.0 - 0.72 * k)
	env.adjustment_saturation = _sat + 0.10 * k
	env.adjustment_contrast = _con + 0.05 * k
	_mine = Vector2(env.fog_density, env.adjustment_saturation)
	if not Life.high():
		return
	if _air:
		_air.global_position = Vector3(cam.focus.x, _air.position.y, cam.focus.z)
	if not tick:
		return
	var here := ""
	if cam.distance < NEAR:
		here = gen.biome_at(Vector2(cam.focus.x, cam.focus.z))
		if Vector2(cam.focus.x, cam.focus.z).length() < WorldGen.GODWELL_R + 6.0:
			here = "ember"
	if here == _biome:
		return
	_biome = here
	if _air:
		_air.queue_free()
		_air = null
	if here != "":
		_air = Life.weather(self, here, Vector3(cam.focus.x, gen.height_at(cam.focus.x, cam.focus.z), cam.focus.z), 46.0)
