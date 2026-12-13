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
	"plot": {"a": "T_Steppe", "ta": Color(0.6, 0.52, 0.42), "b": "T_Marsh", "tb": Color(0.95, 0.82, 0.66),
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
