class_name FastText
extends RefCounted
## Text as one mesh. Godot 4.3 draws every letter as its own call, and its outline as another: a nav button cost 30.
## `hook` (GameSettings, for every Label and Button that enters the tree) lets the control draw itself, then replaces
## that with the same picture made of one mesh per font page. The letters come from Godot's own glyph pages at the
## same pixels, so nothing is blurred or copied, and it is redone only when the control redraws (new text, size,
## state or language). Anything unusual (typed-out text, tabs, right-to-left...) keeps Godot's drawing.
## `Line` is the same for a control that draws its own text (map plaques): shape once, draw many times.
## The layout follows label.cpp, button.cpp and text_paragraph.cpp of 4.3-stable: check with tests/probes/
## hud_draws.gd (COMPARE=1) after an engine update. (4.4 batches canvas drawing itself.)
## Takes no game state.

static var on := not OS.has_environment("GODSEED_PLAIN_TEXT")
static var _glyphs := {}       # font RID -> {size, outline, glyph packed in an int -> [texture, uv corners, rect]}
static var _fonts := {}        # font RID -> {size -> [subpixel steps, snapped to whole pixels]}
static var _oversampling := 0.0
static var _lines := {}        # for `line`: text, size, outline -> Line
static var _seen := {}         # font RID -> {size, outline -> frame its kept pictures were last found current}


static func hook(c: Control) -> void:
	if c.has_meta("fast_text"):
		return
	c.set_meta("fast_text", false)   # true while it is drawn here (hud_draws.gd lists the others)
	if c is Label:
		c.draw.connect(_label.bind(c))
	elif c.get_class() == "Button":   # (OptionButton and CheckButton draw more on top)
		c.draw.connect(_button.bind(c))


## The glyph pages are thrown away when the window's scale changes; ours must follow.
static func _fresh() -> void:
	var o := TextServerManager.get_primary_interface().font_get_global_oversampling()
	if o != _oversampling:
		_oversampling = o
		_glyphs.clear()
		_fonts.clear()
		_lines.clear()
		_seen.clear()


# ------------------------------------------------------------------------------------------------------- letters

## Letters gathered per glyph page: texture RID -> [corners, uvs].
static func _put(into: Dictionary, font: RID, size: int, outline: int, at: Vector2, index: int) -> void:
	if index == 0:
		return
	var ts := TextServerManager.get_primary_interface()
	if not _glyphs.has(font):
		_glyphs[font] = {}
		_fonts[font] = {}
		_seen[font] = {}
	if not _fonts[font].has(size):
		var sp := ts.font_get_subpixel_positioning(font)
		var auto := sp == TextServer.SUBPIXEL_POSITIONING_AUTO
		var steps := 1
		if sp == TextServer.SUBPIXEL_POSITIONING_ONE_QUARTER or (auto and size <= TextServer.SUBPIXEL_POSITIONING_ONE_QUARTER_MAX_SIZE):
			steps = 4
		elif sp == TextServer.SUBPIXEL_POSITIONING_ONE_HALF or (auto and size <= TextServer.SUBPIXEL_POSITIONING_ONE_HALF_MAX_SIZE):
			steps = 2
		# letters sit on whole pixels only while the window is not scaled (font oversampling 1)
		_fonts[font][size] = [steps, ts.font_get_scale(font, size) == 1.0]
	var steps: int = _fonts[font][size][0]
	var snap: bool = _fonts[font][size][1]
	if steps > 1:   # a letter between two pixels has its own picture
		at.x += 0.5 / steps
		index |= int(floorf(steps * at.x) - steps * floorf(at.x)) << 27
	var key := index | size << 32 | outline << 44
	var g: Array = _glyphs[font].get(key, [])
	var s2 := Vector2i(size, outline)
	if g.size() > 2 and not _current(font, s2, index, g[0]):
		g = []
		_glyphs[font] = {}
		_fonts[font] = {size: [steps, snap]}
	if g.is_empty():
		var tex := ts.font_get_glyph_texture_rid(font, s2, index)
		if tex.is_valid():
			var page := ts.font_get_glyph_texture_size(font, s2, index)
			var uv := ts.font_get_glyph_uv_rect(font, s2, index)
			g = [tex, QuadBatch.corners(Rect2(uv.position / page, uv.size / page)),
					Rect2(ts.font_get_glyph_offset(font, s2, index), ts.font_get_glyph_size(font, s2, index))]
		else:
			g = [RID()]   # a space
		_glyphs[font][key] = g
	if g.size() < 3:
		return
	if not into.has(g[0]):
		into[g[0]] = [PackedVector2Array(), PackedVector2Array()]
	into[g[0]][0].append_array(QuadBatch.corners(Rect2((at.floor() if snap else at) + g[2].position, g[2].size)))
	into[g[0]][1].append_array(g[1])


## Godot throws a size's glyph pages away when the window's scale changes, also when it changes and changes back
## before anything is drawn (Larger text, a resize), and makes new ones: once a frame for each font size, a kept
## picture must still be on its page. False (and everything kept forgotten) when it is not.
static func _current(font: RID, s2: Vector2i, index: int, tex: RID) -> bool:
	var sk := s2.x | s2.y << 16
	var frame := Engine.get_frames_drawn()
	if not _seen.has(font):
		_seen[font] = {}
	if int(_seen[font].get(sk, -1)) == frame:
		return true
	_seen[font][sk] = frame
	if TextServerManager.get_primary_interface().font_get_glyph_texture_rid(font, s2, index) == tex:
		return true
	_glyphs.clear()
	_fonts.clear()
	_lines.clear()
	_seen.clear()
	_seen[font] = {sk: frame}
	return false


## One shaped line at its baseline `at`; `room` > 0 leaves out letters that end beyond it. False = not for us.
static func _line(line: RID, at: Vector2, outline: int, face: Dictionary, rim: Dictionary, room: float = 0.0) -> bool:
	var ts := TextServerManager.get_primary_interface()
	var glyphs := ts.shaped_text_get_glyphs(line)
	var trim := ts.shaped_text_get_trim_pos(line)
	if trim >= 0:
		glyphs = glyphs.slice(0, trim)
	if ts.shaped_text_get_ellipsis_pos(line) >= 0:
		glyphs = glyphs + ts.shaped_text_get_ellipsis_glyphs(line)
	var x := at.x
	for g in glyphs:
		for k in int(g["repeat"]):
			if room > 0.0 and x - at.x + g["advance"] > room:
				return true
			var font: RID = g["font_rid"]
			if not font.is_valid():
				if g["index"] != 0:
					return false   # no font has it: Godot draws a code box
			else:
				var p := Vector2(x, at.y) + Vector2(g["offset"])
				if outline > 0:
					_put(rim, font, g["font_size"], outline, p, g["index"])
				_put(face, font, g["font_size"], 0, p, g["index"])
			x += g["advance"]
	return true


static func _draw(ci: RID, letters: Dictionary, col: Color) -> void:
	for tex in letters:
		var pts: PackedVector2Array = letters[tex][0]
		RenderingServer.canvas_item_add_triangle_array(ci, QuadBatch.quad_index(pts.size() / 4), pts,
				PackedColorArray([col]), letters[tex][1], PackedInt32Array(), PackedFloat32Array(), tex)


# --------------------------------------------------------------------------------------------- a control's own text

## A line of text ready to draw at any place: `size` as Font.get_string_size gives it, letters from its top left.
class Line:
	var size := Vector2.ZERO
	var ascent := 0.0
	var face := {}
	var check := []   # one letter: font, size, index, page (FastText._current)

	func draw(b: QuadBatch, at: Vector2, col: Color) -> void:
		for tex in face:
			b.add(tex, face[tex][0], face[tex][1], col, at.floor())


## The shaped line for `text`; kept, and remade only for a text not seen lately.
static func line(font: Font, text: String, fs: int) -> Line:
	_fresh()
	var key := "%d|%d|%s" % [font.get_instance_id(), fs, text]
	if _lines.has(key):
		var c: Array = _lines[key].check
		if c.is_empty() or _current(c[0], c[1], c[2], c[3]):
			return _lines[key]
	if _lines.size() > 400:   # timers leave old texts behind
		_lines.clear()
	var tl := TextLine.new()
	tl.add_string(text, font, fs)
	var l := Line.new()
	l.size = tl.get_size()
	l.ascent = tl.get_line_ascent()
	_line(tl.get_rid(), Vector2.ZERO, 0, l.face, {})   # (from the baseline)
	var ts := TextServerManager.get_primary_interface()
	for gl in ts.shaped_text_get_glyphs(tl.get_rid()):
		var tex := ts.font_get_glyph_texture_rid(gl["font_rid"], Vector2i(fs, 0), gl["index"]) if RID(gl["font_rid"]).is_valid() else RID()
		if tex.is_valid():
			l.check = [gl["font_rid"], Vector2i(fs, 0), gl["index"], tex]
			break
	_lines[key] = l
	return l


# ------------------------------------------------------------------------------------------------- Label and Button

const _BREAK := {
	TextServer.AUTOWRAP_OFF: TextServer.BREAK_MANDATORY,
	TextServer.AUTOWRAP_ARBITRARY: TextServer.BREAK_GRAPHEME_BOUND | TextServer.BREAK_MANDATORY,
	TextServer.AUTOWRAP_WORD: TextServer.BREAK_WORD_BOUND | TextServer.BREAK_MANDATORY,
	TextServer.AUTOWRAP_WORD_SMART: TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE | TextServer.BREAK_MANDATORY,
}
const _TRIM := {
	TextServer.OVERRUN_NO_TRIMMING: TextServer.OVERRUN_NO_TRIM,
	TextServer.OVERRUN_TRIM_CHAR: TextServer.OVERRUN_TRIM,
	TextServer.OVERRUN_TRIM_WORD: TextServer.OVERRUN_TRIM | TextServer.OVERRUN_TRIM_WORD_ONLY,
	TextServer.OVERRUN_TRIM_ELLIPSIS: TextServer.OVERRUN_TRIM | TextServer.OVERRUN_ADD_ELLIPSIS,
	TextServer.OVERRUN_TRIM_WORD_ELLIPSIS: TextServer.OVERRUN_TRIM | TextServer.OVERRUN_TRIM_WORD_ONLY | TextServer.OVERRUN_ADD_ELLIPSIS,
}


static func _label(l: Label) -> void:
	if not on or l.text == "" or l.label_settings != null or l.visible_characters >= 0 or l.visible_ratio < 1.0 \
			or l.horizontal_alignment == HORIZONTAL_ALIGNMENT_FILL or l.vertical_alignment == VERTICAL_ALIGNMENT_FILL \
			or l.lines_skipped > 0 or l.max_lines_visible >= 0 or l.is_layout_rtl() or l.text.contains("\t") \
			or l.get_theme_color("font_shadow_color").a > 0.0 or not l.tab_stops.is_empty():
		return
	_fresh()
	var ts := TextServerManager.get_primary_interface()
	var style := l.get_theme_stylebox("normal")
	var font := l.get_theme_font("font")
	var spacing := l.get_theme_constant("line_spacing")
	var outline := l.get_theme_constant("outline_size")
	var rim_col := l.get_theme_color("font_outline_color")
	if rim_col.a == 0.0:
		outline = 0
	var width := int(l.size.x - style.get_minimum_size().x)
	var text := l.atr(l.text)
	var shaped := ts.create_shaped_text()
	ts.shaped_text_add_string(shaped, ts.string_to_upper(text, l.language) if l.uppercase else text, font.get_rids(),
			l.get_theme_font_size("font_size"), font.get_opentype_features(), l.language)
	var breaks := ts.shaped_text_get_line_breaks(shaped, width, 0, _BREAK[l.autowrap_mode] | TextServer.BREAK_TRIM_EDGE_SPACES)
	var lines: Array[RID] = []
	for i in range(0, breaks.size(), 2):
		lines.append(ts.shaped_text_substr(shaped, breaks[i], breaks[i + 1] - breaks[i]))
	# how many lines fit, and their height
	var tall := 0.0
	var n := 0
	for r in lines:
		if tall + ts.shaped_text_get_size(r).y + spacing > l.size.y - style.get_minimum_size().y + spacing:
			break
		tall += ts.shaped_text_get_size(r).y + spacing
		n += 1
	var trim: int = _TRIM[l.text_overrun_behavior]
	if l.autowrap_mode == TextServer.AUTOWRAP_OFF:
		for r in lines:
			ts.shaped_text_set_custom_ellipsis(r, 0x2026)
			ts.shaped_text_overrun_trim_to_width(r, width, trim)
	elif n > 0 and n < lines.size():
		ts.shaped_text_set_custom_ellipsis(lines[n - 1], 0x2026)
		ts.shaped_text_overrun_trim_to_width(lines[n - 1], width, trim | TextServer.OVERRUN_ENFORCE_ELLIPSIS)
	tall += style.get_margin(SIDE_TOP) + style.get_margin(SIDE_BOTTOM)
	var y := style.get_offset().y
	if n > 0 and l.vertical_alignment == VERTICAL_ALIGNMENT_CENTER:
		y += int((l.size.y - (tall - spacing)) / 2)
	elif n > 0 and l.vertical_alignment == VERTICAL_ALIGNMENT_BOTTOM:
		y += int(l.size.y - (tall - spacing))
	var face := {}
	var rim := {}
	var fine := true
	for i in n:
		var w := ts.shaped_text_get_size(lines[i]).x
		var x := style.get_offset().x
		if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
			x = int(l.size.x - w) / 2
		elif l.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
			x = int(l.size.x - style.get_margin(SIDE_RIGHT) - w)
		y += ts.shaped_text_get_ascent(lines[i])
		fine = fine and _line(lines[i], Vector2(x, y), outline, face, rim)
		y += ts.shaped_text_get_descent(lines[i]) + spacing
	for r in lines:
		ts.free_rid(r)
	ts.free_rid(shaped)
	if not fine:
		return
	l.set_meta("fast_text", true)
	var ci := l.get_canvas_item()
	RenderingServer.canvas_item_clear(ci)
	RenderingServer.canvas_item_set_clip(ci, l.clip_text or l.clip_contents)
	style.draw(ci, Rect2(Vector2.ZERO, l.size))
	_draw(ci, rim, rim_col)
	_draw(ci, face, l.get_theme_color("font_color"))


static func _button(b: Button) -> void:
	if not on or b.text == "" or b.is_layout_rtl() or b.text.contains("\t") \
			or b.vertical_icon_alignment == VERTICAL_ALIGNMENT_FILL or b.icon_alignment == HORIZONTAL_ALIGNMENT_FILL \
			or b.alignment == HORIZONTAL_ALIGNMENT_FILL or b.get_theme_constant("align_to_largest_stylebox") != 0:
		return
	_fresh()
	var style_name := "normal"
	var col := b.get_theme_color("font_focus_color" if b.has_focus() else "font_color")
	var pic := Color.WHITE
	var mode := b.get_draw_mode()
	if mode == BaseButton.DRAW_HOVER_PRESSED and not b.has_theme_stylebox("hover_pressed"):
		mode = BaseButton.DRAW_PRESSED
	match mode:
		BaseButton.DRAW_HOVER:
			style_name = "hover"
		BaseButton.DRAW_PRESSED:
			style_name = "pressed"
		BaseButton.DRAW_HOVER_PRESSED:
			style_name = "hover_pressed"
		BaseButton.DRAW_DISABLED:
			style_name = "disabled"
	if style_name != "normal":
		col = b.get_theme_color("font_%s_color" % style_name)
		if b.has_theme_color("icon_%s_color" % style_name):
			pic = b.get_theme_color("icon_%s_color" % style_name)
	elif b.has_focus():
		pic = b.get_theme_color("icon_focus_color") if b.has_theme_color("icon_focus_color") else pic
	elif b.has_theme_color("icon_normal_color"):
		pic = b.get_theme_color("icon_normal_color")
	var style := b.get_theme_stylebox(style_name)
	var left := style.get_margin(SIDE_LEFT)
	var top := style.get_margin(SIDE_TOP)
	var whole := b.size - Vector2(left + style.get_margin(SIDE_RIGHT), top + style.get_margin(SIDE_BOTTOM))
	var para := TextParagraph.new()
	para.break_flags = _BREAK[b.autowrap_mode] | TextServer.BREAK_TRIM_EDGE_SPACES
	para.add_string(b.atr(b.text), b.get_theme_font("font"), b.get_theme_font_size("font_size"), b.language)
	para.text_overrun_behavior = b.text_overrun_behavior
	para.alignment = b.alignment
	var room := whole      # what the icon leaves for the text
	var icon := b.icon
	var icon_at := Rect2()
	var gap := maxi(0, b.get_theme_constant("h_separation"))
	if icon != null:
		var s := icon.get_size()
		if b.expand_icon:
			var most := whole
			var cut := b.clip_text or b.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING \
					or b.autowrap_mode != TextServer.AUTOWRAP_OFF
			if not cut and b.icon_alignment != HORIZONTAL_ALIGNMENT_CENTER and para.get_size().x > 0.0:
				most.x -= para.get_size().x + gap
			if b.vertical_icon_alignment != VERTICAL_ALIGNMENT_CENTER:
				most.y -= para.get_size().y
			s = Vector2(s.x * most.y / s.y, most.y) if s.x * most.y / s.y <= most.x else Vector2(most.x, s.y * most.x / s.x)
		var widest := b.get_theme_constant("icon_max_width")
		if widest > 0 and s.x > widest:
			s = Vector2(widest, s.y * widest / s.x)
		s = s.round()
		icon_at.size = s
		match b.icon_alignment:
			HORIZONTAL_ALIGNMENT_LEFT: icon_at.position.x = left
			HORIZONTAL_ALIGNMENT_CENTER: icon_at.position.x = left + (whole.x - s.x) / 2.0
			HORIZONTAL_ALIGNMENT_RIGHT: icon_at.position.x = left + whole.x - s.x
		match b.vertical_icon_alignment:
			VERTICAL_ALIGNMENT_TOP: icon_at.position.y = top
			VERTICAL_ALIGNMENT_CENTER: icon_at.position.y = top + (whole.y - s.y) / 2.0
			VERTICAL_ALIGNMENT_BOTTOM: icon_at.position.y = top + whole.y - s.y
		icon_at.position = icon_at.position.floor()
		if b.icon_alignment != HORIZONTAL_ALIGNMENT_CENTER:
			room.x -= s.x + gap
		if b.vertical_icon_alignment != VERTICAL_ALIGNMENT_CENTER:
			room.y -= s.y
	var wide := ceilf(maxf(1.0, room.x))
	para.width = wide
	var at := Vector2(left, (room.y - para.get_size().y) / 2.0 + top)
	if b.alignment == HORIZONTAL_ALIGNMENT_CENTER:
		at.x += (room.x - wide) / 2.0
	if icon != null and b.icon_alignment == HORIZONTAL_ALIGNMENT_LEFT:
		at.x += whole.x - room.x
	if icon != null and b.vertical_icon_alignment == VERTICAL_ALIGNMENT_TOP:
		at.y += whole.y - room.y
	var outline := b.get_theme_constant("outline_size")
	var rim_col := b.get_theme_color("font_outline_color")
	if rim_col.a <= 0.0:
		outline = 0
	var face := {}
	var rim := {}
	var y := at.y
	for i in para.get_line_count():
		var w := para.get_line_width(i)
		var x := at.x
		if b.alignment == HORIZONTAL_ALIGNMENT_CENTER and w <= wide:
			x += floorf((wide - w) / 2.0)
		elif b.alignment == HORIZONTAL_ALIGNMENT_RIGHT:
			x += wide - w
		y += para.get_line_ascent(i)
		if not _line(para.get_line_rid(i), Vector2(x, y), outline, face, rim, maxf(0.0, at.x - x) + wide):
			return
		y += para.get_line_descent(i)
	b.set_meta("fast_text", true)
	var ci := b.get_canvas_item()
	RenderingServer.canvas_item_clear(ci)
	RenderingServer.canvas_item_set_clip(ci, b.clip_contents)
	var all := Rect2(Vector2.ZERO, b.size)
	if not b.flat:
		style.draw(ci, all)
	if b.has_focus():
		b.get_theme_stylebox("focus").draw(ci, all)
	if icon != null and icon_at.size.x > 0.0:
		icon.draw_rect(ci, icon_at, false, pic)
	_draw(ci, rim, rim_col)
	_draw(ci, face, col)
