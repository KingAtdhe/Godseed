class_name Hud
extends RefCounted
## The pieces of the HUD over the world map and the city (interface round 50): the god's plate with his portrait and the ring
## that fills toward his next stage, the row of stocks, the day's plate, round medal buttons with a badge, small round ones
## beside the map. Names Game, so only scenes may use it (like Details).

const GOD_W := 332.0          # the god's plate, upper left
const TOP_FOOT := 118.0       # where the left column begins under it
const ROW_FOOT := 70.0        # the foot of the stocks
const SIDE_R := 160.0         # the medals' column on the right
const SIDE_L := 340.0         # the left column: missions, marches, the small map


# ------------------------------------------------------------------------------------------------------ medals

## A round button's face: the medal over the upper square and the picture on it, room for the name under it.
class MedalBox:
	extends StyleBox
	var tex: Texture2D
	var icon: Texture2D
	var d := 92.0
	var ic := 60.0
	var tint := Color.WHITE
	var icon_tint := Color.WHITE

	func _draw(ci: RID, r: Rect2) -> void:
		var x := r.position.x + (r.size.x - d) * 0.5
		if tex != null:
			var g := d * 18.0 / 168.0      # the picture's own margin for its shadow
			tex.draw_rect(ci, Rect2(x - g * 0.5, r.position.y - g * 0.5, d + g, d + g), false, tint)
		if icon != null:
			icon.draw_rect(ci, Rect2(x + (d - ic) * 0.5, r.position.y + (d - ic) * 0.5, ic, ic), false, icon_tint)


static func _medal_box(name: String, d: float, icon: Texture2D, ic: float, tint: Color, icon_tint: Color) -> MedalBox:
	var b := MedalBox.new()
	b.tex = UiSkin.tex(name)
	b.icon = icon
	b.d = d
	b.ic = ic
	b.tint = tint
	b.icon_tint = icon_tint
	b.content_margin_left = 0.0
	b.content_margin_right = 0.0
	b.content_margin_top = d - 5.0      # the name's first line lies on the lower rim
	b.content_margin_bottom = 0.0
	return b


## A round button: the picture on a medal, the name under it (none: only the medal). `text` is the English name: the tutorial's
## pointer and the probes find it by that.
static func medal(parent: Node, text: String, icon: Texture2D, cb: Callable, d: float = 92.0, face: String = "medal", width: float = 0.0, icon_tint := Color.WHITE) -> Button:
	var b := Button.new()
	b.set_meta("bare", true)
	b.set_meta("medal", d)
	b.focus_mode = Control.FOCUS_NONE
	var ic := roundf(d * (0.72 if face != "gem" else 0.60))
	b.add_theme_stylebox_override("normal", _medal_box(face, d, icon, ic, Color.WHITE, icon_tint))
	b.add_theme_stylebox_override("hover", _medal_box(face, d, icon, ic, Color(1.1, 1.08, 1.04), icon_tint))
	b.add_theme_stylebox_override("pressed", _medal_box("medal_on" if face != "gem" else "gem", d, icon, ic, Color.WHITE, icon_tint))
	b.add_theme_stylebox_override("disabled", _medal_box("medal_off", d, icon, ic, Color.WHITE, Color(0.72, 0.72, 0.74, 0.85)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", Color(1.0, 0.92, 0.74))
	b.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02, 0.95))
	b.add_theme_constant_override("outline_size", 9)
	b.pressed.connect(cb)
	parent.add_child(b)
	name_medal(b, text, width if width > 0.0 else d + 44.0)
	return b


## Sets a medal's name: one line or two, in letters that fit its width.
static func name_medal(b: Button, text: String, width: float) -> void:
	var d: float = b.get_meta("medal")
	b.text = text
	if text == "":
		for s in ["normal", "hover", "pressed", "disabled"]:
			b.get_theme_stylebox(s).content_margin_top = 0.0
		b.custom_minimum_size = Vector2(d, d)
		return
	var f := b.get_theme_font("font")
	var words := Lang.t(text)
	var fs := 20
	var one := 0.0
	while fs > 14:
		one = f.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if one <= width - 6.0:
			break
		var widest := 0.0
		for w in words.split(" "):
			widest = maxf(widest, f.get_string_size(w, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
		if widest <= width - 6.0 and f.get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_CENTER, width, fs).y < 2.5 * f.get_height(fs):
			break
		fs -= 1
	b.add_theme_font_size_override("font_size", fs)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if f.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width - 1.0 else TextServer.AUTOWRAP_OFF
	b.custom_minimum_size = Vector2(width, ceilf(d - 5.0 + f.get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_CENTER, width, fs).y))


## The mark on a medal's upper right: a number, or "!" (something to claim: green). "" takes it away.
static func badge(b: Control, text: String, claim: bool = false, at: Vector2 = Vector2.INF) -> void:
	var m := b.get_node_or_null("Badge") as TextureRect
	if m == null:
		if text == "":
			return
		m = TextureRect.new()
		m.name = "Badge"
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		m.size = Vector2(42, 42)
		var l := Label.new()
		l.name = "N"
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.add_theme_font_size_override("font_size", 22)
		l.add_theme_color_override("font_outline_color", Color(0.12, 0.02, 0.0, 0.9))
		l.add_theme_constant_override("outline_size", 5)
		m.add_child(l)
		b.add_child(m)
	m.visible = text != ""
	if text == "":
		return
	var l := m.get_node("N") as Label
	if l.text != text:
		l.text = text
		l.add_theme_font_size_override("font_size", 22 if text.length() < 3 else 17)
	m.texture = UiSkin.tex("badge_gold" if claim else "badge")
	var d: float = b.get_meta("medal", 92.0)
	m.position = at if at != Vector2.INF else Vector2((b.size.x + d) * 0.5 - 36.0, -6.0)
	if claim and not GameSettings.reduce_motion and not m.has_meta("tw"):
		var tw := m.create_tween().set_loops()
		m.set_meta("tw", tw)
		m.pivot_offset = Vector2(21, 21)
		tw.tween_property(m, "scale", Vector2(1.14, 1.14), 0.45).set_trans(Tween.TRANS_SINE)
		tw.tween_property(m, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_SINE)


# ------------------------------------------------------------------------------------------------------ the stocks

## One stock in the row: a place for the finger and a number; the row draws them all at once.
class Chip:
	extends Control
	var icon: Texture2D
	var col := Color.WHITE
	var text := "":
		set(v):
			if v != text:
				if text != "" and is_inside_tree():
					flash = 1.0
				text = v
				if get_parent():
					(get_parent() as Control).queue_redraw()
	var flash := 0.0


class Row:
	extends Control
	var gap := 8.0
	var h := 46.0
	var fs := 24
	var _busy := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(_lay)

	func chip(icon: Texture2D, details: Variant, col: Color = Color.WHITE) -> Chip:
		var c := Chip.new()
		c.icon = icon
		c.col = col
		c.mouse_filter = Control.MOUSE_FILTER_STOP
		HoldCard.on(c, details)
		add_child(c)
		return c

	## The stocks' pictures in one texture, near the size they are drawn at: one call for all of them.
	static var _sheet := {}

	static func _pictures(pics: Array) -> Dictionary:
		var key := pics.map(func(t): return t.resource_path)
		if _sheet.get("key", []) == key:
			return _sheet
		const S := 72
		var img := Image.create((S + 4) * pics.size(), S + 4, false, Image.FORMAT_RGBA8)
		_sheet = {"key": key}
		for i in pics.size():
			var one: Image = (pics[i] as Texture2D).get_image()
			if one.is_compressed():
				one.decompress()
			one.clear_mipmaps()
			one.convert(Image.FORMAT_RGBA8)
			one.resize(S, S, Image.INTERPOLATE_LANCZOS)
			img.blit_rect(one, Rect2i(0, 0, S, S), Vector2i((S + 4) * i + 2, 2))
			_sheet[pics[i]] = QuadBatch.corners(Rect2(float((S + 4) * i + 2) / img.get_width(), 2.0 / img.get_height(), float(S) / img.get_width(), float(S) / img.get_height()))
		_sheet["tex"] = ImageTexture.create_from_image(img)
		return _sheet

	## As wide as the numbers want, all in the room there is.
	func _lay() -> void:
		var n := 0
		for c in get_children():
			n += 1 if c is Chip and c.visible else 0
		if n == 0:
			return
		var w := floorf(clampf((size.x - gap * (n - 1)) / n, 92.0, 148.0))
		var x := 0.0
		for c in get_children():
			if c is Chip and c.visible:
				c.position = Vector2(x, 0)
				c.size = Vector2(w, h + 8.0)
				x += w + gap
		queue_redraw()

	func _process(d: float) -> void:   # a stock that changed glows up for a moment
		var on := false
		for c in get_children():
			if c is Chip and c.flash > 0.0:
				c.flash = maxf(0.0, c.flash - d * 2.2) if not GameSettings.reduce_motion else 0.0
				on = true
		if on:
			queue_redraw()

	func _draw() -> void:
		var b := QuadBatch.new(get_canvas_item())
		var font := ThemeDB.fallback_font
		var plate := UiSkin.tex("chip")
		var rim := UiSkin.tex("plaque_rim")
		var chips: Array = get_children().filter(func(c): return c is Chip and c.visible)
		for c in chips:
			var r := Rect2(c.position + Vector2(8, 2), Vector2(c.size.x - 8.0, h - 2.0))
			if plate:
				b.plate(r, plate, 34.0, Color.WHITE.lerp(Color(1.5, 1.25, 0.8), c.flash))
			else:
				b.box(r, Color(0, 0, 0, 0.6))
		var sheet := _pictures(chips.map(func(c): return c.icon).filter(func(t): return t != null))
		for c in chips:
			if c.icon:
				var s: float = h + 6.0 + 8.0 * c.flash
				b.add(sheet["tex"].get_rid(), QuadBatch.corners(Rect2(c.position + Vector2(h * 0.5 - s * 0.5, h * 0.5 - s * 0.5), Vector2(s, s))), sheet[c.icon], Color.WHITE)
		var dark := Color(0.04, 0.02, 0.01, 0.85)
		for c in chips:
			var room: float = c.size.x - h - 14.0
			var f := fs
			while f > 16 and font.get_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, f).x > room:
				f -= 1
			var l := FastText.line(font, c.text, f)
			var at: Vector2 = c.position + Vector2(h + 4.0 + maxf(0.0, (room - l.size.x) * 0.5), h * 0.5 + f * 0.36)
			for o in [Vector2(0, 2), Vector2(1, 1), Vector2(-1, 1)]:
				l.draw(b, at + o, dark)
			l.draw(b, at, c.col.lerp(Color(1.0, 0.9, 0.5), c.flash))
		b.flush()


## The top of the screen: the god's plate, the stocks, the day, the menu. Returns {bar, god, row, chips, troops, marches, day, menu}.
## `on_god`, `on_day`, `on_menu`: what a tap does.
static func top(ui: Node, on_god: Callable, on_day: Callable, on_menu: Callable, on_shop := Callable()) -> Dictionary:
	var out := {}
	var shade := TextureRect.new()      # no bar: the map goes on under a dark fall
	shade.texture = UiSkin.tex("shade_top")
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.anchor_right = 1.0
	shade.offset_bottom = 128.0
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(shade)
	var bar := Control.new()
	bar.anchor_right = 1.0
	bar.offset_bottom = ROW_FOOT
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(bar)
	out["bar"] = bar
	out["god"] = GodPlate.new()
	bar.add_child(out["god"])
	(out["god"] as Button).pressed.connect(on_god)
	HoldCard.on(out["god"], Details.realm)
	var menu := medal(bar, "", Icons.res("ui_menu"), on_menu, 68.0)
	menu.name = "Menu"
	menu.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	menu.position = Vector2(-80, 6)
	menu.offset_left = -80.0
	menu.offset_right = -12.0
	menu.offset_top = 6.0
	menu.offset_bottom = 74.0
	out["menu"] = menu
	var day := DayPlate.new()
	bar.add_child(day)
	day.anchor_left = 1.0
	day.anchor_right = 1.0
	day.offset_left = -80.0 - DayPlate.W - 8.0
	day.offset_right = -88.0
	day.offset_top = 6.0
	day.offset_bottom = 72.0
	day.pressed.connect(on_day)
	out["day"] = day
	var row := Row.new()
	row.anchor_right = 1.0
	row.offset_left = GOD_W + 14.0
	row.offset_right = -(88.0 + DayPlate.W + 20.0)
	row.offset_top = 10.0
	row.offset_bottom = 66.0
	bar.add_child(row)
	out["row"] = row
	var chips := {}
	for r in Game.RES:
		chips[r] = row.chip(Icons.res(r), Details.resource.bind(r))
	out["ichor"] = row.chip(Icons.res("ichor"), Details.ichor, Color(0.90, 0.78, 1.0))
	if on_shop.is_valid():
		var tap := Button.new()      # a tap opens the shop, a long press still tells what Ichor is
		tap.name = "ShopTap"
		tap.set_meta("bare", true)
		tap.focus_mode = Control.FOCUS_NONE
		for s in ["normal", "hover", "pressed", "disabled", "focus"]:
			tap.add_theme_stylebox_override(s, StyleBoxEmpty.new())
		tap.set_anchors_preset(Control.PRESET_FULL_RECT)
		out["ichor"].add_child(tap)
		HoldCard.on(tap, Details.ichor)
		tap.pressed.connect(func(): SfxBus.play("click"))
		tap.pressed.connect(on_shop)
	out["troops"] = row.chip(Icons.res("class_infantry"), Details.realm)
	out["marches"] = row.chip(Icons.res("ui_march"), Details.realm)
	out["chips"] = chips
	row._lay.call_deferred()
	return out


static func refresh_top(t: Dictionary) -> void:
	for r in Game.RES:
		t["chips"][r].text = UiKit.short(int(Game.resources[r]))
	t["ichor"].text = UiKit.short(Game.ichor)
	t["troops"].text = UiKit.short(Game.army_size())
	t["marches"].text = "%d/%d" % [Game.marches.size(), Game.march_slots()]
	(t["god"] as GodPlate).refresh()
	(t["day"] as DayPlate).refresh()


# ------------------------------------------------------------------------------------------------------ the god

const ROUND := preload("res://shaders/round.gdshader")


## The picture of the god as he stands now: his Seed, his Sapling, his body, and what he grows into.
static func god_picture() -> String:
	var st := Game.stage()
	if st <= 0:
		return "seed_" + String(Game.domain)
	if st == 1 or Game.god_body == "":
		return String(UnitDefs.DOMAINS[Game.domain]["sapling"])
	return Game.god_body + ("_%d" % st if st >= 3 else "")


static func round_material(tint: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = ROUND
	m.set_shader_parameter("back", tint)
	return m


## A portrait in a gold ring.
static func round_portrait(parent: Node, pic: Texture2D, d: float, domain: String) -> TextureRect:
	var p := TextureRect.new()
	p.texture = pic
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.stretch_mode = TextureRect.STRETCH_SCALE
	p.size = Vector2(d, d)
	p.custom_minimum_size = Vector2(d, d)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.material = round_material(UnitDefs.DOMAINS.get(domain, {}).get("col", Color(0.5, 0.35, 0.2)))
	var god := Skins.domain_of(pic.resource_path.get_file().get_basename()) if pic else ""
	if god != "":
		Skins.round_on(p.material, god)
	parent.add_child(p)
	return p


class GodPlate:
	extends Button
	const D := 104.0
	var _pic: TextureRect
	var _arc: TextureProgressBar
	var _name: Label
	var _state: Label
	var _shown := ""

	func _init() -> void:
		name = "GodPlate"
		set_meta("bare", true)
		focus_mode = Control.FOCUS_NONE
		position = Vector2(8, 4)
		custom_minimum_size = Vector2(GOD_W - 8.0, D + 4.0)
		size = custom_minimum_size
		for s in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(s, StyleBoxEmpty.new())
		var plate := Panel.new()
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plate.position = Vector2(D * 0.5, 8)
		plate.size = Vector2(GOD_W - 8.0 - D * 0.5, 78)
		plate.add_theme_stylebox_override("panel", UiSkin.plate("chip", 0.0, 0.0))
		add_child(plate)
		_pic = Hud.round_portrait(self, null, D - 18.0, "")
		_pic.position = Vector2(9, 9)
		_arc = TextureProgressBar.new()
		_arc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_arc.fill_mode = TextureProgressBar.FILL_CLOCKWISE
		_arc.nine_patch_stretch = true
		_arc.texture_under = UiSkin.tex("arc")
		_arc.texture_progress = UiSkin.tex("arc")
		_arc.tint_under = Color(0.10, 0.07, 0.05, 0.95)
		_arc.max_value = 1000.0
		_arc.position = Vector2(-1, -1)
		_arc.size = Vector2(D + 2.0, D + 2.0)
		add_child(_arc)
		var ring := TextureRect.new()
		ring.texture = UiSkin.tex("ring_god")
		ring.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ring.position = Vector2(0, 0)
		ring.size = Vector2(D, D)
		add_child(ring)
		_name = Label.new()
		_name.position = Vector2(D + 6.0, 12)
		_name.size = Vector2(GOD_W - D - 34.0, 34)
		_name.add_theme_font_override("font", UiKit.display_font(700))
		_name.add_theme_font_size_override("font_size", 24)
		_name.add_theme_color_override("font_color", UiKit.GOLD)
		_name.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02, 0.9))
		_name.add_theme_constant_override("outline_size", 6)
		_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_name.clip_text = true
		UiSkin.gild(_name)
		UiKit.fit(_name)
		add_child(_name)
		_state = Label.new()
		_state.position = Vector2(D + 6.0, 46)
		_state.size = Vector2(GOD_W - D - 34.0, 30)
		_state.add_theme_font_size_override("font_size", 21)
		_state.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_state.clip_text = true
		UiKit.fit(_state)
		add_child(_state)

	func refresh() -> void:
		var st := Game.stage()
		_name.text = Game.god_name() if st > 0 else String(UnitDefs.DOMAINS[Game.domain]["god"]).get_slice(",", 0)
		var line: String = Game.stage_name()
		var col := Color(0.93, 0.88, 0.78)
		if Game.is_wounded():
			line = Lang.f("Wounded %s", Season.clock(Game.god_wounded - Game.clock))
			col = Color(1.0, 0.6, 0.5)
		elif not Game.hero_home:
			line = Lang.f("Recovering %s", Season.clock(Game.hero_recover)) if Game.hero_recover > 0.0 else Lang.t("On the march")
			col = Color(1.0, 0.82, 0.55)
		elif st < 4:
			line = Lang.t(line) + "  " + "%s / %s" % [UiKit.short(Game.faith_total), UiKit.short(int(UnitDefs.STAGE_FAITH[st + 1]))]
		_state.text = line
		_state.add_theme_color_override("font_color", col)
		var from := float(UnitDefs.STAGE_FAITH[st])
		_arc.value = 1000.0 if st >= 4 else 1000.0 * clampf((float(Game.faith_total) - from) / (float(UnitDefs.STAGE_FAITH[st + 1]) - from), 0.0, 1.0)
		var key := "%s %s %s" % [Hud.god_picture(), Game.domain, Skins.on.get(Game.domain, false)]
		if key != _shown:
			_shown = key
			var c: Color = UnitDefs.DOMAINS[Game.domain]["col"]
			_arc.tint_progress = c.lightened(0.15)
			_pic.texture = Icons.portrait(Hud.god_picture())
			_pic.material = Hud.round_material(c)
			Skins.round_on(_pic.material, Game.domain)
		_pic.modulate = Color(0.62, 0.62, 0.70) if not Game.hero_home or Game.is_wounded() else Color.WHITE


# ------------------------------------------------------------------------------------------------------ the day

class DayPlate:
	extends Button
	const W := 230.0
	var _day: Label
	var _age: Label

	func _init() -> void:
		name = "DayPlate"
		set_meta("bare", true)
		focus_mode = Control.FOCUS_NONE
		for s in ["normal", "hover", "pressed", "disabled"]:
			add_theme_stylebox_override(s, UiSkin.plate("chip", 0.0, 0.0, Color.WHITE if s != "pressed" else Color(1.4, 1.2, 0.8)))
		add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var ic := UiKit.picture(Icons.res("ui_season"), 58.0)
		ic.position = Vector2(4, 4)
		ic.size = Vector2(58, 58)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(ic)
		_day = Label.new()
		_day.position = Vector2(66, 5)
		_day.size = Vector2(W - 82.0, 30)
		_day.add_theme_font_override("font", UiKit.display_font(700))
		_day.add_theme_font_size_override("font_size", 24)
		_day.add_theme_color_override("font_color", UiKit.GOLD)
		_day.clip_text = true
		UiSkin.gild(_day)
		UiKit.fit(_day)
		add_child(_day)
		_age = Label.new()
		_age.position = Vector2(66, 34)
		_age.size = Vector2(W - 82.0, 26)
		_age.add_theme_font_size_override("font_size", 20)
		_age.add_theme_color_override("font_color", Color(0.93, 0.88, 0.78))
		_age.clip_text = true
		UiKit.fit(_age)
		add_child(_age)
		HoldCard.on(self, Details.realm)

	func refresh() -> void:
		_day.text = Lang.f("Day %d", Game.day)
		_age.text = Game.season_phase()["name"]
