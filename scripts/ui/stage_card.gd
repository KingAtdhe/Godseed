class_name StageCard
extends RefCounted
## The god speaks: a short scene for every new stage, with what it opens (troops, the Aspect or the body to choose, his
## strength). The world map and the city show the same card (the city had only a toast: 23 Dec 2026). `host` gives
## `_modal(title, width, head)`. Names Game, so only scenes may use it (like Details).


static func open(host: Node, st: int) -> VBoxContainer:
	var dm: Dictionary = UnitDefs.DOMAINS[Game.domain]
	var box: VBoxContainer = host._modal(Lang.f("Your god becomes %s", UnitDefs.STAGES[st]), 1000, "powers")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
	var pic := TextureRect.new()
	pic.texture = Icons.portrait(Game.god_body)
	pic.custom_minimum_size = Vector2(240, 240)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(pic)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 14)
	row.add_child(v)
	var q := UiKit.label(v, Lang.f("“%s”", Lore.STAGE_LINES[Game.domain][st]), 32, Color(1.0, 0.9, 0.7))
	q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# the god remembers the Aspects you chose (GDD: its lines react to your Aspect choices)
	var chosen := PackedStringArray()
	for k in Game.aspects:
		var opts: Array = Divine.ASPECTS[Game.domain].get(int(k), [])
		if int(Game.aspects[k]) < opts.size():
			chosen.append(Lang.t(opts[int(Game.aspects[k])]["name"]))
	if not chosen.is_empty():
		var mem := UiKit.label(v, Lang.f("“You made me %s. I have not forgotten.”", Lang.t(" and ").join(chosen)), 26,
				Color(1.0, 0.85, 0.6))
		mem.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var who := UiKit.label(v, "- " + Lang.t(dm["god"]), 24, dm["col"])
	who.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var more: float = UnitDefs.GOD_GROWTH[st] / UnitDefs.GOD_GROWTH[st - 1]
	var t := UiKit.label(v, (Lang.t("New troops open. Choose an Aspect in Powers & Aspects.") if st != 2 else \
			Lang.t("New troops open. Choose your god's body in God & champion.")) + \
			("\n" + Lang.f("In battle your god now has x%s the health and damage it had.", Lang.num(("%.2f" % more).trim_suffix("0").trim_suffix("0").trim_suffix("."))) if more > 1.01 else ""), 24)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var cc := CenterContainer.new()
	box.add_child(cc)
	UiKit.button(cc, "Onward", func(): UiKit.close_modal(box), 320, 80)
	return box
