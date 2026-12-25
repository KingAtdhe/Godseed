class_name UiKit
extends RefCounted
## Shared look for the game's menus: the Cinzel display font (SIL OFL, art/ui/fonts), panel and button styles,
## and small builders. Sizes are for the 1920x1080 canvas (phones scale it down).

const GOLD := Color(1.0, 0.85, 0.55)
const INK := Color(0.1, 0.09, 0.09, 0.92)
const THUMB := 60.0        # the smallest control, in canvas units
const CARDS := &"ui_cards"   # every open modal card's backdrop
static var _display: Font


## Cinzel at a weight (400 regular .. 900 black).
static func display_font(weight: int = 700) -> Font:
	var base: FontFile = load("res://art/ui/fonts/Cinzel.ttf")
	var fv := FontVariation.new()
	fv.base_font = base
	fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	return fv


static var _kept: Font

## The bold one, made once: FastText keeps its lines by the font.
static func display_font_kept() -> Font:
	if _kept == null:
		_kept = display_font(700)
	return _kept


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
		UiSkin.gild(l)
	parent.add_child(l)
	return l


## Sets the label's letters small enough for one line of `room` units, down to 65% of their size (every language: the
## march list cut "Longbows" and "Ember Sapling" in English).
static func shrink(l: Label, room: float) -> void:
	if not l.has_meta("letters"):
		l.set_meta("letters", l.get_theme_font_size("font_size"))
	var full: int = l.get_meta("letters")
	var want := full
	if room > 1.0:
		var need := l.get_theme_font("font").get_string_size(l.atr(l.text), HORIZONTAL_ALIGNMENT_LEFT, -1, full).x
		if need > room:
			want = maxi(int(full * 0.65), int(floorf(full * room / need)))
	if want != l.get_theme_font_size("font_size"):
		l.add_theme_font_size_override("font_size", want)


## Keeps a label with a fixed width (clip_text) readable whole, whatever its text and size become.
static func fit(l: Label) -> void:
	l.draw.connect(func(): shrink.call_deferred(l, l.size.x))


## A picture kept in proportion in a `size` square.
static func picture(t: Texture2D, size: float) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t
	r.custom_minimum_size = Vector2(size, size)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return r


## A small square-cornered button for rows (Train 5, +, Claim): the plain plate leaves the whole width to the text.
static func small_button(parent: Node, text: String, cb: Callable, size: Vector2 = Vector2(110, 64), font: int = 22) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.focus_mode = Control.FOCUS_NONE
	b.set_meta("bare", true)
	b.add_theme_font_size_override("font_size", font)
	UiSkin.clear_ends(b, 0.0, true)
	b.pressed.connect(func(): SfxBus.play("click"))
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


## The square plate with nearly its whole width for the word.
static func tight_plate(b: Button, bright: bool) -> void:
	for st in [["normal", "button_primary" if bright else "button"], ["hover", "button_primary" if bright else "button"], ["pressed", "button_pressed"], ["disabled", "button_disabled"]]:
		var pb := UiSkin.plate(st[1], 8.0, 8.0)
		if pb is PlateBox:
			(pb as PlateBox).always_tall = true
		b.add_theme_stylebox_override(st[0], pb)


## The X at the right end of a panel's title strip (`title` = what UiSkin.header returned).
static func close_x(title: Control, cb: Callable) -> void:
	var b := small_button(title.get_parent(), "\u00d7", cb, Vector2(84, 76), 52)
	b.name = "X"
	b.add_theme_font_override("font", ThemeDB.fallback_font)
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER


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
	b.add_theme_color_override("font_disabled_color", Color(0.80, 0.79, 0.77))
	b.pressed.connect(func(): SfxBus.play("click"))
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


## A centred dark card on a dimmed full-screen backdrop (taps on the backdrop are swallowed). Returns the card's
## VBox; `head` names a header painting; free `backdrop` (the returned VBox's get_meta("backdrop")) to close it.
static func modal(parent: Node, title: String, width: int = 860, head: String = "") -> VBoxContainer:
	var back := ColorRect.new()
	back.color = Color(0.02, 0.012, 0.01, 0.66)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_STOP
	back.add_to_group(CARDS)
	parent.add_child(back)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.add_child(center)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(width, 0)
	card.add_theme_stylebox_override("panel", UiSkin.panel("panel_grand", 48.0))
	center.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	card.add_child(box)
	if head != "":   # a painted strip carries the title (UiSkin.scene "head_<name>")
		UiSkin.header(box, title, head, 42, 150.0)
	else:
		var t := label(box, title, 44, GOLD, true)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.set_meta("backdrop", back)
	# a card grown taller than the screen (longer words, larger text): smaller letters, three steps at most
	card.resized.connect(func():
		if card.size.y <= card.get_viewport_rect().size.y - 8.0 or int(card.get_meta("steps", 0)) >= 3:
			return
		card.set_meta("steps", int(card.get_meta("steps", 0)) + 1)
		(func():
			if is_instance_valid(card):
				for l in card.find_children("*", "Label", true, false):
					l.add_theme_font_size_override("font_size", int(l.get_theme_font_size("font_size") * 0.92))
		).call_deferred())
	SfxBus.play("panel_open")
	appear(card, back)
	return box


## A panel or card comes up: a breath larger to its size, out of nothing. Less motion: it is there.
static func appear(c: Control, back: CanvasItem = null) -> void:
	if GameSettings.reduce_motion or not c.is_inside_tree():
		return
	c.modulate.a = 0.0
	c.scale = Vector2(0.96, 0.96)
	var tw := c.create_tween().set_parallel()
	tw.tween_property(c, "modulate:a", 1.0, 0.12)
	tw.tween_method(func(k: float):
		c.pivot_offset = Vector2(c.size.x * 0.5, c.size.y * (0.5 if back != null else 1.0))
		c.scale = Vector2.ONE * k, 0.96, 1.0, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if back != null:
		back.self_modulate.a = 0.0
		tw.tween_property(back, "self_modulate:a", 1.0, 0.14)


## Android back while a card is open, on every screen: the topmost card closes, whoever opened it (the speed-up card and
## the title's Settings were not known to the scenes: back closed the panel under them, or the whole game). A card whose
## button moves the game on gives its backdrop an "on_back" meta: back does that (an empty Callable: nothing).
## True when a card took the press.
static func back_closes_card(tree: SceneTree) -> bool:
	var top: Control = null
	for n in tree.get_nodes_in_group(CARDS):   # in the order they are drawn
		if n is Control and not n.is_queued_for_deletion() and n.is_visible_in_tree():
			top = n
	if top == null:
		return false
	if top.has_meta("on_back"):
		var cb: Callable = top.get_meta("on_back")
		if cb.is_valid():
			cb.call()
		return true
	SfxBus.play("panel_close")
	top.queue_free()
	return true


static func close_modal(box: Control) -> void:
	var back: Node = box.get_meta("backdrop")
	if is_instance_valid(back):
		SfxBus.play("panel_close")
		back.queue_free()


## The settings card: music and sound sliders, graphics quality, battery saver. Changes apply and save at once.
static func settings_modal(parent: Control) -> VBoxContainer:
	var box := modal(parent, "Settings")
	if GameSettings.big_text:
		box.add_theme_constant_override("separation", 10)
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
		for g in ["grabber", "grabber_highlight"]:
			s.add_theme_icon_override(g, UiSkin.tex("knob") if UiSkin.tex("knob") else _dot(30, GOLD))
		s.add_theme_stylebox_override("slider", _slot("bar"))
		s.add_theme_stylebox_override("grabber_area", _slot("bar_gold"))
		s.add_theme_stylebox_override("grabber_area_highlight", _slot("bar_gold"))
		var key: String = row[1]
		s.value_changed.connect(func(v: float):
			if key == "music":
				GameSettings.music = v
			else:
				GameSettings.sound = v
			GameSettings.apply()
			GameSettings.save())
		if key == "sound":   # hear the new level when the finger lifts
			s.drag_ended.connect(func(_c): SfxBus.play("collect"))
		hb.add_child(s)
	var q := HBoxContainer.new()
	q.add_theme_constant_override("separation", 12)
	box.add_child(q)
	label(q, "Graphics", 30).custom_minimum_size = Vector2(280, 0)
	var picks := {}
	var now := func() -> String: return "auto" if GameSettings.auto else ["low", "medium", "high"][GameSettings.level()]
	for g in [["auto", "Automatic"], ["high", "High"], ["medium", "Medium"], ["low", "Low"]]:
		var what: String = g[0]
		picks[what] = toggle(q, g[1], now.call() == what, func():
			GameSettings.pick(what)
			for k in picks:
				picks[k].button_pressed = k == what)
		picks[what].custom_minimum_size.x = 150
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
	_language_row(box, parent)
	var note := label(box, "Automatic fits the graphics to your phone and lowers them if the game stays slow. " +
			"Notifications: builds done, attacks coming (at most 3 a day besides attack alerts).", 22,
			Color(0.75, 0.72, 0.68))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var close := CenterContainer.new()
	box.add_child(close)
	var last := HBoxContainer.new()
	last.add_theme_constant_override("separation", 18)
	close.add_child(last)
	if OnlineAccount.secret(OnlineAccount.url()) != "":      # this phone plays in the online world too
		var ob := button(last, "Online account", func(): load("res://scripts/ui/online/online_account_card.gd").open(parent), 300, 76)
		ob.set_meta("fit_w", 320.0)
	button(last, "About", func(): load("res://scripts/ui/about_card.gd").open(parent), 300, 76)
	button(last, "Done", func(): close_modal(box), 300, 76)
	return box


## The language: "Automatic" follows the phone.
static func _language_row(box: VBoxContainer, parent: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
	label(row, "Language", 30).custom_minimum_size = Vector2(280, 0)
	var ob := OptionButton.new()
	ob.name = "Language"
	ob.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED   # every language is written in its own words
	ob.custom_minimum_size = Vector2(440, 64)
	ob.add_theme_font_size_override("font_size", 26)
	ob.focus_mode = Control.FOCUS_NONE
	ob.add_item(Lang.f("Automatic (%s)", Lang.NAMES[Lang.of_phone()]))
	ob.set_item_metadata(0, "")
	for c in Lang.NAMES:
		ob.add_item(Lang.NAMES[c])
		ob.set_item_metadata(ob.item_count - 1, c)
		if GameSettings.language == c:
			ob.select(ob.item_count - 1)
	row.add_child(ob)
	ob.item_selected.connect(func(i):
		GameSettings.language = ob.get_item_metadata(i)
		Lang.use(GameSettings.language)
		GameSettings.save()
		if not box.has_meta("reload"):   # this card follows at once; the texts behind it are made again when it closes
			box.set_meta("reload", true)
			box.get_meta("backdrop").tree_exited.connect(func():
				if is_instance_valid(parent) and parent.is_inside_tree() and not parent.is_queued_for_deletion():
					parent.get_tree().reload_current_scene.call_deferred()))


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
	b.pressed.connect(func(): SfxBus.play("click"))
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


## Where a toast (a short message) goes, the same on every screen. With nothing open: centred at `y` (under the status,
## subtitle and attack lines), no wider than the room between the side columns (`side` wide each), so it never lies on
## the march list or the navigation. With a panel or card open (`lane`): the lane at the bottom of the left column,
## over the map, its foot on `floor_y` (the minimap's top in the world) and never above `ceil_y` (the march list's
## foot); when the column is full it slides down over the minimap rather than up onto the marches.
## Never over a panel's title or first lines. Larger text is the window's scale, so the numbers stay as they are.
## `free`: how wide the lane is, up to the left edge of what is open (lane_free); what would take more than
## three lines there goes over the top bar; a text of more than one line gets the
## square panel, not the plaque: the plaque's pointed ends grow with its height and ran through the words.
static func place_toast(t: Label, lane: bool, y: float, side: float, ceil_y: float = 0.0, floor_y: float = 0.0, free: float = 0.0) -> void:
	var view := t.get_viewport_rect().size
	var fs := 22 if lane else 30
	t.add_theme_font_size_override("font_size", fs)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiSkin.backed(t, 32.0 if lane else 60.0, 10.0 if lane else 14.0)   # a narrow lane keeps its room for the words
	var font := t.get_theme_font("font")
	var sb := t.get_theme_stylebox("normal")
	var pad := sb.get_minimum_size() if sb else Vector2.ZERO
	var room := (clampf(free, 220.0, LANE_MAX) if free > 0.0 else side - 24.0) if lane else maxf(420.0, view.x - 2.0 * side - 40.0)
	var one := font.get_string_size(t.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 8.0
	if one > room - pad.x:
		sb = UiSkin.panel("panel", 22.0)
		t.add_theme_stylebox_override("normal", sb)
		pad = sb.get_minimum_size()
	var w := minf(one, room - pad.x)
	# more than three lines there (a long one, or a very wide card): in one line over the top bar instead, for its moment;
	# only numbers stand there, no button
	# (three lines in a lane as narrow as beside the mission card were a tall little box: over the bar as well)
	var tall := font.get_multiline_string_size(t.text, HORIZONTAL_ALIGNMENT_CENTER, w, fs).y
	var over_bar := lane and (tall > 3.5 * font.get_height(fs) or (one > w and tall + pad.y > 0.38 * (w + pad.x)))
	if over_bar:
		UiSkin.backed(t, 32.0, 9.0)
		pad = t.get_theme_stylebox("normal").get_minimum_size()
		while fs > 16 and font.get_string_size(t.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 8.0 > view.x - BAR_ENDS - pad.x:
			fs -= 1
		t.add_theme_font_size_override("font_size", fs)
		w = minf(font.get_string_size(t.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 8.0, view.x - BAR_ENDS - pad.x)
		var sub := bar_subtitle(t)
		if sub.has_area():   # the god speaks up there too: the toast left of the words, in one or two lines
			var beside := sub.position.x - 352.0 - 8.0 - pad.x
			fs = 22
			while fs > 13 and font.get_multiline_string_size(t.text, HORIZONTAL_ALIGNMENT_CENTER, beside, fs).y > 62.0 - pad.y:
				fs -= 1
			t.add_theme_font_size_override("font_size", fs)
			w = minf(font.get_string_size(t.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 8.0, beside)
	var h := font.get_multiline_string_size(t.text, HORIZONTAL_ALIGNMENT_CENTER, w, fs).y + pad.y
	t.anchor_left = 0.0
	t.anchor_right = 0.0
	t.anchor_top = 0.0
	t.anchor_bottom = 0.0
	t.grow_horizontal = Control.GROW_DIRECTION_END
	t.grow_vertical = Control.GROW_DIRECTION_END
	var at := Vector2((view.x - w - pad.x) * 0.5, y)
	if over_bar:
		at = Vector2(352.0 + (view.x - BAR_ENDS - w - pad.x) * 0.5, 4.0)
		if bar_subtitle(t).has_area():
			at = Vector2(352.0, 2.0)
	elif lane:
		at = Vector2(16.0, maxf(ceil_y + 8.0, floor_y - 10.0 - h))
		at.y = minf(at.y, view.y - 8.0 - h)
	t.offset_left = at.x
	t.offset_top = at.y
	t.offset_right = at.x + w + pad.x
	t.offset_bottom = at.y + h
	t.custom_minimum_size = Vector2(w + pad.x, 0.0)   # wrapped at this width, never at a stale one
	t.size = Vector2(w + pad.x, h)
	t.update_minimum_size()   # the wrap or the width just changed: an old size must not hold
	t.size = Vector2(w + pad.x, h)
	t.get_parent().move_child(t, -1)   # over a modal's backdrop too


## The god's subtitle while it stands in the top bar (Sfx._place_sub: a panel or card is open); no size when it does not.
static func bar_subtitle(t: Control) -> Rect2:
	var sfx := t.get_node_or_null("/root/Sfx")
	var sub = sfx.get("_sub") if sfx else null
	return sub.get_global_rect() if sub is Control and sub.visible and sub.global_position.y < 40.0 else Rect2()


## A toast over the top bar and the god's words came to lie on each other: the toast must be placed again.
static func on_subtitle(t: Control) -> bool:
	var bar := bar_subtitle(t)   # (none: grown smaller it had a negative size, an error in the log every frame)
	return bar.has_area() and bar.grow(-1.0).intersects(t.get_global_rect())


const LANE_MAX := 520.0
const BAR_ENDS := 690.0     # the god's plate and the day's, at the ends of the top row: a toast over the row keeps between them


## The room left of whatever is open (`panel`, and every card over the screen), from the screen's edge: the toast's lane.
static func lane_free(panel: Control) -> float:
	var view := panel.get_viewport_rect().size.x
	var left := view
	var open: Array = [panel] if panel.is_visible_in_tree() else []
	for n in panel.get_tree().get_nodes_in_group(CARDS):
		if n is Control and n.is_visible_in_tree() and not n.is_queued_for_deletion() and n.get_child_count() > 0:
			open.append(n.get_child(0).get_child(0))   # backdrop, centring box, card
	for c in open:   # both kinds stand in the middle (a panel a little to the right); a card opened this moment has no place yet, only its width
		left = minf(left, (view - maxf(c.size.x, c.get_combined_minimum_size().x)) * 0.5 + float(c.get_meta("shift", 0.0)))
	return left - 16.0 - 10.0


## The upper edge of whatever is open (`panel`, and every card over the screen); INF with nothing open.
static func open_top(panel: Control) -> float:
	var y := panel.get_global_rect().position.y if panel.is_visible_in_tree() else INF
	for n in panel.get_tree().get_nodes_in_group(CARDS):
		if n is Control and n.is_visible_in_tree() and not n.is_queued_for_deletion() and n.get_child_count() > 0:
			y = minf(y, n.get_child(0).get_child(0).get_global_rect().position.y)
	return y


const CHIPS_FOOT := 330.0      # how far down the chips under the top bar reach: a panel that begins higher moves them aside
const SUBTITLE_FOOT := 165.0   # and the god's subtitle


## A line of the left column (a Label): in one line on its plaque where `width` is enough, else broken between words on
## the square panel, `width` wide, in letters of `lane_fs`. `left`: room at its left for a picture.
static func chip(l: Label, width: float, fs: int, lane_fs: int, left: float = 0.0) -> void:
	var key := "%s|%d|%s" % [l.text, int(width), l.atr(l.text)]
	if l.get_meta("chip", "") == key:
		return
	l.set_meta("chip", key)
	var font := l.get_theme_font("font")
	var ends := 60.0 + (left + 6.0 if left > 0.0 else 0.0)
	if font.get_multiline_string_size(l.atr(l.text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + ends > width:
		fs = lane_fs   # one line in smaller letters before two
	var wrap := font.get_multiline_string_size(l.atr(l.text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + ends > width or l.text.contains("\n")
	var sb: StyleBox = UiSkin.panel("panel", 20.0) if wrap else UiSkin.plate("plaque", 30.0, 8.0)
	if left > 0.0:   # (the plaque: more, its pointed end)
		sb.content_margin_left = left + (18.0 if wrap else 36.0)
	l.add_theme_stylebox_override("normal", sb)
	l.add_theme_font_size_override("font_size", lane_fs if wrap else fs)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	l.custom_minimum_size = Vector2.ZERO
	var pad := sb.get_minimum_size()
	if wrap:
		var words := l.atr(l.text)
		var w := minf(width, font.get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, lane_fs).x + 8.0 + pad.x)
		l.custom_minimum_size = Vector2(w, font.get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, w - pad.x, lane_fs).y + pad.y)
	l.update_minimum_size()
	l.reset_size()


## How tall what a panel holds may be: it stays under the god's plate and the day's.
static func panel_room(c: Control) -> float:
	return c.get_viewport_rect().size.y - 152.0


## A panel a little too tall for the screen (larger text, a long language) draws itself in instead of scrolling for a line
## or two: rows closer, letters a unit smaller, low plates, a step at a time and six at most. A real list (Deeds, the
## gallery) is much taller and scrolls as it did.
const DRAW_IN := 170.0     # more than this over: a list
const DRAW_STEPS := 6

static func _draw_in(box: VBoxContainer, room: float) -> void:
	if box.get_child_count() == 0:
		return
	var id := box.get_child(0).get_instance_id()
	if int(box.get_meta("drawn_for", 0)) != id:     # new contents: from the start
		if box.has_meta("sep_was") and box.get_theme_constant("separation") == int(box.get_meta("sep_now", -1)):
			box.add_theme_constant_override("separation", int(box.get_meta("sep_was")))
		box.remove_meta("sep_was")
		box.set_meta("drawn_for", id)
		box.set_meta("steps", 0)
	var over := box.get_combined_minimum_size().y - room
	if over <= 0.0 or over > DRAW_IN:
		return
	if not box.has_meta("sep_was"):
		box.set_meta("sep_was", box.get_theme_constant("separation"))
	while int(box.get_meta("steps")) < DRAW_STEPS and box.get_combined_minimum_size().y > room:
		box.set_meta("steps", int(box.get_meta("steps")) + 1)
		var sep := maxi(3, box.get_theme_constant("separation") - 2)
		box.add_theme_constant_override("separation", sep)
		box.set_meta("sep_now", sep)
		for c in box.find_children("*", "Control", true, false):
			if c is Label and not c.get_parent() is Button:
				var fs := (c as Label).get_theme_font_size("font_size")
				if fs > 17 and fs < 30:
					(c as Label).add_theme_font_size_override("font_size", fs - 1)
			elif c is Button or c is TextureRect:
				var h := (c as Control).custom_minimum_size.y
				if h > 56.0:      # never lower than a thumb asks for
					(c as Control).custom_minimum_size.y = maxf(56.0, h - 5.0)
			elif c is VBoxContainer or c is HFlowContainer:
				var k := "separation" if c is VBoxContainer else "v_separation"
				(c as Control).add_theme_constant_override(k, maxi(0, (c as Control).get_theme_constant(k) - 1))


## Puts `box` into a bottom-centred panel so that it scrolls when it is taller than the screen.
static func scroll_into(panel: PanelContainer, box: VBoxContainer) -> void:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.scroll_deadzone = 16
	panel.add_child(sc)
	sc.add_child(box)
	# back to its smallest size, growing up from the bottom edge, once the frame's sizes are final: a width that was only
	# there for a moment (a button before its letters were set, last panel's scroll bar) stayed on the panel, over the
	# buttons on the right
	var settle := func():
		if not is_instance_valid(sc) or not sc.is_inside_tree():
			return
		sc.update_minimum_size()
		panel.reset_size()
		panel.offset_left = float(panel.get_meta("shift", 0.0))   # the left column is wider than the right one
		panel.offset_right = panel.offset_left
		panel.offset_top = -20.0
		panel.offset_bottom = -20.0
	var fit := func():
		if not is_instance_valid(sc) or not sc.is_inside_tree():
			return
		var room := panel_room(sc)
		_draw_in(box, room)
		var need := box.get_combined_minimum_size()
		sc.custom_minimum_size = Vector2(need.x + (14.0 if need.y > room else 0.0), minf(need.y, room))
		if not sc.get_tree().process_frame.is_connected(settle):
			sc.get_tree().process_frame.connect(settle, CONNECT_ONE_SHOT)
	box.minimum_size_changed.connect(func(): fit.call_deferred())
	sc.get_v_scroll_bar().visibility_changed.connect(func(): fit.call_deferred())
	var view := panel.get_viewport()
	view.size_changed.connect(fit)
	sc.tree_exiting.connect(func(): view.size_changed.disconnect(fit))   # the window outlives this screen
	fit.call_deferred()


## A stock for the top bar: "8450", "90.1k", "1.25M".
static func short(n: int) -> String:
	if absi(n) < 10000:
		return str(n)
	return Lang.num(("%.1fk" % (n / 1000.0)).replace(".0k", "k") if absi(n) < 1000000 else "%.2fM" % (n / 1000000.0))


## A slider's groove or its filled part.
static func _slot(name: String) -> StyleBox:
	var s := UiSkin.bar(name)
	s.content_margin_top = 10
	s.content_margin_bottom = 10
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
## The painted skin for every control that sets no style of its own (HUD buttons, panels, bars, sliders, scrolls):
## dark leather and stone plates with gold rims (UiSkin, PlateBox), Cinzel in gold leaf on buttons. GameSettings merges
## it into the default theme at start, so every scene has it.
const STONE := Color(0.165, 0.137, 0.125, 0.92)
const RIM := Color(0.79, 0.64, 0.36)
static var _theme: Theme


static func game_theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	for type in ["Button", "OptionButton", "CheckButton"]:
		t.set_stylebox("normal", type, UiSkin.plate("button"))
		t.set_stylebox("hover", type, UiSkin.plate("button", 26.0, 10.0, Color(1.12, 1.1, 1.06)))
		t.set_stylebox("pressed", type, UiSkin.plate("button_pressed"))
		t.set_stylebox("hover_pressed", type, UiSkin.plate("button_pressed", 26.0, 10.0, Color(1.1, 1.08, 1.05)))
		t.set_stylebox("disabled", type, UiSkin.plate("button_disabled"))
		t.set_stylebox("focus", type, StyleBoxEmpty.new())
		t.set_color("font_color", type, GOLD)
		t.set_color("font_hover_color", type, Color(1, 0.95, 0.8))
		t.set_color("font_pressed_color", type, Color.WHITE)
		t.set_color("font_hover_pressed_color", type, Color.WHITE)
		t.set_color("font_disabled_color", type, Color(0.80, 0.79, 0.77))
		t.set_color("icon_disabled_color", type, Color(0.72, 0.72, 0.74, 0.85))
		t.set_color("font_outline_color", type, Color(0.04, 0.02, 0.01, 0.85))
		t.set_constant("outline_size", type, 5)
		t.set_constant("h_separation", type, 10)
		t.set_font("font", type, display_font(700))
	for state in ["normal", "pressed", "hover", "hover_pressed", "disabled"]:   # a switch, not a push button
		t.set_stylebox(state, "CheckButton", UiSkin.plate("plaque", 34.0, 10.0))
	t.set_stylebox("panel", "PanelContainer", UiSkin.panel())
	t.set_stylebox("panel", "Panel", UiSkin.panel())
	t.set_stylebox("panel", "PopupMenu", UiSkin.panel("panel", 22.0))
	t.set_stylebox("hover", "PopupMenu", UiSkin.plate("tab", 10.0, 4.0))
	t.set_font_size("font_size", "PopupMenu", 24)
	t.set_constant("v_separation", "PopupMenu", 18)
	t.set_stylebox("background", "ProgressBar", UiSkin.bar("bar"))
	t.set_stylebox("fill", "ProgressBar", UiSkin.bar("bar_gold"))
	t.set_color("font_color", "ProgressBar", Color.WHITE)
	t.set_stylebox("slider", "HSlider", _slot("bar"))
	t.set_stylebox("grabber_area", "HSlider", _slot("bar_gold"))
	t.set_stylebox("grabber_area_highlight", "HSlider", _slot("bar_gold"))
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
	b.custom_minimum_size = b.custom_minimum_size.max(Vector2(THUMB, THUMB))   # every control fits a thumb
	if b is Button:
		UiSkin.gild(b)
		_dress_later.call_deferred(b.get_instance_id())   # once its text and size are set; it may be gone by then
	b.pressed.connect(func(): SfxBus.play("click"))   # every button answers (a second click in the same moment is dropped)
	if b is OptionButton:
		b.item_selected.connect(func(_i): SfxBus.play("click"))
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


## What a button does, as a picture: the start of its text -> art/ui/icons. The first match wins; a word of two
## letters ("Go") only matches the whole text.
const BUTTON_ICONS := [["Return to map", "ui_map"], ["My city", "ui_city"], ["Enter city", "ui_city"], ["World map", "ui_map"], ["Whole map", "ui_map"],
	["Missions", "ui_banner"], ["Go", "ui_map"], ["Daily Rites", "ui_rites"], ["See the Daily", "ui_rites"], ["Mail", "ui_mail"], ["Weekly event", "ui_event"],
	["Season", "ui_season"], ["God & champion", "ui_god"], ["Powers", "ui_powers"], ["Godwell", "ui_godwell"],
	["Menu", "ui_menu"], ["Settings", "ui_menu"], ["Research", "ui_codex"], ["Codex", "ui_codex"],
	["Attack", "ui_attack"], ["Battle test", "ui_attack"], ["Gather", "ui_gather"], ["Collect", "ui_gather"],
	["Scout", "ui_scout"], ["Follow", "ui_scout"], ["Train champion", "ui_star"], ["Train", "ui_train"],
	["Build", "ui_build"], ["Upgrade", "ui_build"], ["Forge:", "ui_relic"], ["Exalted", "ui_lock"], ["Ascendant", "ui_lock"], ["Wounded", "ui_wounded"], ["Speed up", "speedup"], ["Finish now", "ichor"],
	["Retreat", "ui_march"], ["Recall", "ui_march"], ["Select all", "ui_banner"], ["Fire Burst", "ui_powers"],
	["Cast", "ui_powers"], ["Claim", "ui_check"], ["Star up", "ui_sigil"], ["Continue", "ui_crown"],
	["New realm", "ui_godwell"], ["Reset talents", "ichor"], ["Yes, tell me", "ui_horn"], ["Begin the next", "ui_season"],
	["Save and exit", "ui_march"], ["Resume", "ui_banner"]]


## What a panel is for: these wear the bright plate (one or two in a panel). The rest are walnut.
const PRIMARY := ["Attack", "Gather", "Go", "Claim", "Continue", "Enter city", "Build", "Upgrade", "Train champion", "Onward", "Welcome", "Thank you",
	"Collect", "Lead", "Recruit", "Star up", "Resume", "See the Daily Rites", "Begin the next Age", "Plant this seed", "Return to map"]


static func primary(b: Button) -> void:
	b.set_meta("primary", true)
	b.add_theme_color_override("font_color", Color(1.0, 0.98, 0.92))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_outline_color", Color(0.26, 0.10, 0.01, 0.9))
	b.add_theme_constant_override("outline_size", 7)


static func _is_primary(b: Button) -> bool:
	var en := Lang.en(b.text)
	for w in PRIMARY:
		if en == w or (w.length() > 5 and en.begins_with(w + ":")):
			return true
	return false


## A button whose text wraps, `width` wide (its "wrap_w" meta): as high as its lines need. Godot counts them before the
## button has its width, so a third line ran over the frame (the Academy, the Aspects in German).
static func wrap_text(b: Button, width: float = 0.0) -> void:
	if width > 0.0:
		b.set_meta("wrap_w", width)
	if not b.has_meta("wrap_w"):
		return
	var sb := b.get_theme_stylebox("normal")
	var h := b.get_theme_font("font").get_multiline_string_size(b.atr(b.text), HORIZONTAL_ALIGNMENT_LEFT,
			float(b.get_meta("wrap_w")) - sb.get_margin(SIDE_LEFT) - sb.get_margin(SIDE_RIGHT) - 2.0, b.get_theme_font_size("font_size")).y
	b.custom_minimum_size.y = maxf(THUMB, ceilf(h + sb.get_margin(SIDE_TOP) + sb.get_margin(SIDE_BOTTOM)))


static func _dress_later(id: int) -> void:
	var b := instance_from_id(id) as Button
	if b:
		_dress(b)


static func _dress(b: Button) -> void:
	if not is_instance_valid(b):
		return
	b.custom_minimum_size = b.custom_minimum_size.max(Vector2(THUMB, THUMB))   # (sizes are set after adding it)
	if b.has_meta("primary") or (not b.has_meta("bare") and not b.toggle_mode and _is_primary(b)):
		primary(b)
	if b.has_meta("bare"):
		wrap_text(b)
		return
	_body_font_if_long(b)
	if b is CheckButton:
		return
	if b.icon != null:   # a portrait: the plain square plate, the picture gets the room
		UiSkin.clear_ends(b, 0.0, true)
		return
	if b.text in ["+", "-"]:
		b.add_theme_font_override("font", ThemeDB.fallback_font)
		b.add_theme_font_size_override("font_size", 38)
		UiSkin.clear_ends(b, 0.0, true)
		return
	if not b is OptionButton:
		var en := Lang.en(b.text)   # (the pictures go by the English words)
		for e in BUTTON_ICONS:
			if en.begins_with(e[0]) and (e[0].length() > 2 or en == e[0]):   # "Go" only for itself, not "God's saga"
				b.icon = Icons.res(e[1])
				# the tick only on a reward you can take now or took (greyed); one not earned yet has the lock
				if e[0] == "Claim" and en.begins_with("Claim") and not en.begins_with("Claimed") and b.disabled:
					b.icon = Icons.res("ui_lock")
				if not b.has_theme_constant_override("icon_max_width"):
					b.add_theme_constant_override("icon_max_width", clampi(int(b.get_theme_font_size("font_size") * 1.6), 28, 46))
				break
	UiSkin.clear_ends(b, b.custom_minimum_size.y)
	wrap_text(b)
	fit_button(b, true)


## Keeps a button no wider than its "fit_w" meta: smaller letters, down to 15, for a longer text (again when it changes).
static func fit_button(b: Button, again := false) -> void:
	if not b.has_meta("fit_w") or (not again and b.get_meta("fit_for", "") == b.text):
		return
	b.set_meta("fit_for", b.text)
	if not b.has_meta("letters"):
		b.set_meta("letters", b.get_theme_font_size("font_size"))
	var fs: int = b.get_meta("letters")
	b.add_theme_font_size_override("font_size", fs)
	while fs > 15 and b.get_combined_minimum_size().x > float(b.get_meta("fit_w")):
		fs -= 1
		b.add_theme_font_size_override("font_size", fs)


## Cinzel is for titles and short buttons; a button carrying a sentence or two lines reads better in the body sans.
static func _body_font_if_long(b: Button) -> void:
	if is_instance_valid(b) and not b.has_theme_font_override("font") and (Lang.t(b.text).length() > 24 or b.text.contains("\n")):
		b.add_theme_font_override("font", ThemeDB.fallback_font)
