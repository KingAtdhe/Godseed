class_name WorldOverlay
extends Control
## 2D labels over the world map: city names, camp levels, what a field holds and how much is left, respawn
## timers, and a marker over each march (troop count, and a progress bar while it gathers).

var world: Node        # world_map.gd
var cam: Camera3D
var font: Font


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = ThemeDB.fallback_font


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if cam == null or world == null:
		return
	var zoom_k := clampf(70.0 / maxf(10.0, cam.global_position.distance_to(cam.get("focus"))), 0.6, 1.4)
	for s in WorldGen.SITES:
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
		match s["kind"]:
			"city":
				text = s["name"]
				bg = Color(0.1, 0.25, 0.6, 0.8) if s["team"] == 0 else Color(0.45, 0.08, 0.06, 0.75)
			"temple":
				text = s["name"]
				col = Color(1.0, 0.8, 0.4)
			"ruin":
				text = s["name"]
				col = Color(0.85, 0.85, 0.8)
			"camp":
				if st["alive"]:
					text = "War camp  Lv %d" % s["level"]
					bg = Color(0.5, 0.08, 0.05, 0.8)
				else:
					text = "Camp cleared  %s" % _clock(st["respawn"])
					col = Color(0.8, 0.8, 0.8)
			"field":
				if st["alive"]:
					text = "%s  %d" % [String(s["res"]).capitalize(), int(st["amount"])]
					bg = Color(0, 0, 0, 0.55)
					col = Game.RES_COL[s["res"]].lightened(0.35)
				else:
					text = "Depleted  %s" % _clock(st["respawn"])
					col = Color(0.75, 0.75, 0.75)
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
		var ring := Color(1.0, 0.45, 0.3) if m["kind"] == "attack" else Color(0.45, 0.85, 1.0)
		draw_circle(p, r + 3.0, Color(0, 0, 0, 0.6))
		draw_circle(p, r, Color(0.12, 0.3, 0.7))
		draw_arc(p, r + 1.5, 0, TAU, 32, ring, 3.0)
		var n := str(Game.march_units(m))
		var fs := 22
		var w := font.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, p + Vector2(-w * 0.5, fs * 0.35), n, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
		if m["phase"] == "work" and m["work_total"] > 0.0:
			var f: float = 1.0 - m["work"] / m["work_total"]
			var br := Rect2(p + Vector2(-34, r + 8), Vector2(68, 9))
			draw_rect(br, Color(0, 0, 0, 0.7))
			draw_rect(Rect2(br.position, Vector2(68 * f, 9)), Color(0.45, 0.9, 0.45))
		if world.selected_march == id:
			draw_arc(p, r + 8.0, 0, TAU, 32, Color(0.6, 1.0, 0.6), 3.0)


func _label(p: Vector2, text: String, col: Color, bg: Color, fs: int) -> void:
	var size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var r := Rect2(p - Vector2(size.x * 0.5 + 10, size.y * 0.5 + 4), Vector2(size.x + 20, size.y + 8))
	draw_rect(r, bg)
	draw_string(font, Vector2(r.position.x + 10, r.position.y + 4 + fs * 0.92), text, HORIZONTAL_ALIGNMENT_LEFT,
			-1, fs, col)


static func _clock(t: float) -> String:
	var s := maxi(0, ceili(t))
	return "%d:%02d" % [s / 60, s % 60]
