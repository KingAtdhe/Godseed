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
static func modal(parent: Node, title: String, width: int = 860) -> VBoxContainer:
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
	var nt := HBoxContainer.new()
	nt.add_theme_constant_override("separation", 24)
	box.add_child(nt)
	label(nt, "Notifications", 30).custom_minimum_size = Vector2(280, 0)
	var non: Button
	non = toggle(nt, "On" if GameSettings.notifications else "Off", GameSettings.notifications, func():
		GameSettings.notifications = not GameSettings.notifications
		non.button_pressed = GameSettings.notifications
		non.text = "On" if GameSettings.notifications else "Off"
		GameSettings.notify_asked = true
		if GameSettings.notifications:
			Notify.turn_on()
		GameSettings.save())
	var acc := GridContainer.new()
	acc.columns = 4
	acc.add_theme_constant_override("h_separation", 24)
	acc.add_theme_constant_override("v_separation", 14)
	box.add_child(acc)
	_switch(acc, "Subtitles", func(): return GameSettings.subtitles, func(v): GameSettings.subtitles = v)
	_switch(acc, "Vibration", func(): return GameSettings.haptics, func(v): GameSettings.haptics = v)
	_switch(acc, "Larger text", func(): return GameSettings.big_text, func(v): GameSettings.big_text = v)
	_switch(acc, "Less motion", func(): return GameSettings.reduce_motion, func(v): GameSettings.reduce_motion = v)
	var note := label(box, "Low graphics draws the 3D at 75% resolution without shadows: smoother on older phones. " +
			"Notifications: builds done, attacks coming (at most 3 a day besides attack alerts).", 22,
			Color(0.75, 0.72, 0.68))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var close := CenterContainer.new()
	box.add_child(close)
	button(close, "Done", func(): close_modal(box), 300, 76)
	return box


## A name and an On / Off button for one setting.
static func _switch(parent: Node, text: String, read: Callable, write: Callable) -> void:
	label(parent, text, 28).custom_minimum_size = Vector2(190, 0)
	var ref := []
	var b := toggle(parent, "On" if read.call() else "Off", read.call(), func():
		write.call(not read.call())
		ref[0].button_pressed = read.call()
		ref[0].text = "On" if read.call() else "Off"
		GameSettings.apply()
		GameSettings.save())
	b.custom_minimum_size = Vector2(150, 60)
	ref.append(b)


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


## Puts `box` into a bottom-centred panel so that it scrolls when it is taller than the screen.
static func scroll_into(panel: PanelContainer, box: VBoxContainer) -> void:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.scroll_deadzone = 16
	panel.add_child(sc)
	sc.add_child(box)
	var fit := func():
		if not is_instance_valid(sc) or not sc.is_inside_tree():
			return
		var need := box.get_combined_minimum_size()
		var room := sc.get_viewport_rect().size.y - 130.0
		sc.custom_minimum_size = Vector2(need.x + (14.0 if need.y > room else 0.0), minf(need.y, room))
		panel.offset_left = 0.0   # back to its smallest size: it grows up from the bottom edge
		panel.offset_right = 0.0
		panel.offset_top = -20.0
		panel.offset_bottom = -20.0
	box.minimum_size_changed.connect(func(): fit.call_deferred())
	var view := panel.get_viewport()
	view.size_changed.connect(fit)
	sc.tree_exiting.connect(func(): view.size_changed.disconnect(fit))   # the window outlives this screen
	fit.call_deferred()


## A stock for the top bar: "8450", "90.1k", "1.25M".
static func short(n: int) -> String:
	if absi(n) < 10000:
		return str(n)
	return "%.1fk" % (n / 1000.0) if absi(n) < 1000000 else "%.2fM" % (n / 1000000.0)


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


# ---------------------------------------------------------------------------------- art direction: the game theme
## Stone-and-gold skin for every control that sets no style of its own (HUD buttons, panels, bars, sliders,
## scrolls): warm dark stone #2A2320, a thin gold rim #C9A45C, a soft drop shadow, Cinzel on buttons.
## GameSettings sets it on the root window at start, so every scene inherits it.
const STONE := Color(0.165, 0.137, 0.125, 0.92)
const RIM := Color(0.79, 0.64, 0.36)
static var _theme: Theme


static func _stone(c: Color, rim: Color, pad: int = 12, radius: int = 10, shadow: bool = true) -> StyleBoxFlat:
	var s := style(c, pad, radius, rim)
	s.set_border_width_all(2)
	s.border_width_bottom = 3     # a heavier lower edge reads as a carved, raised plate
	if shadow:
		s.shadow_color = Color(0, 0, 0, 0.35)
		s.shadow_size = 4
		s.shadow_offset = Vector2(0, 2)
	s.anti_aliasing = true
	return s


static func game_theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.set_stylebox("normal", "Button", _stone(STONE, Color(RIM, 0.75)))
	t.set_stylebox("hover", "Button", _stone(Color(0.23, 0.18, 0.14, 0.95), RIM))
	t.set_stylebox("pressed", "Button", _stone(Color(0.36, 0.25, 0.13, 0.97), Color(1.0, 0.85, 0.5), 12, 10, false))
	t.set_stylebox("disabled", "Button", _stone(Color(0.12, 0.11, 0.1, 0.7), Color(0.36, 0.33, 0.3), 12, 10, false))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", GOLD)
	t.set_color("font_hover_color", "Button", Color(1, 0.95, 0.8))
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(0.5, 0.47, 0.42))
	t.set_color("font_outline_color", "Button", Color(0, 0, 0, 0.6))
	t.set_constant("outline_size", "Button", 2)
	t.set_font("font", "Button", display_font(700))
	t.set_stylebox("panel", "PanelContainer", _stone(INK, Color(RIM, 0.65), 18, 14))
	t.set_stylebox("panel", "Panel", _stone(INK, Color(RIM, 0.65), 18, 14))
	var bg := _stone(Color(0.08, 0.07, 0.06, 0.85), Color(RIM, 0.5), 2, 6, false)
	var fill := style(Color(0.85, 0.62, 0.26), 2, 6)
	t.set_stylebox("background", "ProgressBar", bg)
	t.set_stylebox("fill", "ProgressBar", fill)
	t.set_color("font_color", "ProgressBar", Color.WHITE)
	t.set_stylebox("slider", "HSlider", bg)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	t.set_stylebox("scroll", "VScrollBar", style(Color(0, 0, 0, 0.25), 2, 6))
	t.set_stylebox("grabber", "VScrollBar", style(Color(RIM, 0.7), 2, 6))
	t.set_stylebox("grabber_highlight", "VScrollBar", style(RIM, 2, 6))
	t.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.55))
	t.set_constant("outline_size", "Label", 3)
	_theme = t
	return t


## A short press animation on every button (scale 0.94 and back), hooked once for the whole tree.
static func press_juice(b: BaseButton) -> void:
	if b.has_meta("juice"):
		return
	b.set_meta("juice", true)
	var up := b.get_parent()
	while up != null:   # inside a scrolling panel a drag that starts on a button scrolls
		if up is ScrollContainer:
			b.mouse_filter = Control.MOUSE_FILTER_PASS
			break
		up = up.get_parent()
	if b is Button:
		_body_font_if_long.call_deferred(b)
	b.button_down.connect(func():
		GameSettings.buzz(12)
		if GameSettings.reduce_motion:
			return
		b.pivot_offset = b.size * 0.5
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2(0.94, 0.94), 0.05))
	b.button_up.connect(func():
		if b.scale == Vector2.ONE:
			return
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))


## Cinzel is for titles and short buttons; a button carrying a sentence or two lines reads better in the body sans.
static func _body_font_if_long(b: Button) -> void:
	if is_instance_valid(b) and not b.has_theme_font_override("font") and (b.text.length() > 24 or b.text.contains("\n")):
		b.add_theme_font_override("font", ThemeDB.fallback_font)
