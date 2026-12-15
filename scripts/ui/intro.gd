extends Control
## A new realm's opening (GDD First session, 0:00-0:45): the fall, a skippable 20-second scene (the Sundering and
## a seed falling into the earth), then choosing a domain: five cards, each with its god, one line and its voice.
## Planting the chosen seed opens the city, where the tutorial goes on (Tutorial.PLANT).

const CITY := "res://scenes/city/City.tscn"
const FALL := [
	"The world of Vael was once the body of the Maker, the first god.",
	"Five younger gods killed him for his power, then each other. Their power hardened into seeds.",
	"A thousand years later, the seeds are waking. One has chosen you.",
]
const LINE_TIME := 5.6
var _bg: TextureRect
var _line: Label
var _t := 0.0
var _fall := true
var _seed_y := -0.1
var _voice: AudioStreamPlayer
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
	_bg.texture = load("res://art/ui/title_bg.jpg")
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.pivot_offset = Vector2(960, 540)
	_bg.modulate = Color(0.35, 0.3, 0.32, 0.0)
	add_child(_bg)
	_line = UiKit.label(self, "", 48, Color(1.0, 0.93, 0.8), true)
	_line.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_line.anchor_left = 0.0
	_line.anchor_right = 1.0
	_line.offset_left = 60
	_line.offset_right = -60
	_line.offset_top = -260
	_line.offset_bottom = -150
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_line.add_theme_constant_override("outline_size", 10)
	_skip = UiKit.button(self, "Skip", _to_cards, 200, 70)
	_skip.anchor_left = 1.0
	_skip.anchor_right = 1.0
	_skip.anchor_top = 1.0
	_skip.anchor_bottom = 1.0
	_skip.offset_left = -240
	_skip.offset_top = -110
	_skip.offset_right = -40
	_skip.offset_bottom = -40
	_voice = AudioStreamPlayer.new()
	add_child(_voice)
	SfxBus.music("world")
	if Game.has_meta("skip_fall"):  # a new Age: straight to choosing a god
		Game.remove_meta("skip_fall")
		_to_cards.call_deferred()


func _process(delta: float) -> void:
	_t += delta
	if _fall:
		var total := LINE_TIME * FALL.size() + 1.5
		_bg.modulate.a = clampf(_t / 2.0, 0.0, 1.0) * clampf((total - _t) / 1.2, 0.0, 1.0)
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
	if _seed_y >= 1.0:
		var flash := clampf(1.0 - (_t - LINE_TIME * (FALL.size() - 1) - LINE_TIME * 0.8) / 1.2, 0.0, 1.0)
		draw_circle(p, 120.0 + 300.0 * (1.0 - flash), Color(1.0, 0.85, 0.5, 0.5 * flash))


## Choose a domain: five cards. The pick can be changed for free until the seed becomes a Sapling.
func _to_cards() -> void:
	if not _fall:
		return
	_fall = false
	_skip.queue_free()
	_line.queue_free()
	_bg.modulate = Color(0.45, 0.4, 0.42, 1.0)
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
	_select(Game.domain, false)


func _card(parent: Control, dm: String) -> Button:
	var d: Dictionary = UnitDefs.DOMAINS[dm]
	var b := Button.new()
	b.custom_minimum_size = Vector2(330, 0)
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	b.toggle_mode = true
	b.pressed.connect(func(): _select(dm, true))
	parent.add_child(b)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 16
	v.offset_right = -16
	v.offset_top = 18
	v.offset_bottom = -18
	v.add_theme_constant_override("separation", 10)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var pic := TextureRect.new()
	pic.texture = Icons.portrait(d["bodies"][0])
	pic.custom_minimum_size = Vector2(0, 300)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(pic)
	var name_l := UiKit.label(v, d["name"], 40, d["col"], true)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var god_l := UiKit.label(v, d["god"], 22, Color(1.0, 0.93, 0.8))
	god_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	god_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var pitch := UiKit.label(v, Tutorial.PITCH[dm], 21, Color(0.82, 0.8, 0.75))
	pitch.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pitch.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var q := UiKit.label(v, "“%s”" % Tutorial.VOICE[dm], 21, Color(1.0, 0.85, 0.55))
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for l in [name_l, god_l, pitch, q]:
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func _select(dm: String, speak: bool) -> void:
	_pick = dm
	for k in _cards:
		(_cards[k] as Button).button_pressed = k == dm
		(_cards[k] as Button).modulate = Color.WHITE if k == dm else Color(0.7, 0.7, 0.7)
	_plant.disabled = false
	_plant.text = "Plant the %s seed" % UnitDefs.DOMAINS[dm]["name"]
	var path := Tutorial.voice_path(dm)
	if speak and ResourceLoader.exists(path):
		_voice.stream = load(path)
		_voice.play()
	SfxBus.play("click")


func _plant_seed() -> void:
	Game.set_domain(_pick)
	if Game.tut >= 0:   # a new realm: the domain's first champion (a new Age keeps the champions you have)
		Game.champion = Tutorial.first_champion(_pick)
		Game.champs = {Game.champion: Champions.new_entry()}
	Game.save_game()
	get_tree().change_scene_to_file(CITY if Game.tut >= 0 else "res://scenes/world/WorldMap.tscn")
