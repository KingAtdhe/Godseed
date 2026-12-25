class_name FastText
extends RefCounted
## A line of text shaped once and drawn many times, for controls that draw their own (map plaques, portrait cards, the battle's
## top bar): its letters go into a QuadBatch with the plates and dots, so forty plaques are three calls, not eighty.
## Labels and Buttons draw themselves: since 4.4 Godot gathers their letters into one call a font page. (Until 4.3 this
## file drew those too.) The letters are Godot's own glyph pictures in the size they have on the screen, so they stay sharp
## when the window is scaled. Takes no game state.

static var _glyphs := {}       # font RID -> {size | index -> [texture, uv corners, rect]}
static var _fonts := {}        # font RID -> {size -> [subpixel steps, size of the glyph pictures]}
static var _scale := 1.0       # pixels of the screen a unit of the interface has
static var _lines := {}        # text, size, font -> Line
static var _seen := {}         # font RID -> {size -> frame its kept pictures were last found current}


## The glyph pictures are made for the window's scale; when that changes, new ones are needed.
static func _fresh() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var k := tree.root.get_oversampling() if tree else 1.0
	if k != _scale:
		_scale = k
		_glyphs.clear()
		_fonts.clear()
		_lines.clear()
		_seen.clear()


# ------------------------------------------------------------------------------------------------------- letters

## Letters gathered per glyph page: texture RID -> [corners, uvs].
static func _put(into: Dictionary, font: RID, size: int, at: Vector2, index: int) -> void:
	if index == 0:
		return
	var ts := TextServerManager.get_primary_interface()
	if not _glyphs.has(font):
		_glyphs[font] = {}
		_fonts[font] = {}
		_seen[font] = {}
	if not _fonts[font].has(size):
		var big := maxi(1, roundi(size * _scale))
		var sp := ts.font_get_subpixel_positioning(font)
		var auto := sp == TextServer.SUBPIXEL_POSITIONING_AUTO
		var steps := 1
		if sp == TextServer.SUBPIXEL_POSITIONING_ONE_QUARTER or (auto and big <= TextServer.SUBPIXEL_POSITIONING_ONE_QUARTER_MAX_SIZE):
			steps = 4
		elif sp == TextServer.SUBPIXEL_POSITIONING_ONE_HALF or (auto and big <= TextServer.SUBPIXEL_POSITIONING_ONE_HALF_MAX_SIZE):
			steps = 2
		_fonts[font][size] = [steps, big]
	var steps: int = _fonts[font][size][0]
	var s2 := Vector2i(_fonts[font][size][1], 0)
	if steps > 1:   # a letter between two pixels has its own picture
		at.x += 0.5 / steps
		index |= int(floorf(steps * at.x) - steps * floorf(at.x)) << 27
	var key := index | size << 32
	var g: Array = _glyphs[font].get(key, [])
	if g.size() > 2 and not _current(font, s2, index, g[0]):
		g = []
		_glyphs[font] = {}
		_fonts[font] = {size: [steps, s2.x]}
	if g.is_empty():
		var tex := ts.font_get_glyph_texture_rid(font, s2, index)
		if tex.is_valid():
			var page := ts.font_get_glyph_texture_size(font, s2, index)
			var uv := ts.font_get_glyph_uv_rect(font, s2, index)
			var k := float(size) / s2.x    # from the picture's pixels to the interface's units
			g = [tex, QuadBatch.corners(Rect2(uv.position / page, uv.size / page)),
					Rect2(ts.font_get_glyph_offset(font, s2, index) * k, ts.font_get_glyph_size(font, s2, index) * k)]
		else:
			g = [RID()]   # a space
		_glyphs[font][key] = g
	if g.size() < 3:
		return
	if not into.has(g[0]):
		into[g[0]] = [PackedVector2Array(), PackedVector2Array()]
	into[g[0]][0].append_array(QuadBatch.corners(Rect2((at.floor() if _scale == 1.0 else at) + g[2].position, g[2].size)))
	into[g[0]][1].append_array(g[1])


## Godot may throw a size's glyph pages away and make new ones (a resize, Larger text): once a frame for each font size, a
## kept picture must still be on its page. False (and everything kept forgotten) when it is not.
static func _current(font: RID, s2: Vector2i, index: int, tex: RID) -> bool:
	var frame := Engine.get_frames_drawn()
	if not _seen.has(font):
		_seen[font] = {}
	if int(_seen[font].get(s2.x, -1)) == frame:
		return true
	_seen[font][s2.x] = frame
	if TextServerManager.get_primary_interface().font_get_glyph_texture_rid(font, s2, index) == tex:
		return true
	_glyphs.clear()
	_fonts.clear()
	_lines.clear()
	_seen.clear()
	_seen[font] = {s2.x: frame}
	return false


# --------------------------------------------------------------------------------------------------------- a line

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
	var ts := TextServerManager.get_primary_interface()
	var x := 0.0   # (from the baseline)
	for g in ts.shaped_text_get_glyphs(tl.get_rid()):
		for k in int(g["repeat"]):
			var f: RID = g["font_rid"]
			if f.is_valid():   # (else no font has it)
				_put(l.face, f, g["font_size"], Vector2(x, 0.0) + Vector2(g["offset"]), g["index"])
				if l.check.is_empty():
					var s2 := Vector2i(maxi(1, roundi(int(g["font_size"]) * _scale)), 0)
					var tex := ts.font_get_glyph_texture_rid(f, s2, g["index"])
					if tex.is_valid():
						l.check = [f, s2, g["index"], tex]
			x += g["advance"]
	_lines[key] = l
	return l
