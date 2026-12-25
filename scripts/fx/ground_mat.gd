class_name GroundMat
extends RefCounted
## Ground materials for the battlefield (per biome) and the city: shaders/ground.gdshader with three
## art/textures tiles, their normal maps (tools/textures/make_normals.py) and the macro noise.
## GameSettings Low gives the cheap variant (no rotated copy, no third layer, no normal maps).

const SHADER := preload("res://shaders/ground.gdshader")

## a: main tile, b: patches, c: worn ground. Tints and saturation keep the hand-painted tiles from going neon
## or blowing out under the filmic tonemapper.
const LOOKS := {
	"grass": {"a": "T_Grass", "ta": Color(0.8, 0.86, 0.7), "b": "T_Steppe", "tb": Color(0.78, 0.82, 0.6),
			"c": "T_Marsh", "tc": Color(0.9, 0.78, 0.62), "amount_b": 0.32, "amount_c": 0.16, "sat": 0.82,
			"macro": Color(1.0, 0.93, 0.74)},
	"steppe": {"a": "T_Steppe", "ta": Color(0.86, 0.82, 0.72), "b": "T_Grass", "tb": Color(0.86, 0.84, 0.56),
			"c": "T_Marsh", "tc": Color(0.95, 0.8, 0.62), "amount_b": 0.28, "amount_c": 0.2, "sat": 0.85,
			"macro": Color(1.0, 0.9, 0.75)},
	"snow": {"a": "T_Snow", "ta": Color(0.74, 0.77, 0.82), "b": "T_Snow", "tb": Color(0.64, 0.69, 0.78),
			"c": "T_Rock", "tc": Color(0.62, 0.66, 0.74), "amount_b": 0.4, "amount_c": 0.12, "sat": 0.9,
			"macro": Color(0.9, 0.95, 1.08), "tile_b": 11.0, "normal": 0.45},
	"marsh": {"a": "T_Marsh", "ta": Color(0.92, 0.94, 0.86), "b": "T_Grass", "tb": Color(0.55, 0.62, 0.42),
			"c": "T_Steppe", "tc": Color(0.6, 0.56, 0.42), "amount_b": 0.3, "amount_c": 0.18, "sat": 0.85,
			"macro": Color(0.9, 1.0, 0.85)},
	"ember": {"a": "T_Ash", "ta": Color(0.85, 0.8, 0.78), "b": "T_Basalt", "tb": Color(0.62, 0.6, 0.6),
			"c": "T_Rock", "tc": Color(0.36, 0.33, 0.32), "amount_b": 0.25, "amount_c": 0.22, "sat": 0.95,
			"macro": Color(1.0, 0.82, 0.7), "emit": 0.55, "cool": 0.85},
	"city": {"a": "T_Grass", "ta": Color(0.72, 0.8, 0.62), "b": "T_Steppe", "tb": Color(0.76, 0.8, 0.58),
			"c": "T_Marsh", "tc": Color(0.88, 0.76, 0.6), "amount_b": 0.26, "amount_c": 0.12, "sat": 0.74,
			"macro": Color(1.0, 0.94, 0.78)},
	# an empty city plot: packed dirt with mud and loose stones, small repeats (it is only 12 m across)
	"plot": {"a": "T_Soil", "ta": Color(1.15, 1.1, 1.05), "b": "T_Marsh", "tb": Color(0.95, 0.82, 0.66),
			"c": "T_Cobblestone", "tc": Color(0.8, 0.76, 0.7), "amount_b": 0.3, "amount_c": 0.34, "sat": 0.5,
			"macro": Color(1.0, 0.95, 0.88), "tile_a": 6.0, "tile_b": 5.0, "tile_c": 3.0, "mask": 9.0},
}

static var _cache := {}


static func tex(name: String) -> Texture2D:
	return load("res://art/textures/%s.png" % name)


static func normal(name: String) -> Texture2D:
	var p := "res://art/textures/%s_N.png" % name
	return load(p) if ResourceLoader.exists(p) else null


static func make(look: String) -> ShaderMaterial:
	var hq := GameSettings.quality == "high"
	var key := "%s|%s" % [look, hq]
	if _cache.has(key):
		return _cache[key]
	var d: Dictionary = LOOKS.get(look, LOOKS["steppe"])
	var m := ShaderMaterial.new()
	m.shader = SHADER
	for k in ["a", "b", "c"]:
		m.set_shader_parameter("tex_" + k, tex(d[k]))
		m.set_shader_parameter("tint_" + k, d["t" + k])
		if hq:
			m.set_shader_parameter("nrm_" + k, normal(d[k]))
	m.set_shader_parameter("noise", tex("T_GroundNoise"))
	m.set_shader_parameter("amount_b", d["amount_b"])
	m.set_shader_parameter("amount_c", d["amount_c"])
	m.set_shader_parameter("saturation", d["sat"])
	m.set_shader_parameter("macro_tint", d["macro"])
	m.set_shader_parameter("tile_a", d.get("tile_a", 20.0))
	m.set_shader_parameter("tile_b", d.get("tile_b", 16.0))
	m.set_shader_parameter("tile_c", d.get("tile_c", 12.0))
	m.set_shader_parameter("emit_a", d.get("emit", 0.0))
	m.set_shader_parameter("crack_cool", d.get("cool", 0.0))
	m.set_shader_parameter("mask_scale", d.get("mask", 55.0))
	m.set_shader_parameter("normal_strength", d.get("normal", 0.9))
	m.set_shader_parameter("high_quality", hq)
	_cache[key] = m
	return m


# ------------------------------------------------------------------------------------------------- the battlefield

const BATTLE := preload("res://shaders/battle_ground.gdshader")
## a: the land's cover, b: its second one, c: trodden earth (see battle_ground.gdshader; tiles in metres, a man is 1.8);
## has: what stands in the hollows of the land's plan (WATER, ICE, LAVA), with its colours.
const FIELDS := {
	"grass": {"a": "T_Grass", "ta": Color(0.62, 0.70, 0.60), "ta2": Color(0.86, 0.80, 0.56), "sat": 0.62, "tile_a": 3.0, "b": "T_Steppe", "tb": Color(0.46, 0.60, 0.44),
			"c": "T_Soil", "tc": Color(1.05, 1.20, 1.25), "amount_b": 0.24, "has": "WATER",
			"deep": Color(0.09, 0.25, 0.27), "shore": Color(0.30, 0.33, 0.20), "sky": Color(0.66, 0.80, 0.88)},
	"steppe": {"a": "T_Steppe", "ta": Color(0.74, 0.74, 0.72), "ta2": Color(0.90, 0.82, 0.74), "sat": 0.56, "b": "T_Grass", "tb": Color(0.80, 0.70, 0.36),
			"c": "T_Soil", "tc": Color(1.75, 1.85, 1.85), "amount_b": 0.16, "tile_a": 3.8},
	"snow": {"a": "T_Snow", "ta": Color(0.74, 0.77, 0.82), "ta2": Color(0.86, 0.85, 0.85), "sat": 0.55, "b": "T_Snow", "tb": Color(0.66, 0.71, 0.80),
			"c": "T_Soil", "tc": Color(1.60, 1.95, 2.40), "keep": 0.62, "amount_b": 0.34, "tile_a": 7.0, "tile_b": 4.4,
			"tile_c": 3.6, "normal": 0.55, "gloss": 0.2, "has": "ICE",
			"deep": Color(0.16, 0.34, 0.46), "shore": Color(0.46, 0.64, 0.74), "sky": Color(0.80, 0.90, 0.98)},
	"marsh": {"a": "T_Grass", "ta": Color(0.84, 0.74, 0.58), "ta2": Color(1.12, 0.90, 0.58), "sat": 0.50, "tile_a": 3.4, "b": "T_Grass", "tb": Color(0.52, 0.66, 0.44),
			"c": "T_Marsh", "tc": Color(1.25, 1.20, 1.05), "amount_b": 0.30, "tile_c": 5.0, "gloss": 0.45, "has": "WATER",
			"deep": Color(0.05, 0.20, 0.18), "shore": Color(0.27, 0.30, 0.13), "sky": Color(0.58, 0.74, 0.68), "mist": Color(0.68, 0.76, 0.66, 0.26)},
	"ember": {"a": "T_Snow", "ta": Color(0.355, 0.36, 0.385), "ta2": Color(0.50, 0.475, 0.455), "sat": 0.10, "tile_a": 6.4, "b": "T_Basalt", "tb": Color(1.35, 1.25, 1.25),
			"c": "T_Rock", "tc": Color(0.46, 0.42, 0.42), "amount_b": 0.24, "tile_b": 4.2, "tile_c": 4.4, "keep": 0.18,
			"calm": 0.35, "normal": 0.7, "has": "LAVA", "glow": 1.0},
	"cave": {"a": "T_Rock", "ta": Color(0.58, 0.60, 0.68), "ta2": Color(0.76, 0.76, 0.82), "sat": 0.6, "b": "T_BasaltSlab", "tb": Color(0.95, 1.05, 1.30),
			"c": "T_Soil", "tc": Color(0.80, 0.86, 1.00), "amount_b": 0.34, "tile_a": 5.0, "tile_b": 4.6, "gloss": 0.3, "has": "WATER",
			"deep": Color(0.02, 0.16, 0.22), "shore": Color(0.08, 0.22, 0.28), "sky": Color(0.36, 0.62, 0.76), "glow": 0.16, "glow_col": Color(0.12, 0.70, 0.95)},
}
## The middle colour of each cover's painting (measured; the shader calms it toward this).
const MEAN := {"T_Grass": Color(0.36, 0.55, 0.15), "T_Steppe": Color(0.76, 0.58, 0.24), "T_Snow": Color(0.84, 0.88, 0.95), "T_Marsh": Color(0.28, 0.26, 0.17), "T_Ash": Color(0.17, 0.14, 0.13), "T_Rock": Color(0.46, 0.46, 0.45)}
static var _battle_shader := {}


## The battlefield's ground, its fine masks `shift` metres on, its plan mirrored and moved (`plan`: each battle on another
## piece of the land).
static func battle(land: String, shift: Vector2, plan: Vector3) -> ShaderMaterial:
	var hq := GameSettings.quality == "high"
	var d: Dictionary = FIELDS.get(land, FIELDS["steppe"])
	var defs := ("\n#define MID" if GameSettings.mid else "") if hq else "\n#define LOW"
	if d.has("has"):
		defs += "\n#define " + String(d["has"])
	if d.has("mist") and hq and not GameSettings.mid:
		defs += "\n#define MIST"
	if not _battle_shader.has(defs):
		var s := Shader.new()
		s.code = BATTLE.code.replace("shader_type spatial;", "shader_type spatial;" + defs)
		_battle_shader[defs] = s
	var m := ShaderMaterial.new()
	m.shader = _battle_shader[defs]
	for k in ["a", "b", "c"]:
		m.set_shader_parameter("tex_" + k, tex(d[k]))
		m.set_shader_parameter("tint_" + k, d["t" + k])
		if hq and k != "b":
			m.set_shader_parameter("nrm_" + k, normal(d[k]))
	if d.get("has", "") == "LAVA":
		m.set_shader_parameter("tex_l", tex("T_Lava"))
	m.set_shader_parameter("tint_a2", d["ta2"])
	m.set_shader_parameter("mean_a", MEAN[d["a"]])
	m.set_shader_parameter("mask", tex("T_FieldMask"))
	m.set_shader_parameter("field", tex("T_Field_" + (land if FIELDS.has(land) else "steppe")))
	m.set_shader_parameter("sat_a", d["sat"])
	for k in {"calm": 0.52, "amount_b": 0.0, "tile_a": 4.6, "tile_b": 5.2, "tile_c": 2.5, "gloss": 0.0, "keep": 0.0, "glow": 0.0}:
		m.set_shader_parameter(k, d.get(k, {"calm": 0.52, "tile_a": 4.6, "tile_b": 5.2, "tile_c": 2.5}.get(k, 0.0)))
	for k in ["deep", "shore", "sky"]:
		if d.has(k):
			m.set_shader_parameter(k + "_col", d[k])
	if d.has("glow_col"):
		m.set_shader_parameter("glow_col", d["glow_col"])
	if d.has("mist"):
		m.set_shader_parameter("mist", d["mist"])
	m.set_shader_parameter("normal_strength", d.get("normal", 0.6))
	m.set_shader_parameter("shift", shift)
	m.set_shader_parameter("plan", plan)
	return m
