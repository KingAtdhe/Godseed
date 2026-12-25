class_name OnlineGod
extends RefCounted
## The god's page in the online world: how he stands, the road of his five stages with the Faith on it, his state, and which god it is while that
## can still change (a Seed).


static func open(h: OnlineHud) -> void:
	OnlinePage.open(h, "Your god", "gods", _fill, ["god", "who", "levels"])


static func _fill(p: OnlinePage) -> void:
	var m: Dictionary = Online.me
	var g := OnlineRules.part(m, "god")
	var dm := OnlineRules.domain(m)
	var d: Dictionary = UnitDefs.DOMAINS[dm]
	var st := OnlineRules.stage(m)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	p.box.add_child(body)
	var side := 360.0
	var foot := Gallery.stand(body, OnlineKit.god_id(dm, st), dm, Vector2(side, p.room - 8.0), (d["col"] as Color).lightened(0.15))
	Gallery.centred(foot, OnlineKit.god_name(dm), 32, UiKit.GOLD, true, side - 48.0)
	Gallery.centred(foot, UnitDefs.STAGES[st], 24, (d["col"] as Color).lightened(0.35), false, side - 48.0)
	var cw := p.w - side - 18.0
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.scroll_deadzone = 16
	sc.custom_minimum_size = Vector2(cw, p.room - 8.0)
	body.add_child(sc)
	p.scroll = sc
	cw -= 14.0
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	col.custom_minimum_size = Vector2(cw, 0)
	sc.add_child(col)
	Gallery.section(col, "Stages")
	_road(col, dm, st, float(g.get("faith", 0)), cw)
	if st < 4:
		var from := float(UnitDefs.STAGE_FAITH[st])
		var next := float(g.get("next", UnitDefs.STAGE_FAITH[st + 1]))
		Gallery.bar(col, float(g.get("faith", 0)) - from, next - from, Lang.f("%d / %d Faith to %s", [int(g.get("faith", 0)), int(next), UnitDefs.STAGES[st + 1]]), 36.0, 22)
		var need := 5 * (st + 1)
		var r := OnlineKit.row(col, cw, 62.0)
		var ok := OnlineRules.level(m, "sanctum") >= need
		OnlineKit.pic(r, Icons.res("ui_check" if ok else "ui_lock"), 42)
		OnlineKit.line(r, Lang.f("%s also needs the Sanctum at level %d. Yours is at %d.", [UnitDefs.STAGES[st + 1], need, OnlineRules.level(m, "sanctum")]), 23,
				OnlineKit.GOOD if ok else OnlineKit.CREAM, cw - 90.0).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var r2 := OnlineKit.row(col, cw, 62.0)
	OnlineKit.pic(r2, Icons.res("faith"), 42)
	OnlineKit.words(r2, "Faith comes from the Temple and from hunting the Hollow. All that you ever earn counts.", 22, OnlineKit.CREAM, cw - 90.0).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# how he is
	Gallery.section(col, "How he is")
	var now := Online.now()
	var state := "He is at home and fights for your city."
	var tone := OnlineKit.CREAM
	var until := 0.0
	if float(g.get("wounded", 0)) > now:
		state = "Wounded: your city was sacked. Until he heals he earns half the Faith. %s left."
		tone = OnlineKit.BAD
		until = float(g["wounded"])
	elif int(g.get("out", 0)) != 0:
		state = "He leads one of your marches."
	elif float(g.get("rest", 0)) > now:
		state = "He was beaten in the field and rests for %s."
		until = float(g["rest"])
	elif st < 2:
		state = "From Awakened on he can lead your hunts and attacks: 15% more strength."
	else:
		state = "He is at home. Let him lead a hunt or an attack: 15% more strength."
	var sl := OnlineKit.words(col, state if until == 0.0 else " ", 24, tone, cw)
	if until > 0.0:
		OnlineKit.clock(sl, until, state)
	# which god
	if st == 0:
		Gallery.section(col, "Your god")
		var dr := HBoxContainer.new()
		dr.add_theme_constant_override("separation", 8)
		col.add_child(dr)
		var bw := floorf((cw - 32.0) / 5.0)
		for k in UnitDefs.DOMAIN_ORDER:
			var b := OnlineKit.act(dr, UnitDefs.DOMAINS[k]["name"], func():
				if k != OnlineRules.domain(Online.me):
					Online.ask("domain", {"id": k}, func(ok: bool, _d: Dictionary, _c: String):
						if ok:
							SfxBus.voice("god_" + k)), bw, false, "domain_" + k, 68.0, 22)
			b.set_meta("tab", true)
			Gallery.choose(b, k == dm)
			HoldCard.on(b, {"title": UnitDefs.DOMAINS[k]["name"], "sub": UnitDefs.DOMAINS[k]["god"], "icon": Icons.domain(k), "lines": [Tutorial.PITCH[k]]})
		OnlineKit.words(col, "You can change your mind for free until your seed becomes a Sapling.", 21, OnlineKit.SOFT, cw)
	else:
		var elite: String = d["elite"]
		Gallery.section(col, "His own")
		var r3 := OnlineKit.row(col, cw, 90.0)
		Gallery.face(r3, elite, "", 72.0, Color(0.16, 0.34, 0.66), OnlineArmy.troop_card.bind(elite))
		OnlineKit.two(r3, UnitDefs.TROOPS[elite]["name"], "His elite troops, open when he is Ascendant." if st < 4 else "His elite troops.", cw - 130.0)
		var bid: String = ""
		for id in Buildings.DEFS:
			if Buildings.DEFS[id].get("domain", "") == dm:
				bid = id
		var r4 := OnlineKit.row(col, cw, 90.0)
		var bp := "res://art/ui/buildings/%s.webp" % bid
		OnlineKit.pic(r4, load(bp) if ResourceLoader.exists(bp) else Icons.domain(dm), 72.0)
		OnlineKit.two(r4, Buildings.DEFS[bid]["name"], "The building only his city has, open when he is Awakened." if st < 2 else "The building only his city has.", cw - 130.0)


## The five stages on one road, gold as far as he has come (as on Gallery.god).
static func _road(col: Control, dm: String, st: int, faith: float, cw: float) -> void:
	var road := HBoxContainer.new()
	road.add_theme_constant_override("separation", 0)
	col.add_child(road)
	var step := floorf(cw / 5.0)
	var d := clampf(step - 34.0, 84.0, 122.0)
	for i in 5:
		var v := VBoxContainer.new()
		v.custom_minimum_size = Vector2(step, 0)
		v.add_theme_constant_override("separation", 2)
		road.add_child(v)
		var hold := Control.new()
		hold.custom_minimum_size = Vector2(0, d + 4.0)
		hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(hold)
		var x := (step - d) * 0.5
		if i < 4:
			var from := float(UnitDefs.STAGE_FAITH[i])
			var b := ProgressBar.new()
			b.show_percentage = false
			b.max_value = 1.0
			b.step = 0.001
			b.value = clampf((faith - from) / (float(UnitDefs.STAGE_FAITH[i + 1]) - from), 0.0, 1.0) if st == i else (1.0 if st > i else 0.0)
			b.position = Vector2(x + d - 6.0, d * 0.5 - 8.0)
			b.size = Vector2(step - d + 14.0, 17.0)
			b.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hold.add_child(b)
		var p := OnlineKit.god_face(hold, dm, i, d)
		p.position = Vector2(x, 0)
		p.size = Vector2(d, d)
		if i > st:
			p.modulate = Color(0.45, 0.45, 0.50)
		Gallery.centred(v, UnitDefs.STAGES[i], 22, UiKit.GOLD if i == st else (Color(0.88, 0.83, 0.75) if i < st else Color(0.66, 0.62, 0.57)), true, step - 8.0)
		Gallery.centred(v, UiKit.short(int(UnitDefs.STAGE_FAITH[i])) if i > 0 else "", 19, Color(0.86, 0.80, 0.68))
