class_name Skins
extends RefCounted
## Alternate looks for the five gods (sold in the shop, looks only). One turn of hue does the whole god: his Seed, Sapling, both
## bodies at every stage, his Aspect parts, his glow and his pictures. Which are worn is told by Store (`on`); no Game here.

## from hue, half its width, to, how much of the spread stays | saturation, value, least saturation that counts
const DEFS := {
	"ember": {"name": "Blue Flame", "text": "Kharzul burns so hot that his fire has turned blue.",
			"hue": Vector4(0.05, 0.105, 0.575, -0.45), "tone": Vector4(0.92, 1.08, 0.42, 1.0)},
	"tide": {"name": "Blood Tide", "text": "Merrowen as the drowned remember the sea: deep crimson.",
			"hue": Vector4(0.514, 0.13, 0.978, 0.35), "tone": Vector4(1.0, 0.95, 0.16, 1.0)},
	"verdant": {"name": "Autumn Court", "text": "Sylvara in the gold and copper of the last warm days.",
			"hue": Vector4(0.264, 0.16, 0.078, -0.35), "tone": Vector4(1.15, 1.12, 0.18, 1.0)},
	"umbra": {"name": "Ghostlight", "text": "Nocthis lit by the green lamps of the dead.",
			"hue": Vector4(0.764, 0.14, 0.417, 0.4), "tone": Vector4(0.95, 1.1, 0.14, 1.0)},
	"aurum": {"name": "Moonsilver", "text": "Solenne by night: her gold turned to silver.",
			"hue": Vector4(0.122, 0.075, 0.594, 0.4), "tone": Vector4(0.30, 1.06, 0.22, 1.0)},
}
const UI := preload("res://shaders/skin_ui.gdshader")
static var on := {}            # domain -> true: the looks the player wears
static var _mats := {}         # "material id|domain" -> its copy in that look
static var _ui := {}


## The domain whose look the picture `id` ("Flameborn_3", "seed_tide", a sapling) would wear, "" for anyone else.
static func domain_of(id: String) -> String:
	var bare := id.get_slice("_", 0)
	for d in UnitDefs.DOMAINS:
		if id == "seed_" + d or bare == String(UnitDefs.DOMAINS[d]["sapling"]) or bare in UnitDefs.DOMAINS[d]["bodies"]:
			return d
	return ""


## The material for a picture of `domain`'s god (null while he wears his own colours). force: to show it in the shop.
static func picture(domain: String, force := false) -> ShaderMaterial:
	if not DEFS.has(domain) or not (force or on.get(domain, false)):
		return null
	if not _ui.has(domain):
		var m := ShaderMaterial.new()
		m.shader = UI
		_paint(m, domain)
		_ui[domain] = m
	return _ui[domain]


static func _paint(m: ShaderMaterial, domain: String) -> void:
	m.set_shader_parameter("skin_hue", DEFS[domain]["hue"])
	m.set_shader_parameter("skin_tone", DEFS[domain]["tone"])


## Tells the round portrait's own shader (Hud.ROUND).
static func round_on(m: ShaderMaterial, domain: String) -> void:
	if on.get(domain, false):
		_paint(m, domain)


## Dresses everything under `n` (a god and what he wears) in his domain's look, when it is worn.
static func dress(n: Node, domain: String, force := false) -> void:
	if not DEFS.has(domain) or not (force or on.get(domain, false)):
		return
	for k: String in _mats.keys():      # models freed since: their copies go too
		if not is_instance_id_valid(int(k.get_slice("|", 0))):
			_mats.erase(k)
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or mi.name == "BlobShadow":
			continue
		if mi.material_override != null:
			var o := _copy(mi.material_override, domain)
			if o:
				mi.material_override = o
			continue
		for s in mi.mesh.get_surface_count():
			var c := _copy(mi.get_active_material(s), domain)
			if c:
				mi.set_surface_override_material(s, c)
	for l: Light3D in n.find_children("*", "Light3D", true, false):
		l.light_color = turn(l.light_color, domain)
	for p: CPUParticles3D in n.find_children("*", "CPUParticles3D", true, false):
		p.color = turn(p.color, domain)
		p.color_ramp = _ramp(p.color_ramp, domain)
	for p: GPUParticles3D in n.find_children("*", "GPUParticles3D", true, false):      # the fire crown, the buds' flames, an aura
		if p.has_meta("skinned"):
			continue
		p.set_meta("skinned", true)
		var pm := p.process_material as ParticleProcessMaterial
		if pm:
			pm = pm.duplicate()
			pm.color = turn(pm.color, domain)
			if pm.color_ramp is GradientTexture1D:
				var r := GradientTexture1D.new()
				r.gradient = _ramp(pm.color_ramp.gradient, domain)
				pm.color_ramp = r
			p.process_material = pm
		var q := p.draw_pass_1
		var m := q.surface_get_material(0) as StandardMaterial3D if q and q.get_surface_count() > 0 else null
		if m:
			m = m.duplicate()
			m.albedo_color = turn(m.albedo_color, domain)
			m.albedo_texture = _painted(m.albedo_texture, domain)
			q = q.duplicate()
			q.surface_set_material(0, m)
			p.draw_pass_1 = q


static func _ramp(g: Gradient, domain: String) -> Gradient:
	if g == null:
		return null
	var out: Gradient = g.duplicate()
	for i in out.get_point_count():
		out.set_color(i, turn(out.get_color(i), domain))
	return out


static var _sprites := {}

## A flame or a spark in the look's colours: a small copy, painted once.
static func _painted(t: Texture2D, domain: String) -> Texture2D:
	if t == null:
		return null
	var key := "%s|%s" % [t.resource_path if t.resource_path != "" else str(t.get_instance_id()), domain]
	if not _sprites.has(key):
		var im := t.get_image()
		if im == null:
			return t
		if im.is_compressed():
			im.decompress()
		im.convert(Image.FORMAT_RGBA8)
		im.resize(96, maxi(1, 96 * im.get_height() / im.get_width()), Image.INTERPOLATE_LANCZOS)
		for y in im.get_height():
			for x in im.get_width():
				var c := im.get_pixel(x, y)
				if c.a > 0.01:
					im.set_pixel(x, y, turn(c, domain))
		im.generate_mipmaps()
		_sprites[key] = ImageTexture.create_from_image(im)
	return _sprites[key]


static func _copy(src: Material, domain: String) -> Material:
	if src == null or src.has_meta("skinned"):
		return null
	var key := "%d|%s" % [src.get_instance_id(), domain]
	if _mats.has(key):
		return _mats[key]
	var out: Material = null
	if src is ShaderMaterial:
		if (src as ShaderMaterial).shader == null or not (src as ShaderMaterial).shader.code.contains("skin_linear"):
			return null
		out = src.duplicate()
		(out as ShaderMaterial).shader = Look.skinned((src as ShaderMaterial).shader)
		_paint(out, domain)
	elif src is StandardMaterial3D:
		var sm := src as StandardMaterial3D
		if sm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			out = sm.duplicate()     # an aura, a glow: its colour is all it has
			(out as StandardMaterial3D).albedo_color = turn(sm.albedo_color, domain)
			(out as StandardMaterial3D).emission = turn(sm.emission, domain)
		else:
			out = Look.unit_material(sm)
			(out as ShaderMaterial).shader = Look.skinned((out as ShaderMaterial).shader)
			_paint(out, domain)
	if out:
		out.set_meta("skinned", true)
		_mats[key] = out
	return out


## A colour in the look (lights, glows): as the shader does it.
static func turn(c: Color, domain: String) -> Color:
	var hue: Vector4 = DEFS[domain]["hue"]
	var tone: Vector4 = DEFS[domain]["tone"]
	var off := fposmod(c.h - hue.x + 0.5, 1.0) - 0.5
	var m := (1.0 - smoothstep(hue.y, hue.y + 0.035, absf(off))) * smoothstep(tone.z, tone.z + 0.18, c.s)
	return c.lerp(Color.from_hsv(fposmod(hue.z + off * hue.w, 1.0), minf(1.0, c.s * tone.x), c.v * tone.y, c.a), m)
