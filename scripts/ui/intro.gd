extends Control
## A new realm's opening (GDD First session, 0:00-0:45): the fall, a skippable 20-second scene (the Sundering and
## a seed falling into the earth), then choosing a domain: five cards, each with its god, one line and its voice.
## Planting the chosen seed opens the city, where the tutorial goes on (Tutorial.PLANT).

const CITY := "res://scenes/city/City.tscn"
const FALL := [
	"The world of Vael was once a body: the body of the Maker, the first god.",
	"The five gods who served him killed him, then each other. Their power hardened into seeds.",
	"A thousand years later, the seeds are waking. One has chosen you.",
]
const LINE_TIME := 5.6
var _bg: TextureRect
var _line: Label
var _t := 0.0
var _fall := true
var _seed_y := -0.1
var _pick := ""
var _cards := {}
var _plant: Button
var _skip: Button


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(black)
	_bg = TextureRect.new()
	_bg.texture = UiSkin.scene("intro1")
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.pivot_offset = Vector2(960, 540)
	_bg.modulate = Color(0.85, 0.83, 0.85, 0.0)
	add_child(_bg)
	_line = UiKit.label(self, "", 48, Color(1.0, 0.93, 0.8), true)
	_line.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_line.anchor_left = 0.0
	_line.anchor_right = 1.0
	_line.offset_left = 60
	_line.offset_right = -60
	_line.offset_top = -280
	_line.offset_bottom = -150
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_line.add_theme_constant_override("outline_size", 10)
	_skip = UiKit.button(self, "Skip", _to_cards, 200, 70)
	_skip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_skip.anchor_left = 1.0
	_skip.anchor_right = 1.0
	_skip.anchor_top = 1.0
	_skip.anchor_bottom = 1.0
	_skip.offset_left = -240
	_skip.offset_top = -110
	_skip.offset_right = -40
	_skip.offset_bottom = -40
	SfxBus.music("world")
	SfxBus.ambient("")
	if Game.has_meta("skip_fall"):  # a new Age: straight to choosing a god
		Game.remove_meta("skip_fall")
		_to_cards.call_deferred()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:   # Android back skips the opening, like its button
		_to_cards()


func _process(delta: float) -> void:
	_t += delta
	if _fall:
		var total := LINE_TIME * FALL.size() + 1.5
		# one painting per line; each comes up from black and sinks back before the next
		var scene_i := mini(int(_t / LINE_TIME), FALL.size() - 1)
		_bg.texture = UiSkin.scene("intro%d" % (scene_i + 1))
		var st := _t - scene_i * LINE_TIME
		var ends := total if scene_i == FALL.size() - 1 else (scene_i + 1) * LINE_TIME
		_bg.modulate.a = clampf(st / (2.0 if scene_i == 0 else 0.7), 0.0, 1.0) * clampf((ends - _t) / 0.7, 0.0, 1.0)
		_bg.scale = Vector2.ONE * (1.0 + 0.05 * _t / total)
		var i := int(_t / LINE_TIME)
		if i < FALL.size():
			_line.text = FALL[i]
			var k := fmod(_t, LINE_TIME)
			_line.modulate.a = clampf(k / 0.8, 0.0, 1.0) * clampf((LINE_TIME - k) / 0.8, 0.0, 1.0)
		else:
			_line.modulate.a = 0.0
		# the seed falls during the last line, a streak of light into the earth
		var start := LINE_TIME * (FALL.size() - 1)
		_seed_y = clampf((_t - start) / (LINE_TIME * 0.8), 0.0, 1.0) if _t > start else -0.1
		if _t > total:
			_to_cards()
	queue_redraw()


func _draw() -> void:
	if not _fall or _seed_y <= 0.0:
		return
	var w := size.x
	var h := size.y
	var p := Vector2(w * 0.5, lerpf(-40.0, h * 0.58, ease(_seed_y, 2.2)))
	var col: Color = Color(1.0, 0.75, 0.35)
	for k in 14:
		var tail := p - Vector2(0, k * 26.0)
		draw_circle(tail, 16.0 - k, Color(col, 0.35 * (1.0 - k / 14.0)))
	draw_circle(p, 34.0, Color(col, 0.25))
	draw_circle(p, 16.0, Color(1.0, 0.95, 0.8))
	var star := 150.0 + 20.0 * sin(_t * 9.0)
	draw_texture_rect(UiSkin.fx("sparkle"), Rect2(p - Vector2.ONE * star, Vector2.ONE * star * 2.0), false, Color(1.0, 0.9, 0.6))
	if _seed_y >= 1.0:
		var flash := clampf(1.0 - (_t - LINE_TIME * (FALL.size() - 1) - LINE_TIME * 0.8) / 1.2, 0.0, 1.0)
		var rr := 200.0 + 500.0 * (1.0 - flash)
		draw_texture_rect(UiSkin.fx("rays"), Rect2(p - Vector2(rr, rr * 1.7), Vector2(rr, rr) * 2.0), false, Color(1.0, 0.85, 0.5, flash))
		draw_texture_rect(UiSkin.fx("ring_shock"), Rect2(p - Vector2(rr, rr * 0.4), Vector2(rr, rr * 0.4) * 2.0), false, Color(1.0, 0.8, 0.45, 0.8 * flash))


## Choose a domain: five cards. The pick can be changed for free until the seed becomes a Sapling.
func _to_cards() -> void:
	if not _fall:
		return
	_fall = false
	_skip.queue_free()
	_line.queue_free()
	_bg.texture = UiSkin.scene("intro3")
	_bg.modulate = Color(0.4, 0.36, 0.38, 1.0)
	_bg.scale = Vector2.ONE * 1.05
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 60
	col.offset_right = -60
	col.offset_top = 50
	col.offset_bottom = -40
	col.add_theme_constant_override("separation", 22)
	add_child(col)
	var title := UiKit.label(col, "Choose your god", 64, UiKit.GOLD, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub := UiKit.label(col, "You can change your mind for free until your seed becomes a Sapling.", 26,
			Color(0.9, 0.86, 0.78))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(row)
	for dm in UnitDefs.DOMAIN_ORDER:
		_cards[dm] = _card(row, dm)
	var c := CenterContainer.new()
	col.add_child(c)
	_plant = UiKit.button(c, "Plant this seed", _plant_seed, 460, 90)
	_plant.disabled = true
	_plant.set_meta("primary", true)
	_select(Game.domain, false)


func _card(parent: Control, dm: String) -> Button:
	var d: Dictionary = UnitDefs.DOMAINS[dm]
	var b := Button.new()
	b.custom_minimum_size = Vector2(240, 0)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	b.toggle_mode = true
	b.set_meta("bare", true)
	b.pressed.connect(func(): _select(dm, true))
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	parent.add_child(b)
	# the god's own hall behind the card, its frame on top (leaf corners on the one you picked)
	var hall := TextureRect.new()
	hall.texture = UiSkin.scene("card_" + dm)
	hall.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hall.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	hall.set_anchors_preset(Control.PRESET_FULL_RECT)
	hall.offset_left = 6   # inside the frame's outer edge
	hall.offset_top = 6
	hall.offset_right = -6
	hall.offset_bottom = -6
	hall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(hall)
	# the god from head to foot, the words over a dark fall at his feet
	var fig := TextureRect.new()
	fig.texture = Gallery.figure(d["bodies"][0])
	fig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fig.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	fig.anchor_right = 1.0
	fig.anchor_bottom = 0.74
	fig.offset_left = 14
	fig.offset_right = -14
	fig.offset_top = 26
	fig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(fig)
	var fall := TextureRect.new()
	fall.texture = UiSkin.tex("shade_top")
	fall.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fall.flip_v = true
	fall.anchor_right = 1.0
	fall.anchor_bottom = 1.0
	fall.anchor_top = 0.34
	fall.offset_left = 8
	fall.offset_right = -8
	fall.offset_bottom = -8
	fall.self_modulate = Color(1, 1, 1, 1.2)
	fall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(fall)
	var frame := Panel.new()
	frame.name = "Frame"
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(frame)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 30
	v.offset_right = -30
	v.offset_top = 34
	v.offset_bottom = -30
	v.add_theme_constant_override("separation", 10)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	v.alignment = BoxContainer.ALIGNMENT_END
	var name_l := UiKit.label(v, d["name"], 40, d["col"], true)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var god_l := UiKit.label(v, d["god"], 22, Color(1.0, 0.93, 0.8))
	god_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	god_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var small := 21 if Lang.code == "en" or not GameSettings.big_text else 18   # longer words, the same card
	var pitch := UiKit.label(v, Tutorial.PITCH[dm], small, Color(0.82, 0.8, 0.75))
	pitch.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pitch.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var q := UiKit.label(v, Lang.f("“%s”", Tutorial.VOICE[dm]), small, Color(1.0, 0.85, 0.55))
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for l in [name_l, god_l, pitch, q]:
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_constant_override("outline_size", 8)
		l.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.02, 0.85))
	return b


func _select(dm: String, speak: bool) -> void:
	_pick = dm
	for k in _cards:
		(_cards[k] as Button).button_pressed = k == dm
		(_cards[k] as Button).modulate = Color.WHITE if k == dm else Color(0.74, 0.74, 0.76)
		(_cards[k].get_node("Frame") as Panel).add_theme_stylebox_override("panel",
				UiSkin.panel("panel_grand" if k == dm else "panel", 10.0, true))
	_plant.disabled = false
	_plant.text = Lang.f("Plant the %s seed", UnitDefs.DOMAINS[dm]["name"])
	if speak:
		SfxBus.voice("god_" + dm)
	SfxBus.play("click")


func _plant_seed() -> void:
	SfxBus.voice("")
	Game.set_domain(_pick)
	if _pick != "ember":   # the starting Ember Sapling belongs to Ember's army only
		Game.army["Militia"] += int(Game.army["EmberSapling"])
		Game.army["EmberSapling"] = 0
	if Game.tut >= 0:   # a new realm: the domain's first champion (a new Age keeps the champions you have)
		Game.champion = Tutorial.first_champion(_pick)
		Game.champs = {Game.champion: Champions.new_entry()}
	Game.save_game()
	Veil.sign = Game.domain
	Veil.go(get_tree(), CITY if Game.tut >= 0 else "res://scenes/world/WorldMap.tscn")
