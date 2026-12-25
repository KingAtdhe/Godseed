class_name ShopScreen
extends RefCounted
## The shop (GDD "Monetization and fair play"), the same over the world map and the city: offers, Ichor, the gods' looks, banners
## and trails, the Season Pass. It opens only when the player asks (the Shop medal, the Ichor in the top row, the menu): no pop-ups.
## Every offer shows all it gives; what costs Ichor also shows about how much money that is. Rules and state: Store, SeasonPass.
## `host` gives `_blockers` and `_hud` or `_ui` (scenes only: names Game).

const TABS := [["offers", "Offers", "ui_star"], ["ichor", "Ichor", "ichor"], ["looks", "Gods' looks", "ui_god"],
		["cloth", "Banners & trails", "ui_banner"], ["pass", "Season Pass", "ui_season"]]
const LILAC := Color(0.92, 0.80, 1.0)
const CREAM := Color(1.0, 0.95, 0.86)
const SOFT := Color(0.86, 0.80, 0.70)


static func open(host: Node, tab := "") -> void:
	if tab == "":
		tab = "pass" if not Game.pass_open().is_empty() else "offers"
	var layer: Node = host.get("_hud") if host.get("_hud") else host.get("_ui")
	var back := ColorRect.new()
	back.name = "Shop"
	back.color = Color(0.02, 0.012, 0.01, 0.72)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_STOP
	back.add_to_group(UiKit.CARDS)
	layer.add_child(back)
	host._blockers = host._blockers.filter(func(b): return is_instance_valid(b))
	host._blockers.append(back)
	SfxBus.play("panel_open")
	if Store.adult < 0:
		_age(host, back, tab)
		return
	_build(back, tab)
	var on_change := func():
		if is_instance_valid(back) and not back.is_queued_for_deletion():
			_build(back, back.get_meta("tab"))
	Store.changed.connect(on_change)
	var on_bought := func(_id: String, words: String):
		back.set_meta("news", Lang.f("%s: yours now. Thank you!", words))
		SfxBus.play("research")
		on_change.call()
	Store.bought.connect(on_bought)
	var on_failed := func(why: String):
		back.set_meta("news", Lang.t(why))
		on_change.call()
	Store.failed.connect(on_failed)
	back.tree_exiting.connect(func():
		Store.changed.disconnect(on_change)
		Store.bought.disconnect(on_bought)
		Store.failed.disconnect(on_failed))


## Once, before the first look: how old. Only "18 or older" or not is kept, on the phone.
static func _age(host: Node, back: Control, tab: String) -> void:
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.add_child(c)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(900, 0)
	card.add_theme_stylebox_override("panel", UiSkin.panel("panel_grand", 48.0))
	c.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 20)
	card.add_child(box)
	var t := UiKit.label(box, "How old are you?", 42, UiKit.GOLD, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var l := Gallery._wrap(box, "The shop asks once. For players under 18 it closes at 50 euros a month. Your answer stays on this phone.", 27, CREAM, 780)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
	for a in [["Under 18", 0], ["18 or older", 1]]:
		var b := UiKit.button(row, a[0], func():
			Store.adult = a[1]
			Store.save()
			back.queue_free()
			open(host, tab), 340, 80)
		b.set_meta("fit_w", 340.0)
	UiKit.appear(card, back)


# ------------------------------------------------------------------------------------------------------ the frame

static func _build(back: Control, tab: String) -> void:
	var first := not back.has_meta("tab")
	var keep := 0
	if back.get_meta("tab", "") == tab and back.has_node("Card"):
		var was: ScrollContainer = back.get_meta("scroll")
		keep = was.scroll_horizontal if tab == "pass" else was.scroll_vertical
	back.set_meta("tab", tab)
	for c in back.get_children():
		back.remove_child(c)
		c.queue_free()
	var view := back.get_viewport_rect().size
	var w := minf(1560.0, view.x - 60.0)
	var h := minf(940.0, view.y - 28.0)
	var card := PanelContainer.new()
	card.name = "Card"
	card.add_theme_stylebox_override("panel", UiSkin.panel("panel", 26.0))
	card.position = Vector2((view.x - w) * 0.5, (view.y - h) * 0.5)
	card.custom_minimum_size = Vector2(w, h)
	card.size = Vector2(w, h)
	back.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	card.add_child(box)
	var title := UiSkin.header(box, "Shop", "gods", 38, 84.0)
	UiKit.close_x(title, func():
		SfxBus.play("panel_close")
		back.queue_free())
	var cw := w - 60.0
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	box.add_child(tabs)
	var stock := 150.0
	var face := UiKit.display_font(700)      # each tab as wide as its word asks
	var need := TABS.map(func(t): return 100.0 + face.get_string_size(Lang.t(t[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x)
	var share: float = (cw - stock - 8.0 * TABS.size()) / need.reduce(func(a, n): return a + n, 0.0)
	for t in TABS:
		var tw := floorf(need[TABS.find(t)] * share)
		var b := UiKit.small_button(tabs, t[1], func():
			back.remove_meta("news")
			_build(back, t[0]), Vector2(tw, 62), 23)
		b.icon = Icons.res(t[2])
		b.add_theme_constant_override("icon_max_width", 36)
		b.set_meta("tab", true)
		b.add_theme_font_override("font", UiKit.display_font(700))
		_fit(b, tw)
		Gallery.choose(b, t[0] == tab)
		if t[0] == "pass" and not Game.pass_open().is_empty():
			(func(): if is_instance_valid(b): Hud.badge(b, str(Game.pass_open().size()), true, Vector2(b.size.x - 34.0, -8.0))).call_deferred()
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(gap)
	Gallery.fact(tabs, Icons.res("ichor"), UiKit.short(Game.ichor), LILAC)
	var room := h - 84.0 - 62.0 - 44.0 - 88.0
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(cw, room)
	sc.scroll_deadzone = 16
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if tab == "pass":
		sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	else:
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	back.set_meta("scroll", sc)
	match tab:
		"offers": _offers(back, box, sc, cw, room)
		"ichor": _ichor(back, box, sc, cw, room)
		"looks": _looks(back, box, sc, cw, room)
		"cloth": _cloth(back, box, sc, cw, room)
		"pass": _pass(back, box, sc, cw, room, keep)
	_foot(back, box, cw)
	if first:
		UiKit.appear(card, back)
	if keep > 0 and tab != "pass":
		(func(): if is_instance_valid(sc): sc.scroll_vertical = keep).call_deferred()


## The line at the foot: news of a purchase, else what kind of shop this is.
static func _foot(back: Control, box: Control, cw: float) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.custom_minimum_size = Vector2(0, 44)
	box.add_child(row)
	var words := ""
	var col := SOFT
	if back.has_meta("news"):
		words = back.get_meta("news")
		col = UiKit.GOLD
	elif Store.mode() == "test":
		words = Lang.t("Test build: nothing is charged.")
		col = Color(0.62, 0.90, 0.62)
	elif Store.mode() == "closed":
		words = Lang.t("Google Play does not answer. Try again later.")
	else:
		words = Lang.t("Paid through Google Play. No sale gives troops, resources, Faith or powers.")
	var l := UiKit.label(row, words, 22, col)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.clip_text = true
	l.name = "News"
	UiKit.shrink(l, cw - (240.0 if Store.can_restore() else 0.0))
	if Store.can_restore():
		var b := UiKit.small_button(row, "Restore purchases", Store.restore, Vector2(226, 60), 20)
		_fit(b, 226)


static func _fit(b: Button, w: float) -> void:
	b.set_meta("fit_w", w)
	var fs := b.get_theme_font_size("font_size")
	var room := w - 44.0 - (40.0 if b.icon else 0.0)
	var f := b.get_theme_font("font")
	while fs > 14 and f.get_string_size(b.atr(b.text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
		fs -= 1
	b.add_theme_font_size_override("font_size", fs)


## The price plate of a product: buys it, or says why not.
static func _price(back: Control, parent: Node, id: String, w: float, named := false) -> Button:
	var why := Store.blocked(id)
	var b := UiKit.small_button(parent, Store.price(id) if why == "" or why.begins_with("Under") else why, func():
		var no := Store.buy(id)
		if no != "":
			back.set_meta("news", Lang.t(no))
			_build(back, back.get_meta("tab")), Vector2(w, 68), 28)
	b.name = "Buy_" + id
	if why == "Yours already":
		b.text = "Yours already"
		b.disabled = true
	elif why != "" and not why.begins_with("Under"):
		b.text = "Closed"
		b.disabled = true
	else:
		if named:
			b.text = "%s  ·  %s" % [Lang.t(Store.PRODUCTS[id]["name"]), Store.price(id)]
		UiKit.primary(b)
		UiKit.tight_plate(b, true)
	_fit(b, w)
	return b


## An upright card on a tray: returns its column.
static func _card(parent: Node, w: float, h: float, gold := false) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiSkin.tray("row_gold" if gold else "row", 18.0, 16.0))
	p.custom_minimum_size = Vector2(w, h)
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	return v


static func _spring(v: Control) -> void:
	var s := Control.new()
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(s)


static func _name(v: Control, t: String, w: float, fs := 30) -> Label:
	var l := UiKit.label(v, t, fs, UiKit.GOLD, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.shrink(l, w)
	return l


## A picture with a glow behind it.
static func _art(v: Control, pic: Texture2D, h: float, size: float, glow: Color, n := 1) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(c)
	c.draw.connect(func():
		var mid := c.size * 0.5
		c.draw_texture_rect(UiSkin.tex("glow"), Rect2(mid - Vector2(h, h) * 0.75, Vector2(h, h) * 1.5), false, glow)
		for i in n:      # the more, the bigger the heap
			var row := 0 if n < 4 else (0 if i < n / 2 else 1)
			var per := n if n < 4 else (n / 2 if row == 0 else n - n / 2)
			var k := i if row == 0 else i - n / 2
			var s := size * (1.0 if n == 1 else (0.82 if n < 4 else 0.70))
			var at := mid + Vector2((k - (per - 1) * 0.5) * s * 0.62, (row - 0.5) * s * 0.42 if n >= 4 else 0.0)
			c.draw_texture_rect(pic, Rect2(at - Vector2(s, s) * 0.5, Vector2(s, s)), false))
	return c


# ------------------------------------------------------------------------------------------------------ offers

static func _offers(back: Control, box: Control, sc: ScrollContainer, cw: float, room: float) -> void:
	box.add_child(sc)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	sc.add_child(row)
	var w := floorf((cw - 28.0 - 10.0) / 3.0)
	for o in [["starter_pact", "ui_build", Color(1.0, 0.72, 0.35, 0.5), "Once for every Keeper.",
				["500 Ichor", "A second builder for 7 more days", "The banner Founder's copper"]],
			["temple_tithe", "ui_rites", Color(0.80, 0.55, 1.0, 0.5), "30 days. It ends by itself and never renews.",
				["100 Ichor every day, also for days you miss", "A second builder all the while", "Your city's output is collected for you while you play"]],
			["season_pass", "ui_season", Color(1.0, 0.86, 0.40, 0.5), "For this Age. Steps already climbed are paid at once.",
				["1120 Ichor and 24 hours of speed-ups over 30 steps", "Two banners and the trail Starlight", "The title Pilgrim of the Age"]]]:
		var on: bool = (o[0] == "temple_tithe" and Store.tithe_on()) or (o[0] == "season_pass" and not Store.season_pass.is_empty())
		var v := _card(row, w, room - 6.0, on)
		var iw := w - 40.0
		_art(v, Icons.res(o[1]), 150.0 if room > 645.0 else 112.0, 128.0 if room > 645.0 else 96.0, o[2])
		_name(v, Store.PRODUCTS[o[0]]["name"], iw)
		var under := Gallery._wrap(v, o[3], 21, SOFT, iw)
		under.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UiSkin.rule(v, 14.0)
		for line in o[4]:
			var r := HBoxContainer.new()
			r.add_theme_constant_override("separation", 10)
			r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			v.add_child(r)
			r.add_child(UiKit.picture(Icons.res("ui_check"), 30))
			Gallery._wrap(r, line, 23, CREAM, iw - 40.0)
		_spring(v)
		if o[0] == "temple_tithe" and Store.tithe_on():
			_name(v, Lang.f("%d [day|days] left", ceili(Store.tithe_left() / Store.DAY)), iw, 22)
		if o[0] == "season_pass":
			var see := UiKit.small_button(v, "See the steps", func(): _build(back, "pass"), Vector2(iw, 60), 22)
			_fit(see, iw)
		_price(back, v, o[0], iw)


# ------------------------------------------------------------------------------------------------------ Ichor

static func _ichor(back: Control, box: Control, sc: ScrollContainer, cw: float, room: float) -> void:
	var l := Gallery._wrap(box, Lang.f("1 Ichor finishes 1 minute of building, research or training, up to %d hours a week. It also buys banners, trails and a fresh start for talents.",
			Game.ICHOR_WEEK_MINS / 60), 22, CREAM, cw)
	l.size_flags_vertical = Control.SIZE_FILL
	sc.custom_minimum_size.y = room - 44.0
	box.add_child(sc)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	sc.add_child(grid)
	var w := floorf((cw - 28.0 - 14.0) / 3.0)
	var h := maxf(236.0, floorf((room - 58.0) * 0.5))
	for i in Store.PACKS.size():
		var id: String = Store.PACKS[i]
		var v := _card(grid, w, h)
		var n := int(Store.PRODUCTS[id]["ichor"])
		_art(v, Icons.res("ichor"), h - 166.0, minf(124.0, h - 160.0), Color(0.72, 0.36, 1.0, 0.25 + 0.07 * i), i + 1)
		_name(v, Lang.f("%s Ichor", Lang.group(n)), w - 40.0, 28)
		_price(back, v, id, w - 40.0)


# ------------------------------------------------------------------------------------------------------ the gods' looks

static func _looks(back: Control, box: Control, sc: ScrollContainer, cw: float, room: float) -> void:
	box.add_child(sc)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	sc.add_child(col)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	col.add_child(row)
	var w := floorf((cw - 40.0 - 12.0) / 5.0)
	var all := Skins.DEFS.keys().all(func(d): return Store.has("look:" + d))
	var foot := 0.0 if all else 92.0
	var order := UnitDefs.DOMAIN_ORDER.duplicate()
	order.erase(Game.domain)
	order.push_front(Game.domain)      # your own god first
	for d in order:
		var dm: Dictionary = UnitDefs.DOMAINS[d]
		var mine: bool = Store.has("look:" + d)
		var on: bool = mine and Store.wears.get(d, false)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 8)
		row.add_child(v)
		var pic: String = Hud.god_picture() if d == Game.domain and Game.stage() >= 2 else String(dm["bodies"][0])
		var tint := Skins.turn((dm["col"] as Color).lightened(0.15), d)
		var st := Gallery.stand(v, pic, d, Vector2(w, room - 158.0 - foot), tint)
		for r in st.get_parent().find_children("*", "TextureRect", false, false):    # the figure in the look, the hall in its own light
			if r.texture == Gallery.figure(pic) or r.texture == PortraitCard.picture_of(pic):
				r.material = Skins.picture(d, true)
		Gallery.centred(st, Skins.DEFS[d]["name"], 27, UiKit.GOLD, true, w - 44.0)
		Gallery.centred(st, String(dm["god"]).get_slice(",", 0), 21, CREAM, false, w - 44.0)
		var t := Gallery._wrap(v, Skins.DEFS[d]["text"], 19, SOFT, w)
		t.custom_minimum_size.y = 74.0
		t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if mine:
			var b := UiKit.small_button(v, "Take off" if on else "Put on", func(): Store.wear(d, not on), Vector2(w, 68), 25)
			if not on:
				UiKit.primary(b)
				UiKit.tight_plate(b, true)
			_fit(b, w)
		else:
			_price(back, v, "look_" + d, w)
	if not all:
		var r := Gallery.tray(col, "row_gold", 16)
		r.add_child(UiKit.picture(Icons.res("ui_star"), 48))
		var words := Gallery._wrap(r, "All five looks. Each dresses the god from Seed to Ascendant: both bodies, on the map, in the city and in battle. Looks only, no power.", 22, CREAM, cw - 420.0)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_price(back, r, "looks_all", 270.0)


# ------------------------------------------------------------------------------------------------------ banners, trails

static func _cloth(back: Control, box: Control, sc: ScrollContainer, cw: float, room: float) -> void:
	box.add_child(sc)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	sc.add_child(col)
	var h := maxf(262.0, floorf((room - 98.0) * 0.5))
	Gallery.section(col, "Trails behind your marches")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	var w := floorf((cw - 36.0 - 12.0) / 4.0)
	for id in Trails.DEFS:
		var d: Dictionary = Trails.DEFS[id]
		var on: bool = Store.trail_on == id
		var v := _card(row, w, h, on)
		var art := Control.new()
		art.custom_minimum_size = Vector2(0, h - 160.0)
		art.clip_contents = true
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(art)
		art.draw.connect(_draw_trail.bind(art, id))
		_name(v, d["name"], w - 40.0, 26)
		_choice(back, v, "trail:" + id, int(d["cost"]), on, func(): Store.set_trail("" if on else id), w - 40.0)
	Gallery.section(col, "Banners over your city and marches")
	row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	col.add_child(row)
	w = floorf((cw - 50.0 - 12.0) / 6.0)
	for id in Store.BANNERS:
		var on: bool = Game.banner == id
		var v := _card(row, w, h - 8.0, on)
		var art := Control.new()
		art.custom_minimum_size = Vector2(0, h - 160.0)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(art)
		art.draw.connect(_draw_banner.bind(art, Store.BANNER_COL[id]))
		_name(v, Store.BANNERS[id][0], w - 40.0, 23)
		_choice(back, v, "banner:" + id, int(Store.BANNERS[id][1]), on, func():
			Game.banner = "" if on else id
			Game.changed.emit()
			_build(back, "cloth"), w - 40.0)


## Fly it, take it off, buy it for Ichor, or where it is won.
static func _choice(back: Control, v: Control, what: String, cost: int, on: bool, use: Callable, w: float) -> void:
	if Store.has(what):
		var b := UiKit.small_button(v, "Take off" if on else "Use", use, Vector2(w, 60), 22)
		_fit(b, w)
		return
	if cost <= 0:
		var l := Gallery._wrap(v, "In the Starter Pact" if what == "banner:founder" else "In the Season Pass", 20, SOFT, w)
		l.custom_minimum_size.y = 60.0
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return
	var b2 := UiKit.small_button(v, Lang.f("%d Ichor", cost), func(): _spend(back, what, cost), Vector2(w, 60), 22)
	b2.icon = Icons.res("ichor")
	b2.add_theme_constant_override("icon_max_width", 32)
	b2.name = "Buy_" + what.replace(":", "_")
	UiKit.primary(b2)
	UiKit.tight_plate(b2, true)
	_fit(b2, w)


## Ichor for a look: asked once more, with what it is worth in money.
static func _spend(back: Control, what: String, cost: int) -> void:
	var id := what.get_slice(":", 1)
	var name: String = Trails.DEFS[id]["name"] if what.begins_with("trail:") else Store.BANNERS[id][0]
	var box := UiKit.modal(back, name, 760)
	var l := Gallery._wrap(box, Lang.f("%d Ichor, worth about %s. It is yours for good, in every Age.", [cost, Store.ichor_worth(cost)]), 26, CREAM, 640)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	box.add_child(row)
	var b := UiKit.button(row, "Buy", func():
		UiKit.close_modal(box)
		var why := Store.buy_look(what, cost)
		back.set_meta("news", Lang.t(why) if why != "" else Lang.f("%s: yours now. Thank you!", Lang.t(name)))
		if why == "":
			SfxBus.play("research")
			if what.begins_with("trail:"):
				Store.set_trail(id)
			else:
				Game.banner = id
				Game.changed.emit()
		_build(back, "cloth"), 280, 78)
	b.name = "Yes"
	UiKit.primary(b)
	UiKit.button(row, "Not now", func(): UiKit.close_modal(box), 280, 78)


static func _draw_trail(c: Control, id: String) -> void:
	var d: Dictionary = Trails.DEFS[id]
	var s := c.size
	c.draw_rect(Rect2(Vector2.ZERO, s), Color(0.10, 0.12, 0.07))
	var road := PackedVector2Array()
	for i in 21:
		var u := i / 20.0
		road.append(Vector2(s.x * u, s.y * (0.66 - 0.22 * sin(u * 3.4))))
	c.draw_polyline(road, Color(0.30, 0.25, 0.15), 30.0, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var spot := Trails._spot(id)
	for i in 46:
		var u := pow(rng.randf(), 0.75)      # thicker toward the marchers, at the right
		var at := Vector2(s.x * u, s.y * (0.66 - 0.22 * sin(u * 3.4))) + Vector2(rng.randf_range(-6, 6), rng.randf_range(-34, 8) * (1.3 - u))
		var k := rng.randf_range(16.0, 40.0) * (0.35 + 0.75 * u)
		c.draw_set_transform(at, rng.randf() * TAU)
		c.draw_texture_rect(spot, Rect2(Vector2(-k, -k) * 0.5, Vector2(k, k)), false, Color((d["b"] as Color).lerp(d["a"], u), 0.35 + 0.65 * u))
	c.draw_set_transform(Vector2.ZERO, 0.0)
	var men := Icons.res("ui_march")
	var ms := minf(76.0, s.y * 0.7)
	c.draw_texture_rect(men, Rect2(Vector2(s.x - ms - 8.0, s.y * 0.62 - ms * 0.62), Vector2(ms, ms)), false)


static func _draw_banner(c: Control, col: Color) -> void:
	var s := c.size
	var h := s.y - 6.0
	var w := minf(s.x * 0.62, h * 0.78)
	var x := (s.x - w) * 0.5
	c.draw_texture_rect(UiSkin.tex("glow"), Rect2(s * 0.5 - Vector2(h, h) * 0.7, Vector2(h, h) * 1.4), false, Color(col.lightened(0.3), 0.35))
	var n := 14
	for i in n:      # folds: a strip at a time, the light runs over them
		var u := float(i) / n
		var lit := 0.82 + 0.26 * sin(u * 9.0 + 0.6)
		var hang := 8.0 * sin(u * 3.1)
		var tail := h * (0.80 + 0.20 * absf(u + 0.5 / n - 0.5) * 2.0)
		c.draw_rect(Rect2(x + w * u, 12.0, w / n + 1.0, tail - 14.0 + hang * 0.3), Color(col.r * lit, col.g * lit, col.b * lit))
	c.draw_rect(Rect2(x, 14.0, w, 5.0), Color(UiKit.GOLD, 0.8))
	var crest := Icons.domain(Game.domain)
	var k := w * 0.58
	c.draw_texture_rect(crest, Rect2(x + (w - k) * 0.5, 24.0 + (h * 0.72 - k) * 0.4, k, k), false, Color(1, 1, 1, 0.95))
	c.draw_line(Vector2(x - 12.0, 9.0), Vector2(x + w + 12.0, 9.0), Color(0.36, 0.22, 0.12), 9.0, true)
	for e in [x - 14.0, x + w + 14.0]:
		c.draw_circle(Vector2(e, 9.0), 8.0, UiKit.GOLD.darkened(0.15))


# ------------------------------------------------------------------------------------------------------ the Season Pass

## What a gift is, for its cell: [picture, words, tint].
static func gift_face(g: Dictionary) -> Array:
	if g.has("own"):
		var id := String(g["own"]).get_slice(":", 1)
		if String(g["own"]).begins_with("trail:"):
			return [Icons.res("ui_star"), Lang.t(Trails.DEFS[id]["name"]), Color(1.0, 0.95, 0.8)]
		return [Icons.res("ui_banner"), Lang.t(Store.BANNERS[id][0]), (Store.BANNER_COL[id] as Color).lightened(0.45)]
	if g.has("title"):
		return [Icons.res("ui_crown"), Lang.f("%d Ichor and a title", int(g["ichor"])), Color.WHITE]
	var it: Array = Gallery.loot_items(g)
	return [it[-1][0], it[-1][1] if it.size() == 1 else it[-1][1] + "\n+ " + Lang.f("%d [Relic|Relics]", int(g["relics"])) if g.has("relics") else it[0][1], Color.WHITE]


static func _pass(back: Control, box: Control, sc: ScrollContainer, cw: float, room: float, keep: int) -> void:
	var have := not Store.season_pass.is_empty()
	var at := SeasonPass.step(Game.pass_points)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 18)
	box.add_child(top)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 6)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(left)
	var bw := 300.0
	Gallery.bar(left, Game.pass_points % SeasonPass.STEP if at < SeasonPass.STEPS else SeasonPass.STEP, SeasonPass.STEP,
			Lang.f("Step %d of %d", [at, SeasonPass.STEPS]) + ("   ·   %d / %d" % [Game.pass_points % SeasonPass.STEP, SeasonPass.STEP] if at < SeasonPass.STEPS else ""), 36.0, 23)
	Gallery._wrap(left, Lang.f("A Daily Rite gives %d points, all five of a day %d more, a milestone of the weekly event %d. A new Age starts anew.",
			[SeasonPass.RITE, SeasonPass.RITES, SeasonPass.EVENT]), 21, CREAM, cw - bw - (0.0 if have else 380.0) - 40.0)
	var open: Array = Game.pass_open()
	var claim := UiKit.small_button(top, Lang.f("Claim all (%d)", open.size()) if not open.is_empty() else Lang.t("Nothing to claim"), func():
		for o in Game.pass_open():
			Game.take_pass(o[0], o[1])
		SfxBus.play("claim")
		Game.save_game()
		_build(back, "pass"), Vector2(bw, 68), 24)
	claim.name = "ClaimAll"
	claim.disabled = open.is_empty()
	if not open.is_empty():
		UiKit.primary(claim)
		UiKit.tight_plate(claim, true)
	claim.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_fit(claim, bw)
	if not have:
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		top.add_child(v)
		_price(back, v, "season_pass", 380.0, true)
	var mid := HBoxContainer.new()
	mid.add_theme_constant_override("separation", 10)
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(mid)
	var ch := floorf((room - 110.0 - 58.0 - 34.0) * 0.5)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", 6)
	mid.add_child(names)
	for e in [["For everyone", ch, CREAM], ["", 58.0, CREAM], ["With the Pass", ch, UiKit.GOLD]]:
		var l := Gallery._wrap(names, e[0], 23, e[2], 150.0)
		l.custom_minimum_size.y = e[1]
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sc.custom_minimum_size = Vector2(cw - 160.0, ch * 2.0 + 58.0 + 30.0)
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_child(sc)
	var road := HBoxContainer.new()
	road.add_theme_constant_override("separation", 8)
	sc.add_child(road)
	const W := 142.0
	for n in range(1, SeasonPass.STEPS + 1):
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		road.add_child(v)
		for side in [false, null, true]:
			if side == null:
				var c := Control.new()
				c.custom_minimum_size = Vector2(W, 58)
				c.mouse_filter = Control.MOUSE_FILTER_IGNORE
				v.add_child(c)
				c.draw.connect(func():
					c.draw_line(Vector2(-8, 29), Vector2(W, 29), UiKit.GOLD if n <= at else Color(0.30, 0.24, 0.18), 8.0)
					c.draw_texture_rect(UiSkin.tex("gem"), Rect2(W * 0.5 - 29, 0, 58, 58), false, Color.WHITE if n <= at else Color(0.55, 0.52, 0.50)))
				var l := UiKit.label(c, str(n), 25, Color.WHITE if n <= at else SOFT, false)
				l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				l.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02))
				l.add_theme_constant_override("outline_size", 7)
				continue
			_cell(back, v, n, side, at, have, Vector2(W, ch))
	(func():
		if is_instance_valid(sc):
			sc.scroll_horizontal = keep if keep > 0 else int(maxf(0.0, (at - 2) * (W + 8.0)))).call_deferred()


static func _cell(back: Control, parent: Control, n: int, paid: bool, at: int, have: bool, size: Vector2) -> void:
	var g := SeasonPass.gift(n, paid)
	var got: bool = Game.pass_got.has(SeasonPass.key(n, paid))
	var ready: bool = n <= at and not got and (have or not paid)
	var b := Button.new()
	b.name = "Gift_%s" % SeasonPass.key(n, paid)
	b.custom_minimum_size = size
	b.focus_mode = Control.FOCUS_NONE
	b.set_meta("bare", true)
	for s in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(s, UiSkin.tray("row_gold" if ready or g.has("own") else "slot", 6.0, 6.0, Color.WHITE if ready or got or n <= at else Color(0.78, 0.76, 0.74)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	parent.add_child(b)
	b.pressed.connect(func():
		if ready:
			Game.take_pass(n, paid)
			SfxBus.play("claim")
			Game.save_game()
			_build(back, "pass"))
	b.mouse_filter = Control.MOUSE_FILTER_PASS      # a drag over it still moves the road
	var face := gift_face(g)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 2)
	b.add_child(v)
	var p := UiKit.picture(face[0], minf(74.0, size.y - 74.0))
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.modulate = face[2]
	v.add_child(p)
	var l := Gallery._wrap(v, face[1], 19, CREAM, size.x - 14.0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_constant_override("line_spacing", -3)
	if got or (paid and not have):
		var m := UiKit.picture(Icons.res("ui_check" if got else "ui_lock"), 34)
		m.position = Vector2(size.x - 38.0, 4.0)
		m.size = Vector2(34, 34)
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(m)
	if got:
		v.modulate = Color(0.55, 0.53, 0.52)
