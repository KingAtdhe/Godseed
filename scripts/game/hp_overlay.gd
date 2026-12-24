class_name HPOverlay
extends Control
## Health bars drawn in 2D over the living units, thin and quiet: a whole unit shows only a faint hairline, a hurt one its
## bar, with what the last blows took still pale for a moment. Yours cyan with square ends, an enemy's red-orange with
## slanted ends (told apart without the colours), a chosen unit's a little stronger; leaders' and bosses' are taller.
## Screen-space, so they stay crisp at every zoom on a phone. All bars are one draw call.

var cam: Camera3D
var _was := {}            # unit -> the share of health the pale part still shows


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	for u in _was.keys():
		if not is_instance_valid(u) or not (u as Unit).alive:
			_was.erase(u)
			continue
		_was[u] = maxf((u as Unit).hp / maxf(1.0, (u as Unit).max_hp), float(_was[u]) - delta * 0.45)
	queue_redraw()


## A bar from x0 to x1, its ends leaning by `lean`.
static func _bar(b: QuadBatch, r: Rect2, lean: float, col: Color) -> void:
	if r.size.x <= 0.0:
		return
	b.add(QuadBatch.white().get_rid(), PackedVector2Array([r.position + Vector2(lean, 0), Vector2(r.end.x + lean, r.position.y),
			r.end, Vector2(r.position.x, r.end.y)]), QuadBatch.corners(Rect2(0, 0, 1, 1)), col)


func _draw() -> void:
	if cam == null:
		return
	var b := QuadBatch.new(get_canvas_item())
	for n in get_tree().get_nodes_in_group("units"):
		var u := n as Unit
		if u == null or not u.alive:
			continue
		var top := u.global_position + Vector3.UP * u.bar_height
		if cam.is_position_behind(top):
			continue
		var p := cam.unproject_position(top)
		var k := clampf(24.0 / maxf(1.0, cam.global_position.distance_to(top)), 0.6, 1.35)
		var big := u.max_hp >= 1000.0 or u.unit_class == "hero" or u.is_structure
		var w := clampf(u.radius * 74.0, 40.0, 130.0) * k
		var h := (7.0 if big else 4.5) * k
		var frac := clampf(u.hp / maxf(1.0, u.max_hp), 0.0, 1.0)
		var col := Color(0.42, 0.86, 1.0) if u.team == 0 else Color(1.0, 0.36, 0.20)
		var lean := 0.0 if u.team == 0 else h * 0.9
		var r := Rect2(p - Vector2(w * 0.5, h * 0.5), Vector2(w, h))
		if frac >= 0.995 and not u.selected and not big:      # whole: a hairline is enough
			r = Rect2(p - Vector2(w * 0.36, 1.2 * k), Vector2(w * 0.72, 2.4 * k))
			_bar(b, r.grow(0.9), lean * 0.4, Color(0.02, 0.02, 0.04, 0.32))
			_bar(b, r, lean * 0.4, Color(col, 0.62))
			continue
		var pale: float = _was.get(u, 1.0)
		_was[u] = maxf(pale, frac)
		_bar(b, r.grow(1.6 * k), lean, Color(0.03, 0.025, 0.045, 0.78))
		if frac < 0.3:
			col = col.lerp(Color(1.0, 0.86, 0.25), 0.55)
		_bar(b, Rect2(r.position, Vector2(w * pale, h)), lean, Color(1.0, 0.94, 0.84, 0.75))
		_bar(b, Rect2(r.position, Vector2(w * frac, h)), lean, col)
		_bar(b, Rect2(r.position, Vector2(w * frac, h * 0.38)), lean * 0.38, Color(1, 1, 1, 0.30))      # its lit upper edge
		if u.selected:
			_bar(b, Rect2(r.position.x, r.end.y + 2.6 * k, w, 1.6 * k), 0.0, Color(0.66, 1.0, 0.74, 0.95))
		if big:      # quarters, so a long fight can be read
			for q in [0.25, 0.5, 0.75]:
				_bar(b, Rect2(r.position.x + w * q - 0.6 * k, r.position.y, 1.2 * k, h), lean, Color(0.03, 0.02, 0.04, 0.55))
	b.flush()
