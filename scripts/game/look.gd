class_name Look
extends RefCounted
## The finishing look shared by the battle, the city and the world map (graphics quality pass, 13 Dec 2026):
##   ground_material(set)  shaders/ground.gdshader with three art/textures tiles per biome (+ normal maps)
##   grade(env, scene)     glow on bright and emissive things, contrast / saturation, per scene
##   vignette(parent)      a soft dark edge drawn over the 3D view, under the HUD
##   blob(parent, radius)  a soft contact shadow under a unit (the Mobile renderer has no SSAO)
## GameSettings quality "low" drops the costly parts: glow, the vignette, the ground's normal maps and wide sample,
## and normal maps on MapProps.tmat surfaces. Blob shadows stay (one quad each, and on Low there are no real shadows).

const T := "res://art/textures/"

## Ground sets. a / b / c = texture names, ta / tb / tc = tints, tile = metres per repeat of a, b, c,
## cover = share of the ground for b and c. Optional: macro, macro_tint, hot_cool, hot_emit, normal, rough.
const GROUND := {
	"grass": {"a": "T_Grass", "b": "T_Steppe", "c": "T_Marsh",
		"ta": Color(0.72, 0.8, 0.58), "tb": Color(0.76, 0.74, 0.52), "tc": Color(0.95, 0.9, 0.78),
		"tile": Vector3(10.0, 12.5, 11.0), "cover": Vector2(0.2, 0.14), "origin": Vector2(40, 70)},
	"steppe": {"a": "T_Steppe", "b": "T_Grass", "c": "T_Rock",
		"ta": Color(0.86, 0.8, 0.66), "tb": Color(0.78, 0.76, 0.5), "tc": Color(0.82, 0.76, 0.64),
		"tile": Vector3(11.0, 11.5, 8.0), "cover": Vector2(0.2, 0.1), "origin": Vector2(-55, 20)},
	"snow": {"a": "T_Snow", "b": "T_Snow", "c": "T_Rock",
		"ta": Color(0.8, 0.83, 0.88), "tb": Color(0.74, 0.78, 0.86), "tc": Color(0.7, 0.72, 0.78),
		"tile": Vector3(12.0, 15.0, 8.0), "cover": Vector2(0.3, 0.08), "macro": 0.1,
		"macro_tint": Color(0.92, 0.96, 1.05), "origin": Vector2(15, -45)},
	"marsh": {"a": "T_Marsh", "b": "T_Grass", "c": "T_Marsh",
		"ta": Color(0.95, 0.95, 0.88), "tb": Color(0.5, 0.57, 0.38), "tc": Color(0.62, 0.66, 0.62),
		"tile": Vector3(10.0, 11.0, 13.0), "cover": Vector2(0.24, 0.25), "origin": Vector2(-30, -80)},
	"ember": {"a": "T_Ash", "b": "T_Basalt", "c": "T_Ash",
		"ta": Color(1.1, 1.02, 0.98), "tb": Color(1.1, 1.06, 1.05), "tc": Color(1.0, 1.0, 1.0),
		"tile": Vector3(11.0, 9.0, 12.0), "cover": Vector2(0.22, 0.26), "hot_cool": 0.9, "hot_emit": 1.8,
		"macro_tint": Color(1.05, 0.9, 0.85), "origin": Vector2(65, -10)},
	# the city's lawn: calmer grass with dry and trodden patches
	"city": {"a": "T_Grass", "b": "T_Steppe", "c": "T_Marsh",
		"ta": Color(0.64, 0.73, 0.52), "tb": Color(0.7, 0.68, 0.5), "tc": Color(0.95, 0.9, 0.78),
		"tile": Vector3(11.0, 12.5, 11.5), "cover": Vector2(0.16, 0.12)},
	# an empty city plot: packed dirt with stones and a little gravel
	"plot": {"a": "T_Steppe", "b": "T_Cobblestone", "c": "T_Rock",
		"ta": Color(0.5, 0.42, 0.34), "tb": Color(0.62, 0.58, 0.52), "tc": Color(0.6, 0.56, 0.5),
		"tile": Vector3(5.0, 2.6, 4.0), "cover": Vector2(0.22, 0.18), "mask": 22.0, "macro": 0.1,
		"macro_tint": Color(1.0, 1.0, 1.0)},
}

static var _ground := {}
static var _blob_mat: StandardMaterial3D
static var _blob_mesh: PlaneMesh
static var _vignette_shader: Shader


static func high() -> bool:
	return GameSettings.quality != "low"


static func ground_material(set_name: String) -> ShaderMaterial:
	var key := "%s|%s" % [set_name, GameSettings.quality]
	if _ground.has(key):
		return _ground[key]
	var g: Dictionary = GROUND.get(set_name, GROUND["grass"])
	var sh := Shader.new()
	var code: String = (load("res://shaders/ground.gdshader") as Shader).code
	sh.code = code if high() else code.replace("//LOW_FLAG", "#define LOW")
	var m := ShaderMaterial.new()
	m.shader = sh
	for k in ["a", "b", "c"]:
		m.set_shader_parameter("tex_" + k, load(T + g[k] + ".png"))
		if high():
			m.set_shader_parameter("nrm_" + k, load(T + g[k] + "_N.png"))
		m.set_shader_parameter("tint_" + k, g["t" + k])
	m.set_shader_parameter("noise", load(T + "T_GroundNoise.png"))
	m.set_shader_parameter("tile", g["tile"])
	m.set_shader_parameter("cover", g["cover"])
	m.set_shader_parameter("mask_tile", g.get("mask", 110.0))
	m.set_shader_parameter("origin", g.get("origin", Vector2.ZERO))
	m.set_shader_parameter("macro_amount", g.get("macro", 0.16))
	m.set_shader_parameter("macro_tint", g.get("macro_tint", Color(1.0, 0.95, 0.85)))
	m.set_shader_parameter("hot_cool", g.get("hot_cool", 0.0))
	m.set_shader_parameter("hot_emit", g.get("hot_emit", 0.0))
	_ground[key] = m
	return m


## Colour grading and glow for a scene's Environment ("battle", "city", "world").
static func grade(e: Environment, scene: String) -> void:
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_white = 1.6   # snow and bright stone keep their detail instead of clipping to white
	e.tonemap_exposure = 1.06
	e.adjustment_enabled = true
	e.adjustment_brightness = 1.0
	match scene:
		"battle":
			e.adjustment_contrast = 1.1
			e.adjustment_saturation = 0.92
		"city":
			e.adjustment_contrast = 1.08
			e.adjustment_saturation = 0.9
		_:
			e.adjustment_contrast = 1.06
			e.adjustment_saturation = 0.97
	e.glow_intensity = 0.55
	e.glow_strength = 0.9
	e.glow_bloom = 0.0
	e.glow_hdr_threshold = 1.0
	e.glow_hdr_scale = 2.0
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	e.set_meta("glow_wanted", true)
	apply_quality(e)


## Called again by GameSettings when the quality changes.
static func apply_quality(e: Environment) -> void:
	e.glow_enabled = bool(e.get_meta("glow_wanted", e.glow_enabled)) and high()


## A soft dark edge over the 3D view (under every HUD layer). Hidden on Low.
static func vignette(parent: Node, strength: float = 0.32) -> CanvasLayer:
	if _vignette_shader == null:
		_vignette_shader = Shader.new()
		_vignette_shader.code = """shader_type canvas_item;
uniform float strength = 0.32;
uniform float inner = 0.42;
uniform float outer = 0.95;
void fragment() {
	vec2 d = (UV - 0.5) * vec2(1.0, 0.82) * 2.0;
	float v = smoothstep(inner, outer, length(d) * 0.72);
	COLOR = vec4(0.03, 0.02, 0.04, v * v * strength);
}
"""
	var cl := CanvasLayer.new()
	cl.name = "Vignette"
	cl.layer = -1
	cl.add_to_group("vignette")
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = _vignette_shader
	m.set_shader_parameter("strength", strength)
	r.material = m
	cl.add_child(r)
	cl.visible = high()
	parent.add_child(cl)
	return cl


## A soft round contact shadow on the ground under a unit (one cached quad mesh and material for all).
static func blob(parent: Node3D, radius: float) -> MeshInstance3D:
	if _blob_mat == null:
		var gr := Gradient.new()
		gr.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		gr.colors = PackedColorArray([Color(0, 0, 0, 0.62), Color(0, 0, 0, 0.36), Color(0, 0, 0, 0.0)])
		var gt := GradientTexture2D.new()
		gt.gradient = gr
		gt.width = 64
		gt.height = 64
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		_blob_mat = StandardMaterial3D.new()
		_blob_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_blob_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_blob_mat.albedo_texture = gt
		_blob_mat.render_priority = -1  # under the team rings
		_blob_mesh = PlaneMesh.new()
		_blob_mesh.size = Vector2.ONE
		_blob_mesh.material = _blob_mat
	var mi := MeshInstance3D.new()
	mi.name = "BlobShadow"
	mi.mesh = _blob_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var d := radius * 2.7
	mi.scale = Vector3(d, 1.0, d)
	mi.position.y = 0.02
	parent.add_child(mi)
	return mi
