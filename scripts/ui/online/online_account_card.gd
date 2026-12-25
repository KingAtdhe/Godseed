class_name OnlineAccountCard
extends RefCounted
## The online account in the settings: what this phone holds, everything the world knows as a file, whom you blocked, and deleting it all.
## Opened from the online menu and from the settings (UiKit.settings_modal loads it by its path); on the title it signs in first.


static func open(parent: Control) -> void:
	var box := UiKit.modal(parent, "Online account", 1000, "library")
	UiKit.close_x(box.get_child(0).get_child(-1), func(): UiKit.close_modal(box))
	var on := Online.status == Online.SIGNED_IN
	if on:
		_fill(box, parent)
		return
	var l := OnlineKit.words(box, "Signing in ...", 26, OnlineKit.CREAM, 900, true)
	var was_off := Online.status == Online.OFF
	var step := func():
		if not is_instance_valid(l) or box.has_meta("full"):
			return
		if Online.status == Online.SIGNED_IN:
			l.queue_free()
			box.set_meta("full", true)
			_fill(box, parent)
		elif Online.problem != "":
			l.text = OnlineWords.refusal(Online.problem)
	Online.status_changed.connect(step)
	box.tree_exiting.connect(func():
		Online.status_changed.disconnect(step)
		if was_off:      # only here for this card
			Online.stop())
	if not Online.start():
		l.text = "This phone has no online account."


static func _fill(box: VBoxContainer, parent: Control) -> void:
	var n := String(OnlineRules.part(Online.me, "who").get("name", ""))
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	box.add_child(body)
	if n != "":
		var r := OnlineKit.row(body, 900, 80.0, true)
		OnlineKit.pic(r, Icons.res("ui_god"), 54)
		OnlineKit.two(r, n, Lang.f("Account %d", Online.account), 780.0, UiKit.GOLD, true)
	OnlineKit.words(body, "This phone holds the key to your account, and nobody can show it to you again. If the app or its data is deleted, the city is lost.", 24, OnlineKit.CREAM, 900)
	var note := OnlineKit.words(body, " ", 22, Color(1.0, 0.86, 0.52), 900)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 14)
	body.add_child(grid)
	UiKit.button(grid, "Save my data", func():
		note.text = "Asking the world ..."
		Online.export_data(func(ok: bool, js: String):
			if is_instance_valid(note):
				note.text = _keep_file(js) if ok else Lang.t("That did not work. Try again in a minute.")), 420, 78).set_meta("fit_w", 420.0)
	UiKit.button(grid, "Blocked players", func(): _blocked(parent), 420, 78).set_meta("fit_w", 420.0)
	UiKit.button(grid, "Delete my account", func(): _delete(parent), 420, 78).set_meta("fit_w", 420.0)
	UiKit.button(grid, "Done", func(): UiKit.close_modal(box), 420, 78)


## Where a player finds it: the phone's Downloads, else the app's own folder; the text is in the clipboard as well.
static func _keep_file(js: String) -> String:
	DisplayServer.clipboard_set(js)
	var name_ := "godseed-my-data.json"
	for dir in [OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS), OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)]:
		if String(dir) == "":
			continue
		var f := FileAccess.open(String(dir).path_join(name_), FileAccess.WRITE)
		if f != null and f.store_string(js):
			return Lang.f("Saved as %s, and copied.", String(dir).get_file().path_join(name_))
	return Lang.t("Copied. Paste it into a note or a message to yourself.")


static func _blocked(parent: Control) -> void:
	var box := UiKit.modal(parent, "Blocked players", 900)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(820, 420)
	box.add_child(sc)
	sc.add_child(col)
	Online.ask_blocked(func(_ok: bool):
		if not is_instance_valid(col):
			return
		if Online.blocked.is_empty():
			OnlineKit.empty(col, "ui_check", "You have blocked nobody.", 800)
		for id in Online.blocked:
			var r := OnlineKit.row(col, 800, 78.0)
			OnlineKit.two(r, Online.blocked[id], "", 500.0, Color(1.0, 0.90, 0.66), true)
			OnlineKit.act(r, "Unblock", func():
				Online.block(id, "", false, func(ok: bool):
					if ok and is_instance_valid(r):
						r.get_parent().queue_free()), 220.0, false, "", 62.0, 22))
	UiKit.button(box, "Close", func(): UiKit.close_modal(box), 300, 76).size_flags_horizontal = Control.SIZE_SHRINK_CENTER


## Twice asked, and only with the box ticked: it cannot be taken back.
static func _delete(parent: Control) -> void:
	var box := UiKit.modal(parent, "Delete my account?", 980)
	OnlineKit.words(box, "Your city, your troops, your letters, your chat lines and your name are deleted for good, on the world's server and on this phone. Nobody can bring them back.", 26, OnlineKit.CREAM, 880, true)
	OnlineKit.words(box, "Your one-player realm and anything you bought stay.", 23, OnlineKit.SOFT, 880, true)
	var row := HBoxContainer.new()
	var ref := []
	var tick := OnlineKit.box(box, "Yes, delete everything", false, func(v: bool): (ref[0] as Button).disabled = not v, 620.0)
	tick.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
	var b := UiKit.button(row, "Delete for ever", func():
		(ref[0] as Button).disabled = true
		Online.delete_account(func(ok: bool):
			if ok and is_instance_valid(box):
				UiKit.close_modal(box)), 380, 78)      # (what follows is the HUD's or the title's card: Online.problem "deleted")
	b.disabled = true
	b.set_meta("fit_w", 380.0)
	ref.append(b)
	UiKit.button(row, "Keep my city", func(): UiKit.close_modal(box), 380, 78).set_meta("primary", true)
