class_name HPOverlay
extends Control
## Health bars drawn in 2D over every living unit (blue team = player, red = enemy, white frame = selected).
## Screen-space, so they stay crisp and readable at every zoom on a phone.

var cam: Camera3D
var _bars: Array = []     # QuadBatch.stack of the trough and the fill


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if cam == null:
		return
	# trough and fill from one picture: the whole field's bars are one draw call, the later ones over the earlier
	var b := QuadBatch.new(get_canvas_item())
	if _bars.is_empty() and UiSkin.tex("bar") and UiSkin.tex("bar_white"):
		_bars = QuadBatch.stack([UiSkin.tex("bar"), UiSkin.tex("bar_white")])
	var trough: Texture2D = _bars[0] if _bars else null
	for n in get_tree().get_nodes_in_group("units"):
		var u := n as Unit
		if u == null or not u.alive:
			continue
		var top := u.global_position + Vector3.UP * u.bar_height
		if cam.is_position_behind(top):
			continue
		var p := cam.unproject_position(top)
		var k := clampf(24.0 / maxf(1.0, cam.global_position.distance_to(top)), 0.55, 1.5)
		var w := clampf(u.radius * 80.0, 46.0, 120.0) * k
		var h := 8.0 * k
		var r := Rect2(p - Vector2(w * 0.5, h * 0.5), Vector2(w, h))
		if trough:
			b.plate(r.grow_individual(4.0 * k, 3.2 * k, 4.0 * k, 3.2 * k), trough, 22.0,
					Color(0.6, 1.3, 0.6) if u.selected else Color.WHITE, _bars[1])
		else:
			b.box(r.grow(1.5), Color(0, 0, 0, 0.65))
		var frac := clampf(u.hp / maxf(1.0, u.max_hp), 0.0, 1.0)
		var col := Color(0.35, 0.85, 1.0) if u.team == 0 else Color(1.0, 0.3, 0.22)
		if frac < 0.3:
			col = col.lerp(Color(1.0, 0.85, 0.2), 0.5)
		var full := Rect2(r.position, Vector2(w * frac, h))
		if trough:
			if frac > 0.0:
				b.plate(full, trough, 16.0, col, _bars[2])
		else:
			b.box(full, col)
		if u.selected and not trough:
			b.box(Rect2(r.position.x - 3.0, r.end.y + 1.5, r.size.x + 6.0, 2.0), Color(0.55, 1.0, 0.55))
	b.flush()
