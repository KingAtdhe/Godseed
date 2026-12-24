class_name UiSkin
extends RefCounted
## The painted look of everything that is drawn by code: panels, plates, bars, paintings, header banners, gold-leaf
## lettering, effect sprites and ground circles. Metal, wood and enamel are painted by
## tools/ui/paint_skin.py, the paintings and icons were cut by tools/textures/cut_ui.py, the figures are renders of the
## game's own models (tools/ui/portraits.sh). A missing picture returns null and callers keep their plain drawing.
## Takes no game state, so probes can use it.

const GILDED := preload("res://shaders/gilded.gdshader")
static var _cache := {}
static var _gold: ShaderMaterial
static var _flat := {}


static func _load(path: String) -> Texture2D:
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]


static func tex(name: String) -> Texture2D:
	return _load("res://art/ui/skin/%s.png" % name)


## A painting: title, intro1..3, card_<domain>, head_<screen>.
static func scene(name: String) -> Texture2D:
	return _load("res://art/ui/scenes/%s.jpg" % name)


## An effect sprite or ground circle: white with alpha, tinted by the material.
static func fx(name: String) -> Texture2D:
	var t := _load("res://art/fx/sprites/%s.png" % name)
	return t if t != null else FireCrown._soft_dot()


# ---------------------------------------------------------------------------------------------------- 2D

## A panel: "panel" (plain, gold studs) or "panel_grand" (leaf corners, for cards over a dimmed screen).
static func panel(name: String = "panel", pad: float = 26.0, rim_only: bool = false) -> StyleBox:
	if name == "panel" and pad <= 24.0:   # a few lines over the map: the slim frame
		name = "panel_small"
	var t := tex(name + "_rim" if rim_only else name)
	if t == null:
		return UiKit.style(UiKit.INK, int(pad), 14, UiKit.GOLD)
	var s := StyleBoxTexture.new()
	s.texture = t
	s.set_texture_margin_all({"panel_grand": 78.0, "panel_small": 28.0}.get(name, 64.0))
	s.content_margin_left = pad + 6.0
	s.content_margin_right = pad + 6.0
	s.content_margin_top = pad
	s.content_margin_bottom = pad
	s.modulate_color = Color(1, 1, 1, 0.97)
	return s


## A sheet of parchment for anything written to be read (mail, Codex pages); put dark ink text on it.
static func parchment(parent: Node) -> PanelContainer:
	var box := PanelContainer.new()
	var t := _load("res://art/textures/T_Parchment.png")
	var sb: StyleBox = UiKit.style(Color(0.85, 0.75, 0.58), 14, 6)
	if t != null:
		var s := StyleBoxTexture.new()
		s.texture = t
		s.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		s.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		for side in 4:
			s.set_content_margin(side, 18.0)
		sb = s
	box.add_theme_stylebox_override("panel", sb)
	parent.add_child(box)
	return box


## A tray in a panel's board that holds one thing of a list: "row", "row_gold" (yours, chosen, to claim) or "slot" (sunk, dark).
static func tray(name: String = "row", pad_x: float = 14.0, pad_y: float = 8.0, tint: Color = Color.WHITE) -> StyleBox:
	var t := tex(name)
	if t == null:
		return UiKit.style(Color(0, 0, 0, 0.25), int(pad_y), 8)
	var key := "%s|%s|%s|%s" % [name, pad_x, pad_y, tint]
	if _trays.has(key):
		return _trays[key]
	var s := StyleBoxTexture.new()
	s.texture = t
	s.set_texture_margin_all(16.0)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	s.modulate_color = tint
	_trays[key] = s
	return s


static var _trays := {}


## The frame of a portrait card, tinted (a champion's rarity); its window is empty.
static func card_frame(tint: Color) -> StyleBox:
	var t := tex("card")
	if t == null:
		return UiKit.style(Color(0, 0, 0, 0), 0, 8, tint)
	var s := StyleBoxTexture.new()
	s.texture = t
	s.set_texture_margin_all(30.0)
	s.draw_center = false
	s.modulate_color = tint
	return s


## A thin rule with a stud: between the parts of a panel.
static func rule(parent: Node, height: float = 18.0) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex("rule")
	r.custom_minimum_size = Vector2(0, height)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


## A button plate: "button", "button_pressed", "button_disabled" or "tab".
static func plate(name: String, pad_x: float = 26.0, pad_y: float = 10.0, tint: Color = Color.WHITE) -> StyleBox:
	var t := tex(name)
	if t == null:
		return UiKit.style(UiKit.STONE * tint, int(pad_y), 10, UiKit.RIM)
	var sq := name.replace("button", "square") if name.begins_with("button") else ""
	return PlateBox.make(t, {"plaque": 40.0, "chip": 34.0}.get(name, 32.0), pad_x, pad_y, tex(sq) if sq != "" else null, tint)


static func bar(name: String) -> StyleBox:
	var t := tex(name)
	if t == null:
		return UiKit.style(Color(0.08, 0.07, 0.06) if name == "bar" else Color(0.85, 0.62, 0.26), 2, 6)
	return PlateBox.make(t, 22.0, 4.0, 6.0)


## Button plates whose text and icon keep clear of the end ornaments, for a button `h` units high; `tile`
## gives the plain square-cornered plate (buttons with a portrait).
static var _wide := {}

static func clear_ends(b: Button, h: float, tile: bool = false) -> void:
	var pad := 20.0 if tile and b.icon == null and b.text.length() > 3 else 12.0 if tile else 10.0 + 20.0 * clampf(h, 40.0, 110.0) / 104.0
	var face := "button_primary" if b.has_meta("primary") else "button"
	for e in [["normal", face, Color.WHITE], ["hover", face, Color(1.12, 1.1, 1.06)],
			["pressed", "button_pressed", Color.WHITE], ["disabled", "button_disabled", Color.WHITE]]:
		if b.has_theme_stylebox_override(e[0]):
			continue
		var k := "%s%s%d%s" % [e[0], face, int(pad), tile]
		if not _wide.has(k):
			_wide[k] = plate(e[1], pad, 13.0 if tile else 10.0, e[2])
			if tile and _wide[k] is PlateBox:
				(_wide[k] as PlateBox).always_tall = true
		b.add_theme_stylebox_override(e[0], _wide[k])


## Gold leaf for lettering: only gold-coloured text takes it, so it is safe on whole buttons and labels.
static func gild(c: CanvasItem) -> void:
	if tex("panel") == null or c.material != null:
		return
	if _gold == null:
		_gold = ShaderMaterial.new()
		_gold.shader = GILDED
		_gold.set_shader_parameter("leaf", _load("res://art/textures/T_Gold.png"))
	c.material = _gold


## A title over a painted strip (UiSkin.scene "head_<name>"): the picture's calm left side carries the words.
static func header(parent: Node, text: String, name: String, size: int = 36, height: float = 92.0) -> Label:
	var t := scene("head_" + name)
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UiKit.display_font(700))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", UiKit.GOLD)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02, 0.95))
	l.add_theme_constant_override("outline_size", 10)
	gild(l)
	if t == null:
		parent.add_child(l)
		return l
	var box := MarginContainer.new()
	box.custom_minimum_size = Vector2(0, height)
	box.clip_contents = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(box)
	var pic := TextureRect.new()
	pic.texture = t
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(pic)
	var shade := TextureRect.new()
	shade.texture = _fade()
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(shade)
	var pad := StyleBoxEmpty.new()
	pad.content_margin_left = 22.0
	pad.content_margin_right = 22.0
	l.add_theme_stylebox_override("normal", pad)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_vertical = Control.SIZE_FILL
	box.add_child(l)
	return l


static func _fade() -> Texture2D:
	if not _cache.has("fade"):
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.45, 0.8])
		g.colors = PackedColorArray([Color(0.05, 0.03, 0.02, 0.8), Color(0.05, 0.03, 0.02, 0.45), Color(0.05, 0.03, 0.02, 0.0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.width = 128
		t.height = 4
		_cache["fade"] = t
	return _cache["fade"]


## A dark plaque behind a line of text laid over the 3D view (status lines, toasts).
static func backed(l: Label, pad_x: float = 34.0, pad_y: float = 10.0) -> void:
	l.add_theme_stylebox_override("normal", plate("plaque", pad_x, pad_y))


## Adds a name plaque centred on `p` to a control's batch: a stone face tinted `bg`, a gold rim, the text on it.
static func plaque(b: QuadBatch, font: Font, p: Vector2, text: String, col: Color, bg: Color, fs: int) -> void:
	var line := FastText.line(font, text, fs)
	var size := line.size
	var r := Rect2(p - Vector2(size.x * 0.5 + 10, size.y * 0.5 + 4), Vector2(size.x + 20, size.y + 8))
	var face := tex("plaque_face")
	if face:
		var pr := r.grow_individual(12, 4, 12, 4)
		b.claim(pr)
		b.plate(pr, face, 40.0, Color(bg.lightened(0.12), maxf(bg.a, 0.8)))
		b.plate(pr, tex("plaque_rim"), 40.0)
	else:
		b.claim(r)
		b.box(r, bg)
	line.draw(b, Vector2(r.position.x + 10, r.position.y + 4 + fs * 0.92), col)


# ---------------------------------------------------------------------------------------------------- 3D

## Flat unshaded material with an effect sprite, for a ground circle.
static func decal_mat(name: String, col: Color, add: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = fx(name)
	m.albedo_color = col
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_receive_shadows = true
	m.disable_fog = true   # it is a mark for the player, not a thing in the air: fog greyed the far rings
	return m


## A ground circle of radius 1 (scale it), lying flat and facing up.
static func decal(name: String, col: Color, add: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if not _flat.has("unit"):
		var p := PlaneMesh.new()
		p.size = Vector2(2, 2)
		_flat["unit"] = p
	mi.mesh = _flat["unit"]
	mi.material_override = decal_mat(name, col, add)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
