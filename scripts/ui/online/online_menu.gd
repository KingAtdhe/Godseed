class_name OnlineMenu
extends RefCounted
## The small things of the online HUD: the menu behind the cog, the season card, finding a player, the shield's card, and the cards behind a long
## press on the top row.


static func open(h: OnlineHud) -> void:
	h.close_page()
	var box := h.modal("Menu", 900, "season")
	var flow := HFlowContainer.new()
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.add_theme_constant_override("h_separation", 12)
	flow.add_theme_constant_override("v_separation", 12)
	flow.custom_minimum_size = Vector2(800, 0)
	box.add_child(flow)
	for p in [["Your god", "ui_god", func(): OnlineGod.open(h)], ["Army", "ui_train", func(): OnlineArmy.open(h, "train")], ["Marches", "ui_march", func(): OnlineArmy.open(h, "marches")],
			["Mail", "ui_mail", func(): OnlineMail.open(h)], ["Alliance", "ui_banner", func(): OnlineAlliance.open(h)], ["Chat", "ui_horn", func(): OnlineChat.open(h)],
			["Find a player", "ui_scout", func(): find(h)], ["Season", "ui_season", func(): season(h)]]:
		Hud.medal(flow, p[0], Icons.res(p[1]), func():
			UiKit.close_modal(box)
			(p[2] as Callable).call(), 96.0, "medal", 150.0)
	UiSkin.rule(box)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 14)
	box.add_child(grid)
	for a in [["Resume", Callable()], ["Settings", func(): h.blockers.append(UiKit.settings_modal(h.cards).get_meta("backdrop"))],
			["Online account", func(): OnlineAccountCard.open(h.cards)], ["Leave the online world", func(): OnlineHud.leave_world(h.get_tree())]]:
		UiKit.button(grid, a[0], func():
			UiKit.close_modal(box)
			if (a[1] as Callable).is_valid():
				a[1].call(), 390, 78).set_meta("fit_w", 390.0)


# ------------------------------------------------------------------------------------------------------ the season

static func phase() -> Dictionary:
	var id := String(Online.season.get("phase", "awakening"))
	for p in Season.PHASES:
		if p["id"] == id:
			return p
	return Season.PHASES[0]


static func season(h: OnlineHud) -> void:
	var s: Dictionary = Online.season
	var box := h.modal(Lang.f("Season %d  ·  day %d of %d", [int(s.get("season", 1)), int(s.get("day", 1)), Season.LENGTH]), 1000, "season")
	var age: Dictionary = Season.AGES.get(String(s.get("age", "plenty")), Season.AGES["plenty"])
	var r := OnlineKit.row(box, 900, 76.0, true)
	OnlineKit.pic(r, Icons.res("ui_season"), 54)
	OnlineKit.two(r, age["name"], age["text"], 780.0)
	for p in Season.PHASES:
		var on: bool = p["id"] == String(s.get("phase", ""))
		var row := OnlineKit.row(box, 900, 58.0, on)
		OnlineKit.line(row, p["name"], 25, UiKit.GOLD if on else OnlineKit.SOFT, 480.0, true).custom_minimum_size.x = 500.0
		OnlineKit.line(row, Lang.f("Days %d to %d", [p["from"], p["to"]]), 23, OnlineKit.CREAM if on else OnlineKit.DIM, 340.0)
	OnlineKit.words(box, Lang.f("The Outer Passes open for everybody on day %d, the inner ones on day %d, the Godwell's Gates in Ascension.", [Season.OUTER_PASS_DAY, Season.INNER_DAY]), 23, OnlineKit.CREAM, 900.0, true)
	var l := UiKit.label(box, "", 24, Color(1.0, 0.86, 0.52))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	OnlineKit.clock(l, s.get("next", 0), "The next day begins in %s.")


static func day_card() -> Dictionary:
	return {"title": Lang.f("Day %d", int(Online.season.get("day", 1))), "sub": phase()["name"], "icon": Icons.res("ui_season"),
			"lines": [Lang.f("The next day begins in %s.", Season.clock(Online.left(Online.season.get("next", 0)))), "Every Keeper of this world lives in the same season."]}


# ------------------------------------------------------------------------------------------------------ the shield

static func shield(h: OnlineHud) -> void:
	var box := h.modal("Newcomer's shield", 900)
	var l := UiKit.label(box, "", 34, OnlineKit.GOOD, false)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	OnlineKit.clock(l, OnlineRules.part(Online.me, "who").get("shield", 0), "", "It is over.")
	OnlineKit.words(box, "Nobody can attack your city while it stands. It ends when its time is over, or the moment you attack another Keeper. Fields, lairs and scouts do not end it.", 26, OnlineKit.CREAM, 800, true)
	UiKit.button(box, "Close", func(): UiKit.close_modal(box), 300, 76).size_flags_horizontal = Control.SIZE_SHRINK_CENTER


# ------------------------------------------------------------------------------------------------------ finding a player

static func find(h: OnlineHud) -> void:
	OnlinePage.open(h, "Find a player", "library", _find, [], [], "", {"name": "", "hits": null}).most_w = 1200.0
	h.page.redo()


static func _find(p: OnlinePage) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	p.box.add_child(row)
	var e := OnlineKit.field(row, "The name, or how it begins", 16, p.w - 230.0)
	e.name = "Name"
	e.text = p.bag["name"]
	var go := func():
		p.bag["name"] = e.text.strip_edges()
		if p.bag["name"].length() < 2:
			p.hud.refuse("Write at least two letters.")
			return
		e.release_focus()
		Online.ask("find", {"name": p.bag["name"]}, func(ok: bool, d: Dictionary, _c: String):
			if ok and is_instance_valid(p):
				p.bag["hits"] = d.get("cities", [])
				p.redo(false))
	e.text_submitted.connect(func(_t: String): go.call())
	OnlineKit.act(row, "Search", go, 220.0, true, "ui_scout", 66.0, 24)
	p.room -= 74.0
	var col := p.column()
	var w := p.w - 14.0
	if p.bag["hits"] == null:
		OnlineKit.empty(col, "ui_scout", "Whom are you looking for?", w)
		return
	if (p.bag["hits"] as Array).is_empty():
		OnlineKit.empty(col, "ui_scout", "Nobody in this world goes by that name.", w)
	for c in p.bag["hits"]:
		player_row(p, col, c, w)


## A player as `find` gives him: his god, his name, his power; a tap opens his card.
static func player_row(p: OnlinePage, col: Node, c: Dictionary, w: float) -> void:
	var dm := OnlineRules.domain_of(int(c["d"]))
	var st := clampi(int(c.get("s", 0)), 0, 4)
	var r := OnlineKit.row(col, w, 90.0, int(c["i"]) == Online.account, func():
		p.shut()
		OnlinePlaces.city(p.hud, int(c["i"]), c))
	OnlineKit.god_face(r, dm, st, 72.0)
	OnlineKit.two(r, OnlineKit.tagged(c.get("t"), String(c["n"])), Lang.f("%s, %s", [UnitDefs.DOMAINS[dm]["name"], UnitDefs.STAGES[st]]), w - 480.0, Color(1.0, 0.90, 0.66), true)
	Gallery.fact(r, Icons.res("ui_march"), Lang.f("%d [tile|tiles] away", OnlineLand.dist(OnlinePlaces.here(), Vector2i(int(c["q"]), int(c["r"])))))
	Gallery.fact(r, Icons.res("ui_crown"), Lang.group(int(c.get("p", 0))), Color(1.0, 0.88, 0.62))


# ------------------------------------------------------------------------------------------------------ hold cards of the top row

static func stock_card(r: String) -> Dictionary:
	var m: Dictionary = Online.me
	var now := Online.now()
	var per := 0.0
	var wait := 0.0
	for id in OnlineRules.part(m, "prod"):
		if Buildings.DEFS.has(id) and Buildings.DEFS[id].get("out", "") == r:
			per += float(m["prod"][id][2]) * 60.0
			wait += OnlineRules.waiting(m, id, now)[0]
	var stats := [["In the stores", Lang.group(OnlineRules.have(m, r, now))], ["Made in an hour", Lang.group(int(per))], ["To collect", Lang.group(int(wait))]]
	if r == "grain":
		stats.append(["Eaten in an hour", Lang.group(int(OnlineRules.part(m, "stock").get("upkeep", 0)))])
	if r != "faith":
		stats.append(["Safe from plunder", Lang.group(int(OnlineRules.part(m, "limits").get("protected", 0)))])
	return {"title": Lang.cap(r), "icon": Icons.res(r), "stats": stats, "lines": [Details.RES_TEXT[r]],
			"bad": "The Grain is gone: nobody trains and nobody heals." if r == "grain" and OnlineRules.part(m, "stock").get("starving", false) else ""}


static func army_card() -> Dictionary:
	var m: Dictionary = Online.me
	var l := OnlineRules.part(m, "limits")
	var out := 0
	for x in OnlineRules.rows(m, "marches"):
		out += OnlineRules.count(x.get("units", {}))
	return {"title": "Your army", "icon": Icons.res("class_infantry"), "stats": [["At home", OnlineRules.count(OnlineRules.army(m, Online.now()))], ["On the road", out],
			["Wounded", OnlineRules.count(OnlineRules.part(OnlineRules.part(m, "wounded"), "units"))], ["Marches", "%d / %d" % [OnlineRules.rows(m, "marches").size(), int(l.get("slots", 0))]]],
			"lines": [Lang.f("A march holds %d troops. The War Camp makes it bigger, your god's stages allow more marches.", int(l.get("march", 0)))]}
