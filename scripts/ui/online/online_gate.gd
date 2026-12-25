extends Control
## The door of the online world: signs in with this phone's account, or, on the first visit, asks for a name and a god and founds the city.
## Nothing is sent and no account is made before "Found my city" is pressed; before that only the world's public state is asked (Online.look).

enum {LOOKING, FORM, WAITING, STUCK}

var _state := -1
var _box: Control
var _spin: TextureRect
var _name: LineEdit
var _note: Label
var _found: Button
var _pitch: Label
var _cards := {}
var _pick := "ember"
var _wish := ""
var _news := ""               # what was wrong with the last try
var _founding := false
var _lift := 0.0
var _gone := false
var _bg: TextureRect


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg = TextureRect.new()
	_bg.texture = UiSkin.scene("intro3")
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.modulate = Color(0.42, 0.38, 0.40)
	add_child(_bg)
	SfxBus.music("world")
	Online.status_changed.connect(_look)
	Online.me_changed.connect(func(_s): _look())
	Online.land_ready.connect(_look)
	_pick = Game.domain if UnitDefs.DOMAINS.has(Game.domain) else "ember"
	if Online.known():
		_show(WAITING)
		if Online.status == Online.OFF:
			Online.start()
		_look()
	else:
		_show(LOOKING)
		Online.look(_seen)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and not UiKit.back_closes_card(get_tree()):
		_title()


func _title() -> void:
	Online.stop()
	Veil.go(get_tree(), OnlineHud.TITLE)


func _seen(ok: bool, d: Dictionary) -> void:
	if not is_inside_tree() or _state != LOOKING:
		return
	if ok and int(d.get("protocol", 1)) != Online.PROTOCOL:
		_news = OnlineWords.refusal("version")
		_show(STUCK)
	elif ok:
		_show(FORM)
	else:
		_news = OnlineWords.refusal("no_answer")
		_show(STUCK)


## Where the connection stands decides what is on the screen.
func _look() -> void:
	if _gone or not is_inside_tree():
		return
	match Online.status:
		Online.SIGNED_IN:
			if not Online.has_city:
				if not _founding:
					_show(FORM)
			elif Online.me.has("who") and Online.me.has("levels") and Online.land != null:
				_gone = true
				Online.problem = ""
				if _founding or not ResourceLoader.exists(OnlineHud.MAP):
					OnlineHud.to_city(get_tree())
				else:
					OnlineHud.to_map(get_tree())
		Online.UPDATE_NEEDED:
			_news = OnlineWords.refusal("version")
			_show(STUCK)
		Online.REPLACED:
			_news = "Your account signed in on another phone."
			_show(STUCK)
		Online.OFF:
			if _state == WAITING and Online.problem != "":
				_news = OnlineWords.refusal(Online.problem)
				_show(STUCK)
		_:
			if _state == WAITING and _note:
				_note.text = OnlineWords.refusal(Online.problem) if Online.problem != "" else (" " if not _founding else "The world looks for free ground.")


func _process(d: float) -> void:
	if _spin and not GameSettings.reduce_motion:
		_spin.rotation += d * 0.9
	if _state == FORM and _name:
		var kb := OnlineKit.keyboard(self)
		var lift := maxf(0.0, _name.get_global_rect().end.y + _lift + 60.0 - (size.y - kb)) if kb > 1.0 and _name.has_focus() else 0.0
		if not is_equal_approx(lift, _lift):
			_box.position.y += _lift - lift
			_lift = lift


# ------------------------------------------------------------------------------------------------------ the screens

func _show(s: int) -> void:
	if s == _state and s != STUCK:
		return
	_state = s
	if _box:
		_box.queue_free()
	_spin = null
	_name = null
	_note = null
	_box = Control.new()
	_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	if s == FORM:
		_form()
	else:
		_wait()


func _wait() -> void:
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_box.add_child(c)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	c.add_child(v)
	var d := 150.0
	var seal := Control.new()
	seal.custom_minimum_size = Vector2(d, d)
	seal.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(seal)
	var icon := UiKit.picture(Icons.domain(_pick) if _founding else Icons.res("ui_godwell"), d * 0.62)
	icon.position = Vector2(d, d) * 0.19
	icon.size = Vector2(d, d) * 0.62
	seal.add_child(icon)
	_spin = TextureRect.new()
	_spin.texture = UiSkin.tex("map_ring")
	_spin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_spin.size = Vector2(d, d)
	_spin.pivot_offset = Vector2(d, d) * 0.5
	seal.add_child(_spin)
	var t := UiKit.label(v, "The online world" if _state != WAITING else ("Your city is being founded" if _founding else "Signing in ..."), 46, UiKit.GOLD, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note = OnlineKit.words(v, _news if _state == STUCK else " ", 27, OnlineKit.CREAM, 1000.0, true)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	v.add_child(row)
	if _state == STUCK:
		if Online.problem == "sign_in" and Online.known():      # the world forgot it, or never had it
			UiKit.button(row, "Found a new city", _forget, 420, 80).set_meta("fit_w", 420.0)
		elif Online.status == Online.REPLACED:
			UiKit.button(row, "Play here", _again, 340, 80).set_meta("primary", true)
		elif Online.status != Online.UPDATE_NEEDED and Online.problem != "banned":
			UiKit.button(row, "Try again", _again, 340, 80).set_meta("primary", true)
	UiKit.button(row, "To the title", _title, 340, 80)


func _again() -> void:
	_news = ""
	if Online.known():
		_founding = false
		_show(WAITING)
		if Online.status == Online.OFF:
			Online.start()
		else:
			Online.again()
	else:
		_state = -1
		_show(LOOKING)
		Online.look(_seen)


func _forget() -> void:
	var box := UiKit.modal(self, "Found a new city?", 940)
	OnlineKit.words(box, "The key to the old account is deleted from this phone. If that account still lives in another world, it is lost.", 26, OnlineKit.CREAM, 840, true)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
	UiKit.button(row, "Found a new city", func():
		OnlineAccount.forget(OnlineAccount.url())
		UiKit.close_modal(box)
		Online.stop()
		_news = ""
		_show(FORM), 400, 78).set_meta("fit_w", 400.0)
	UiKit.button(row, "Keep the key", func(): UiKit.close_modal(box), 340, 78)


## The first visit: a name, one of the five gods, and off.
func _form() -> void:
	var view := get_viewport_rect().size
	var low := view.y < 1000.0
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10 if low else 16)
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 56
	col.offset_right = -56
	col.offset_top = 22 if low else 34
	col.offset_bottom = -22 if low else -34
	_box.add_child(col)
	var w := view.x - 112.0
	# the top: what this is, and the name (over the phone's keyboard)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 24)
	col.add_child(top)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(words)
	var fw := 640.0
	OnlineKit.line(words, "Found your city", 48 if low else 54, UiKit.GOLD, w - fw - 40.0, true)
	OnlineKit.words(words, "One world for everybody. Your neighbours are real Keepers: they see your name, your city and what you write.", 23, OnlineKit.CREAM, w - fw - 40.0)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 4)
	top.add_child(right)
	_name = OnlineKit.field(right, "Your name", 16, fw, 72.0)
	_name.name = "Name"
	_name.text = _wish
	_name.text_changed.connect(func(_t: String):
		_news = ""
		_check())
	_name.text_submitted.connect(func(_t: String): _name.release_focus())
	_note = UiKit.label(right, " ", 22, OnlineKit.SOFT)
	_note.custom_minimum_size = Vector2(fw, 30)
	_note.clip_text = true
	UiKit.fit(_note)
	# the five gods
	var ch := view.y - (22.0 if low else 34.0) * 2.0 - 120.0 - 84.0 - 88.0 - (30.0 if low else 48.0)
	var cw := floorf((w - 4 * 16.0) / 5.0)
	var row := HBoxContainer.new()
	row.name = "Gods"
	row.add_theme_constant_override("separation", 16)
	col.add_child(row)
	_cards = {}
	for dm in UnitDefs.DOMAIN_ORDER:
		_cards[dm] = _card(row, dm, Vector2(cw, ch))
	_pitch = OnlineKit.words(col, " ", 25, OnlineKit.CREAM, w, true)
	_pitch.custom_minimum_size.y = 68.0
	_pitch.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 24)
	col.add_child(foot)
	_found = UiKit.button(foot, "Found my city", _go, 460, 84)
	_found.set_meta("primary", true)
	_found.set_meta("fit_w", 480.0)
	_found.name = "Found"
	UiKit.button(foot, "To the title", _title, 340, 84)
	_choose(_pick, false)
	_check()


func _card(parent: Node, dm: String, sz: Vector2) -> Button:
	var d: Dictionary = UnitDefs.DOMAINS[dm]
	var b := Button.new()
	b.name = "God_" + dm
	b.set_meta("bare", true)
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = sz
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.pressed.connect(_choose.bind(dm, true))
	parent.add_child(b)
	var foot := Gallery.stand(b, d["bodies"][0], dm, sz, (d["col"] as Color).lightened(0.15))
	foot.offset_bottom = -84.0      # over the leaves in the chosen one's corners, with larger text too
	Gallery.centred(foot, d["name"], 34, d["col"], true, sz.x - 44.0)
	Gallery.centred(foot, d["god"], 21, OnlineKit.CREAM, false, sz.x - 52.0)
	var on := Panel.new()
	on.name = "On"
	on.set_anchors_preset(Control.PRESET_FULL_RECT)
	on.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on.add_theme_stylebox_override("panel", UiSkin.panel("panel_grand", 10.0, true))
	b.add_child(on)
	return b


func _choose(dm: String, speak: bool) -> void:
	_pick = dm
	for k in _cards:
		(_cards[k] as Button).modulate = Color.WHITE if k == dm else Color(0.62, 0.62, 0.66)
		(_cards[k].get_node("On") as Control).visible = k == dm
	_pitch.text = Lang.t(Tutorial.PITCH[dm]) + "\n" + Lang.f("\u201C%s\u201D", Tutorial.VOICE[dm])
	if speak:
		SfxBus.voice("god_" + dm)


## The rule the name breaks right now, or what the world said about it.
func _check() -> void:
	_wish = _name.text
	var fault := OnlineWords.name_fault(_wish)
	var n := _wish.strip_edges().length()
	if _news != "":
		_note.text = _news
		_note.add_theme_color_override("font_color", OnlineKit.BAD)
	elif fault != "":
		_note.text = fault
		_note.add_theme_color_override("font_color", OnlineKit.BAD if n >= 3 else OnlineKit.SOFT)
	else:
		_note.text = "3 to 16 letters. The name stays for the season." if n == 0 else "A good name."
		_note.add_theme_color_override("font_color", OnlineKit.SOFT if n == 0 else OnlineKit.GOOD)
	_found.disabled = n < 3 or fault != ""


func _go() -> void:
	_founding = true
	_news = ""
	_name.release_focus()
	_show(WAITING)
	_note.text = "The world looks for free ground."
	SfxBus.play("seed_root")
	Online.found(_wish.strip_edges(), _pick, _founded)


func _founded(ok: bool, _d: Dictionary, code: String) -> void:
	if not is_inside_tree():
		return
	if ok:
		_look()
		return
	_founding = false
	SfxBus.play("error")
	_news = OnlineWords.refusal(code, "join")
	_show(FORM if code in ["bad_name", "name_taken", "bad_request"] else STUCK)
