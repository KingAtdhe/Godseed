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
