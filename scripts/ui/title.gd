extends Control
## Title screen (main scene): the painted altar of the Godseed and the logo; Continue (the saved realm, with time away played
## on load), New realm (asks first when a save exists), Settings, Quit.

const WORLD := "res://scenes/world/WorldMap.tscn"
const INTRO := "res://scenes/ui/Intro.tscn"
var _menu: VBoxContainer
var _loading: Label
var _bg: TextureRect
var _pack: Label   # the extra pack's progress line (Packs), tap to retry when offline
var _t := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg = TextureRect.new()
	_bg.texture = UiSkin.scene("title")
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.pivot_offset = Vector2(960, 540)
	add_child(_bg)
	# darken towards the bottom and the left, where the menu is
	var shade := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.03, 0.02, 0.015, 0.0))
	g.set_color(1, Color(0.03, 0.02, 0.015, 0.55))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0.42, 0.0)
	gt.fill_to = Vector2(0.0, 0.0)
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)

	var col := VBoxContainer.new()
	col.anchor_top = 0.0
	col.anchor_bottom = 1.0
	col.offset_left = 120
	col.offset_top = 50
	col.offset_bottom = -60
	col.add_theme_constant_override("separation", 14)
	add_child(col)
	var logo := TextureRect.new()
	logo.texture = UiSkin.tex("logo")
	logo.custom_minimum_size = Vector2(920, 212)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(logo)
	var sub := UiKit.label(col, "Plant a god. Take the Godwell.", 38, Color(1.0, 0.93, 0.8))
	sub.add_theme_font_override("font", UiKit.display_font(500))
	sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	sub.add_theme_constant_override("outline_size", 8)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(gap)

	_menu = VBoxContainer.new()
	_menu.add_theme_constant_override("separation", 16)
	_menu.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(_menu)
	if Game.has_save() and Game.save_summary() != "":
		UiKit.button(_menu, "Continue", _continue).set_meta("primary", true)
		var info := UiKit.label(_menu, Game.save_summary(), 24, Color(0.85, 0.82, 0.76))
		info.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		info.add_theme_constant_override("outline_size", 6)
	var nr := UiKit.button(_menu, "New realm", _ask_new)
	if _menu.get_child_count() == 1:   # nothing to go on with: this is the way in
		nr.set_meta("primary", true)
	_online_button()
	UiKit.button(_menu, "Settings", func(): UiKit.settings_modal(self))
	if OS.get_name() != "iOS":
		UiKit.button(_menu, "Quit", func(): get_tree().quit())

	_loading = UiKit.label(self, "", 34, UiKit.GOLD, true)
	_loading.anchor_left = 1.0
	_loading.anchor_right = 1.0
	_loading.anchor_top = 1.0
	_loading.anchor_bottom = 1.0
	_loading.offset_left = -520
	_loading.offset_top = -90
	_loading.offset_right = -60
	_loading.offset_bottom = -40
	_loading.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var ver := UiKit.label(self, Lang.f("Test build %s" if OS.is_debug_build() else "Version %s", str(ProjectSettings.get_setting("application/config/version", "0.1"))), 18, Color(0.95, 0.92, 0.85, 0.72))   # out of the picture's way
	ver.anchor_left = 1.0
	ver.anchor_right = 1.0
	ver.anchor_top = 1.0
	ver.anchor_bottom = 1.0
	ver.offset_left = -420
	ver.offset_right = -24
	ver.offset_top = -38
	ver.offset_bottom = -12
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pack = UiKit.label(self, "", 22, Color(0.95, 0.88, 0.7))
	_pack.anchor_left = 1.0
	_pack.anchor_right = 1.0
	_pack.offset_left = -760
	_pack.offset_right = -30
	_pack.offset_top = 20
	_pack.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pack.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_pack.add_theme_constant_override("outline_size", 6)
	_pack.mouse_filter = Control.MOUSE_FILTER_STOP
	_pack.gui_input.connect(func(e: InputEvent):
		if (e is InputEventMouseButton or e is InputEventScreenTouch) and e.is_pressed():
			Packs.retry())
	Packs.start(get_tree())
	SfxBus.voice("")   # a line begun on the map does not go on over the title
	SfxBus.music("world")
	SfxBus.ambient("coast")


## The way into the online world. Until a world has an address (project setting godseed/online/url) players see nothing of it; a test
## build shows the closed door and lets a tester name one.
func _online_button() -> void:
	if not Online.available() and not OS.is_debug_build():
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_menu.add_child(row)
	var b := UiKit.button(row, "Online world" if Online.available() else "Online world: not open yet", func(): Veil.go(get_tree(), "res://scenes/ui/OnlineGate.tscn"))
	b.disabled = not Online.available()
	b.set_meta("fit_w", 420.0)
	if OS.is_debug_build():
		var t := UiKit.small_button(row, "Address", _ask_address, Vector2(130, 84), 20)
		t.name = "Address"


func _ask_address() -> void:
	var box := UiKit.modal(self, "Test world", 940)
	OnlineKit.words(box, "Only in test builds: the address of the world server, for example ws://192.168.1.20:7400. Empty: none.", 25, OnlineKit.CREAM, 840, true)
	var e := OnlineKit.field(box, "ws://host:7400", 200, 840)
	e.text = OnlineAccount.url()
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
	UiKit.button(row, "Save", func():
		OnlineAccount.set_debug_url(e.text)
		UiKit.close_modal(box)
		get_tree().reload_current_scene(), 300, 76).set_meta("primary", true)
	UiKit.button(row, "Close", func(): UiKit.close_modal(box), 300, 76)


func _process(delta: float) -> void:
	_t += delta
	_bg.scale = Vector2.ONE * (1.03 + 0.02 * sin(_t * 0.12))   # a slow breath of the background
	var line := Packs.status_line()
	if _pack.text != line:
		_pack.text = line


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and not UiKit.back_closes_card(get_tree()):   # Settings, "a new realm?" first
		get_tree().quit()


func _continue() -> void:
	_go(func(): return Game.load_game(), Lang.t("Waking your realm…"))


func _ask_new() -> void:
	if not Game.has_save():
		_go(func(): Game.new_game(); return true, Lang.t("Planting the Godseed…"), INTRO)
		return
	var box := UiKit.modal(self, "Start a new realm?", 900)
	var t := UiKit.label(box, Lang.f("Your current realm (%s) will be lost.", Game.save_summary()), 28)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
	UiKit.button(row, "New realm", func():
		UiKit.close_modal(box)
		_go(func(): Game.new_game(); return true, Lang.t("Planting the Godseed…"), INTRO), 300, 76)
	UiKit.button(row, "Keep mine", func(): UiKit.close_modal(box), 300, 76)


## Shows the loading line for a frame (so it is drawn), then runs `start` and opens the world map.
func _go(start: Callable, text: String, to: String = WORLD) -> void:
	_menu.visible = false
	_loading.text = text
	await get_tree().process_frame
	await get_tree().process_frame
	if not start.call():
		_menu.visible = true
		_loading.text = "That save could not be read."
		return
	# a realm still in its tutorial goes back to where the tutorial is
	if to == WORLD and Game.tut >= 0 and Tutorial.WHERE.get(Game.tut, "world") == "city":
		to = "res://scenes/city/City.tscn"
	if to == WORLD or Game.tut >= 0:
		Veil.sign = Game.domain
	Veil.go(get_tree(), to, true, text)
