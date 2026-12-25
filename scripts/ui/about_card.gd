class_name AboutCard
extends RefCounted
## "About" behind the settings: the version, who and what the game is made with, what it keeps about the player, and the licences that
## must travel with it (Godot's MIT text and its parts, the fonts' OFL). Names no Game: the title screen opens it too.

## The privacy policy's page for the store (docs/release/privacy.md); the button shows once there is an address.
const PRIVACY_URL := ""
const FONTS := ["res://art/ui/fonts/OFL_Cinzel.txt", "res://art/ui/fonts/OFL_GodseedSans.txt"]


static func open(parent: Control, tab := "about") -> VBoxContainer:
	var box := UiKit.modal(parent, "About GODSEED", 1180, "library")
	UiKit.close_x(box.get_child(0).get_child(-1), func(): UiKit.close_modal(box))
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 12)
	box.add_child(tabs)
	var body := ScrollContainer.new()
	body.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.scroll_deadzone = 16
	body.custom_minimum_size = Vector2(1080, minf(560.0, parent.get_viewport_rect().size.y - 420.0))
	box.add_child(body)
	var buttons := {}
	var show := func(which: String):
		for k in buttons:
			Gallery.choose(buttons[k], k == which)
		for c in body.get_children():
			body.remove_child(c)
			c.queue_free()
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 14)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_child(col)
		body.scroll_vertical = 0
		match which:
			"about": _about(col)
			"privacy": _privacy(col)
			"licences": _licences(col)
	for t in [["about", "The game"], ["privacy", "Privacy"], ["licences", "Licences"]]:
		var b := UiKit.small_button(tabs, t[1], func(): show.call(t[0]), Vector2(330, 62), 25)
		b.name = "Tab_" + t[0]
		buttons[t[0]] = b
	show.call(tab)
	return box


static func _text(col: Control, t: String, fs := 26, tint := Color(1.0, 0.95, 0.86)) -> Label:
	var l := UiKit.label(col, t, fs, tint)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 1040.0
	return l


static func _about(col: Control) -> void:
	var t := UiKit.label(col, "GODSEED", 54, UiKit.GOLD, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := _text(col, Lang.f("Version %s", str(ProjectSettings.get_setting("application/config/version", "0.1"))), 24, Color(0.86, 0.80, 0.70))
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text(col, "A dead god. One seed. One Age to bring it back to life.").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiSkin.rule(col)
	_text(col, "Made with Godot Engine and Blender. Models with the help of Tripo; pictures, music, sounds and the gods' voices with ElevenLabs. Translations are made by machine.")
	_text(col, "All names, places and gods are invented.")


static func _privacy(col: Control) -> void:
	_text(col, "Your realm lives on this phone. There is no account, no advertising and no tracking, and the game sends nothing about you to us.")
	_text(col, "Kept on the phone: your realm, your settings, what you bought, and whether you are 18 or older. Uninstalling the game deletes it all.")
	_text(col, "Going online: the game fetches its own extra files once, and Google Play handles purchases under Google's privacy policy. We never see your card or your name.")
	_text(col, "Notifications are made by the phone itself and only when you allow them. You can switch them off in the settings.")
	if PRIVACY_URL != "":
		var c := CenterContainer.new()
		col.add_child(c)
		UiKit.button(c, "Privacy policy", func(): OS.shell_open(PRIVACY_URL), 420, 74)


static func _licences(col: Control) -> void:
	var raw := func(t: String):      # licences stay in their own words
		var l := _text(col, t, 19, Color(0.88, 0.84, 0.78))
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var head := func(t: String):
		var l := UiKit.label(col, t, 28, UiKit.GOLD, true)
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	head.call("Godot Engine")
	raw.call(Engine.get_license_text())
	for f in FONTS:
		if FileAccess.file_exists(f):
			head.call(f.get_file().get_basename().trim_prefix("OFL_"))
			raw.call(FileAccess.get_file_as_string(f))
	head.call("Third-party parts of Godot Engine")
	var lines := PackedStringArray()
	for c in Engine.get_copyright_info():
		for p in c["parts"]:
			lines.append("%s: © %s (%s)" % [c["name"], ", ".join(p["copyright"]), p["license"]])
	raw.call("\n".join(lines))
	var texts: Dictionary = Engine.get_license_info()
	for k in texts:
		head.call(k)
		raw.call(texts[k])
	if Engine.has_singleton("PlayStore"):
		head.call("Google Play Billing Library")
		raw.call("© Google LLC, used under the Android Software Development Kit License Agreement: https://developer.android.com/studio/terms")
