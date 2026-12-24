class_name GameSettings
extends RefCounted
## Player settings, kept in user://settings.cfg: music and sound volume, graphics quality and the battery saver.
## Static, so any script can read or change them; the Game autoload loads and applies them at start.
##   high quality: full resolution, 4x MSAA, sharper mipmaps, soft shadows, glow, vignette, normal maps.
##   low: 3D drawn at 75% resolution, 2x MSAA, no shadows, no glow / vignette / ground and prop normal maps (see Look).
##   battery saver: 30 frames a second instead of 60.

const PATH := "user://settings.cfg"
static var music := 0.8
static var sound := 0.9
static var quality := "high"
static var battery_saver := false
static var notifications := false   # opt-in phone notifications (Notify)
static var notify_asked := false   # the offer after the first long build was answered (Notify.offer)
static var subtitles := true        # every god line has a subtitle (GDD Accessibility)
static var reduce_motion := false   # no button springs, birds or weather
static var haptics := true          # short vibrations: buttons, a new stage, an attack
static var big_text := false        # the whole interface 15% larger
static var language := ""          # "" = the phone's, or one of Lang.NAMES
static var _hooked := false


static func load_and_apply(tree: SceneTree) -> void:
	var c := ConfigFile.new()
	if c.load(PATH) == OK:
		music = clampf(float(c.get_value("audio", "music", music)), 0.0, 1.0)
		sound = clampf(float(c.get_value("audio", "sound", sound)), 0.0, 1.0)
		quality = String(c.get_value("video", "quality", quality))
		battery_saver = bool(c.get_value("video", "battery_saver", battery_saver))
		notifications = bool(c.get_value("alerts", "notifications", notifications))
		subtitles = bool(c.get_value("access", "subtitles", subtitles))
		reduce_motion = bool(c.get_value("access", "reduce_motion", reduce_motion))
		haptics = bool(c.get_value("access", "haptics", haptics))
		big_text = bool(c.get_value("access", "big_text", big_text))
		language = String(c.get_value("access", "language", language))
		notify_asked = bool(c.get_value("alerts", "asked", notify_asked))
	Lang.use(OS.get_environment("GODSEED_LANG") if OS.has_environment("GODSEED_LANG") else language)
	if not _hooked and tree != null:
		_hooked = true
		tree.node_added.connect(_on_node_added)
		# art direction: stone-and-gold skin for every control. Merged into the default theme (not set on the root
		# window) because HUDs sit under CanvasLayers, which stop theme inheritance.
		ThemeDB.get_default_theme().merge_with(UiKit.game_theme())
		tree.root.add_child.call_deferred(HoldCard.new())   # long-press for details, over every scene
	apply()


static func save() -> void:
	var c := ConfigFile.new()
	c.set_value("audio", "music", music)
	c.set_value("audio", "sound", sound)
	c.set_value("video", "quality", quality)
	c.set_value("video", "battery_saver", battery_saver)
	c.set_value("alerts", "notifications", notifications)
	c.set_value("alerts", "asked", notify_asked)
	c.set_value("access", "subtitles", subtitles)
	c.set_value("access", "reduce_motion", reduce_motion)
	c.set_value("access", "haptics", haptics)
	c.set_value("access", "big_text", big_text)
	c.set_value("access", "language", language)
	c.save(PATH)


## A short vibration on phones, when the player has them on.
static func buzz(ms: int) -> void:
	if haptics and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)


static func _db(v: float) -> float:
	return -80.0 if v <= 0.01 else linear_to_db(v)


static func apply() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var sfx := tree.root.get_node_or_null("Sfx")
	if sfx != null and sfx.has_method("set_volumes"):
		sfx.set_volumes(-8.0 + _db(music), -2.0 + _db(sound))
	var hq := quality == "high"
	tree.root.scaling_3d_scale = 1.0 if hq else 0.75
	tree.root.msaa_3d = Viewport.MSAA_4X if hq else Viewport.MSAA_2X      # (phones resolve MSAA in their tile memory)
	tree.root.mesh_lod_threshold = 3.5 if hq else 8.0
	tree.root.texture_mipmap_bias = -0.35 if hq else 0.0      # a crisper mipmap: MSAA and the new atlases can take it
	tree.root.content_scale_factor = 1.15 if big_text else 1.0
	Engine.max_fps = 30 if battery_saver else 60
	for n in tree.root.find_children("*", "DirectionalLight3D", true, false):
		_on_node_added(n)
	for n in tree.root.find_children("*", "WorldEnvironment", true, false):
		_on_node_added(n)
	for n in tree.get_nodes_in_group("vignette"):
		(n as CanvasLayer).visible = quality == "high"


static func _on_node_added(n: Node) -> void:
	if n is BaseButton:
		UiKit.press_juice(n)
		FastText.hook(n)
	elif n is Label:
		FastText.hook(n)
	elif n is DirectionalLight3D:
		if not n.has_meta("shadow_wanted"):
			n.set_meta("shadow_wanted", (n as DirectionalLight3D).shadow_enabled)
		(n as DirectionalLight3D).shadow_enabled = bool(n.get_meta("shadow_wanted")) and quality == "high"
	elif n is WorldEnvironment and (n as WorldEnvironment).environment != null:
		Look.apply_quality((n as WorldEnvironment).environment)
