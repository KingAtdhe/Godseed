class_name SpeedupModal
## The speed-up card (kept apart from UiKit, which must not depend on the Game autoload).

## Speed up a timer ("build:<id>", "research", "training"): speed-up items, or finish now with Ichor.
static func open(parent: Node, target: String, what: String) -> void:
	var box := UiKit.modal(parent, Lang.f("Speed up: %s", what), 820)
	var info := UiKit.label(box, "", 28)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 12)
	box.add_child(rows)
	var refresh := func(): pass
	refresh = func():
		for c in rows.get_children():
			c.queue_free()
		var left := Game.timer_left(target)
		if left <= 0.0:
			UiKit.close_modal(box)
			return
		info.text = Lang.f("%s left   ·   you have %d Ichor", [WorldOverlay._clock(left), Game.ichor])
		for k in Game.SPEEDUPS:
			var row := HBoxContainer.new()
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row.add_theme_constant_override("separation", 18)
			rows.add_child(row)
			var ic := TextureRect.new()
			ic.texture = Icons.res("speedup")
			ic.custom_minimum_size = Vector2(48, 48)
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			row.add_child(ic)
			var l := UiKit.label(row, Lang.f("%s speed-up   x%d", [Game.SPEEDUP_NAME[k], int(Game.speedups.get(k, 0))]), 26)
			l.custom_minimum_size = Vector2(360, 0)
			var b := UiKit.button(row, "Use", func():
				SfxBus.play("speedup" if Game.use_speedup(target, k) else "error")
				refresh.call(), 160, 60)
			b.disabled = int(Game.speedups.get(k, 0)) <= 0
		var frow := HBoxContainer.new()
		frow.alignment = BoxContainer.ALIGNMENT_CENTER
		rows.add_child(frow)
		var cost := Game.ichor_cost(target)
		var fb := UiKit.button(frow, Lang.f("Finish now: %d Ichor", cost), func():
			var why := Game.finish_with_ichor(target)
			if why != "":
				SfxBus.play("error")
				info.text = why
			else:
				SfxBus.play("speedup")
				refresh.call(), 460, 70)
		fb.disabled = cost > Game.ichor or cost > Game.ichor_week_left()
	refresh.call()
	var c := CenterContainer.new()
	box.add_child(c)
	UiKit.button(c, "Close", func(): UiKit.close_modal(box), 260, 70)
