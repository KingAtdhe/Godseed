class_name Look
extends RefCounted
## Finishing that is cheap on the Mobile renderer, shared by the battle, the city and the world map:
## colour grading (Environment adjustments), mild glow on bright / emissive things, a soft vignette, and blob
## contact shadows under units (the Mobile renderer has no SSAO, so the blobs ground them).
## GameSettings Low keeps the grading and the blobs (nearly free) and skips glow and the vignette.

static var _blob_mat: ShaderMaterial
static var _blob_mesh: PlaneMesh
const VIGNETTE := preload("res://shaders/vignette.gdshader")
const BLOB := preload("res://shaders/blob_shadow.gdshader")
const POOL := preload("res://shaders/divine_pool.gdshader")


## contrast / saturation per scene: the hand-painted textures are bright and flat under the filmic curve.
static func grade(e: Environment, contrast: float = 1.1, saturation: float = 1.06, brightness: float = 1.0,
		glow_threshold: float = 1.0) -> void:
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_white = 6.0       # keeps bright snow and plaster from clipping to flat white
	e.adjustment_enabled = true
	e.adjustment_contrast = contrast
	e.adjustment_saturation = saturation
	e.adjustment_brightness = brightness
	e.set_meta("glow_threshold", glow_threshold)
	apply_quality(e)


## Glow on High only. GameSettings.apply calls this for the open scene when the player changes quality.
static func apply_quality(e: Environment) -> void:
	var hq := GameSettings.quality == "high"
	e.glow_enabled = hq
	if hq:
		e.glow_intensity = 0.55
		e.glow_strength = 1.0
		e.glow_bloom = 0.02
		e.glow_hdr_threshold = float(e.get_meta("glow_threshold", 1.0))
		e.glow_hdr_scale = 2.0
		e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
		# levels 3-5 only: a wide, soft halo, and fewer passes than the default set on phones
		for i in 7:
			e.set_glow_level(i, 1.0 if i in [2, 3, 4] else 0.0)


## A full-screen soft vignette under the HUD (a CanvasLayer at layer 0; HUDs sit on layer 1).
static func vignette(parent: Node, strength: float = 0.35) -> void:
	var cl := CanvasLayer.new()
	cl.name = "Vignette"
	cl.add_to_group("vignette")  # GameSettings.apply shows it on High only
	cl.visible = GameSettings.quality == "high"
	cl.layer = 0
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = VIGNETTE
	m.set_shader_parameter("strength", strength)
	r.material = m
	cl.add_child(r)
	parent.add_child(cl)


## A soft dark disc on the ground under a unit, `size` metres across.
static func blob_shadow(parent: Node3D, size: float, y: float = 0.03) -> MeshInstance3D:
	if _blob_mat == null:
		_blob_mat = ShaderMaterial.new()
		_blob_mat.shader = BLOB
		_blob_mesh = PlaneMesh.new()
		_blob_mesh.size = Vector2.ONE
		_blob_mesh.material = _blob_mat
	var mi := MeshInstance3D.new()
	mi.name = "BlobShadow"
	mi.mesh = _blob_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3(size, 1.0, size)
	mi.position.y = y
	parent.add_child(mi)
	return mi


# ------------------------------------------------------------------------------------------- art direction: light
## The "GODSEED — Art direction" doc, Light: warm key, cool fill from above, rim, corner shade, divine light.

## Each domain's light colour (art direction palette): Seed glow, divine light, effects.
const DOMAIN_LIGHT := {"ember": Color(1.0, 0.54, 0.16), "tide": Color(0.56, 0.89, 0.88), "verdant": Color(0.72, 0.94, 0.42),
		"umbra": Color(0.7, 0.55, 1.0), "aurum": Color(1.0, 0.83, 0.42)}

## Each domain's main colour (roofs, banners, cloth).
const DOMAIN_MAIN := {"ember": Color(0.71, 0.28, 0.18), "tide": Color(0.18, 0.43, 0.49), "verdant": Color(0.31, 0.48, 0.23),
		"umbra": Color(0.29, 0.21, 0.38), "aurum": Color(0.18, 0.31, 0.6)}

static var _rim_cache := {}       # source material -> its rim-lit copy (shared by every instance)
static var _rim_new := 0          # copies made since the cache was last swept
static var _shade_mat: ShaderMaterial
static var _pool_mats := {}


## Sky ambient: cool blue light from above and warm earth light from below instead of one flat ambient colour,
## so the tops of things read sunlit-cool and the undersides warm. The sky is static, so Godot renders it once.
## horizon tints the band near the ground (the domain's colour, faintly). Keeps the scene's background colour.
static func sky_ambient(e: Environment, energy: float = 0.75, horizon: Color = Color(0.86, 0.84, 0.8)) -> void:
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.42, 0.56, 0.78)
	sm.sky_horizon_color = horizon
	sm.ground_horizon_color = horizon.darkened(0.15)
	sm.ground_bottom_color = Color(0.36, 0.3, 0.24)
	sm.sun_angle_max = 30.0
	var sky := Sky.new()
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_sky_contribution = 1.0
	e.ambient_light_energy = energy
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED


## A thin warm rim on every StandardMaterial3D under `n`, so silhouettes separate from the ground on a phone.
## Copies are cached per source material, so a whole army shares a handful of materials.
static func rim(n: Node, amount: float = 0.35) -> void:
	if GameSettings.quality != "high":
		return
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null:
			continue
		for s in m3.mesh.get_surface_count():
			var src := m3.get_active_material(s) as StandardMaterial3D
			if src == null or src.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED \
					or src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			if src.rim_enabled:
				continue
			var key := src.get_instance_id()
			if not _rim_cache.has(key):
				_rim_new += 1
				if _rim_new >= 64:   # each battle loads the models again, with new materials: forget the copies of
					_rim_new = 0     # freed ones (they kept those models' textures in memory too)
					for k in _rim_cache.keys():
						if not is_instance_id_valid(k):
							_rim_cache.erase(k)
				var m := src.duplicate() as StandardMaterial3D
				m.rim_enabled = true
				m.rim = amount
				m.rim_tint = 0.65
				_rim_cache[key] = m
			m3.set_surface_override_material(s, _rim_cache[key])


# ---------------------------------------------------------------------------------------------- the battle's light
## Each land its own hour: [sun colour, energy, height of the sun in degrees, horizon of the ambient sky, haze, its share,
## contrast, saturation].
const BATTLE_LIGHT := {
	"grass": [Color(1.0, 0.89, 0.72), 2.05, 50.0, Color(0.74, 0.82, 0.88), Color(0.56, 0.69, 0.74), 0.68, 1.06, 1.04],
	"steppe": [Color(1.0, 0.86, 0.66), 2.0, 44.0, Color(0.88, 0.80, 0.70), Color(0.88, 0.78, 0.64), 0.52, 1.08, 1.02],
	"snow": [Color(1.0, 0.90, 0.78), 1.65, 40.0, Color(0.74, 0.80, 0.90), Color(0.68, 0.76, 0.87), 0.50, 1.10, 0.96],
	"marsh": [Color(1.0, 0.92, 0.68), 2.1, 44.0, Color(0.76, 0.82, 0.70), Color(0.58, 0.68, 0.56), 0.66, 1.06, 1.04],
	"ember": [Color(1.0, 0.84, 0.70), 2.3, 44.0, Color(0.80, 0.70, 0.70), Color(0.37, 0.20, 0.16), 0.58, 1.06, 1.05],
	"cave": [Color(0.86, 0.93, 1.0), 1.9, 58.0, Color(0.46, 0.60, 0.80), Color(0.04, 0.09, 0.15), 0.9, 1.08, 1.06]}


static func battle_sun(sun: DirectionalLight3D, land: String) -> void:
	var d: Array = BATTLE_LIGHT.get(land, BATTLE_LIGHT["grass"])
	sun.light_color = d[0]
	sun.light_energy = d[1]
	sun.rotation_degrees = Vector3(-float(d[2]), -112.0, 0)     # from the left, a little behind the enemy
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.92
	sun.shadow_blur = 1.0
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	# one pass over just what is in view (Battlefield follows the zoom with the distance): as sharp as the two splits were,
	# and every body is drawn into the shadow map once instead of twice
	sun.directional_shadow_max_distance = 56.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_fade_start = 0.9
	unit_air(Color(0.40, 0.55, 0.82).lerp(d[3], 0.25), (d[0] as Color).lerp(Color.WHITE, 0.3) * 1.15, Color(0.15, 0.12, 0.09), d[0])


## The battle's picture: film curve with a real black, warm lights over cool shades (one small curve texture, no extra
## pass), and air that thickens with the distance from the camera's own place, so the back of the field recedes.
static func battle_grade(e: Environment, land: String) -> void:
	var d: Array = BATTLE_LIGHT.get(land, BATTLE_LIGHT["grass"])
	sky_ambient(e, 0.75, d[3])
	grade(e, float(d[6]), float(d[7]), 1.0, 1.0)
	e.adjustment_color_correction = _curve()
	e.background_color = d[4]
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_light_color = d[4]
	e.fog_light_energy = 1.0
	e.fog_density = float(d[5])
	e.fog_depth_curve = 1.0
	e.fog_depth_begin = 30.0
	e.fog_depth_end = 100.0
	e.fog_sky_affect = 0.0


static var _curve_tex: GradientTexture1D


## Split toning: shades lean to blue, lights to gold; black stays black and white white.
static func _curve() -> GradientTexture1D:
	if _curve_tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.12, 0.35, 0.65, 0.88, 1.0])
		g.colors = PackedColorArray([Color(0.004, 0.006, 0.014), Color(0.104, 0.112, 0.142), Color(0.348, 0.348, 0.358),
				Color(0.668, 0.652, 0.626), Color(0.905, 0.880, 0.835), Color(1.0, 0.99, 0.965)])
		_curve_tex = GradientTexture1D.new()
		_curve_tex.gradient = g
		_curve_tex.width = 256
	return _curve_tex


# --------------------------------------------------------------------------------------- the bodies on the battlefield
## shaders/unit.gdshader for everything that fights: see its head for what it does. Materials are shared by all units of
## a model; what differs from man to man (cloth, tone, the hit's flash) are instance uniforms, which cost nothing.

const UNIT_SHADER := preload("res://shaders/unit.gdshader")
static var _unit_shaders := {}
static var _unit_mats := {}       # source material -> its unit material
static var _air: Array = [Color(0.42, 0.56, 0.8), Color(1.0, 0.95, 0.84), Color(0.16, 0.13, 0.1), Color(1.0, 0.9, 0.74)]
## The cloth of each side: the player's in his god's colour, a rival lord's in his alliance's (Battlefield sets both).
static var cloth := [Color(0.7, 0.1, 0.08, 0.0), Color(0.7, 0.1, 0.08, 0.0)]
## Cloth colours by domain: DOMAIN_MAIN is for roofs, on a man of 90 pixels it has to be clearer.
const CLOTH := {"ember": Color(0.72, 0.10, 0.06), "tide": Color(0.05, 0.42, 0.50), "verdant": Color(0.20, 0.42, 0.10),
		"umbra": Color(0.24, 0.12, 0.38), "aurum": Color(0.08, 0.17, 0.42)}


## The alliances' cloth on the field: the Iron Covenant black iron under a rusty sign, the Drowned Moon pale silver, the Thornbound
## bramble green. None of them is any god's colour; against Verdant the Thornbound wear their autumn.
static func foe_cloth(rival: int, domain: String) -> Color:
	var c: Color = [Color(0.10, 0.105, 0.125), Color(0.66, 0.66, 0.80), Color(0.30, 0.40, 0.06)][clampi(rival, 0, 2)]
	if rival == 2 and domain == "verdant":
		c = Color(0.62, 0.36, 0.05)
	return Color(c, 1.0)


static func _unit_shader(two_sided: bool, low: bool, dark := false) -> Shader:
	var key := "%s%s%s" % [two_sided, low, dark]
	if not _unit_shaders.has(key):
		var s := UNIT_SHADER
		if two_sided or low or dark:
			s = Shader.new()
			var t := UNIT_SHADER.code
			if two_sided:
				t = t.replace("render_mode cull_back;", "render_mode cull_disabled;")
			if low:
				t = t.replace("shader_type spatial;", "shader_type spatial;\n#define LOW")
			if dark:
				t = t.replace("shader_type spatial;", "shader_type spatial;\n#define DARK")
			s.code = t
		_unit_shaders[key] = s
	return _unit_shaders[key]


## The unit shader `s` with an alternate look's turn of hue in it (Skins).
static func skinned(s: Shader) -> Shader:
	var key := "skin%d" % s.get_instance_id()
	if not _unit_shaders.has(key):
		var k := Shader.new()
		k.code = s.code.replace("shader_type spatial;", "shader_type spatial;\n#define SKIN")
		_unit_shaders[key] = k
	return _unit_shaders[key]


## A unit material of its own for a model's plain one (a god's crown in an alternate look).
static func unit_material(src: StandardMaterial3D) -> ShaderMaterial:
	return _unit_mat(src, false, GameSettings.quality != "high")


## What the steel mirrors and the colour of the rims: open sky by default; a cave, a night or a red dusk differ.
static func unit_air(sky: Color, horizon: Color, earth: Color, rim_light: Color) -> void:
	_air = [sky, horizon, earth, rim_light]
	for k in _unit_mats:
		_breathe(_unit_mats[k])


static func _breathe(m: ShaderMaterial) -> void:
	m.set_shader_parameter("gs_sky", _air[0])
	m.set_shader_parameter("gs_horizon", _air[1])
	m.set_shader_parameter("gs_earth", _air[2])
	if not m.get_meta("own_rim", false):
		m.set_shader_parameter("rim_col", _air[3])


## Dresses every lit, opaque mesh under `n` in the unit shader. hollow: a cold rim and a light that breathes.
static func unit(n: Node, hollow: bool = false) -> void:
	var low := GameSettings.quality != "high"
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null or m3.material_override != null:
			continue
		for s in m3.mesh.get_surface_count():
			var src := m3.get_active_material(s) as StandardMaterial3D
			if src == null or src.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED \
					or src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			var key := "%d|%s|%s" % [src.get_instance_id(), hollow, low]
			if not _unit_mats.has(key):
				_forget()
				_unit_mats[key] = _unit_mat(src, hollow, low)
			m3.set_surface_override_material(s, _unit_mats[key])


static func _forget() -> void:   # models freed with the last battle: their materials (and textures) go too
	for k: String in _unit_mats.keys():
		if not is_instance_id_valid(int(k.get_slice("|", 0))):
			_unit_mats.erase(k)


static func _unit_mat(src: StandardMaterial3D, hollow: bool, low: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _unit_shader(src.cull_mode == BaseMaterial3D.CULL_DISABLED, low, not src.emission_enabled)
	m.set_shader_parameter("albedo_tex", src.albedo_texture)
	m.set_shader_parameter("albedo_col", src.albedo_color)
	m.set_shader_parameter("orm_tex", src.roughness_texture)
	# Low never reads the normal map: let go of it (the model's own material kept it in memory); High fetches it again
	if low and src.normal_texture and src.normal_texture.resource_path != "":
		src.set_meta("normal", src.normal_texture.resource_path)
		src.normal_texture = null
	elif not low and src.normal_texture == null and src.has_meta("normal"):
		src.normal_texture = load(src.get_meta("normal"))
	if src.normal_texture and not low:
		m.set_shader_parameter("normal_tex", src.normal_texture)
	if src.roughness_texture == null:
		m.set_shader_parameter("metal_scale", src.metallic)
		m.set_shader_parameter("rough_add", src.roughness - 1.0)
	# champions and gods carry a light of their own with them (nobody may lose his face in the shade), the men a little of it
	var pic: String = src.albedo_texture.resource_path if src.albedo_texture else ""
	m.set_shader_parameter("fill", (0.26 if "Behemoth" in pic or "Tidelord" in pic or "PassGuardian" in pic else 0.13) if hollow else (0.62 if "/champions/" in pic else (0.40 if "/gods/" in pic or "/flameborn/" in pic else 0.20)))
	var paragon := "Paragons" in src.resource_name     # manes and tails of light: half its picture glows
	if src.emission_enabled:
		m.set_shader_parameter("emission_tex", src.emission_texture)
		m.set_shader_parameter("emission_energy", minf(src.emission_energy_multiplier, 1.7 if hollow else (1.2 if paragon else 2.2)))
		m.set_shader_parameter("emission_col", Color(1.0, 0.70, 0.22) if paragon else (src.emission if src.emission != Color.BLACK else Color.WHITE))
	if hollow:
		m.set_meta("own_rim", true)
		m.set_shader_parameter("rim_col", Color(0.45, 0.8, 1.0))
		m.set_shader_parameter("rim_amount", 3.2)
		m.set_shader_parameter("pulse", 1.0)
	_breathe(m)
	return m


## Sets one of the unit shader's instance uniforms (cloth, vary, flash) on every mesh under `n`.
static func unit_set(n: Node, what: StringName, v: Variant) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).material_override == null:
			(mi as MeshInstance3D).set_instance_shader_parameter(what, v)


## Soft dark shade on the ground round the foot of a building (fake ambient occlusion), `size` metres across.
static func corner_shade(parent: Node3D, size: float, y: float = 0.025) -> MeshInstance3D:
	if _shade_mat == null:
		_shade_mat = ShaderMaterial.new()
		_shade_mat.shader = BLOB
		_shade_mat.set_shader_parameter("strength", 0.55)
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE
	var mi := MeshInstance3D.new()
	mi.name = "CornerShade"
	mi.set_meta("batch_any", true)   # Batch may fold all shades into one draw
	mi.mesh = pm
	mi.material_override = _shade_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3(size, 1.0, size)
	mi.position.y = y
	parent.add_child(mi)
	return mi


## Divine light: a warm pool of light painted on the ground (additive, no lighting cost) plus a real light.
static func divine_pool(parent: Node3D, at: Vector3, colour: Color, size: float, energy: float) -> OmniLight3D:
	var key := colour.to_html()
	if not _pool_mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = POOL
		m.set_shader_parameter("colour", colour)
		_pool_mats[key] = m
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE
	var mi := MeshInstance3D.new()
	mi.name = "DivinePool"
	mi.mesh = pm
	mi.material_override = _pool_mats[key]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3(size, 1.0, size)
	mi.position = at + Vector3(0, 0.05, 0)
	parent.add_child(mi)
	var l := OmniLight3D.new()
	l.name = "DivineLight"
	l.light_color = colour
	l.light_energy = energy
	l.omni_range = size * 0.75
	l.omni_attenuation = 1.2
	l.shadow_enabled = false
	l.position = at + Vector3(0, size * 0.22, 0)
	parent.add_child(l)
	return l


## Stage mood: a new city starts bright and clear; each Godseed stage (0 Seed .. 4 Ascendant) adds warmth and gold.
static func stage_mood(e: Environment, sun: DirectionalLight3D, divine: OmniLight3D, stage: int) -> void:
	var t := clampf(stage / 4.0, 0.0, 1.0)
	sun.light_color = Color(1.0, 0.96, 0.9).lerp(Color(1.0, 0.86, 0.66), t)
	sun.light_energy = lerpf(1.25, 1.4, t)
	e.adjustment_saturation = lerpf(1.0, 1.1, t)
	e.adjustment_brightness = lerpf(1.0, 1.04, t)
	if divine:
		divine.light_energy = lerpf(2.5, 6.0, t)
