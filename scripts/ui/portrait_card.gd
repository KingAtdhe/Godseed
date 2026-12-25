class_name PortraitCard
extends Button
## A portrait card (interface round 50): the figure in its domain's hall (art/ui/cards, tools/ui/compose_portraits.py), a frame in
## the colour of its worth, the name, stars, level or price, all drawn by one control in a few calls. The Button's own text is
## the name, so that the probes and the pointer find it. Takes no game state.

const RARITY := {"Rare": Color(0.45, 0.70, 1.0), "Epic": Color(0.80, 0.52, 1.0), "Legendary": Color(1.0, 0.74, 0.28), "": Color(0.80, 0.66, 0.46)}
const CARDS := "res://art/ui/cards/%s.webp"

var pic: Texture2D
var title := ""            # English or ready words: Lang.t is asked
var frame := RARITY[""]
var stars := -1            # -1: none shown
var mark := ""             # upper left: "Lv 16", "T3"
var mark_col := Color(1.0, 0.95, 0.85)
var emblem: Texture2D      # upper right: the domain
var foot := ""             # under the name, when there are no stars: a price, a state
var foot_icon: Texture2D
var foot_col := Color(1.0, 0.93, 0.78)
var dim := false           # not yours yet
var chosen := false        # a bright frame
var name_size := 21
var _face: Control
static var _frames := {}


static func picture_of(id: String) -> Texture2D:
	return load(CARDS % id) if ResourceLoader.exists(CARDS % id) else Icons.portrait(id)


static func make(parent: Node, id: String, name_: String, size_: Vector2, cb: Callable) -> PortraitCard:
	var c := PortraitCard.new()
	c.pic = picture_of(id)
	c.title = name_
	c.custom_minimum_size = size_
	c.pressed.connect(cb)
	parent.add_child(c)
	return c


func _init() -> void:
	set_meta("bare", true)
	set_meta("fast_text", true)      # (its face draws the words)
	focus_mode = Control.FOCUS_NONE
	clip_text = true
	for s in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(s, StyleBoxEmpty.new())
	for s in ["font_color", "font_pressed_color", "font_hover_color", "font_disabled_color", "font_hover_pressed_color", "font_outline_color"]:
		add_theme_color_override(s, Color(0, 0, 0, 0))
	_face = Control.new()
	_face.set_anchors_preset(Control.PRESET_FULL_RECT)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.draw.connect(_paint)
	add_child(_face)


func _ready() -> void:
	text = title
	add_theme_font_size_override("font_size", 8)      # (never seen: the face writes it)
	button_down.connect(_face.queue_redraw)
	button_up.connect(_face.queue_redraw)


func redo() -> void:
	_face.queue_redraw()


func _paint() -> void:
	var ci := _face.get_canvas_item()
	var r := Rect2(Vector2(5, 5), size - Vector2(10, 10))
	if pic:
		var ps := pic.get_size()
		var k := maxf(r.size.x / ps.x, r.size.y / ps.y)
		var part := r.size / k      # covered, the head's end kept
		_face.draw_texture_rect_region(pic, r, Rect2(Vector2((ps.x - part.x) * 0.5, 0.0), part), Color(0.60, 0.60, 0.66) if dim else Color.WHITE)
	else:
		_face.draw_rect(r, Color(0.1, 0.07, 0.06))
	var col := frame if not dim else frame.darkened(0.28)
	if chosen:
		_face.draw_texture_rect(UiSkin.tex("glow"), Rect2(-size * 0.10, size * 1.20), false, Color(frame, 0.35))
		col = frame.lightened(0.35)
	if not _frames.has(col):
		_frames[col] = UiSkin.card_frame(col)
	(_frames[col] as StyleBox).draw(ci, Rect2(Vector2.ZERO, size))
	var b := QuadBatch.new(ci)
	var f := UiKit.display_font_kept()
	var body := ThemeDB.fallback_font
	var y := size.y - 15.0
	var dark := Color(0.03, 0.015, 0.01, 0.92)
	if stars >= 0:
		var s := clampf(size.x * 0.125, 15.0, 24.0)
		var t := Icons.res("ui_star")
		for i in 5:
			b.rect(t, Rect2(size.x * 0.5 + (i - 2.5) * s, y - s, s, s), Color.WHITE if i < stars else Color(0.16, 0.13, 0.12, 0.9))
		y -= s + 2.0
	elif foot != "":
		var words := Lang.t(foot)
		var fs := 21
		var pic_w := 26.0 if foot_icon else 0.0
		while fs > 14 and body.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > size.x - 26.0 - pic_w:
			fs -= 1
		var l := FastText.line(body, words, fs)
		var x := (size.x - l.size.x - pic_w) * 0.5
		if foot_icon:
			b.rect(foot_icon, Rect2(x, y - 25.0, 26, 26))
		_line(b, l, Vector2(x + pic_w, y - 5.0), foot_col, dark)
		y -= 27.0
	if title != "":
		var words := Lang.t(title)
		var fs := name_size
		while fs > 14 and f.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > size.x - 24.0:
			fs -= 1
		var l := FastText.line(f, words, fs)
		_line(b, l, Vector2((size.x - l.size.x) * 0.5, y - 5.0), Color(0.80, 0.77, 0.72) if dim else Color(1.0, 0.90, 0.66), dark)
	if mark != "":
		var l := FastText.line(body, Lang.t(mark), 20)
		var tag := Rect2(9, 9, l.size.x + 20.0, 28)
		b.claim(tag)
		b.plate(tag, UiSkin.tex("chip"), 34.0)
		_line(b, l, Vector2(19, 30), mark_col, dark)
	if emblem:
		var s := clampf(size.x * 0.20, 28.0, 40.0)
		b.rect(emblem, Rect2(size.x - s - 9.0, 9.0, s, s), Color(0.6, 0.6, 0.65) if dim else Color.WHITE)
	b.flush()


static func _line(b: QuadBatch, l: FastText.Line, at: Vector2, col: Color, dark: Color) -> void:
	for o in [Vector2(0, 2), Vector2(1, 1), Vector2(-1, 1), Vector2(0, -1)]:
		l.draw(b, at + o, dark)
	l.draw(b, at, col)
