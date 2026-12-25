class_name WorldOverlay
extends Control
## The world map's tags (MapTags): a picture of the kind, the name or what a field still holds, the level; respawn
## timers, and a marker over each march (troop count, and a progress bar while it gathers).

var world: Node        # world_map.gd
var cam: Camera3D
var font: Font
var _batch: QuadBatch
var _seen: Array = []     # the camera at the last drawing
var _t := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = ThemeDB.fallback_font


## Drawn again when the camera moves or while marches walk, and ten times a second for the timers.
func _process(delta: float) -> void:
	_t -= delta
	var now := [cam.global_transform, cam.fov, size] if is_instance_valid(cam) else []
	if _t <= 0.0 or now != _seen or not world.march_views.is_empty():
		_t = 0.1
		_seen = now
		queue_redraw()


func _draw() -> void:
	if cam == null or world == null:
		return
	var dist: float = cam.global_position.distance_to(cam.get("focus"))
	var far := dist > 140.0
	var tags := MapTags.new()
	tags.fs = int(clampf(20.0 * 70.0 / maxf(10.0, dist), 16.0, 21.0))
	var blue := Color(0.13, 0.30, 0.66)
	var teal := Color(0.08, 0.30, 0.36)
	var wood := Color(0.20, 0.15, 0.12)
	var white := Color(1.0, 0.97, 0.90)
	var view := get_viewport_rect()
	for s in world.gen.sites:
		var kind: String = s["kind"]
		# zoomed far out, only the landmarks keep their labels
		var ev := Saga.event_at(Game, s["id"]) if not Game.saga.is_empty() else ""
		if far and ev == "" and not (kind in ["heart", "pass", "shrine", "behemoth"] or (kind == "city" and s["team"] == 0)):
			continue
		var top: Vector3 = world.site_top(s)
		if cam.is_position_behind(top):
			continue
		var p := cam.unproject_position(top)
		if not view.grow(20).has_point(p):
			continue
		var st := Game.site_state(s["id"])
		var held := Game.held(s["id"])
		var text := ""
		var level := ""
		var icon: Texture2D = null
		var col := white
		var bg := wood
		var prio := 1
		var faded := false
		match kind:
			"city":
				text = Lang.t(s["name"])
				icon = Icons.res("ui_city" if s["team"] == 0 else "ui_crown")
				bg = blue if s["team"] == 0 else Color(0.50, 0.10, 0.07)
				prio = 9 if s["team"] == 0 else 6
				if s["team"] != 0:
					level = str(Game.lord_level(WorldGen.ring_of(s["pos"])))
			"heart":
				text = Lang.t("The Heart")
				icon = Icons.res("ui_godwell")
				col = Color(1.0, 0.86, 0.5)
				prio = 8
			"gate":
				text = Lang.t("Gate")
				icon = Icons.res("ui_godwell")
				prio = 5
			"ruin":
				text = Lang.t("Ruins") if not far else ""
				icon = Icons.res("ui_relic")
				level = str(int(s.get("level", 3)))
				faded = not st["alive"]
			"pass":
				icon = Icons.res("ui_tower")
				prio = 5
				text = Lang.t(s["name"])
				if Saga.collapsed(s["id"]):   # a heap of rocks: its name only, on grey
					bg = Color(0.25, 0.23, 0.22)
					faded = true
				elif held:
					bg = blue
				else:
					level = str(int(s["level"]))
					bg = teal
			"shrine":
				text = Lang.t("Shrine")
				icon = Icons.res("faith")
				prio = 5
				bg = blue if held else Color(0.42, 0.32, 0.08)
			"lair":
				icon = Icons.portrait("Husk")
				bg = teal
				prio = 3
				if st["alive"]:
					text = Lang.t("Hollow")
					level = str(Saga.lair_level(Game, s["id"], int(s["level"])))
				else:
					text = _clock(st["respawn"])
					faded = true
					prio = 0
			"behemoth":
				icon = Icons.portrait(UnitDefs.behemoth_today())
				bg = Color(0.44, 0.10, 0.36)
				prio = 7
				if st["alive"]:
					text = Lang.cap(Lang.t(UnitDefs.display_name(UnitDefs.behemoth_today())).trim_prefix("the "))
				else:
					text = clock_nb(st["respawn"])
					faded = true
			"node":
				icon = Icons.res(s["res"])
				prio = 2
				if st["alive"]:
					text = UiKit.short(int(st["amount"]))
					level = str(int(s["level"]))
				else:
					text = _clock(st["respawn"])
					faded = true
					prio = 0
		if kind in Divine.HOLLOW_KINDS and st["alive"] and not held:
			var m := Game.site_mod(s["id"])
			if m["def"] < 1.0 or m["hp"] < 1.0 or m["dmg"] < 1.0 or m["speed"] < 1.0 or m["knockout"] > 0.0:
				text += "  · " + Lang.t("cursed")
				col = Color(1.0, 0.75, 0.45)
		if ev == "siege":   # the besieger's colour
			bg = SagaLook.ALLY_COL[clampi(int(Game.saga["siege"]["r"]), 0, 2)].darkened(0.35)
			icon = Icons.res("ui_attack")
			prio = 9
		elif ev == "wander":
			bg = Color(0.4, 0.12, 0.5)
			prio = 8
		elif ev != "":
			prio = 8
		if world.selected_march < 0 and world._panel.visible and world._panel_site == s["id"]:
			prio = 20
		tags.add(p, icon, text, level, col, bg, prio, faded)
	tags.draw(get_canvas_item(), view, world._blockers)
	_batch = QuadBatch.new(get_canvas_item())
	for id in world.march_views:
		var v: MarchView = world.march_views[id]
		var m := Game.march_by_id(id)
		if m.is_empty() or not is_instance_valid(v):
			continue
		var a := v.anchor()
		if cam.is_position_behind(a):
			continue
		var p := cam.unproject_position(a)
		var r := 22.0
		# a gold medal over the march: red face for an attack, blue for the rest, the troop count on it
		var big := Rect2(p - Vector2.ONE * (r + 8.0), Vector2.ONE * (r + 8.0) * 2.0)
		var br := Rect2(p + Vector2(-34, r + 8), Vector2(68, 9))
		var working: bool = m["phase"] == "work" and m["work_total"] > 0.0
		_batch.claim(big.merge(br.grow(4.0)) if working else big)
		var face := UiSkin.tex("medal_face")
		if face:
			_batch.rect(face, big, Color(0.62, 0.16, 0.12) if m["kind"] == "attack" else Color(0.14, 0.34, 0.75))
			_batch.rect(UiSkin.tex("medal_rim"), big, Color(1.25, 1.2, 1.1))
		else:
			_batch.dot(p, r + 1.5, Color(1.0, 0.45, 0.3) if m["kind"] == "attack" else Color(0.45, 0.85, 1.0))
			_batch.dot(p, r, Color(0.12, 0.3, 0.7))
		var fs := 22
		var n := FastText.line(font, str(Game.march_units(m)), fs)
		n.draw(_batch, p + Vector2(-n.size.x * 0.5, fs * 0.35), Color.WHITE)
		if working:
			var f: float = 1.0 - m["work"] / m["work_total"]
			if UiSkin.tex("bar"):
				_batch.plate(br.grow(4.0), UiSkin.tex("bar"), 22.0)
				if f > 0.0:
					_batch.plate(Rect2(br.position, Vector2(68 * f, 9)), UiSkin.tex("bar_white"), 16.0, Color(0.45, 0.9, 0.45))
			else:
				_batch.box(br, Color(0, 0, 0, 0.7))
				_batch.box(Rect2(br.position, Vector2(68 * f, 9)), Color(0.45, 0.9, 0.45))
		if world.selected_march == id:
			_batch.rect(UiSkin.fx("ring_select"), Rect2(p - Vector2.ONE * (r + 26.0), Vector2.ONE * (r + 26.0) * 2.0),
					Color(0.6, 1.0, 0.6))
	_batch.flush()


## A time that stays on one line where the text round it is broken ("2 h | 30 min" read badly).
static func clock_nb(t: float) -> String:
	return _clock(t).replace(" ", "\u00a0")


static func _clock(t: float) -> String:
	return Season.clock(t)
