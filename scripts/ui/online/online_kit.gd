class_name OnlineKit
extends RefCounted
## Small pieces for the online world's screens, from the game's own skin (UiKit, UiSkin, Gallery): rows of a list, buttons that fit, lines
## to write in, and timers that follow the world's clock. Names no game state.

const CREAM := Color(1.0, 0.95, 0.86)
const SOFT := Color(0.86, 0.80, 0.70)
const DIM := Color(0.70, 0.66, 0.60)
const GOOD := Color(0.66, 0.95, 0.62)
const BAD := Color(1.0, 0.62, 0.52)
const CLOCKS := &"online_clocks"


# ------------------------------------------------------------------------------------------------------ time

## The label counts down to a moment of the world (ms). `words`: a text with one %s for the time (translated), "" = only the time.
## When it is over it says `done` ("" = 0s).
static func clock(l: Label, at: Variant, words := "", done := "") -> Label:
	l.set_meta("until", float(at))
	l.set_meta("words", words)
	l.set_meta("done", done)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	if not l.is_in_group(CLOCKS):
		l.add_to_group(CLOCKS)
	_tell(l)
	return l


## A bar that fills from `from` to `to` (ms of the world), its words counting down.
static func timer(parent: Node, from: Variant, to: Variant, words := "", h := 36.0, fs := 21) -> ProgressBar:
	var b := Gallery.bar(parent, 0.0, 1.0, " ", h, fs)
	b.step = 0.0005
	b.set_meta("from", float(from))
	var l := b.get_child(0) as Label
	l.set_meta("bar", b)
	l.clip_text = true
	UiKit.fit(l)
	clock(l, to, words)
	return b


static func _tell(l: Label) -> void:
	var at := float(l.get_meta("until"))
	var secs := Online.left(at)
	var t := Season.clock(secs)
	if secs <= 0.0 and String(l.get_meta("done")) != "":
		t = Lang.t(l.get_meta("done"))
	elif String(l.get_meta("words")) != "":
		t = Lang.f(l.get_meta("words"), t)
	if l.text != t:
		l.text = t
	if l.has_meta("bar"):
		var b := l.get_meta("bar") as ProgressBar
		var from := float(b.get_meta("from"))
		b.value = clampf((Online.now() - from) / maxf(1.0, at - from), 0.0, 1.0)


## All of them, a few times a second (OnlineHud).
static func tick(tree: SceneTree) -> void:
	for l in tree.get_nodes_in_group(CLOCKS):
		if (l as Label).is_visible_in_tree():
			_tell(l)


# ------------------------------------------------------------------------------------------------------ words

static func words(parent: Node, t: String, fs: int, col: Color, width: float, middle := false) -> Label:
	var l := Gallery._wrap(parent, t, fs, col, width)
	if middle:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## One line that gets smaller rather than longer than `room`.
static func line(parent: Node, t: String, fs: int, col: Color, room: float, display := false) -> Label:
	var l := UiKit.label(parent, t, fs, col, display)
	l.custom_minimum_size.x = 0.0
	UiKit.shrink(l, room)
	if l.get_theme_font("font").get_string_size(l.atr(l.text), HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x > room:
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.clip_text = true
		l.custom_minimum_size.x = room
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## What a player wrote or is called: never translated.
static func said(l: Label) -> Label:
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return l


## Nothing here yet: a picture and a sentence in the middle.
static func empty(parent: Node, icon: String, t: String, width: float) -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.custom_minimum_size = Vector2(width, 220)
	parent.add_child(v)
	var p := UiKit.picture(Icons.res(icon), 84)
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.modulate = Color(1, 1, 1, 0.75)
	v.add_child(p)
	words(v, t, 25, SOFT, width, true)


# ------------------------------------------------------------------------------------------------------ buttons and rows

## A button of a fixed width whose letters give way; `main`: the bright plate.
static func act(parent: Node, text: String, cb: Callable, w: float, main := false, icon := "", h := 64.0, fs := 24) -> Button:
	var b := UiKit.small_button(parent, text, cb, Vector2(w, h), fs)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_override("font", UiKit.display_font_kept())
	if icon != "":
		b.icon = Icons.res(icon)
		b.add_theme_constant_override("icon_max_width", 34)
	if main:
		UiKit.primary(b)
	UiKit.tight_plate(b, main)
	fit(b, w)
	return b


static func fit(b: Button, w: float) -> void:
	b.clip_text = false
	b.set_meta("fit_w", w)
	var fs := b.get_theme_font_size("font_size")
	var room := w - 26.0 - (42.0 if b.icon else 0.0)
	var f := b.get_theme_font("font")
	while fs > 13 and f.get_string_size(b.atr(b.text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
		fs -= 1
	b.add_theme_font_size_override("font_size", fs)


## A row of a list, `w` wide: returns the box its things go into. With `cb` the whole row is a button.
static func row(parent: Node, w: float, h := 84.0, gold := false, cb := Callable()) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if cb.is_valid():
		var b := Button.new()
		b.set_meta("bare", true)
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(w, h)
		for st in [["normal", "row_gold" if gold else "row"], ["hover", "row_gold" if gold else "row"], ["pressed", "row_gold"], ["disabled", "slot"], ["focus", ""]]:
			b.add_theme_stylebox_override(st[0], UiSkin.tray(st[1], 14.0, 6.0) if st[1] != "" else StyleBoxEmpty.new())
		b.pressed.connect(cb)
		parent.add_child(b)
		b.add_child(hb)
		hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		hb.offset_left = 14
		hb.offset_right = -14
		hb.offset_top = 5
		hb.offset_bottom = -5
	else:
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(w, h)
		p.mouse_filter = Control.MOUSE_FILTER_PASS
		p.add_theme_stylebox_override("panel", UiSkin.tray("row_gold" if gold else "row", 14.0, 5.0))
		parent.add_child(p)
		p.add_child(hb)
	return hb


## A picture at the head of a row.
static func pic(parent: Node, t: Texture2D, d := 56.0) -> TextureRect:
	var p := UiKit.picture(t, d)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p


## A name over a smaller line, as wide as `room`; they take what the row has left.
static func two(parent: Node, name_: String, under: String, room: float, col := Color(1.0, 0.90, 0.66), written := false) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(v)
	var a := line(v, name_, 25, col, room)
	a.name = "Name"
	if written:
		said(a)
	if under != "":
		line(v, under, 20, SOFT, room).name = "Under"
	return v


## A god's face in his ring, as the map and the lists show a player: his domain and how far he has grown.
static func god_face(parent: Node, domain: String, stage: int, d := 60.0) -> Control:
	var hold := Control.new()
	hold.custom_minimum_size = Vector2(d, d)
	hold.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(hold)
	var p := Hud.round_portrait(hold, Icons.portrait(god_id(domain, stage)), d - 12.0, domain)
	p.position = Vector2(6, 6)
	var ring := TextureRect.new()
	ring.texture = UiSkin.tex("ring_god")
	ring.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ring.size = Vector2(d, d)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hold.add_child(ring)
	return hold


## The picture of a god at a stage. (Online every god wears his first body: the choice comes with the Aspects.)
static func god_id(domain: String, stage: int) -> String:
	var d: Dictionary = UnitDefs.DOMAINS[domain]
	if stage <= 0:
		return "seed_" + domain
	if stage == 1:
		return d["sapling"]
	return String(d["bodies"][0]) + ("_%d" % stage if stage >= 3 else "")


static func god_name(domain: String) -> String:
	return String(UnitDefs.DOMAINS[domain]["god"]).get_slice(",", 0)


## "[TAG] Name"
static func tagged(tag: Variant, name_: String) -> String:
	return "[%s] %s" % [tag, name_] if tag != null and String(tag) != "" else name_


# ------------------------------------------------------------------------------------------------------ a line to write in

static func field(parent: Node, hint: String, most: int, w: float, h := 66.0) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = hint
	e.max_length = most
	e.custom_minimum_size = Vector2(w, h)
	e.context_menu_enabled = false
	e.caret_blink = true
	e.add_theme_font_size_override("font_size", 27)
	e.add_theme_color_override("font_color", Color(1.0, 0.97, 0.90))
	e.add_theme_color_override("font_placeholder_color", Color(0.80, 0.74, 0.64, 0.75))
	e.add_theme_color_override("caret_color", UiKit.GOLD)
	e.add_theme_color_override("selection_color", Color(0.75, 0.52, 0.18, 0.6))
	e.add_theme_stylebox_override("normal", UiSkin.tray("slot", 18.0, 8.0))
	e.add_theme_stylebox_override("focus", UiSkin.tray("row_gold", 18.0, 8.0, Color(1, 1, 1, 0.35)))
	e.add_theme_stylebox_override("read_only", UiSkin.tray("slot", 18.0, 8.0))
	parent.add_child(e)
	return e


## How much of the screen the phone's keyboard hides, in canvas units.
static func keyboard(c: Control) -> float:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		return 0.0
	var px := float(DisplayServer.virtual_keyboard_get_height())
	return px * c.get_viewport_rect().size.y / maxf(1.0, float(DisplayServer.window_get_size().y))


## A drawn tick box row: [square] words. Returns the button.
static func box(parent: Node, t: String, on: bool, cb: Callable, w: float) -> Button:
	var b := Button.new()
	b.set_meta("bare", true)
	b.toggle_mode = true
	b.button_pressed = on
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(w, 64)
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(st, UiSkin.tray("row", 12.0, 6.0))
	parent.add_child(b)
	var box := Panel.new()
	box.position = Vector2(12, 11)
	box.size = Vector2(42, 42)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_stylebox_override("panel", UiSkin.tray("slot", 0.0, 0.0))
	b.add_child(box)
	var m := UiKit.picture(Icons.res("ui_check"), 42)
	m.size = Vector2(42, 42)
	m.visible = on
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(m)
	var l := line(b, t, 24, CREAM, w - 82.0)
	l.position = Vector2(66, 8)
	l.size = Vector2(w - 78.0, 48)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	b.toggled.connect(func(v: bool):
		m.visible = v
		cb.call(v))
	return b
