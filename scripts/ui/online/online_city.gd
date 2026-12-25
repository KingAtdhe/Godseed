extends "res://scripts/city/city_view.gd"
## Your city in the online world: the same place, buildings and cards as the one-player city, answered by the server's state (Online.me). It adds nothing
## to the scene but the online HUD; every wish goes through Online.ask, and what stands here changes when the server says so.

## What a building does online, where the one-player text would be untrue.
const SAYS := {
	"embassy": "Room for the troops of allies who stand with you: 30, and 40 more a level.",
	"market": "Trade with allies. It does nothing in this version of the online world.",
	"rallyhall": "Marches together with allies. It does nothing in this version of the online world.",
	"forge": "Forges champion gear. Champions do not march in this version of the online world.",
	"ossuary": "Umbra only. Hides your army from scouts.",
	"hall_of_law": "Aurum only. It does nothing in this version of the online world.",
	"hospital": "Beds for the wounded (15 a level). It heals them one by one for a quarter of their training cost, faster with each level. Without a bed the wounded of a battle die.",
	"siegeworkshop": "Trains siege, 4% faster with each level after the first. A march with a tenth of its strength in siege opens a city's walls.",
}
static var show_next := ""      # a building whose card opens as the city does

var hud: OnlineHud
var _said_hi := false


func _ready() -> void:
	OnlineHud.arrive(get_tree())
	_build_world()
	_build_city()
	_build_hud()
	SfxBus.music("theme_" + _domain())
	SfxBus.ambient("city")
	Online.me_changed.connect(_on_me)
	Online.pushed.connect(_on_push)
	_shown_domain = _domain()
	_on_changed()
	if show_next != "":
		show_building.call_deferred(show_next)
		show_next = ""


var _shown_domain := ""


# ------------------------------------------------------------------------------------------------------ whose city

func _lv(id: String) -> int:
	return OnlineRules.level(Online.me, id)


func _stage() -> int:
	return OnlineRules.stage(Online.me)


func _domain() -> String:
	return OnlineRules.domain(Online.me)


func _god_form() -> Array:
	return [String(UnitDefs.DOMAINS[_domain()]["bodies"][0]), {}, false]


func _banner_col() -> Color:
	return UnitDefs.DOMAINS[_domain()]["col"]


func _tut() -> int:
	return -1


func _have(r: String) -> int:
	return OnlineRules.have(Online.me, r, Online.now())


func _ready_out(id: String) -> float:
	return floorf(OnlineRules.waiting(Online.me, id, Online.now())[0])


func _production() -> float:
	return OnlineRules.production(Online.me)


func _logistics() -> int:
	return int(OnlineRules.tech(Online.me, "logistics"))


## The server's timers as the one-player city keeps them: {id, to, left, total} in seconds.
func _job(id: String) -> Dictionary:
	return _as_job(OnlineRules.job(Online.me, id))


func _as_job(j: Dictionary) -> Dictionary:
	if j.is_empty():
		return {}
	return {"id": j["id"], "to": int(j["to"]), "left": Online.left(j["end"]), "total": maxf(1.0, float(j["total"]) / 1000.0), "asked": j.get("asked", false), "helps": int(j.get("helps", 0))}


func _left(job: Dictionary) -> float:
	return float(job["left"])


func _build_secs(id: String, to: int) -> float:
	return OnlineRules.build_secs(Online.me, id, to, Online.now())


func _study_secs(to: int) -> float:
	return OnlineRules.research_secs(Online.me, to, Online.now())


func _why_not(id: String) -> String:
	return OnlineRules.build_block(Online.me, id, Online.now())


func _study() -> Dictionary:
	return _as_job(OnlineRules.part(Online.me, "study"))


func _study_block(id: String) -> String:
	return OnlineRules.research_block(Online.me, id, Online.now())


func _tech_lv(id: String) -> int:
	return int(OnlineRules.part(Online.me, "tech").get(id, 0))


func _hurt() -> Dictionary:
	return OnlineRules.part(OnlineRules.part(Online.me, "wounded"), "units")


func _says(id: String) -> String:
	return SAYS.get(id, Buildings.DEFS[id]["text"])


func _try_build(id: String) -> void:
	Online.ask("build", {"id": id}, func(ok: bool, _d: Dictionary, _code: String):
		if ok:
			SfxBus.play("build_start")
			if is_instance_valid(self) and _panel_id == id:
				_open(id))


func _try_study(id: String) -> void:
	Online.ask("research", {"id": id}, func(ok: bool, _d: Dictionary, _code: String):
		if ok:
			SfxBus.play("research")
			if is_instance_valid(self) and _panel_id == "academy":
				_open("academy"))


## No speed-ups online: beside a timer stands the allies' help.
func _hurry(row: HBoxContainer, _id: String, j: Dictionary) -> void:
	_help(row, j)


func _hurry_study(row: HBoxContainer) -> Button:
	return _help(row, _study())


func _help(row: HBoxContainer, j: Dictionary) -> Button:
	var asked: bool = j.get("asked", false)
	var b := OnlineKit.act(row, Lang.f("Helped %d times", int(j.get("helps", 0))) if asked else "Ask for help", func():
		Online.ask("help_ask", {"id": j["id"]}, func(ok: bool, _d: Dictionary, _c: String):
			if ok:
				SfxBus.play("claim")
				hud.toast("Your allies can help now. Each one takes a minute or more off.")), 250.0, false, "ui_banner", 62.0, 22)
	b.name = "Help"
	b.disabled = asked or OnlineRules.part(Online.me, "ally").is_empty()
	HoldCard.on(b, {"title": "Help from allies", "icon": Icons.res("ui_banner"), "lines": ["Every ally can take 1% off a timer once, at least a minute, ten times in all.", "You need an alliance for it."]})
	return b


func _effect(id: String, lv: int) -> String:
	if lv > 0 and id == "embassy":
		return Lang.f("room for %d of your allies' troops", 30 + 40 * lv)
	return "" if id == "forge" else super(id, lv)


func _to_train(cls: String) -> void:
	OnlineArmy.cls = cls
	OnlineArmy.open(hud, "train")


func _about(id: String) -> Dictionary:
	var lv := _lv(id)
	var d: Dictionary = Buildings.DEFS[id]
	var out := {"title": d["name"], "sub": Lang.f("%s, level %d of %d", [d["group"], lv, Buildings.MAX_LEVEL]), "icon": Icons.res("ui_build"), "lines": [_says(id)], "bad": _why_not(id), "stats": []}
	if lv < Buildings.MAX_LEVEL:
		var cost := Buildings.build_cost(id, lv + 1)
		for r in OnlineRules.RES:
			if int(cost.get(r, 0)) > 0:
				out["stats"].append([Lang.cap(r), Lang.f("%s of %s", [UiKit.short(_have(r)), UiKit.short(int(cost[r]))])])
	return out


func _about_research(id: String) -> Dictionary:
	var r: Dictionary = Buildings.RESEARCH[id]
	var lv := _tech_lv(id)
	var l: Array = [Lang.f("%s a level.", r["text"])]
	if lv < 5:
		l.append(Lang.f("Level %d costs %s and takes %s.", [lv + 1, Details.amounts(Buildings.research_cost(lv + 1)), Details.span(_study_secs(lv + 1))]))
	return {"title": r["name"], "sub": Lang.f("%s research, level %d of 5", [r["tree"], lv]), "icon": Icons.res("ui_codex"), "lines": l, "bad": _study_block(id)}


func _leave() -> void:
	OnlineHud.to_map(get_tree())


# ------------------------------------------------------------------------------------------------------ the HUD

func _build_hud() -> void:
	hud = OnlineHud.new("city")
	add_child(hud)
	_ui = hud
	_blockers = hud.blockers
	_panel = hud.panel
	_panel_box = hud.pbox
	var names := CityOverlay.new()
	names.plots = plots
	names.cam = cam
	names.walls = _walls_name
	names.blockers = hud.blockers
	hud.add_child(names)
	hud.move_child(names, 0)
	hud.panel_closed.connect(func(): _panel_id = "")


func _clear() -> void:
	hud.clear_panel(self)


func _close() -> void:
	hud.close_panel()


func _show_toast(t: String) -> void:
	hud.toast(t)


func _card_open() -> bool:
	return hud._open_card()


func _place_toast() -> void:
	pass


func subtitle_bar() -> Rect2:
	return Rect2()


func _update_status() -> void:
	pass


func _over_ui(p: Vector2) -> bool:
	return hud.over(p)


## The HUD's own panels (a march, the player card) take the same place.
func _process(delta: float) -> void:
	_scale_labels()
	if _panel_id != "" and hud.panel_owner != self:
		_panel_id = ""
	_refresh_t -= delta
	if _refresh_t > 0.0:
		return
	_refresh_t = 0.5
	for id in plots:
		_update_label(id)
		var b: Sprite3D = plots[id]["bubble"]
		if b.visible:
			b.position.y = 18.0 + 0.5 * sin(Time.get_ticks_msec() / 300.0)
	if _panel.visible and _panel_id != "":
		var t := _panel_box.find_child("Timer", true, false) as Label
		if t:
			t.text = _timer_text(_panel_id)
			var j := _job(_panel_id)
			if not j.is_empty():
				(t.get_parent() as ProgressBar).value = float(j["total"]) - float(j["left"])
		var r := _panel_box.find_child("Ready", true, false) as ProgressBar
		if r:
			r.value = _ready_out(_panel_id)
			(r.get_child(0) as Label).text = "%s / %s" % [Lang.group(int(r.value)), Lang.group(int(r.max_value))]


func _greet() -> void:
	pass


func _chatter() -> void:
	pass


func _offer_notifications() -> void:
	pass


# ------------------------------------------------------------------------------------------------------ what the server says

func _on_me(sections: PackedStringArray) -> void:
	if _domain() != _shown_domain:      # another god (a Seed may still choose): his building, colours and light
		get_tree().reload_current_scene.call_deferred()
		return
	if sections.has("levels") or sections.has("god"):
		_see_done()
		_on_changed()
	if _panel.visible and _panel_id != "" and ["levels", "build", "study", "tech", "limits", "god", "ally", "wounded", "prod", "stock"].any(func(s): return sections.has(s)):
		_open(_panel_id)


func _see_done() -> void:
	for id in _done.keys():
		if _lv(id) >= int(_done[id]):
			_done.erase(id)
			_on_built(id)
			_shown_levels[id] = _lv(id)


func _on_changed() -> void:
	var rebuilt := false
	for id in plots:
		if int(_shown_levels.get(id, -1)) != _lv(id):
			_make_plot(id)
			rebuilt = true
	if rebuilt:
		_batch_plots()
		_crowd()
	if int(_shown_levels.get("walls", -1)) != _lv("walls"):
		if _shown_levels.has("walls"):
			_walls()
		_shown_levels["walls"] = _lv("walls")
	_update_mood()
	_update_god()


var _done := {}      # said to be built, by id: the new level comes a moment later

func _on_push(kind: String, d: Dictionary) -> void:
	if kind == "done" and d.has("build"):
		_done[String(d["build"])] = int(d["to"])
		_see_done()
	elif kind == "stage":
		get_tree().create_timer(1.6).timeout.connect(func(): SfxBus.stage_line(_domain(), _stage()))


func _collect(id: String) -> void:
	Online.ask("collect", {"id": id}, func(ok: bool, d: Dictionary, _c: String):
		if not ok or not is_instance_valid(self):
			return
		var got: Dictionary = d.get("got", {})
		if got.is_empty():
			return
		SfxBus.play("collect")
		var r: String = got.keys()[0]
		_show_toast(Lang.f("+%d %s", [int(got[r]), r]))
		if plots.has(id):
			SkillFX.burst(self, plots[id]["node"].global_position + Vector3.UP * 12.0, Game.RES_COL.get(r, Color.WHITE), 1.2))


## From a chip or another screen: this building's card, with the camera on it.
func show_building(id: String) -> void:
	if not Buildings.DEFS.has(id) or (not plots.has(id) and id != "walls"):
		return
	hud.close_page()
	var at: Vector2 = plots[id]["pos"] if plots.has(id) else Vector2(0, WALL_R)
	if cam.distance > 100.0:
		cam.zoom_by(80.0 / cam.distance)
	cam.look_at_point(Vector3(at.x, 0, at.y + cam.distance * 0.12))
	_open(id)
