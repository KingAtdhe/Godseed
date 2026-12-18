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
