extends SceneTree
## FastText against Godot's own text drawing, control by control (not shipped). Builds screens of awkward text
## (wrapped, centred, ellipsis, uppercase, outlines 1-12, line spacing, Polish and German letters, numbers that change
## length, buttons in every state with icons, text in a scrolled list, a modal), shoots each with GODSEED's FastText
## and with Godot's text, and counts differing pixels inside every control. Then it fills the font's glyph pages with
## hundreds of new letters and sizes and shoots the first screens again, and once more with the window scaled.
## xvfb-run -a godot --path . --resolution 1920x1080 --fixed-fps 30 -s tests/probes/text_hunt.gd   (SHOT_DIR keeps pictures)
## CASES=scale_buttons,stress,... picks cases (labels buttons scroll modal stress, scale_ before one: window scaled 1.37;
## live_ before one: drawn, then Larger text turned on (live_x_back: on and off in one frame) with nothing redrawn here).
## Prints TEXTHUNT PASS or TEXTHUNT FAIL (a control with more than 0 pixels apart by more than 2/255).

var f := 0
var out := OS.get_environment("SHOT_DIR")
var stage: Control
var cases: Array = OS.get_environment("CASES").split(",") if OS.get_environment("CASES") != "" else \
		["labels", "buttons", "scroll", "modal", "stress", "labels", "buttons", "scale_labels", "scale_buttons", "scale_buttons", "live_labels",
		"live_buttons", "live_labels_back"]
var k := 0
var t0 := 9
var plain: Image
var live_pic: Image
var fails := 0
var checked := 0
var icon: Texture2D
const PL := "Zażółć gęślą jaźń: ŹRÓDŁO, Pieczęcie 22"
const DE := "Größenänderung der Straße, Übermäßig"
const LONG := "The Hollow stir beyond the Pass; three marches of Ashborn wait for your word at dawn."


func _initialize() -> void:
	var img := Image.create(48, 48, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.8, 0.3, 0.2))
	icon = ImageTexture.create_from_image(img)


func _process(_d: float) -> bool:
	f += 1
	if f < 10:
		return false
	if k >= cases.size():
		print("TEXTHUNT %s (%d controls compared, %d differ)" % ["PASS" if fails == 0 else "FAIL", checked, fails])
		return true
	var s := f - t0
	var live: bool = cases[k].begins_with("live_")   # drawn, then the window scaled with nothing redrawn by us
	if s == 1:
		_build(cases[k].substr(5) if live else cases[k])
	elif live and s == 3:
		root.content_scale_factor = 1.15   # Larger text
		if cases[k].ends_with("_back"):
			root.content_scale_factor = 1.0
	elif live and s == 6:
		live_pic = root.get_texture().get_image()
		FastText.on = false
		_redraw()
	elif live and s == 9:
		plain = root.get_texture().get_image()
		FastText.on = true
	elif live and s == 12:
		_judge(cases[k], plain, live_pic)
		if out != "":
			live_pic.save_png("%s/hunt_%d_%s_fast.png" % [out, k, cases[k]])
			plain.save_png("%s/hunt_%d_%s_plain.png" % [out, k, cases[k]])
		k += 1
		t0 = f
	elif live:
		pass
	elif s == 6:
		FastText.on = false
		_redraw()
	elif s == 9:
		plain = root.get_texture().get_image()
		FastText.on = true
		_redraw()
	elif s == 12:
		var fast := root.get_texture().get_image()
		_judge(cases[k], plain, fast)
		if out != "":
			plain.save_png("%s/hunt_%d_%s_plain.png" % [out, k, cases[k]])
			fast.save_png("%s/hunt_%d_%s_fast.png" % [out, k, cases[k]])
		k += 1
		t0 = f
	return false


func _redraw() -> void:
	for c in root.find_children("*", "Control", true, false):
		c.queue_redraw()


func _judge(name: String, a: Image, b: Image) -> void:
	var bad_here := 0
	for c in stage.find_children("*", "Control", true, false):
		if not (c is Label or c is Button) or not c.is_visible_in_tree() or c.text == "":
			continue
		var r: Rect2 = c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)
		var ri := Rect2i(r.position.floor(), r.size.ceil() + Vector2.ONE).intersection(Rect2i(Vector2i.ZERO, a.get_size()))
		if ri.size.x <= 0 or ri.size.y <= 0:
			continue
		checked += 1
		var bad := 0
		var most := 0
		for y in range(ri.position.y, ri.end.y):
			for x in range(ri.position.x, ri.end.x):
				var p := a.get_pixel(x, y)
				var q := b.get_pixel(x, y)
				var d := int(255.0 * maxf(absf(p.r - q.r), maxf(absf(p.g - q.g), absf(p.b - q.b))) + 0.5)
				if d > 2:
					bad += 1
					most = maxi(most, d)
		var mine: bool = c.get_meta("fast_text", false)
		if bad > 0:
			fails += 1
			bad_here += 1
			print("  DIFF %-14s %s '%s' (%s): %d pixels, most %d/255" % [name, c.get_class(), c.text.left(30).replace("\n", "|"),
					"FastText" if mine else "Godot", bad, most])
	var w0 := stage.find_child("wrap word", true, false) as Label
	if w0 != null:
		print("  (wrap word: size %s, autowrap %d, lines %d)" % [w0.size, w0.autowrap_mode, w0.get_line_count()])
	print("%-14s %d differing controls" % [name, bad_here])


func _lab(parent: Node, text: String, at: Vector2, sz: Vector2, how: Callable = Callable()) -> Label:
	var l := Label.new()
	l.text = text
	l.position = at
	l.size = sz
	parent.add_child(l)
	if how.is_valid():
		how.call(l)
	l.set_deferred("size", sz)   # a label grows to its whole text until it wraps or clips
	return l


func _build(name: String) -> void:
	if stage != null:
		stage.free()
	root.content_scale_factor = 1.0
	stage = Control.new()
	stage.theme = UiKit.game_theme()
	stage.size = Vector2(1920, 1080)
	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.1, 0.09)
	bg.size = stage.size
	stage.add_child(bg)
	root.add_child(stage)
	if name.begins_with("scale_"):
		root.content_scale_factor = 1.37
		name = name.substr(6)
	match name:
		"labels": _labels()
		"buttons": _buttons()
		"scroll": _scroll()
		"modal": _modal()
		"stress": _stress()


func _labels() -> void:
	var x := 20.0
	var y := 20.0
	var opts := [
		["wrap word", LONG, func(l): l.autowrap_mode = TextServer.AUTOWRAP_WORD],
		["wrap smart centre", LONG, func(l): l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER],
		["wrap arbitrary right", LONG, func(l): l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT],
		["wrap cut short", LONG, func(l): l.autowrap_mode = TextServer.AUTOWRAP_WORD; l.clip_text = true; l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; l.custom_minimum_size.y = 60],
		["ellipsis", LONG, func(l): l.clip_text = true; l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS],
		["trim word", LONG, func(l): l.clip_text = true; l.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD],
		["clip only", LONG, func(l): l.clip_text = true],
		["lines", "One\nTwo lines here\nThree", func(l): l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER],
		["bottom", "Down\nhere", func(l): l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM],
		["upper", "faith and timber", func(l): l.uppercase = true],
		["spacing", "Line one\nLine two", func(l): l.add_theme_constant_override("line_spacing", 14)],
		["polish", PL, func(l): l.add_theme_font_override("font", UiKit.display_font(700))],
		["german", DE, func(l): l.add_theme_font_size_override("font_size", 19)],
		["stylebox", "Padded", func(l): l.add_theme_stylebox_override("normal", UiKit.style(Color(0.3, 0.2, 0.1), 14))],
		["counter grew", "7", func(l): l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER],
		["counter shrank", "1,000,000", func(l): l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT],
		["odd size", "Odd 13 px at x.5", func(l): l.add_theme_font_size_override("font_size", 13); l.position += Vector2(0.5, 0.5)],
		["big", "Sanctum 25", func(l): l.add_theme_font_size_override("font_size", 64)],
		["tiny", "tiny 9px writing", func(l): l.add_theme_font_size_override("font_size", 9)],
		["half alpha", "See-through", func(l): l.modulate.a = 0.5],
		["rotated", "Tilted", func(l): l.rotation = 0.2],
		["scaled", "Scaled x1.5", func(l): l.scale = Vector2(1.5, 1.5)],
	]
	for o in opts:
		var l := _lab(stage, o[1], Vector2(x, y), Vector2(300, 130), o[2])
		l.name = o[0]
		if o[0] == "wrap cut short":
			l.set_deferred("size", Vector2(300, 60))   # two of its lines, the second ends in ...
		x += 320
		if x > 1600:
			x = 20
			y += 160
	# outlines of every width
	for i in 7:
		var w: int = [1, 2, 3, 4, 6, 8, 12][i]
		_lab(stage, "Outline %d" % w, Vector2(20 + i * 260, 900), Vector2(250, 60), func(l):
			l.add_theme_constant_override("outline_size", w)
			l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
			l.add_theme_font_size_override("font_size", 30))
	# numbers that changed length before the picture
	for l in stage.find_children("counter*", "Label", true, false):
		l.text = "1,000,000" if l.name == "counter grew" else "7"
	_lab(stage, "", Vector2(20, 980), Vector2(600, 50)).text = "set after the first frame %d" % f


func _buttons() -> void:
	var x := 20.0
	var y := 20.0
	var specs := [
		["plain", {}], ["disabled", {"disabled": true}], ["pressed toggle", {"toggle_mode": true, "button_pressed": true}],
		["focus", {"focus": true}], ["hover", {"hover": true}], ["flat", {"flat": true}],
		["icon left", {"icon": true}], ["icon right", {"icon": true, "icon_alignment": HORIZONTAL_ALIGNMENT_RIGHT}],
		["icon centre top", {"icon": true, "icon_alignment": HORIZONTAL_ALIGNMENT_CENTER, "vertical_icon_alignment": VERTICAL_ALIGNMENT_TOP}],
		["icon expand", {"icon": true, "expand_icon": true}], ["icon disabled", {"icon": true, "disabled": true}],
		["align left", {"alignment": HORIZONTAL_ALIGNMENT_LEFT}], ["align right", {"alignment": HORIZONTAL_ALIGNMENT_RIGHT}],
		["clip text very long button text here", {"clip_text": true}],
		["ellipsis very long button text indeed", {"text_overrun_behavior": TextServer.OVERRUN_TRIM_ELLIPSIS}],
		["wrapped button text that needs two lines", {"autowrap_mode": TextServer.AUTOWRAP_WORD_SMART}],
		[PL, {"display": true}], [DE, {"display": true}],
		["Outline 3", {"outline": 3}], ["hover pressed", {"toggle_mode": true, "button_pressed": true, "hover": true}],
	]
	var hover_at := Vector2.ZERO
	for sp in specs:
		var b := Button.new()
		b.text = sp[0]
		b.position = Vector2(x, y)
		b.size = Vector2(360, 110)
		var o: Dictionary = sp[1]
		for key in ["disabled", "toggle_mode", "button_pressed", "flat", "icon_alignment", "vertical_icon_alignment",
				"expand_icon", "alignment", "clip_text", "text_overrun_behavior", "autowrap_mode"]:
			if o.has(key):
				b.set(key, o[key])
		if o.has("icon"):
			b.icon = icon
		if o.has("display"):
			b.add_theme_font_override("font", UiKit.display_font(700))
			b.add_theme_font_size_override("font_size", 22)
		if o.has("outline"):
			b.add_theme_constant_override("outline_size", o["outline"])
			b.add_theme_color_override("font_outline_color", Color.BLACK)
		b.add_theme_color_override("font_hover_color", Color(1, 0.4, 0.4))
		b.add_theme_color_override("font_pressed_color", Color(0.4, 1, 0.4))
		b.add_theme_color_override("font_hover_pressed_color", Color(0.4, 0.4, 1))
		b.add_theme_color_override("font_focus_color", Color(1, 1, 0.3))
		b.add_theme_color_override("font_disabled_color", Color(0.5, 0.5, 0.5))
		stage.add_child(b)
		if o.has("focus"):
			b.focus_mode = Control.FOCUS_ALL
			b.grab_focus()
		if o.has("hover"):
			hover_at = b.position + b.size / 2
		x += 380
		if x > 1600:
			x = 20
			y += 130
	Input.warp_mouse(hover_at)
	var mm := InputEventMouseMotion.new()
	mm.position = hover_at
	mm.global_position = hover_at
	root.push_input(mm)


func _scroll() -> void:
	var sc := ScrollContainer.new()
	sc.position = Vector2(100, 100)
	sc.size = Vector2(700, 600)
	stage.add_child(sc)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 680
	sc.add_child(box)
	for i in 40:
		var l := Label.new()
		l.text = "Row %d: %s" % [i, LONG if i % 3 == 0 else "Timber +%d" % (i * 37)]
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 660
		box.add_child(l)
		if i % 5 == 0:
			var b := Button.new()
			b.text = "Claim %d" % i
			box.add_child(b)
	sc.set_deferred("scroll_vertical", 437)


func _modal() -> void:
	var box := UiKit.modal(stage, "Settings and things", 860)
	for t in [LONG, PL, DE, "Ready in 12:04"]:
		var l := UiKit.label(box, t, 26)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiKit.button(box, "Begin the next Age", func(): pass)
	var d := UiKit.button(box, "Not enough resources", func(): pass)
	d.disabled = true


## Hundreds of new letters at many sizes and outlines fill the glyph pages (new pages, grown pages), then the first
## screens are shot again: letters cached before must still come from the right place.
func _stress() -> void:
	var chars := ""
	for cp in range(0x21, 0x17F):
		chars += String.chr(cp)
	var n := 0
	for sz in range(8, 97, 3):
		for o in [0, 2, 5]:
			var l := Label.new()
			l.text = chars
			l.add_theme_font_size_override("font_size", sz)
			if o > 0:
				l.add_theme_constant_override("outline_size", o)
				l.add_theme_color_override("font_outline_color", Color.BLACK)
			if n % 2 == 1:
				l.add_theme_font_override("font", UiKit.display_font(700))
			l.position = Vector2(0, (n * 9) % 1000)
			l.clip_text = true
			l.size = Vector2(1900, sz * 1.6)
			stage.add_child(l)
			n += 1
