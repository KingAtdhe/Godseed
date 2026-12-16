extends Node
## Autoload "Sfx": music and sound effects. Sounds live in res://audio/sfx/<name>.ogg (or .mp3/.wav) and music in
## res://audio/music/<name>.ogg; a name with no file is simply silent, so code can call sounds before they exist.
##   Sfx.play("click")                     a UI / 2D sound
##   Sfx.play_at("sword", position)        a 3D sound in the battle (heard from the camera)
##   Sfx.music("battle")                   cross-fades to a looping music track ("" = silence)
## A sound played many times at once (a whole line attacking) is limited to MAX_SAME voices.

const SFX_DIR := "res://audio/sfx/"
const MUSIC_DIR := "res://audio/music/"
const VOICE_DIR := "res://audio/voice/"
const MAX_SAME := 3
const POOL := 16

var music_volume_db := -8.0
var sfx_volume_db := -2.0
var muted := false

var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _pool3d: Array[AudioStreamPlayer3D] = []
var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _music_name := ""
var _recent := {}   # name -> [ms of the last plays]
var _voice: AudioStreamPlayer
var _duck := 0.0    # music is lowered while the god speaks


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_music_a = AudioStreamPlayer.new()
	_music_b = AudioStreamPlayer.new()
	add_child(_music_a)
	add_child(_music_b)
	_voice = AudioStreamPlayer.new()
	add_child(_voice)
	_voice.finished.connect(func():
		_set_duck(0.0)
		_hide_subtitle())


## A god line (res://audio/voice/<name>.ogg): one at a time (a new line cuts the old one), music ducked 8 dB.
func voice(n: String) -> void:
	if muted:
		return
	var s := _stream(VOICE_DIR, n)
	if s == null:
		return
	_voice.stream = s
	_voice.volume_db = sfx_volume_db + 2.0
	_voice.play()
	_set_duck(-8.0)
	_subtitle(n)


var _sub: Label
var _sub_tween: Tween


## The line as text near the top of the screen (buttons sit at the bottom), while the god speaks. The stage lines have their own card.
func _subtitle(n: String) -> void:
	_hide_subtitle()
	var dm := n.get_slice("_", 0)
	var key := n.trim_prefix(dm + "_")
	if not GameSettings.subtitles or key.begins_with("stage") or not Lore.GOD_VOICE.has(dm) \
			or not Lore.GOD_VOICE[dm].has(key):
		return
	if _sub == null:
		var layer := CanvasLayer.new()
		layer.layer = 90
		add_child(layer)
		_sub = Label.new()
		_sub.set_anchors_preset(Control.PRESET_TOP_WIDE)
		_sub.offset_left = 320
		_sub.offset_right = -320
		_sub.offset_top = 118
		_sub.offset_bottom = 170
		_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_sub.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_sub.add_theme_font_size_override("font_size", 32)
		_sub.add_theme_color_override("font_color", Color(1.0, 0.93, 0.78))
		_sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
		_sub.add_theme_constant_override("outline_size", 12)
		layer.add_child(_sub)
	_sub.text = "%s: %s" % [String(UnitDefs.DOMAINS[dm]["god"]).get_slice(",", 0), Lore.subtitle(Lore.GOD_VOICE[dm][key])]
	_sub.modulate.a = 1.0
	_sub.visible = true


func _hide_subtitle() -> void:
	if _sub_tween != null:
		_sub_tween.kill()
	if _sub == null or not _sub.visible:
		return
	_sub_tween = create_tween()
	_sub_tween.tween_interval(0.6)
	_sub_tween.tween_property(_sub, "modulate:a", 0.0, 0.4)
	_sub_tween.tween_callback(func(): _sub.visible = false)


func _set_duck(db: float) -> void:
	var d := db - _duck
	_duck = db
	for p in [_music_a, _music_b]:
		if p.playing:
			p.volume_db += d


func _stream(dir: String, n: String) -> AudioStream:
	var key := dir + n
	if _streams.has(key):
		return _streams[key]
	var s: AudioStream = null
	for ext in [".ogg", ".mp3", ".wav"]:
		if ResourceLoader.exists(dir + n + ext):
			s = load(dir + n + ext)
			break
	_streams[key] = s
	return s


func _allowed(n: String) -> bool:
	var now := Time.get_ticks_msec()
	var arr: Array = _recent.get(n, [])
	arr = arr.filter(func(t): return now - t < 120)
	if arr.size() >= MAX_SAME:
		_recent[n] = arr
		return false
	arr.append(now)
	_recent[n] = arr
	return true


func play(n: String, vol_db: float = 0.0, pitch: float = 1.0) -> void:
	if muted:
		return
	var s := _stream(SFX_DIR, n)
	if s == null or not _allowed(n):
		return
	for p in _pool:
		if not p.playing:
			p.stream = s
			p.volume_db = sfx_volume_db + vol_db
			p.pitch_scale = pitch
			p.play()
			return


## A sound at a point in the 3D scene. Battles have their camera far up, so distance attenuation is gentle.
func play_at(n: String, pos: Vector3, vol_db: float = 0.0) -> void:
	if muted:
		return
	var s := _stream(SFX_DIR, n)
	if s == null or not _allowed(n):
		return
	var tree := get_tree()
	if tree == null or tree.current_scene == null or not (tree.current_scene is Node3D):
		play(n, vol_db)
		return
	var p: AudioStreamPlayer3D = null
	for q in _pool3d:
		if is_instance_valid(q) and not q.playing and q.is_inside_tree() and q.get_parent() == tree.current_scene:
			p = q
			break
	if p == null:
		_pool3d = _pool3d.filter(func(q): return is_instance_valid(q))
		if _pool3d.size() >= POOL:
			return
		p = AudioStreamPlayer3D.new()
		p.unit_size = 25.0
		p.max_distance = 140.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		tree.current_scene.add_child(p)
		_pool3d.append(p)
	p.stream = s
	p.volume_db = sfx_volume_db + vol_db
	p.pitch_scale = randf_range(0.94, 1.06)
	p.global_position = pos
	p.play()


func music(n: String, fade: float = 1.5) -> void:
	if n == _music_name:
		return
	_music_name = n
	var s: AudioStream = _stream(MUSIC_DIR, n) if n != "" else null
	if s == null and n.begins_with("theme_"):   # a domain without its own theme plays the shared one
		s = _stream(MUSIC_DIR, "world")
	var old := _music_a if _music_a.playing else null
	var nxt := _music_b if old == _music_a else _music_a
	if old != null:
		var tw := create_tween()
		tw.tween_property(old, "volume_db", -60.0, fade)
		tw.tween_callback(old.stop)
	if s == null or muted:
		return
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	elif s is AudioStreamMP3:
		(s as AudioStreamMP3).loop = true
	nxt.stream = s
	nxt.volume_db = -60.0
	nxt.play()
	create_tween().tween_property(nxt, "volume_db", music_volume_db, fade)


## Called by GameSettings: base volumes for music and sounds (dB).
func set_volumes(music_db: float, sfx_db: float) -> void:
	music_volume_db = music_db
	sfx_volume_db = sfx_db
	for p in [_music_a, _music_b]:
		if p != null and p.playing and p.volume_db > -59.0:
			p.volume_db = music_db


func set_muted(on: bool) -> void:
	muted = on
	_music_a.stream_paused = on
	_music_b.stream_paused = on
