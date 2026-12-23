extends Node
## Autoload "Sfx": music, ambience, sound effects and god voices. Files: res://audio/{music,ambient,sfx,voice}/<name>.ogg
## (.mp3 and .wav work too); a name with no file is simply silent, so code can call sounds before they exist.
##   Sfx.play("click")                     a UI / 2D sound
##   Sfx.play_at("swing", position)        a 3D sound in the battle (heard from the camera)
##   Sfx.music("battle")                   cross-fades to a looping music track ("" = silence)
##   Sfx.ambient("forest")                 cross-fades to a looping bed of the place ("" = silence)
##   Sfx.crowd(0.7)                        the roar of a battle under its single blows, 0..1
##   Sfx.voice("ember_win")                a god line, one at a time; everything else steps back ("" = stop)
##   Sfx.chapter("ember_chapter2", 2.0)    the line that opens a chapter: waits for a quiet moment
## Every sound is brought to its level by SoundLevels.GAIN (measured, see tools/audio/levels.py). Buses: Music, Ambient,
## Battle, Ui, Voice, all into Master, where a limiter stops a pile of sounds from clipping. The settings sliders move
## the buses, so whatever plays on them follows at once.

const SFX_DIR := "res://audio/sfx/"
const MUSIC_DIR := "res://audio/music/"
const AMBIENT_DIR := "res://audio/ambient/"
const VOICE_DIR := "res://audio/voice/"

const POOL := 8          # 2D voices
const POOL_3D := 16      # 3D voices
const FILL_MAX := 11     # of them for the common blows: the rest stays free for skills, deaths and powers

## How often one sound may sound: [copies at once, ms between two starts]. A family (see FAMILY) counts as one sound.
const LIMIT_2D := [2, 60]
const LIMIT_3D := [2, 80]
const LIMITS := {
	"swings": [3, 70], "impacts": [3, 60], "shots": [3, 60], "hollow_attack": [2, 250], "hit_structure": [2, 120],
	"deaths": [2, 140], "hooves": [1, 2500], "roar": [1, 4000], "ram": [1, 300], "catapult": [2, 200], "boulder": [2, 150],
	"steps": [3, 110], "heavy_steps": [3, 200],
}
const FAMILY := {
	"swing": "swings", "swing_spear": "swings", "hit": "impacts", "hit_shield": "impacts", "hit_light": "impacts",
	"arrow_hit": "impacts", "bow": "shots", "crossbow": "shots", "sling": "shots", "spell": "shots",
	"death": "deaths", "hollow_death": "deaths",
	"step_soft": "steps", "step_hard": "steps", "step_armour": "steps", "step_heavy": "heavy_steps",
}
const FILL := ["swings", "impacts", "shots", "hit_structure", "hollow_attack"]   # common blows: first to go when it is busy
const VARIANTS := {"swing": ["swing", "swing_spear"], "hit": ["hit", "hit_shield"],   # one of these at random
	"step_soft": ["step_soft_a", "step_soft_b", "step_soft_c", "step_soft_d"],
	"step_hard": ["step_hard_a", "step_hard_b", "step_hard_c", "step_hard_d"],
	"step_armour": ["step_armour_a", "step_armour_b", "step_armour_c", "step_armour_d"],
	"step_heavy": ["step_heavy_a", "step_heavy_b", "step_heavy_c"]}
## Footsteps (Footsteps) lie under everything: none starts while more than LOW_MAX voices are busy, each blow that sounds
## makes them STEP_UNDER dB quieter (at most 6), and any other sound takes a step's place when no voice is free.
const LOW := ["steps", "heavy_steps"]
const LOW_MAX := 8
const STEP_UNDER := 1.0
const COPY_DB := -2.5    # each copy already sounding makes the next one this much quieter

## Where in a file its moment is (s, measured: the loudest attack of the whoosh, the twang, the throw). Unit starts the
## sound of an attack this long before the blow lands or the missile leaves, so ear and eye meet. A file whose moment
## comes later than the motion has time for starts further in (the catapult's arm is up 0.22 s after it begins).
const MOMENT := {
	"swing": 0.18, "ram": 0.32, "hollow_attack": 0.35, "bow": 0.12, "crossbow": 0.02, "sling": 0.4, "spell": 0.6,
	"catapult": 1.0,
}

## How far each bus steps back while a god speaks (dB).
const DUCK := {"Music": -8.0, "Ambient": -8.0, "Battle": -6.0}
const BUSES := ["Music", "Ambient", "Battle", "Ui", "Voice"]

var music_volume_db := -8.0
var sfx_volume_db := -2.0
var muted := false
var refused := 0         # sounds held back by the limits (for probes)
var refused_low := 0     # footsteps among them
var starts: Array = []   # the latest effects started, [ms, name] (for probes)

var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _pool3d: Array[AudioStreamPlayer3D] = []
var _last_start := {}    # family -> ms of its last start
var _music := {}         # a looping layer: players a and b, the current one, its name, the fades
var _ambient := {}
var _war := {}           # the war drums under the map bed (a second Ambient layer)
var _crowd: AudioStreamPlayer
var _crowd_tw: Tween
var _voice: AudioStreamPlayer
var _duck := 0.0         # 0 = full level, 1 = stepped back for the god's voice
var _duck_tw: Tween


var _away := false   # the app is in the background: no new effects until it is back


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(Packs.GROUP)   # themes and god lines that came with the extra pack
	for b in BUSES:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, &"Master")
	if AudioServer.get_bus_effect_count(0) == 0:
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -1.0
		AudioServer.add_bus_effect(0, lim)
	for i in POOL:
		_pool.append(_player("Ui"))
	for i in POOL_3D:
		var p := AudioStreamPlayer3D.new()
		p.bus = &"Battle"
		p.unit_size = 25.0             # full level at 25 m: the camera stands 8 to 45 m away, so zooming in brings the fight closer
		p.max_distance = 110.0
		p.max_db = 2.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.attenuation_filter_cutoff_hz = 20500.0   # no muffling with distance: cheaper, and phone speakers need the highs
		add_child(p)
		_pool3d.append(p)
	_music = _layer("Music")
	_ambient = _layer("Ambient")
	_war = _layer("Ambient")
	_crowd = _player("Ambient")
	_voice = _player("Voice")
	_voice.finished.connect(func():
		_ch = ""
		_set_duck(0.0)
		_hide_subtitle())
	_apply_volumes()
	var g := get_node_or_null("/root/Game")
	if g != null and g.has_signal("saga_cue"):
		g.saga_cue.connect(cue)


func _player(bus: StringName) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


func _layer(bus: StringName) -> Dictionary:
	return {"a": _player(bus), "b": _player(bus), "cur": null, "name": "", "in": null, "out": null}


# ------------------------------------------------------------------------------------------------------ god voices

## A god line (res://audio/voice/<name>.ogg): one at a time (a new line cuts the old one), the rest ducked. "" stops it.
## `stage_text`: a stage line where no card shows its words (the city) has a subtitle like the others.
func voice(n: String, stage_text: bool = false) -> void:
	if n == "":
		_ch = ""
		_ch_next = {}
		_voice.stop()
		_set_duck(0.0)
		_hide_subtitle()
		return
	if muted:
		return
	var key := n.get_slice("_", 1)
	if _ch != "" and (key.begins_with("idle") or key in ["greet", "built", "march"]):   # small talk does not cut a chapter's line
		return
	var s := _stream(VOICE_DIR, n)
	if s == null:
		return
	_voice.stream = s
	_voice.volume_db = SoundLevels.gain("voice", n)
	_voice.play()
	_ch = n if key.begins_with("chapter") else ""
	_ch_card = _ch != "" and _mission_card()
	_set_duck(1.0)
	_subtitle(n, stage_text)


# --- the line that opens a chapter of the Missions

const MISSION_CARD := &"mission_card"   # the group of the mission card's backdrop (MissionCard.open)
const CHAPTER_PATIENCE := 20.0          # s: a line that finds no quiet moment by then is left for the card's next opening
var _ch := ""            # the chapter line that sounds now
var _ch_card := false    # the mission card was open when we last looked
var _ch_next := {}       # the one that waits: {n, wait, left, begun}


## Speaks a chapter's line `delay` s from now, after whatever line sounds then (never over it). `begun` is called when it
## starts. Closing the card lets it go on (with its subtitle); it lives in the city and on the map only.
func chapter(n: String, delay: float, begun: Callable = Callable()) -> void:
	if _ch == n or _ch_next.get("n", "") == n:
		return
	if _stream(VOICE_DIR, n) == null:
		_ch_next = {}   # the line of the chapter before it, still waiting, would sound over this one's words
		return
	_ch_next = {"n": n, "wait": delay, "left": delay + CHAPTER_PATIENCE, "begun": begun}


func _mission_card() -> bool:
	return get_tree().get_nodes_in_group(MISSION_CARD).any(func(c): return not c.is_queued_for_deletion() and c.is_visible_in_tree())


func _chapter_tick(delta: float) -> void:
	var scene := get_tree().current_scene
	if scene == null or _away:   # (between two scenes)
		return
	if not scene.has_method("mission_go"):   # a battle, the title, the intro
		_ch_next = {}
		if _ch != "":
			voice("")
		return
	if _ch != "":
		var card := _mission_card()
		if card != _ch_card:
			_ch_card = card
			if card:
				_hide_subtitle()
				if _sub != null:
					_sub.visible = false   # at once: the same words stand on the card
			elif _voice.stream.get_length() - _voice.get_playback_position() > 1.0:
				_subtitle(_ch)
	if _ch_next.is_empty():
		return
	_ch_next["wait"] -= delta
	_ch_next["left"] -= delta
	if _ch_next["left"] < 0.0:
		_ch_next = {}
	elif _ch_next["wait"] <= 0.0:
		if _voice.playing:
			_ch_next["wait"] = 0.4   # a breath between two lines
			return
		var c := _ch_next
		_ch_next = {}
		if (c["begun"] as Callable).is_valid():
			c["begun"].call()
		voice(c["n"])


var _sub: Label
var _sub_tween: Tween


## The line as text near the top of the screen (buttons sit at the bottom), while the god speaks. The stage lines have their own card.
func _subtitle(n: String, stage_text: bool = false) -> void:
	_hide_subtitle()
	var dm := n.get_slice("_", 0)
	var key := n.trim_prefix(dm + "_")
	if not GameSettings.subtitles or not Lore.GOD_VOICE.has(dm):
		return
	var words := ""
	if key.begins_with("chapter") and _mission_card():
		return   # the card shows them
	if key.begins_with("stage"):
		words = Lore.STAGE_LINES[dm][int(key)] if stage_text else ""   # "stage3" -> 3
	elif Lore.GOD_VOICE[dm].has(key):
		words = Lore.subtitle(Lore.GOD_VOICE[dm][key])
	if words == "":
		return
	if _sub == null:
		var layer := CanvasLayer.new()
		layer.layer = 90
		add_child(layer)
		_sub = Label.new()
		# a plaque right under the top bar: above the cards and the toasts (_place_sub)
		_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_sub.add_theme_color_override("font_color", Color(1.0, 0.93, 0.78))
		_sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
		_sub.add_theme_constant_override("outline_size", 12)
		layer.add_child(_sub)
	if _sub_tween != null:   # the words before were still fading: that took the new ones away after a second
		_sub_tween.kill()
	_sub.text = Lang.f("%s: %s", [String(UnitDefs.DOMAINS[dm]["god"]).get_slice(",", 0), words])
	_sub.modulate.a = 1.0
	_sub.visible = true
	_sub_at = ""
	_place_sub()


var _sub_at := ""   # where the subtitle was put last, and the box it got
var _sub_box := Rect2()


func _process(delta: float) -> void:
	if _ch != "" or not _ch_next.is_empty():
		_chapter_tick(delta)
	if not _waiting.is_empty():
		_next_chime()
	if _sub != null and _sub.visible:
		_place_sub()


## The subtitle's place: centred under the top bar, between the side columns; while a panel or card reaches up there
## (it lay on the title and the X), in the right half of the top bar, in one or two lines of smaller letters. The scene
## says where that is: `subtitle_bar() -> Rect2` (no size: nothing in the way).
func _place_sub() -> void:
	var scene := get_tree().current_scene
	var bar: Rect2 = scene.subtitle_bar() if scene != null and scene.has_method("subtitle_bar") else Rect2()
	var view := _sub.get_viewport_rect().size
	var at := "%s %s %s" % [bar, view, _sub.text]
	if at == _sub_at:
		if _sub.size != _sub_box.size:   # (its wrap at the width before asked for more lines for a frame)
			_sub.size = _sub_box.size
			_sub.position = _sub_box.position
		return
	_sub_at = at
	var font := _sub.get_theme_font("font")
	var fs := 25
	var room := minf(1150.0, maxf(560.0, view.x - 680.0))
	UiSkin.backed(_sub, 44.0, 10.0)
	if bar.has_area():
		fs = 22
		room = bar.size.x
		UiSkin.backed(_sub, 30.0, 4.0)
	var pad := _sub.get_theme_stylebox("normal").get_minimum_size()
	while bar.has_area() and fs > 15 and font.get_multiline_string_size(_sub.text, HORIZONTAL_ALIGNMENT_CENTER, room - pad.x, fs).y > bar.size.y - pad.y:
		fs -= 1
	if not bar.has_area() and font.get_string_size(_sub.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 12.0 + pad.x <= room:   # one line where letters a little smaller do it
		while font.get_string_size(_sub.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 12.0 + pad.x > room:
			fs -= 1
	_sub.add_theme_font_size_override("font_size", fs)
	var w := minf(font.get_string_size(_sub.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 12.0 + pad.x, room)
	var h := font.get_multiline_string_size(_sub.text, HORIZONTAL_ALIGNMENT_CENTER, w - pad.x, fs).y + pad.y
	_sub.custom_minimum_size = Vector2(w, h)
	var to := Vector2((view.x - w) * 0.5, 62.0) if not bar.has_area() else bar.position + (bar.size - Vector2(w, h)) * 0.5
	_sub_box = Rect2(to, Vector2(w, h))
	_sub.size = _sub_box.size
	_sub.position = to


func _hide_subtitle() -> void:
	if _sub_tween != null:
		_sub_tween.kill()
	if _sub == null or not _sub.visible:
		return
	_sub_tween = create_tween()
	_sub_tween.tween_interval(0.6)
	_sub_tween.tween_property(_sub, "modulate:a", 0.0, 0.4)
	_sub_tween.tween_callback(func(): _sub.visible = false)


func _set_duck(to: float) -> void:
	if _duck_tw != null:
		_duck_tw.kill()
	if is_equal_approx(_duck, to):
		return
	_duck_tw = create_tween()
	_duck_tw.tween_method(func(v: float):
		_duck = v
		_apply_volumes(), _duck, to, 0.15 if to > _duck else 0.7)


# ------------------------------------------------------------------------------------------------------ files

## The extra pack came (Packs): files that were missing may be there now.
func _on_pack_loaded() -> void:
	_streams.clear()


func _stream(dir: String, n: String) -> AudioStream:
	var key := dir + n
	if _streams.has(key):
		return _streams[key]
	var s: AudioStream = null
	for ext in [".ogg", ".mp3", ".wav"]:
		if Packs.has(dir + n + ext):
			s = load(dir + n + ext)
			break
	_streams[key] = s
	return s


# ------------------------------------------------------------------------------------------------------ effects

## May another copy of this sound start? Returns the copies already sounding, or -1 for no. A crowd of equal sounds
## in one instant is only louder, not richer: the limits keep a battle a battle and not a roar.
func _room(fam: String, pool: Array, default: Array) -> int:
	var lim: Array = LIMITS.get(fam, default)
	var now := Time.get_ticks_msec()
	if now - int(_last_start.get(fam, -100000)) < int(lim[1]):
		refused += 1
		return -1
	var same := 0
	for p in pool:
		if p.playing and p.get_meta("fam", "") == fam:
			same += 1
	if same >= int(lim[0]):
		refused += 1
		return -1
	_last_start[fam] = now
	return same


## Chimes tell of something that happened by itself. Two of them can come in one moment (the Sanctum's end raises the god,
## a Codex page opens, he tells his vows): they follow each other CHIME_GAP ms apart instead of ringing as one. A ping
## stands behind the bigger ones that wait; with CHIME_MAX waiting the last one is left out.
const CHIMES := ["research", "build_done", "stage_up", "champion", "capture", "claim", "order_done", "saga_step", "saga_told",
		"vow_sworn", "vow_kept", "vow_broken", "deed", "tiding", "tiding_return", "tiding_good", "tiding_bad", "mail", "oath",
		"age_gong", "crown_won", "crown_lost", "blessing", "truce", "island_change", "march_home", "site_lost", "caravan", "train"]
const PINGS := ["research", "mail", "train", "march_home", "claim"]
const CHIME_GAP := 450
const CHIME_MAX := 3
var _chime_ms := -100000
var _waiting: Array = []   # [name, dB, pitch, the scene it belongs to]


func _wait_chime(n: String, vol_db: float, pitch: float) -> void:
	if _waiting.any(func(w): return w[0] == n):
		return
	var at := _waiting.size()
	while not n in PINGS and at > 0 and _waiting[at - 1][0] in PINGS:
		at -= 1
	_waiting.insert(at, [n, vol_db, pitch, get_tree().current_scene.get_instance_id() if get_tree().current_scene else 0])
	if _waiting.size() > CHIME_MAX:
		_waiting.pop_back()


func _next_chime() -> void:
	if muted or _away:
		_waiting.clear()
		return
	if Time.get_ticks_msec() - _chime_ms < CHIME_GAP:
		return
	var w: Array = _waiting.pop_front()
	var scene := get_tree().current_scene
	if scene != null and scene.get_instance_id() == w[3]:   # (what waited in a scene that was left stays there)
		play(w[0], w[1], w[2])


func play(n: String, vol_db: float = 0.0, pitch: float = 1.0) -> void:
	if muted or _away:
		return
	var chime := n in CHIMES
	if chime and Time.get_ticks_msec() - _chime_ms < CHIME_GAP:
		_wait_chime(n, vol_db, pitch)
		return
	var s := _stream(SFX_DIR, n)
	if s == null:
		return
	var same := _room(n, _pool, LIMIT_2D)
	if same < 0:
		return
	var p := _free_voice(_pool, false)
	if p == null:
		return
	p.stream = s
	p.volume_db = SoundLevels.gain("sfx", n) + vol_db + same * COPY_DB
	p.pitch_scale = pitch * randf_range(0.985, 1.015)
	p.set_meta("fam", n)
	p.play()
	if chime:
		_chime_ms = Time.get_ticks_msec()
	_started(n)


func _started(n: String) -> void:
	starts.append([Time.get_ticks_msec(), n])
	if starts.size() > 400:
		starts = starts.slice(200)


## A sound at a point in the 3D scene, a little different every time (pitch, level and, for blows, the recording).
## `from`: seconds into the file to start at (MOMENT).
func play_at(n: String, pos: Vector3, vol_db: float = 0.0, from: float = 0.0) -> void:
	if muted or _away:
		return
	var take: String = VARIANTS[n].pick_random() if VARIANTS.has(n) else n
	var s := _stream(SFX_DIR, take)
	if s == null:
		return
	if get_viewport().get_camera_3d() == null:
		play(n, vol_db)
		return
	var fam: String = FAMILY.get(n, n)
	var fill := fam in FILL
	var low := fam in LOW
	if low:
		var busy := 0
		var blows := 0
		for p in _pool3d:
			if p.playing:
				busy += 1
				if p.get_meta("fam", "") in FILL:
					blows += 1
		vol_db -= STEP_UNDER * minf(blows, 6)
		if busy > LOW_MAX:
			refused += 1
			refused_low += 1
			return
	if fill:
		var busy := 0
		for p in _pool3d:
			if p.playing and p.get_meta("fam", "") in FILL:
				busy += 1
		if busy >= FILL_MAX:
			refused += 1
			return
	var same := _room(fam, _pool3d, LIMIT_3D)
	if same < 0:
		refused_low += 1 if low else 0
		return
	var p: AudioStreamPlayer3D = _free_voice(_pool3d, not fill and not low, not low)
	if p == null:
		refused += 1
		return
	p.stream = s
	p.volume_db = SoundLevels.gain("sfx", take) + vol_db + same * COPY_DB + randf_range(-1.5, 0.5)
	p.pitch_scale = randf_range(0.93, 1.07)
	p.set_meta("fam", fam)
	p.global_position = pos
	p.play(from)
	_started(take)


## The battle is left: its blows and its roar stop with it (they went on over the map after a retreat).
func leave_battle() -> void:
	for p in _pool3d:
		p.stop()
	crowd(0.0)


## A player that is not busy; anything but a footstep may take a footstep's, an important sound that of a common blow.
func _free_voice(pool: Array, take_fill: bool, take_low: bool = false) -> Node:
	for p in pool:
		if not p.playing:
			return p
	if take_low:
		for p in pool:
			if p.get_meta("fam", "") in LOW:
				return p
	if take_fill:
		for p in pool:
			if p.get_meta("fam", "") in FILL:
				return p
	return null


# ------------------------------------------------------------------------------------------------------ Saga moments

## The Saga's moments (Saga._cue -> Game.saga_cue): [file, delay s, extra god line]. Files of audio/sfx; the delay lets
## a cue that comes with a won battle sound after the victory chime. Reused files where they fit (roar, hollow_horn,
## capture, collapse, champion, build_done). A fourth and fifth field: a second file and its delay.
const CUES := {
	"war_declared": ["war_declared", 0.0, ""], "siege_start": ["siege_start", 0.0, ""],
	"last_night": ["last_night", 0.0, ""], "siege_fallen": ["site_lost", 0.0, "", "collapse", 0.5],
	"siege_broken": ["siege_broken", 1.5, ""], "truce": ["truce", 0.0, ""], "truce_refused": ["war_declared", 0.0, ""],
	"order_done": ["order_done", 1.0, ""], "crown_won": ["crown_won", 0.0, ""], "crown_lost": ["crown_lost", 0.0, ""],
	"behemoth": ["roar", 0.0, ""], "hollow_wave": ["hollow_horn", 0.0, ""], "caravan": ["caravan", 0.0, ""],
	"caravan_raided": ["capture", 1.5, ""], "caravan_saved": ["caravan", 1.5, ""], "vault": ["vault_open", 0.0, ""],
	"blessing": ["blessing", 1.5, ""], "age_event": ["age_gong", 0.0, ""], "island_change": ["island_change", 0.0, ""],
	"oath": ["oath", 0.0, ""], "oath_kept": ["champion", 0.0, ""], "deed": ["deed", 0.0, ""],
	"saga_end": ["deed", 0.0, "aspect"], "keeper": ["build_done", 0.0, ""],
	# 22 Dec 2026: tidings, vows, chiefs, the Age's own events, the second saga (ElevenLabs sound v3, `sfx_22dec`)
	"tiding": ["tiding", 0.0, ""], "tiding_return": ["tiding_return", 0.0, "", "tiding", 1.1],
	"tiding_good": ["tiding_good", 0.0, ""], "tiding_bad": ["tiding_bad", 0.0, ""], "tiding_lapsed": ["tiding_bad", 0.0, ""],
	"vow_told": ["vow_sworn", 0.0, ""], "vow_kept": ["vow_kept", 0.0, "", "deed", 2.2], "vow_broken": ["vow_broken", 0.0, ""],
	"chief": ["chief_call", 1.8, ""], "chief_fall": ["chief_fall", 0.0, ""],
	"age_event_wave": ["age_gong", 0.0, "", "hollow_horn", 1.4], "age_event_wander": ["age_gong", 0.0, "", "roar", 1.4],
	"age_event_caravan": ["age_gong", 0.0, "", "caravan", 1.2],
	"saga_step": ["saga_step", 0.0, ""], "saga2_end": ["saga_told", 0.0, "aspect"],
}
## A cue's own pitch and level for a file it shares with another moment ([pitch, dB] for the first file, then the second):
## a lapsed tiding is the bad answer lower and softer, the return's second letter is higher and quieter, the Age's own
## events take the gong a little lower than the timed Age events so the two do not sound the same, the vow's Deed tail
## (it gives a title) sits under its choir.
const CUE_TONE := {
	"tiding_lapsed": [0.86, -2.0], "tiding_return": [1.0, 0.0, 1.12, -5.0],
	"age_event_wave": [0.9, 0.0, 1.0, -3.0], "age_event_wander": [0.9, 0.0, 1.1, -4.0], "age_event_caravan": [0.9, 0.0, 1.0, -2.0],
	"vow_kept": [1.0, 0.0, 1.0, -6.0],
}
var _cue_frame := -1
var _cue_ms := -100000   # when the last cue sounded: a letter's ping or a claim's chime that comes with it gives way
var cues_heard: Array[String] = []   # for probes
const CUE_GAP := 1200     # ms: a burst (a save catching up on hours away) sounds once, the big moments always
const CUE_ALWAYS := ["war_declared", "siege_start", "last_night", "crown_won", "crown_lost", "truce", "truce_refused", "vault",
		"tiding_good", "tiding_bad", "chief", "chief_fall", "vow_broken", "saga2_end"]


## `always`: an answer to a finger (a chapter claimed) is not lost in a burst; it follows what sounds.
func cue(n: String, always: bool = false) -> void:
	if not CUES.has(n) or _away:
		return
	if not always and Time.get_ticks_msec() - _cue_ms < CUE_GAP and not n in CUE_ALWAYS:
		return
	_cue_ms = Time.get_ticks_msec()
	_cue_frame = Engine.get_process_frames()
	cues_heard.append(n)
	if cues_heard.size() > 200:   # a long session: keep the latest
		cues_heard.remove_at(0)
	var c: Array = CUES[n]
	var tone: Array = CUE_TONE.get(n, [1.0, 0.0, 1.0, 0.0])
	if float(c[1]) > 0.0:
		get_tree().create_timer(float(c[1])).timeout.connect(play.bind(c[0], float(tone[1]), float(tone[0])))
	else:
		play(c[0], float(tone[1]), float(tone[0]))
	if c.size() > 3:
		var t2: Array = tone if tone.size() > 3 else [1.0, 0.0, 1.0, 0.0]
		get_tree().create_timer(float(c[4])).timeout.connect(play.bind(c[3], float(t2[3]), float(t2[2])))
	if c[2] != "":   # the god has a word for it, after the sound
		var g := get_node_or_null("/root/Game")
		if g != null and String(g.get("domain")) != "":
			get_tree().create_timer(float(c[1]) + 1.6).timeout.connect(func(): SfxBus.god(String(g.get("domain")), c[2]))


## A sound that gives way to a Saga cue in the same moment (a letter's ping, a claim): played at the end of the frame.
func soft(n: String) -> void:
	_soft.call_deferred(n, Engine.get_process_frames())


## (With a cue of the same frame it is left out; after an earlier one it follows as a chime: a claim tapped right after the
## god's vows was silent.)
func _soft(n: String, frame: int) -> void:
	var now := Time.get_ticks_msec()
	if _waiting.any(func(w): return w[0] == "stage_up"):
		return
	if _cue_frame != frame and now - int(_last_start.get("stage_up", -100000)) > 500:   # nor over the god's own chime
		play(n)


# ------------------------------------------------------------------------------------------------------ music and beds

## The war drums under the map's bed while an alliance is at war with you (Saga.at_war).
func war_bed(on: bool, fade: float = 4.0) -> void:
	_cross(_war, "war" if on else "", _stream(AMBIENT_DIR, "war") if on else null, SoundLevels.gain("ambient", "war"), fade)


func music(n: String, fade: float = 1.5) -> void:
	var s: AudioStream = _stream(MUSIC_DIR, n) if n != "" else null
	if s == null and n.begins_with("theme_"):   # a domain without its own theme plays the shared one
		s = _stream(MUSIC_DIR, "world")
	_cross(_music, n, s, SoundLevels.gain("music", n), fade)


## The bed of a place: city, grass, forest, snow, marsh, steppe, ember, coast.
func ambient(n: String, fade: float = 2.5) -> void:
	_cross(_ambient, n, _stream(AMBIENT_DIR, n) if n != "" else null, SoundLevels.gain("ambient", n), fade)
	if n == "":
		crowd(0.0)


func _cross(l: Dictionary, n: String, s: AudioStream, gain: float, fade: float) -> void:
	if n == l["name"]:
		return
	l["name"] = n
	for k in ["out", "in"]:
		if l[k] != null:
			(l[k] as Tween).kill()
			l[k] = null
	var old: AudioStreamPlayer = l["cur"]
	var nxt: AudioStreamPlayer = l["b"] if old == l["a"] else l["a"]
	nxt.stop()
	l["cur"] = null
	if old != null and old.playing:
		var out := create_tween()
		out.tween_method(_fade.bind(old), db_to_linear(old.volume_db), 0.0, fade)
		out.tween_callback(old.stop)
		l["out"] = out
	if s == null:
		return
	_loop(s)
	nxt.stream = s
	nxt.volume_db = -60.0
	nxt.play()
	l["cur"] = nxt
	var up := create_tween()
	up.tween_method(_fade.bind(nxt), 0.0, db_to_linear(gain), fade)
	l["in"] = up


static func _fade(v: float, p: AudioStreamPlayer) -> void:
	p.volume_db = linear_to_db(maxf(v, 0.001))


static func _loop(s: AudioStream) -> void:
	if s is AudioStreamOggVorbis or s is AudioStreamMP3:
		s.set("loop", true)


## The far roar of many fighters, 0 (none) .. 1 (a whole line engaged).
func crowd(level: float) -> void:
	if level <= 0.0 and not _crowd.playing:
		return
	if not _crowd.playing:
		var s := _stream(AMBIENT_DIR, "battle")
		if s == null or muted:
			return
		_loop(s)
		_crowd.stream = s
		_crowd.volume_db = -60.0
		_crowd.play()
	if _crowd_tw != null:
		_crowd_tw.kill()
	_crowd_tw = create_tween()
	_crowd_tw.tween_method(_fade.bind(_crowd), db_to_linear(_crowd.volume_db),
			db_to_linear(SoundLevels.gain("ambient", "battle")) * clampf(level, 0.0, 1.0), 1.2)
	if level <= 0.0:
		_crowd_tw.tween_callback(_crowd.stop)


# ------------------------------------------------------------------------------------------------------ levels

## Called by GameSettings: base volumes for music and for everything else (dB).
func set_volumes(music_db: float, sfx_db: float) -> void:
	music_volume_db = music_db
	sfx_volume_db = sfx_db
	_apply_volumes()


func _apply_volumes() -> void:
	for b in BUSES:
		var i := AudioServer.get_bus_index(b)
		if i < 0:
			continue
		var base := music_volume_db if b == "Music" else sfx_volume_db
		AudioServer.set_bus_volume_db(i, base + float(DUCK.get(b, 0.0)) * _duck)
		AudioServer.set_bus_mute(i, muted or base < -60.0)


func set_muted(on: bool) -> void:
	muted = on
	_apply_volumes()


## The app goes to the background (a call, the home button): everything stops where it is and goes on afterwards.
## Godot's Android player does this too; this covers every platform, and a headset that keeps the app's sound open.
func _notification(what: int) -> void:
	if what != NOTIFICATION_APPLICATION_PAUSED and what != NOTIFICATION_APPLICATION_RESUMED:
		return
	var away := what == NOTIFICATION_APPLICATION_PAUSED
	_away = away
	if away:   # (on a phone nothing runs meanwhile: a chime that waited rang minutes later, as the app came back)
		_waiting.clear()
	for c in get_children():
		if c is AudioStreamPlayer3D and away:
			c.stop()   # a blow is over by the time the app is back; one started this frame would not take a pause yet
		elif c is AudioStreamPlayer or c is AudioStreamPlayer3D:
			c.stream_paused = away
