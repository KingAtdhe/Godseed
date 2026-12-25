class_name Gallery
extends RefCounted
## The people of the realm at full size (interface round 50): the champions' gallery with the lead at its side, a champion's page,
## the god's page, the troops to train. Called by the world map's panels (`w` is world_map.gd: its panel, rows and buttons).
## Names Game, so only scenes may use it.

const SIDE_W := 336.0
static var tight := false        # a low screen (larger text at 16:9): rows closer together
static var picked := ""          # the champion whose figure stands at the side of the gallery


# ------------------------------------------------------------------------------------------------------ the standing figure

static func figure(id: String) -> Texture2D:
	var p := "res://art/ui/figures/%s.webp" % id
	return load(p) if Packs.has(p) else Icons.portrait(id)


## A tall window into a domain's hall with the whole figure in it. Returns the box at its foot for names and buttons.
static func stand(parent: Node, id: String, domain: String, size: Vector2, frame: Color, dim := false) -> VBoxContainer:
	var win := Control.new()
	win.custom_minimum_size = size
	win.clip_contents = true
	win.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(win)
	var hall := TextureRect.new()
	hall.texture = UiSkin.scene("card_" + domain)
	hall.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hall.stretch_mode = TextureRect.STRETCH_SCALE
	hall.position = Vector2(4, 4)
	var hw := size.x - 8.0
	hall.size = Vector2(hw, hw * 1126.0 / 396.0)
	hall.position.y = minf(4.0, -0.03 * hall.size.y)
	hall.modulate = Color(0.80, 0.80, 0.82) if not dim else Color(0.42, 0.42, 0.46)
	hall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win.add_child(hall)
	var t := figure(id)
	if not Packs.has("res://art/ui/figures/%s.webp" % id):      # until the extra pack is there: the card's picture, hall and all, fills the window
		hall.texture = PortraitCard.picture_of(id)
		hall.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		hall.position = Vector2(4, 4)
		hall.size = size - Vector2(8, 8)
		hall.modulate = Color(0.5, 0.5, 0.56) if dim else Color.WHITE
		hall.material = Skins.picture(Skins.domain_of(id))
		t = null
	if t:
		var pic := TextureRect.new()
		pic.texture = t
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ts := t.get_size()
		var k := minf((size.y - 110.0) / ts.y, 1.12)
		if ts.x * k > size.x * 1.16:      # wings and staffs may leave the window, the body may not
			k = size.x * 1.16 / ts.x
		pic.size = ts * k
		pic.position = Vector2((size.x - pic.size.x) * 0.5, maxf(18.0, (size.y - 84.0 - pic.size.y)))
		pic.modulate = Color(0.5, 0.5, 0.56) if dim else Color.WHITE
		pic.material = Skins.picture(Skins.domain_of(id))
		win.add_child(pic)
		if not GameSettings.reduce_motion:   # it steps in, then breathes
			pic.pivot_offset = Vector2(pic.size.x * 0.5, pic.size.y)
			pic.position.x -= 18.0
			pic.modulate.a = 0.0
			var tw := pic.create_tween().set_parallel()
			tw.tween_property(pic, "modulate:a", 1.0, 0.18)
			tw.tween_property(pic, "position:x", pic.position.x + 18.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			var br := pic.create_tween().set_loops()
			br.tween_property(pic, "scale", Vector2(1.0, 1.008), 1.7).set_trans(Tween.TRANS_SINE)
			br.tween_property(pic, "scale", Vector2.ONE, 1.7).set_trans(Tween.TRANS_SINE)
	var fall := TextureRect.new()
	fall.texture = UiSkin.tex("shade_top")
	fall.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fall.flip_v = true
	fall.position = Vector2(4, size.y * 0.52)
	fall.size = Vector2(size.x - 8.0, size.y * 0.48 - 4.0)
	fall.self_modulate = Color(1, 1, 1, 1.2)
	fall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win.add_child(fall)
	var rim := Panel.new()
	rim.set_anchors_preset(Control.PRESET_FULL_RECT)
	rim.add_theme_stylebox_override("panel", UiSkin.card_frame(frame))
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win.add_child(rim)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 20
	box.offset_right = -20
	box.offset_top = 16
	box.offset_bottom = -18
	box.alignment = BoxContainer.ALIGNMENT_END
	box.add_theme_constant_override("separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win.add_child(box)
	return box


static func centred(parent: Node, text: String, fs: int, col: Color, display := false, width := 0.0) -> Label:
	var l := UiKit.label(parent, text, fs, col, display)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_outline_color", Color(0.03, 0.015, 0.01, 0.92))
	l.add_theme_constant_override("outline_size", 7)
	if width > 0.0:
		UiKit.shrink(l, width)
	return l


## Five stars in a row, the ones won bright.
static func star_row(parent: Node, n: int, s: float = 30.0) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 0)
	parent.add_child(row)
	for i in 5:
		var p := UiKit.picture(Icons.res("ui_star"), s)
		p.modulate = Color.WHITE if i < n else Color(0.17, 0.14, 0.13, 0.95)
		row.add_child(p)
	return row


## A bar with words on it.
static func bar(parent: Node, have: float, need: float, words: String, h: float = 26.0, fs: int = 20) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.max_value = maxf(1.0, need)
	b.value = have
	b.custom_minimum_size = Vector2(0, h)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(b)
	if words != "":
		var l := UiKit.label(b, words, fs)
		l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02))
		l.add_theme_constant_override("outline_size", 7)
	return b


## A picture and a number on a sunken plate: what sentences used to say.
static func fact(parent: Node, icon: Texture2D, words: String, col: Color = Color(1.0, 0.95, 0.85), hold: Variant = null, fs: int = 23) -> Label:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiSkin.tray("slot", 10.0, 4.0))
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	if icon:
		h.add_child(UiKit.picture(icon, 34))
	var l := UiKit.label(h, words, fs, col)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if hold != null:
		HoldCard.on(p, hold)
	return l


## A part's name over a thin rule.
static func section(parent: Node, text: String, fs: int = 24) -> Label:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	var l := UiKit.label(row, text, fs, UiKit.GOLD, true)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var line := UiSkin.rule(row, 16.0)
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.stretch_mode = TextureRect.STRETCH_SCALE
	return l


## How tall the body of a panel may be under its title (and a row of tabs), so that the panel itself does not scroll.
static func body_room(w: Node, above: float) -> float:
	return clampf(UiKit.panel_room(w._panel) - (76.0 if w._tight else 92.0) - above - (6.0 if w._tight else 0.0), 380.0, 760.0)


## The tabs over the god's and the champions' pages.
static func _tabs(w: Node, on: String) -> void:
	var row: HBoxContainer = w._row(10)
	for t in [["champions", "Champions", "ui_star", w._heroes_panel], ["god", "Your god", "ui_god", w._god_panel]]:
		var b: Button = w._button(row, t[1], t[3])
		b.icon = Icons.res(t[2])
		b.set_meta("tab", true)
		b.custom_minimum_size = Vector2(250, 60)
		b.add_theme_font_size_override("font_size", 23)
		b.add_theme_constant_override("icon_max_width", 38)
		choose(b, t[0] == on)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)
	fact(row, Icons.res("ui_sigil"), str(Game.sigils), Color(0.90, 0.78, 1.0), {"title": "Sigils", "icon": Icons.res("ui_sigil"),
			"lines": ["They recruit champions and raise their stars."]})
	fact(row, Icons.res("ui_relic"), str(Game.relics), Color(1.0, 0.90, 0.66), {"title": "Relics", "icon": Icons.res("ui_relic"),
			"lines": ["The Forge makes champions' gear of them, with Ore."]})


## A tab or a choice that is on: the lit plate.
static func choose(b: Button, on: bool) -> void:
	if not on:
		return
	b.add_theme_stylebox_override("normal", UiSkin.plate("button_pressed", 26.0, 10.0))
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_outline_color", Color(0.26, 0.10, 0.01, 0.9))


# ------------------------------------------------------------------------------------------------------ the champions

static func heroes(w: Node) -> void:
	w._clear_panel()
	w._panel_site = ""
	w.selected_march = -1
	w._title("Your god and champion", "gods")
	_tabs(w, "champions")
	if picked == "" or not UnitDefs.CHAMPIONS.has(picked):
		picked = Game.champion if Game.champion != "" else UnitDefs.CHAMPION_ORDER[0]
	var body: HBoxContainer = w._row(18)
	var room := body_room(w, 86.0)
	_side(w, body, room)
	# the gallery: yours first, then the others; it scrolls beside the figure, which stays
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.scroll_deadzone = 16
	sc.name = "Gallery"
	sc.custom_minimum_size = Vector2(w._w - SIDE_W - 18.0, room)
	body.add_child(sc)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	sc.add_child(col)
	var gw: float = w._w - SIDE_W - 18.0 - 12.0
	var cols := maxi(4, int((gw + 8.0) / 166.0))
	var cw := floorf((gw - 8.0 * (cols - 1)) / cols)
	var own := UnitDefs.CHAMPION_ORDER.filter(func(c): return Game.champs.has(c))
	own.sort_custom(func(a, b): return a == Game.champion or (b != Game.champion and int(Game.champs[a]["lv"]) > int(Game.champs[b]["lv"])))
	var rest := UnitDefs.CHAMPION_ORDER.filter(func(c): return not Game.champs.has(c))
	rest.sort_custom(func(a, b):      # your god's own first
		var ka: bool = UnitDefs.CHAMPIONS[a]["domain"] == Game.domain
		var kb: bool = UnitDefs.CHAMPIONS[b]["domain"] == Game.domain
		return ka and not kb if ka != kb else UnitDefs.CHAMPION_ORDER.find(a) < UnitDefs.CHAMPION_ORDER.find(b))
	for part in [["In your service", own], ["To recruit", rest]]:
		if part[1].is_empty():
			continue
		section(col, part[0], 22)
		var grid := GridContainer.new()
		grid.columns = cols
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		col.add_child(grid)
		for c in part[1]:
			_card(w, grid, c, Vector2(cw, floorf(cw * 1.25)))
	w._panel.visible = true


static func _card(w: Node, parent: Node, c: String, size: Vector2) -> PortraitCard:
	var cd: Dictionary = UnitDefs.CHAMPIONS[c]
	var mine: bool = Game.champs.has(c)
	var b := PortraitCard.make(parent, c, c, size, func(): _tap(w, c))
	b.frame = PortraitCard.RARITY[cd["rarity"]]
	b.emblem = Icons.domain(cd["domain"])
	b.dim = not mine
	b.chosen = c == picked
	if mine:
		b.stars = int(Game.champs[c]["stars"])
		b.mark = Lang.f("Lv %d", int(Game.champs[c]["lv"]))
		if c == Game.champion:
			b.mark_col = Color(1.0, 0.84, 0.36)
	else:
		b.foot = str(Champions.RECRUIT[cd["rarity"]])
		b.foot_icon = Icons.res("ui_sigil")
		b.foot_col = Color(0.92, 0.82, 1.0) if Game.sigils >= int(Champions.RECRUIT[cd["rarity"]]) else Color(1.0, 0.62, 0.52)
	HoldCard.on(b, Details.champion.bind(c))
	return b


## A tap on a card: one of yours leads from now on (as before), any other shows itself with its price.
static func _tap(w: Node, c: String) -> void:
	picked = c
	if Game.champs.has(c) and c != Game.champion:
		if Game.champion_home:
			Game.champion = c
			if Game.second == c and Game.second_home:
				Game.second = ""
		else:
			w._refuse("Your champion is away with a march.")
	_again(w)


## The gallery again with its scroll where it was.
static func _again(w: Node) -> void:
	var old: Node = w._panel_box.find_child("Gallery", true, false)
	var at: int = old.scroll_vertical if old is ScrollContainer else 0
	heroes(w)
	var now: Node = w._panel_box.find_child("Gallery", true, false)
	if now is ScrollContainer:
		(func():
			if is_instance_valid(now):
				now.scroll_vertical = at).call_deferred()


## The champion at the side: figure, name, rarity, stars, level, and what can be done with him.
static func _side(w: Node, parent: Node, room: float) -> void:
	var id := picked
	var cd: Dictionary = UnitDefs.CHAMPIONS[id]
	var mine: bool = Game.champs.has(id)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(SIDE_W, 0)
	col.add_theme_constant_override("separation", 8)
	parent.add_child(col)
	var acts := 136.0      # two rows of buttons under the window
	var foot := stand(col, id, cd["domain"], Vector2(SIDE_W, room - acts - 8.0), PortraitCard.RARITY[cd["rarity"]])
	HoldCard.on(foot.get_parent(), Details.champion.bind(id))
	(foot.get_parent() as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	_who(foot, id)
	if mine:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		col.add_child(row)
		var ob := OptionButton.new()
		ob.name = "Second"
		ob.add_theme_font_size_override("font_size", 20)
		ob.custom_minimum_size = Vector2(SIDE_W, 64)
		ob.clip_text = true
		ob.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE   # a hold shows its details, not the list
		ob.add_item("No second champion")
		ob.set_item_metadata(0, "")
		for cid in UnitDefs.CHAMPION_ORDER:
			if Game.champs.has(cid) and cid != Game.champion:
				ob.add_item(Lang.f("Second: %s (Lv%d)", [cid, int(Game.champs[cid]["lv"])]))
				ob.set_item_metadata(ob.item_count - 1, cid)
				if cid == Game.second:
					ob.select(ob.item_count - 1)
		var fs := 20
		while fs > 13 and ob.get_theme_font("font").get_string_size(ob.atr(ob.text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > SIDE_W - 96.0:
			fs -= 1
		ob.add_theme_font_size_override("font_size", fs)
		ob.disabled = not Game.second_home or ob.item_count < 2
		HoldCard.on(ob, {"title": "Second champion", "icon": Icons.res("ui_star"), "lines": [
				Lang.t("Fights beside your lead champion with its own strength and skill."),
				Lang.t("The march's bonuses, talents and gear still come from the lead.")]})
		ob.item_selected.connect(func(i):
			var why := Game.set_second(ob.get_item_metadata(i))
			if why != "":
				w._refuse(why)
			_again(w))
		row.add_child(ob)
		var tb: Button = w._button(col, "Train champion", func(): w._champion_panel(id))
		tb.custom_minimum_size = Vector2(SIDE_W, 64)
		tb.add_theme_font_size_override("font_size", 24)
		tb.set_meta("fit_w", SIDE_W)
		return
	var cost: int = Champions.RECRUIT[cd["rarity"]]
	var words := UiKit.label(col, Lang.f("%s: %s", [cd["skill_name"], Details.skill_text(cd["skill"], UnitDefs.RARITY[cd["rarity"]])]), 20, Color(0.93, 0.88, 0.80))
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.custom_minimum_size = Vector2(SIDE_W, 60)
	words.clip_text = true
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var rb: Button = w._button(col, Lang.f("Recruit: %d Sigils", cost), func():
		var why := Game.recruit(id)
		if why != "":
			SfxBus.play("error")
			w._show_toast(why)
		else:
			SfxBus.play("champion")
			w._show_toast(Lang.f("%s joins you.", cd["name"]))
			_again(w))
	rb.icon = Icons.res("ui_sigil")
	rb.add_theme_constant_override("icon_max_width", 40)
	rb.set_meta("fit_w", SIDE_W)
	rb.custom_minimum_size = Vector2(SIDE_W, 64)
	rb.add_theme_font_size_override("font_size", 24)
	if Game.sigils >= cost:
		rb.set_meta("primary", true)


## Name, rarity and domain, stars, level.
static func _who(foot: Node, id: String) -> void:
	var cd: Dictionary = UnitDefs.CHAMPIONS[id]
	var room := SIDE_W - 48.0
	centred(foot, cd["name"], 28, UiKit.GOLD, true, room)
	var kin: bool = cd["domain"] == Game.domain
	centred(foot, Lang.f("%s, %s", [cd["rarity"], UnitDefs.DOMAINS[cd["domain"]]["name"]]) + ("  ·  " + Lang.t("Kinship") if kin else ""), 21,
			(PortraitCard.RARITY[cd["rarity"]] as Color).lightened(0.25), false, room)
	if Game.champs.has(id):
		var c: Dictionary = Game.champs[id]
		star_row(foot, int(c["stars"]), 32.0)
		var lead := Lang.t("Leads your marches") if id == Game.champion else (Lang.t("Second champion") if id == Game.second else "")
		centred(foot, Lang.f("Level %d", int(c["lv"])) + ("  ·  " + lead if lead != "" else ""), 21, Color(0.95, 0.91, 0.83), false, room)


## A champion's page: the figure at the side; level, stars and gear, or the talents.
static func champion(w: Node, id: String, tab: String) -> void:
	if not Game.champs.has(id):
		return
	w._clear_panel()
	w._panel_site = ""
	picked = id
	var cd: Dictionary = UnitDefs.CHAMPIONS[id]
	var c: Dictionary = Game.champs[id]
	w._title(cd["name"], "gods")
	var tabs: HBoxContainer = w._row(10)
	var back: Button = w._button(tabs, "Back", w._heroes_panel)
	back.custom_minimum_size = Vector2(150, 60)
	back.add_theme_font_size_override("font_size", 23)
	for tb in [["growth", "Level, stars, gear"], ["talents", Lang.f("Talents (%d)", Champions.talent_points(c))]]:
		var b: Button = w._button(tabs, tb[1], func(): w._champion_panel(id, tb[0]))
		b.custom_minimum_size = Vector2(300, 60)
		b.add_theme_font_size_override("font_size", 22)
		b.set_meta("fit_w", 300.0)
		choose(b, tb[0] == tab)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(gap)
	for f in [["ui_sigil", str(Game.sigils), Color(0.90, 0.78, 1.0)], ["ui_relic", str(Game.relics), Color(1.0, 0.90, 0.66)], ["ore", UiKit.short(int(Game.resources["ore"])), Color(1.0, 0.85, 0.7)]]:
		fact(tabs, Icons.res(f[0]), f[1], f[2])
	var body: HBoxContainer = w._row(18)
	var room := body_room(w, 86.0)
	var foot := stand(body, id, cd["domain"], Vector2(SIDE_W, room), PortraitCard.RARITY[cd["rarity"]])
	(foot.get_parent() as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	HoldCard.on(foot.get_parent(), Details.champion.bind(id))
	_who(foot, id)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 7)
	var cw: float = w._w - SIDE_W - 18.0
	col.custom_minimum_size = Vector2(cw, 0)
	body.add_child(col)
	if tab == "talents":
		_talents(w, col, id, cw)
	else:
		_growth(w, col, id, cw)
		var bio := String(SagaText.BIO.get(id, ""))
		if room > 700.0 and bio != "":      # his story, where there is room for it
			UiSkin.rule(col)
			_wrap(col, bio, 22, Color(0.86, 0.79, 0.67), cw)
	w._panel.visible = true


static func _wrap(parent: Node, t: String, fs: int, col: Color, width: float) -> Label:
	var l := UiKit.label(parent, t, fs, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(width, 0)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l


## A row of a list on its tray.
static func tray(parent: Node, name := "row", gap := 12, tint := Color.WHITE) -> HBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiSkin.tray(name, 12.0, 2.0 if tight else 6.0, tint))
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	return h


static func _growth(w: Node, col: VBoxContainer, id: String, cw: float) -> void:
	var cd: Dictionary = UnitDefs.CHAMPIONS[id]
	var c: Dictionary = Game.champs[id]
	var pw := Game.champ_power(id)
	var big: bool = cw > 760.0
	# strength and level
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	col.add_child(top)
	fact(top, Icons.res("ui_wounded"), "x%s" % Lang.num("%.2f" % pw["hp"]), Color.WHITE, {"title": "Health", "lines": [Lang.f("x%s of a new champion's, with gear, stars and level.", Lang.num("%.2f" % pw["hp"]))]})
	fact(top, Icons.res("ui_attack"), "x%s" % Lang.num("%.2f" % pw["dmg"]), Color.WHITE, {"title": "Damage", "lines": [Lang.f("x%s of a new champion's, with gear, stars and level.", Lang.num("%.2f" % pw["dmg"]))]})
	if int(c["lv"]) < Champions.MAX_LV:
		var need := Champions.xp_need(int(c["lv"]))
		var xb := bar(top, int(c["xp"]), need, Lang.f("XP %d / %d to level %d", [int(c["xp"]), need, int(c["lv"]) + 1]), 34.0, 21)
		HoldCard.on(xb, {"title": "Level", "lines": ["Champions learn by leading battles: more for wins and harder Hollow."]})
		xb.mouse_filter = Control.MOUSE_FILTER_STOP
	var sk := tray(col, "row", 12)
	sk.add_child(UiKit.picture(Icons.domain(cd["domain"]), 46))
	_wrap(sk, Lang.f("%s: %s", [cd["skill_name"], Details.skill_text(cd["skill"], UnitDefs.RARITY[cd["rarity"]])]), 22, Color(1.0, 0.95, 0.86), cw - 96.0)
	# stars and what they open
	var sh := HBoxContainer.new()
	sh.add_theme_constant_override("separation", 14)
	col.add_child(sh)
	section(sh, "Stars").get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if int(c["stars"]) < Champions.MAX_STARS:
		var cost: int = Champions.STAR_COST[int(c["stars"])]
		var sb: Button = w._button(sh, Lang.f("Star up: %d Sigils", cost), func():
			var why := Game.star_up(id)
			SfxBus.play("error" if why != "" else "stage_up")
			if why != "":
				w._show_toast(why)
			w._champion_panel(id))
		sb.custom_minimum_size = Vector2(300, 60)
		sb.add_theme_font_size_override("font_size", 22)
		sb.set_meta("fit_w", 330.0)
		if Game.sigils < cost:
			sb.set_meta("bare_primary", true)
	var pr := HBoxContainer.new()
	pr.add_theme_constant_override("separation", 8)
	col.add_child(pr)
	for st in Champions.PASSIVES:
		var got: bool = int(c["stars"]) >= st
		var cell := tray(pr, "row_gold" if got else "slot", 8)
		(cell.get_parent() as Control).custom_minimum_size = Vector2(floorf((cw - 16.0) / 3.0), 0)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		cell.add_child(v)
		var hr := HBoxContainer.new()
		hr.add_theme_constant_override("separation", 4)
		v.add_child(hr)
		for i in st:
			var p := UiKit.picture(Icons.res("ui_star"), 20)
			p.modulate = Color.WHITE if got else Color(0.4, 0.38, 0.37)
			hr.add_child(p)
		var tw := floorf((cw - 16.0) / 3.0) - 26.0
		var nm := UiKit.label(v, Champions.PASSIVES[st]["name"], 21, Color(1.0, 0.92, 0.72) if got else Color(0.76, 0.72, 0.66))
		UiKit.shrink(nm, tw)
		_wrap(v, Champions.PASSIVES[st]["text"], 19 if big else 18, Color(0.95, 0.91, 0.84) if got else Color(0.70, 0.67, 0.62), tw)
	# gear
	var gh := section(col, "Gear")
	UiKit.label(gh.get_parent(), Lang.f("Forge level %d", Game.level("forge")), 20, Color(0.80, 0.75, 0.68)).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for slot in Champions.SLOTS:
		var t := int(c["gear"][slot])
		var row := tray(col, "row", 12)
		HoldCard.on(row.get_parent(), Details.gear.bind(id, slot))
		row.add_child(UiKit.picture(Icons.res({"weapon": "ui_attack", "armor": "ui_defend", "charm": "ui_relic"}[slot]), 50))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(v)
		var name_l := UiKit.label(v, Lang.f("%s: %s", [Champions.SLOT_NAME[slot], Lang.f("%s tier %d", [Champions.TIER_NAME[t], t]) if t > 0 else "none"]), 23,
				Color(1.0, 0.95, 0.85) if t > 0 else Color(0.82, 0.78, 0.72))
		var room := cw - 24.0 - 62.0 - (280.0 if t < 5 else 0.0) - 24.0
		UiKit.shrink(name_l, room)
		var sub := UiKit.label(v, Champions.SLOT_TEXT[slot], 19, Color(0.84, 0.79, 0.70))
		UiKit.shrink(sub, room)
		if t < 5:
			var cost := Champions.gear_cost(t + 1)
			var pay := HBoxContainer.new()
			pay.add_theme_constant_override("separation", 3)
			pay.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			pay.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(pay)
			for e in [["ui_relic", int(cost["relics"]), Game.relics], ["ore", int(cost["ore"]), int(Game.resources["ore"])]]:
				pay.add_child(UiKit.picture(Icons.res(e[0]), 28))
				UiKit.label(pay, UiKit.short(e[1]), 21, Color(0.95, 0.91, 0.84) if e[2] >= e[1] else Color(1.0, 0.55, 0.45)).size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var b: Button = w._button(row, "Forge", func():
				var why := Game.forge_gear(id, slot)
				SfxBus.play("error" if why != "" else "forge")
				if why != "":
					w._show_toast(why)
				w._champion_panel(id))
			b.icon = Icons.res("ui_build")
			b.name = "Forge_" + slot
			b.add_theme_constant_override("icon_max_width", 32)
			b.custom_minimum_size = Vector2(150, 60)
			b.set_meta("fit_w", 160.0)
			b.add_theme_font_size_override("font_size", 21)


## The three powers of the god: ready, waiting or still to come. A tap goes to where they are cast.
static func _god_powers(w: Node, col: VBoxContainer, cw: float) -> void:
	section(col, "Powers")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	col.add_child(row)
	var n: int = Divine.ORDER[Game.domain].size()
	for id in Divine.ORDER[Game.domain]:
		var p: Dictionary = Divine.POWERS[id]
		var st := Game.power_state(id)
		var pw := floorf((cw - 10.0 * (n - 1)) / n)
		var b: Button = w._button(row, p["name"], w._powers_panel)
		b.set_meta("bare", true)
		b.icon = Icons.power(id)
		b.add_theme_constant_override("icon_max_width", 62)
		b.add_theme_constant_override("h_separation", 12)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(pw, 82)
		for s in ["normal", "hover", "disabled"]:
			b.add_theme_stylebox_override(s, UiSkin.tray("row_gold" if st == "ready" else ("row" if st == "wait" else "slot"), 10.0, 8.0))
		b.add_theme_stylebox_override("pressed", UiSkin.tray("row_gold", 10.0, 8.0))
		b.add_theme_color_override("font_color", Color(1.0, 0.92, 0.72) if st == "ready" else Color(0.78, 0.74, 0.68))
		if st == "locked":
			b.add_theme_color_override("icon_normal_color", Color(0.42, 0.42, 0.46))
		var fs := 21
		while fs > 13 and UiKit.display_font_kept().get_string_size(Lang.t(b.text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > pw - 100.0:
			fs -= 1
		b.add_theme_font_size_override("font_size", fs)
		HoldCard.on(b, Details.power.bind(id))


## Talents: one point a level from level 10; Field talents help the marches this champion leads, Garrison and
## Gathering talents help your city while this is your lead champion.
static func _talents(w: Node, col: VBoxContainer, id: String, cw: float) -> void:
	var c: Dictionary = Game.champs[id]
	_wrap(col, Lang.f("%d talent [point|points] to spend%s.", [
			Champions.talent_points(c), "" if int(c["lv"]) >= Champions.TALENT_FROM else Lang.f(" (from level %d)", Champions.TALENT_FROM)]) + " " +
			Lang.t("Field: marches this champion leads. Garrison and Gathering: your city, while this is your lead champion."), 21, Color(0.90, 0.86, 0.78), cw)
	for path in Champions.PATHS:
		section(col, Champions.PATH_NAME[path], 22)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		col.add_child(row)
		for t in Champions.TALENTS:
			var td: Dictionary = Champions.TALENTS[t]
			if td["path"] != path:
				continue
			var rk := int(c.get("talents", {}).get(t, 0))
			var tw := floorf((cw - 24.0) / 4.0)
			var b: Button = w._button(row, Lang.f("%s %d/%d\n%s", [td["name"], rk, Champions.TALENT_MAX, td["text"]]), func():
				var why := Game.learn_talent(id, t)
				SfxBus.play("error" if why != "" else "claim")
				if why != "":
					w._show_toast(why)
				w._champion_panel(id, "talents"))
			b.custom_minimum_size = Vector2(tw, 104)
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.set_meta("bare", true)
			b.add_theme_font_override("font", ThemeDB.fallback_font)
			var st := UiSkin.tray("row_gold" if rk > 0 else "row", 10.0, 8.0)
			for s in ["normal", "hover", "disabled"]:
				b.add_theme_stylebox_override(s, st)
			b.add_theme_stylebox_override("pressed", UiSkin.tray("row_gold", 10.0, 8.0))
			b.add_theme_font_size_override("font_size", 20 if cw > 900.0 else 18)
			UiKit.wrap_text(b, tw)
			HoldCard.on(b, Details.talent.bind(id, t))
			b.add_theme_color_override("font_color", Color(1.0, 0.95, 0.84) if rk > 0 else Color(0.88, 0.84, 0.77))
	var close := HBoxContainer.new()
	col.add_child(close)
	var rb: Button = w._button(close, "Reset talents (50 Ichor)", func():
		var why := Game.reset_talents(id)
		SfxBus.play("error" if why != "" else "click")
		if why != "":
			w._show_toast(why)
		w._champion_panel(id, "talents"))
	rb.custom_minimum_size = Vector2(380, 60)
	rb.add_theme_font_size_override("font_size", 22)


# ------------------------------------------------------------------------------------------------------ the god

## The god's page: how he stands now, the five stages on one road, his domain (while it can change) and the two bodies.
static func god(w: Node) -> void:
	w._clear_panel()
	w._panel_site = ""
	w.selected_march = -1
	w._title("Your god and champion", "gods")
	_tabs(w, "god")
	var dm: Dictionary = UnitDefs.DOMAINS[Game.domain]
	var st := Game.stage()
	var body: HBoxContainer = w._row(18)
	var room := body_room(w, 86.0)
	var foot := stand(body, Hud.god_picture(), Game.domain, Vector2(SIDE_W, room), (dm["col"] as Color).lightened(0.15))
	centred(foot, String(dm["god"]).get_slice(",", 0), 30, UiKit.GOLD, true, SIDE_W - 48.0)
	centred(foot, Game.god_name() if st > 0 else Game.stage_name(), 23, (dm["col"] as Color).lightened(0.35), false, SIDE_W - 48.0)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	var cw: float = w._w - SIDE_W - 18.0
	col.custom_minimum_size = Vector2(cw, 0)
	body.add_child(col)
	# the road of stages
	section(col, "Stages")
	var road := HBoxContainer.new()
	road.add_theme_constant_override("separation", 0)
	col.add_child(road)
	for i in 5:
		var v := VBoxContainer.new()
		v.custom_minimum_size = Vector2(floorf(cw / 5.0), 0)
		v.add_theme_constant_override("separation", 2)
		road.add_child(v)
		var d := clampf(cw / 5.0 - 34.0, 84.0, 122.0)
		var hold := Control.new()
		hold.custom_minimum_size = Vector2(0, d + 4.0)
		hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(hold)
		var x := (floorf(cw / 5.0) - d) * 0.5
		if i < 4:      # the road to the next one, gold as far as he has come
			var from := float(UnitDefs.STAGE_FAITH[i])
			var part := clampf((float(Game.faith_total) - from) / (float(UnitDefs.STAGE_FAITH[i + 1]) - from), 0.0, 1.0) if st == i else (1.0 if st > i else 0.0)
			var b := ProgressBar.new()
			b.show_percentage = false
			b.max_value = 1.0
			b.step = 0.001
			b.value = part
			b.position = Vector2(x + d - 6.0, d * 0.5 - 8.0)
			b.size = Vector2(floorf(cw / 5.0) - d + 14.0, 17.0)
			b.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hold.add_child(b)
		var id: String = ["seed_" + String(Game.domain), dm["sapling"], Game.god_body, Game.god_body + "_3", Game.god_body + "_4"][i]
		if i >= 2 and Game.god_body == "":
			id = String(dm["bodies"][0]) + ("_%d" % i if i > 2 else "")
		var p := Hud.round_portrait(hold, Icons.portrait(id), d - 14.0, Game.domain)
		p.position = Vector2(x + 7.0, 7.0)
		if i > st:
			p.modulate = Color(0.38, 0.38, 0.44)
		var ring := TextureRect.new()
		ring.texture = UiSkin.tex("ring_god")
		ring.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ring.position = Vector2(x - 3.0, -3.0)
		ring.size = Vector2(d + 6.0, d + 6.0)
		ring.modulate = Color(1.25, 1.15, 0.95) if i == st else (Color.WHITE if i < st else Color(0.5, 0.48, 0.46))
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hold.add_child(ring)
		var nm := centred(v, UnitDefs.STAGES[i], 21, UiKit.GOLD if i == st else Color(0.88, 0.83, 0.75) if i < st else Color(0.66, 0.62, 0.57), true, floorf(cw / 5.0) - 8.0)
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var need := centred(v, UiKit.short(int(UnitDefs.STAGE_FAITH[i])) if i > 0 else "", 19, Color(0.86, 0.80, 0.68), false)
		need.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if st < 4:
		var next := int(UnitDefs.STAGE_FAITH[st + 1])
		bar(col, float(Game.faith_total) - float(UnitDefs.STAGE_FAITH[st]), float(next) - float(UnitDefs.STAGE_FAITH[st]),
				Lang.f("%d / %d Faith to %s", [Game.faith_total, next, UnitDefs.STAGES[st + 1]]), 34.0, 21)
	if Game.can_change_domain():      # stage 0: any of the five gods
		section(col, "Your god")
		var dr := HBoxContainer.new()
		dr.add_theme_constant_override("separation", 8)
		col.add_child(dr)
		for k in UnitDefs.DOMAIN_ORDER:
			var dd: Dictionary = UnitDefs.DOMAINS[k]
			var b: Button = w._button(dr, dd["name"], func():
				Game.set_domain(k)
				w._god_panel())
			b.custom_minimum_size = Vector2(floorf((cw - 32.0) / 5.0), 66)
			b.set_meta("fit_w", b.custom_minimum_size.x)
			b.icon = Icons.domain(k)
			b.set_meta("tab", true)
			b.add_theme_constant_override("icon_max_width", 42)
			b.add_theme_font_size_override("font_size", 22)
			HoldCard.on(b, Details.domain.bind(k))
			choose(b, k == Game.domain)
	section(col, "Awakened body")
	var bodies := HBoxContainer.new()
	bodies.add_theme_constant_override("separation", 10)
	col.add_child(bodies)
	for k in dm["bodies"]:
		var on: bool = k == Game.god_body
		var cell := tray(bodies, "row_gold" if on else "row", 12)
		var bw := floorf((cw - 10.0) * 0.5)
		(cell.get_parent() as Control).custom_minimum_size = Vector2(bw, 0)
		HoldCard.on(cell.get_parent(), Details.god_body.bind(k))
		var pc := PortraitCard.make(cell, k, UnitDefs.GODS[k]["name"], Vector2(132, 165), func(): _body(w, k))
		pc.frame = (dm["col"] as Color).lightened(0.2)
		pc.chosen = on
		pc.name_size = 18
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 6)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_child(v)
		var a := Divine.aspect(Game.domain, 2, maxi(0, (dm["bodies"] as Array).find(k)))
		_wrap(v, Lang.cap(Lang.t(a["text"])) + ".", 20, Color(1.0, 0.95, 0.86), bw - 132.0 - 40.0)
		var b: Button = w._button(v, "Chosen" if on else "Choose", func(): _body(w, k))
		b.custom_minimum_size = Vector2(minf(200.0, bw - 180.0), 60)
		b.set_meta("fit_w", bw - 172.0)
		b.add_theme_font_size_override("font_size", 22)
		b.disabled = on
	if room > 640.0 and not tight and not Game.can_change_domain():
		_god_powers(w, col, cw)
	w._panel.visible = true


static func _body(w: Node, k: String) -> void:
	if not Game.set_god_body(k):
		if k != Game.god_body:
			w._rebirth_modal(2, UnitDefs.GODS[k]["name"], w._god_panel)
		return
	if Game.voice_body() != "":
		SfxBus.voice("%s_greet_%s" % [Game.domain, k.to_lower()])
	w._god_panel()


# ------------------------------------------------------------------------------------------------------ troops to train

## One tier of a class on its card: how many are home, the price, Train 1 and 5, or what opens it.
## Returns [troop, home label, cost box, buttons, the price's room] for the panel's own refresh.
static func troop(w: Node, parent: Node, t: String, cw: float, ch: float) -> Array:
	var d: Dictionary = UnitDefs.TROOPS[t]
	var ok: bool = Game.unlocked(t)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiSkin.tray("row" if ok else "slot", 7.0, 7.0))
	p.custom_minimum_size = Vector2(cw, 0)
	parent.add_child(p)
	HoldCard.on(p, Details.troop.bind(t))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	var pc := PortraitCard.new()
	pc.pic = PortraitCard.picture_of(t)
	pc.title = Game.TROOP_NAME[t]
	pc.custom_minimum_size = Vector2(cw - 14.0, ch)
	pc.mark = Lang.f("T%d", int(d["tier"]))
	pc.dim = not ok
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.name_size = 22
	pc.frame = [Color(0.72, 0.62, 0.48), Color(0.62, 0.80, 0.56), Color(0.48, 0.70, 1.0), Color(0.80, 0.52, 1.0), Color(1.0, 0.74, 0.28)][int(d["tier"]) - 1]
	v.add_child(pc)
	var home := UiKit.label(pc, "", 23, Color(1.0, 0.95, 0.78))
	home.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	home.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	home.offset_right = -16
	home.offset_left = -16
	home.offset_top = 8
	home.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.01, 0.95))
	home.add_theme_constant_override("outline_size", 10)
	var cost := HFlowContainer.new()
	cost.alignment = FlowContainer.ALIGNMENT_CENTER
	cost.add_theme_constant_override("h_separation", 2)
	cost.add_theme_constant_override("v_separation", 0)
	cost.custom_minimum_size = Vector2(cw - 14.0, 30)
	cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(cost)
	var btns := []
	if ok:
		# side by side; one over the other where the word is too long for half the card
		var half := floorf((cw - 20.0) * 0.5)
		var word := UiKit.display_font_kept().get_string_size(Lang.f("Train %d", 5), HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		var over := word > half - 18.0
		var row: BoxContainer = VBoxContainer.new() if over else HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		v.add_child(row)
		var room := (cw - 14.0 if over else half) - 18.0
		for n in [1, 5]:
			var b := UiKit.small_button(row, Lang.f("Train %d", n), func():
				if Game.train(t, n) == 0:
					SfxBus.play("error")
					w._show_toast("Not enough resources." if Game.unlocked(t) else "Locked.")
				else:
					SfxBus.play("train"), Vector2(room + 18.0, 60), 21)
			var fs := 21
			while fs > 13 and UiKit.display_font_kept().get_string_size(Lang.t(b.text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
				fs -= 1
			b.add_theme_font_size_override("font_size", fs)
			if n == 5:
				b.set_meta("primary", true)
			UiKit.tight_plate(b, n == 5)
			btns.append(b)
	else:
		var lock := HBoxContainer.new()
		lock.alignment = BoxContainer.ALIGNMENT_CENTER
		lock.add_theme_constant_override("separation", 6)
		lock.custom_minimum_size = Vector2(0, 62)
		lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(lock)
		lock.add_child(UiKit.picture(Icons.res("ui_lock"), 34))
		var why := UiKit.label(lock, Details.unlock_text(t), 20, Color(0.86, 0.80, 0.70))
		why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		why.custom_minimum_size = Vector2(cw - 66.0, 0)
		why.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return [t, home, cost, btns, cw - 34.0]


# ------------------------------------------------------------------------------------------------------ pictures for sentences

## What something pays, as pictures and numbers (the same order as the sentence in world_map._loot_text).
static func loot_items(l: Dictionary) -> Array:
	var out := []
	for r in Game.RES:
		if int(l.get(r, 0)) > 0:
			out.append([Icons.res(r), UiKit.short(int(l[r])), Color(1.0, 0.95, 0.85)])
	for e in [["ichor", "ichor", Color(0.92, 0.80, 1.0)], ["sigils", "ui_sigil", Color(0.92, 0.80, 1.0)], ["relics", "ui_relic", Color(1.0, 0.90, 0.66)], ["dominion", "ui_crown", UiKit.GOLD]]:
		if int(l.get(e[0], 0)) > 0:
			out.append([Icons.res(e[1]), Lang.group(int(l[e[0]])), e[2]])
	for k in Game.SPEEDUPS:
		if int(l.get(k, 0)) > 0:
			out.append([Icons.res("speedup"), Lang.f("%d x %s", [int(l[k]), Lang.t(Missions.SPEEDUP_NAME.get(k, Game.SPEEDUP_NAME[k]))]), Color(1.0, 0.92, 0.75)])
	return out


static func loot(parent: Node, l: Dictionary, fs: int = 22, pic: float = 34.0, col: Color = Color.WHITE) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 14)
	f.add_theme_constant_override("v_separation", 2)
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	f.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(f)
	for e in loot_items(l):
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 4)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		f.add_child(h)
		h.add_child(UiKit.picture(e[0], pic))
		UiKit.label(h, e[1], fs, e[2] if col == Color.WHITE else col).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return f


## Who stands there: a small portrait for each kind and how many of them.
static func host(parent: Node, comp: Dictionary, foe: bool, d: float = 66.0) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 8)
	f.add_theme_constant_override("v_separation", 6)
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	f.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(f)
	var ids: Array = Game.TROOPS.filter(func(t): return int(comp.get(t, 0)) > 0) + comp.keys().filter(func(t): return UnitDefs.HOLLOW.has(t) and int(comp[t]) > 0)
	for t in ids:
		face(f, t, str(int(comp[t])), d, Color(0.35, 0.60, 0.72) if foe and UnitDefs.HOLLOW.has(t) else (Color(0.62, 0.20, 0.14) if foe else Color(0.16, 0.34, 0.66)),
				Details.troop.bind(t) if UnitDefs.TROOPS.has(t) else _foe.bind(t))
	return f


## The hold card of a kind of Hollow.
static func _foe(t: String) -> Dictionary:
	var d: Dictionary = UnitDefs.HOLLOW[t]
	return {"title": Lang.cap(Lang.t(UnitDefs.display_name(t)).trim_prefix("the ")), "icon": Icons.portrait(t),
			"stats": [["Health", int(d["hp"])], ["Damage", int(d["dmg"])], ["Defence", int(d["def"])], ["Speed", Lang.f("%.2f", d["speed"])]],
			"lines": ["The Hollow grow with the level of the place."]}


## One portrait in a small frame with a number at its foot.
static func face(parent: Node, id: String, n: String, d: float, field: Color, hold: Variant = null) -> Control:
	var c := Panel.new()
	c.custom_minimum_size = Vector2(d, d)
	c.add_theme_stylebox_override("panel", UiSkin.tray("slot", 0.0, 0.0, field.lightened(0.55)))
	if hold != null:
		HoldCard.on(c, hold)
	parent.add_child(c)
	var p := UiKit.picture(Icons.troop(id), d - 6.0)
	p.position = Vector2(3, 3)
	p.size = Vector2(d - 6.0, d - 6.0)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(p)
	if n != "":
		var l := UiKit.label(c, n, 21, Color(1.0, 0.96, 0.84))
		l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		l.offset_right = -5
		l.offset_bottom = 1
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		l.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.01, 0.95))
		l.add_theme_constant_override("outline_size", 9)
	return c
