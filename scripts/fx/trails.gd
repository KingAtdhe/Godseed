class_name Trails
extends RefCounted
## What a march leaves behind it on the world map (a look: Ichor in the shop, one in the Season Pass). One small emitter a
## march, only while it walks near enough to be seen (MarchView).

const DEFS := {
	"embers": {"name": "Embers", "cost": 300, "a": Color(1.0, 0.55, 0.15), "b": Color(0.9, 0.12, 0.02), "up": 1.1, "size": 0.62, "add": true},
	"petals": {"name": "Petals", "cost": 300, "a": Color(1.0, 0.72, 0.82), "b": Color(0.95, 0.45, 0.62), "up": 0.25, "size": 0.52, "add": false},
	"frost": {"name": "Frost", "cost": 300, "a": Color(0.85, 0.97, 1.0), "b": Color(0.35, 0.68, 1.0), "up": 0.4, "size": 0.78, "add": true},
	"stars": {"name": "Starlight", "cost": 0, "a": Color(1.0, 0.95, 0.70), "b": Color(0.62, 0.48, 1.0), "up": 0.6, "size": 0.86, "add": true},
}


static func make(parent: Node3D, id: String) -> CPUParticles3D:
	if not DEFS.has(id):
		return null
	var d: Dictionary = DEFS[id]
	var p := CPUParticles3D.new()
	p.name = "Trail"
	p.amount = 110 if GameSettings.quality == "high" else 48      # a march covers some 20 m in a spark's life
	p.lifetime = 2.2
	p.local_coords = false
	p.emitting = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(1.3, 0.45, 1.3)
	p.direction = Vector3.UP
	p.spread = 40.0
	p.gravity = Vector3(0, -0.15 if id == "petals" else 0.1, 0)
	p.initial_velocity_min = float(d["up"]) * 0.5
	p.initial_velocity_max = float(d["up"])
	p.angular_velocity_min = -90.0
	p.angular_velocity_max = 90.0
	p.angle_max = 360.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var c := Curve.new()
	c.add_point(Vector2(0.0, 0.2))
	c.add_point(Vector2(0.15, 1.0))
	c.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = c
	var g := Gradient.new()
	g.set_color(0, d["a"])
	g.set_color(1, Color(d["b"], 0.0))
	g.add_point(0.6, d["b"])
	p.color_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2.ONE * float(d["size"]) * (1.0 if id != "petals" else 0.8)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if d["add"] else BaseMaterial3D.BLEND_MODE_MIX
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.albedo_texture = _spot(id)
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	return p


static var _spots := {}

## One spark, drawn once: a soft dot, a petal, a four-pointed star.
static func _spot(id: String) -> Texture2D:
	if _spots.has(id):
		return _spots[id]
	var im := Image.create(48, 48, false, Image.FORMAT_RGBA8)
	for y in 48:
		for x in 48:
			var v := (Vector2(x, y) - Vector2(23.5, 23.5)) / 23.5
			var a := pow(clampf(1.0 - v.length(), 0.0, 1.0), 1.6)
			if id == "petals":
				a = 1.0 - smoothstep(0.80, 1.0, Vector2(v.x * 1.9, v.y + 0.25 * v.x * v.x).length())
			elif id in ["stars", "frost"]:
				a = clampf(0.045 / (absf(v.x * v.y) + 0.012) * (1.0 - v.length()) * 0.45 + a * 0.6, 0.0, 1.0) * (1.0 - smoothstep(0.7, 1.0, v.length()))
			im.set_pixel(x, y, Color(1, 1, 1, a))
	im.generate_mipmaps()
	_spots[id] = ImageTexture.create_from_image(im)
	return _spots[id]
