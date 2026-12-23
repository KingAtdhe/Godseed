class_name WorldOverlay
extends Control
## 2D labels over the world map: city names, camp levels, what a field holds and how much is left, respawn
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
	var zoom_k := clampf(70.0 / maxf(10.0, cam.global_position.distance_to(cam.get("focus"))), 0.6, 1.4)
	var far: bool = cam.global_position.distance_to(cam.get("focus")) > 140.0
	_batch = QuadBatch.new(get_canvas_item())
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
		if not get_viewport_rect().grow(80).has_point(p):
			continue
		var st := Game.site_state(s["id"])
		var text := ""
		var col := Color.WHITE
		var bg := Color(0, 0, 0, 0.55)
		match kind:
			"city":
				text = Lang.t(s["name"])
				bg = Color(0.1, 0.25, 0.6, 0.8) if s["team"] == 0 else Color(0.45, 0.08, 0.06, 0.75)
			"heart":
				text = Lang.t("The Heart")
				col = Color(1.0, 0.8, 0.4)
			"gate":
				text = Lang.t("Gate")
				col = Color(1.0, 0.75, 0.45)
			"ruin":
				text = Lang.t("Ruins")
				col = Color(0.85, 0.85, 0.8)
			"pass":
				if Saga.collapsed(s["id"]):   # a heap of rocks: its name only, on grey
					text = Lang.t(s["name"])
					bg = Color(0.25, 0.23, 0.22, 0.85)
					col = Color(0.8, 0.78, 0.75)
				elif Game.held(s["id"]):
					text = Lang.f("%s  (yours)", s["name"])
					bg = Color(0.1, 0.25, 0.6, 0.8)
				else:
					text = Lang.f("%s  Guardian Lv %d", [s["name"], s["level"]])
					bg = Color(0.08, 0.3, 0.36, 0.8)
			"shrine":
				text = Lang.t("Shrine  (yours)" if Game.held(s["id"]) else "Shrine")
				bg = Color(0.1, 0.25, 0.6, 0.8) if Game.held(s["id"]) else Color(0.4, 0.32, 0.08, 0.8)
			"lair":
				if st["alive"]:
					text = Lang.f("Hollow  Lv %d", s["level"])
					bg = Color(0.08, 0.3, 0.36, 0.8)
				else:
					text = Lang.f("Cleared  %s", _clock(st["respawn"]))
					col = Color(0.8, 0.8, 0.8)
			"behemoth":
				if st["alive"]:
					text = world.site_label(s)
					bg = Color(0.45, 0.1, 0.35, 0.85)
					col = Color(1.0, 0.85, 1.0)
				else:
					text = Lang.f("Behemoth slain  %s", _clock(st["respawn"]))
					col = Color(0.8, 0.8, 0.8)
			"node":
				if st["alive"]:
					text = Lang.f("%s Lv%d  %d", [Lang.cap(s["res"]), s["level"], int(st["amount"])])
					col = Game.RES_COL[s["res"]].lightened(0.35)
				else:
					text = Lang.f("Depleted  %s", _clock(st["respawn"]))
					col = Color(0.75, 0.75, 0.75)
		if kind in Divine.HOLLOW_KINDS and st["alive"] and not Game.held(s["id"]):
			var m := Game.site_mod(s["id"])
			if m["def"] < 1.0 or m["hp"] < 1.0 or m["dmg"] < 1.0 or m["speed"] < 1.0 or m["knockout"] > 0.0:
				text += "  · " + Lang.t("cursed")
				col = Color(1.0, 0.75, 0.45)
		if ev == "siege":   # the besieger's colour
			bg = Color(SagaLook.ALLY_COL[clampi(int(Game.saga["siege"]["r"]), 0, 2)].darkened(0.35), 0.88)
		elif ev == "wander":
			bg = Color(0.4, 0.12, 0.5, 0.88)
		_label(p, text, col, bg, int(22 * zoom_k))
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


func _label(p: Vector2, text: String, col: Color, bg: Color, fs: int) -> void:
	UiSkin.plaque(_batch, font, p, text, col, bg, fs)


## A time that stays on one line where the text round it is broken ("2 h | 30 min" read badly).
static func clock_nb(t: float) -> String:
	return _clock(t).replace(" ", "\u00a0")


static func _clock(t: float) -> String:
	var s := maxi(0, ceili(t))
	if s >= 86400:
		return Lang.f("%dd %02dh", [s / 86400, (s % 86400) / 3600])
	if s >= 3600:
		return Lang.f("%dh %02dm", [s / 3600, (s % 3600) / 60])
	return "%d:%02d" % [s / 60, s % 60]
