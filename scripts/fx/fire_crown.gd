class_name FireCrown
extends GPUParticles3D
## Flameborn's crown of fire: additive, billboarded flame sprites rising from the top of the helm, plus a warm
## flickering light. Attached by hero_flameborn.gd to the FX_FireCrown socket (follows the head bone).
## Everything is built in code so there are no extra resource files to keep in sync.

@export var flame_size: float = 0.24
@export var light_energy: float = 1.6
@export var flame_count: int = 56
@export var emit_radius: float = 0.09
@export var rise_speed: float = 1.0
## > 0: flames rise from a ring of this radius (a crown) instead of a ball.
@export var ring_radius: float = 0.0
@export var flame_life: float = 0.75
## Overall brightness of each flame sprite (additive sprites stack up fast).
@export var intensity: float = 1.0
## Off for small flames (the Ember Sapling's buds) to keep the light count low on phones.
@export var with_light: bool = true

var _light: OmniLight3D
var _base_energy := 1.6
var _t := 0.0


func _ready() -> void:
	_base_energy = light_energy
	amount = flame_count
	lifetime = flame_life
	local_coords = false  # flames trail behind when he moves
	visibility_aabb = AABB(Vector3(-0.6, -0.3, -0.6), Vector3(1.2, 1.6, 1.2))

	var pm := ParticleProcessMaterial.new()
	if ring_radius > 0.0:
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		pm.emission_ring_axis = Vector3(0, 1, 0)
		pm.emission_ring_radius = ring_radius
		pm.emission_ring_inner_radius = ring_radius * 0.6
		pm.emission_ring_height = 0.03
	else:
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pm.emission_sphere_radius = emit_radius
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 14.0
	pm.initial_velocity_min = 0.45 * rise_speed
	pm.initial_velocity_max = 0.9 * rise_speed
	pm.gravity = Vector3(0, 0.8, 0)  # hot air rises
	pm.damping_min = 0.4
	pm.damping_max = 0.8
	pm.angle_min = -20.0   # painted tongues of flame: they stand up
	pm.angle_max = 20.0
	pm.scale_min = 0.6
	pm.scale_max = 1.0

	var size_curve := Curve.new()
	size_curve.add_point(Vector2(0.0, 0.55))
	size_curve.add_point(Vector2(0.25, 1.0))
	size_curve.add_point(Vector2(1.0, 0.0))
	var size_tex := CurveTexture.new()
	size_tex.curve = size_curve
	pm.scale_curve = size_tex

	var ramp := Gradient.new()
	var k := intensity
	ramp.set_color(0, Color(1.0, 0.85, 0.45, 0.9 * k))  # yellow core
	ramp.set_color(1, Color(0.6, 0.06, 0.0, 0.0))       # dark red, fading out
	ramp.add_point(0.3, Color(1.0, 0.5, 0.08, 0.8 * k))
	ramp.add_point(0.65, Color(0.9, 0.2, 0.02, 0.45 * k))
	var ramp_tex := GradientTexture1D.new()
	ramp_tex.gradient = ramp
	pm.color_ramp = ramp_tex
	process_material = pm

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true  # ramp colours are authored in sRGB; without this they render washed out
	mat.albedo_texture = UiSkin.fx("flame")
	mat.no_depth_test = false
	var quad := QuadMesh.new()
	quad.size = Vector2(flame_size, flame_size) * 2.0   # the flame fills about half its picture
	quad.material = mat
	draw_pass_1 = quad

	if with_light:
		_light = OmniLight3D.new()
		_light.light_color = Color(1.0, 0.5, 0.15)
		_light.light_energy = light_energy
		_light.omni_range = 3.0
		_light.position = Vector3(0, 0.25, 0)
		add_child(_light)
	emitting = true


func _process(delta: float) -> void:
	_t += delta
	if _light:
		_light.light_energy = light_energy * (0.85 + 0.15 * sin(_t * 17.0) * sin(_t * 7.3))


## Bigger, brighter flare (Cast). Call with 1.0 to return to normal.
func flare(strength: float = 1.8) -> void:
	speed_scale = strength
	if _light:
		light_energy = _base_energy * strength


## Burns out (death): stops emitting and fades the light.
func extinguish() -> void:
	emitting = false
	if _light:
		create_tween().tween_property(self, "light_energy", 0.0, 0.8)


static func _soft_dot() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t
