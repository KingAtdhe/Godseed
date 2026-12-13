class_name UiKit
extends RefCounted
## Shared look for the game's menus: the Cinzel display font (SIL OFL, art/ui/fonts), panel and button styles,
## and small builders. Sizes are for the 1920x1080 canvas (phones scale it down).

const GOLD := Color(1.0, 0.85, 0.55)
const INK := Color(0.1, 0.09, 0.09, 0.92)
static var _display: Font


## Cinzel at a weight (400 regular .. 900 black).
static func display_font(weight: int = 700) -> Font:
	var base: FontFile = load("res://art/ui/fonts/Cinzel.ttf")
	var fv := FontVariation.new()
	fv.base_font = base
	fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	return fv


static func style(c: Color, pad: int = 10, radius: int = 10, border: Color = Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad + 6
	s.content_margin_right = pad + 6
	s.content_margin_top = pad
	s.content_margin_bottom = pad
	if border.a > 0.0:
		s.border_color = border
		s.set_border_width_all(2)
	return s


static func label(parent: Node, text: String, size: int = 26, col: Color = Color.WHITE, display: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if display:
		l.add_theme_font_override("font", display_font(700))
	parent.add_child(l)
	return l


## A big menu button (gold-edged, dark), with the click sound.
static func button(parent: Node, text: String, cb: Callable, width: int = 420, height: int = 84) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, height)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", display_font(700))
	b.add_theme_font_size_override("font_size", 32)
	b.add_theme_color_override("font_color", GOLD)
	b.add_theme_color_override("font_hover_color", Color(1, 0.95, 0.8))
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	b.add_theme_color_override("font_disabled_color", Color(0.5, 0.47, 0.42))
	b.add_theme_stylebox_override("normal", style(Color(0.12, 0.1, 0.09, 0.88), 12, 12, Color(0.75, 0.6, 0.35, 0.8)))
	b.add_theme_stylebox_override("hover", style(Color(0.2, 0.16, 0.12, 0.92), 12, 12, Color(1.0, 0.8, 0.45)))
	b.add_theme_stylebox_override("pressed", style(Color(0.32, 0.22, 0.12, 0.95), 12, 12, Color(1.0, 0.85, 0.5)))
	b.add_theme_stylebox_override("disabled", style(Color(0.1, 0.1, 0.1, 0.6), 12, 12, Color(0.35, 0.33, 0.3)))
	b.pressed.connect(func(): SfxBus.play("click"))
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


## A centred dark card on a dimmed full-screen backdrop (taps on the backdrop are swallowed). Returns the card's
## VBox; free `backdrop` (the returned VBox's get_meta("backdrop")) to close it.
static func modal(parent: Control, title: String, width: int = 860) -> VBoxContainer:
	var back := ColorRect.new()
	back.color = Color(0, 0, 0, 0.55)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(back)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.add_child(center)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(width, 0)
	card.add_theme_stylebox_override("panel", style(INK, 28, 16, Color(0.75, 0.6, 0.35, 0.7)))
	center.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	card.add_child(box)
	var t := label(box, title, 44, GOLD, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.set_meta("backdrop", back)
	return box


static func close_modal(box: Control) -> void:
	var back: Node = box.get_meta("backdrop")
	if is_instance_valid(back):
		back.queue_free()


## The settings card: music and sound sliders, graphics quality, battery saver. Changes apply and save at once.
static func settings_modal(parent: Control) -> VBoxContainer:
	var box := modal(parent, "Settings")
	for row in [["Music", "music"], ["Sound effects", "sound"]]:
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 24)
		box.add_child(hb)
		var l := label(hb, row[0], 30)
		l.custom_minimum_size = Vector2(280, 0)
		var s := HSlider.new()
		s.min_value = 0.0
		s.max_value = 1.0
		s.step = 0.05
		s.value = GameSettings.music if row[1] == "music" else GameSettings.sound
		s.custom_minimum_size = Vector2(440, 60)
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.add_theme_icon_override("grabber", _dot(28, GOLD))
		s.add_theme_icon_override("grabber_highlight", _dot(32, Color(1, 0.95, 0.8)))
		s.add_theme_stylebox_override("slider", _bar(Color(0.3, 0.27, 0.24)))
		s.add_theme_stylebox_override("grabber_area", _bar(Color(0.85, 0.65, 0.3)))
		s.add_theme_stylebox_override("grabber_area_highlight", _bar(Color(0.95, 0.75, 0.4)))
		var key: String = row[1]
		s.value_changed.connect(func(v: float):
			if key == "music":
				GameSettings.music = v
			else:
				GameSettings.sound = v
			GameSettings.apply()
			GameSettings.save())
		hb.add_child(s)
	var q := HBoxContainer.new()
	q.add_theme_constant_override("separation", 24)
	box.add_child(q)
	label(q, "Graphics", 30).custom_minimum_size = Vector2(280, 0)
	var hi: Button
	var lo: Button
	hi = toggle(q, "High", GameSettings.quality == "high", func():
		GameSettings.quality = "high"
		hi.button_pressed = true
		lo.button_pressed = false
		GameSettings.apply()
		GameSettings.save())
	lo = toggle(q, "Low", GameSettings.quality == "low", func():
		GameSettings.quality = "low"
		hi.button_pressed = false
		lo.button_pressed = true
		GameSettings.apply()
		GameSettings.save())
	var bs := HBoxContainer.new()
	bs.add_theme_constant_override("separation", 24)
	box.add_child(bs)
	label(bs, "Battery saver", 30).custom_minimum_size = Vector2(280, 0)
	var on: Button
	on = toggle(bs, "30 fps" if GameSettings.battery_saver else "Off", GameSettings.battery_saver, func():
		GameSettings.battery_saver = not GameSettings.battery_saver
		on.button_pressed = GameSettings.battery_saver
		on.text = "30 fps" if GameSettings.battery_saver else "Off"
		GameSettings.apply()
		GameSettings.save())
	var note := label(box, "Low graphics draws the 3D at 75% resolution without shadows: smoother on older phones.", 22,
			Color(0.75, 0.72, 0.68))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var close := CenterContainer.new()
	box.add_child(close)
	button(close, "Done", func(): close_modal(box), 300, 76)
	return box


static func toggle(parent: Node, text: String, pressed: bool, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.button_pressed = pressed
	b.custom_minimum_size = Vector2(200, 68)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 28)
	b.add_theme_stylebox_override("normal", style(Color(0.18, 0.16, 0.15), 10, 10))
	b.add_theme_stylebox_override("hover", style(Color(0.24, 0.2, 0.17), 10, 10))
	b.add_theme_stylebox_override("pressed", style(Color(0.55, 0.38, 0.16), 10, 10, GOLD))
	b.add_theme_stylebox_override("hover_pressed", style(Color(0.6, 0.42, 0.18), 10, 10, GOLD))
	b.pressed.connect(func(): SfxBus.play("click"))
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


static func _bar(c: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(6)
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s


static func _dot(d: int, c: Color) -> Texture2D:
	var img := Image.create(d, d, false, Image.FORMAT_RGBA8)
	var r := d * 0.5
	for y in d:
		for x in d:
			var dist := Vector2(x + 0.5 - r, y + 0.5 - r).length()
			img.set_pixel(x, y, Color(c.r, c.g, c.b, clampf(r - dist, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)
