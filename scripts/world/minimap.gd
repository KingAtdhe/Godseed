class_name Minimap
extends Control
## The world in a corner: the island seen from straight above (a render, tools/ui/render_minimap.gd) in a round gold frame, with
## live marks for your city, rival lords, Passes, shrines (green once held), the Behemoth, marches, and the camera's view.
## Tap or drag on it to look there.

const SIZE := 236.0
const HALF := 180.0          # metres from the middle to the edge

var world: Node3D        # WorldMap
var _dragging := false
var _t := 0.0
var _seen := Vector3.INF     # the camera at the last drawing
var _pic: TextureRect
var _marks: Control


func _ready() -> void:
	custom_minimum_size = Vector2(SIZE, SIZE)
	size = Vector2(SIZE, SIZE)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_pic = TextureRect.new()
	_pic.texture = UiSkin.tex("minimap")
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic.size = size
	_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pic.material = Hud.round_material(Color.BLACK)
	add_child(_pic)
	_marks = Control.new()
	_marks.size = size
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	add_child(_marks)


func _to_map(p: Vector2) -> Vector2:
	return (p + Vector2(HALF, HALF)) / (HALF * 2.0) * SIZE


func _to_world(m: Vector2) -> Vector2:
	return m / SIZE * HALF * 2.0 - Vector2(HALF, HALF)


func _has_point(p: Vector2) -> bool:   # round: the map beside its corners stays the map's
	return p.distance_to(Vector2(SIZE, SIZE) * 0.5) < SIZE * 0.5 + 8.0


## Drawn again when the camera moves, and five times a second for the marches.
func _process(d: float) -> void:
	_t -= d
	var now := Vector3(world.cam.focus.x, world.cam.distance, world.cam.focus.z)
	if _t <= 0.0 or now != _seen:
		_t = 0.2
		_seen = now
		_marks.queue_redraw()


## A diamond, a disc or a square in a dark rim.
static func _mark(b: QuadBatch, at: Vector2, r: float, col: Color, shape: String) -> void:
	var dark := Color(0.06, 0.03, 0.02, 0.95)
	match shape:
		"disc":
			b.dot(at, r + 1.8, dark)
			b.dot(at, r, col)
		"box":
			b.box(Rect2(at - Vector2.ONE * (r + 1.6), Vector2.ONE * (r + 1.6) * 2.0), dark)
			b.box(Rect2(at - Vector2.ONE * r, Vector2.ONE * r * 2.0), col)
		_:
			for e in [[r + 2.2, dark], [r, col]]:
				var k: float = e[0]
				b.add(QuadBatch.white().get_rid(), PackedVector2Array([at + Vector2(0, -k), at + Vector2(k, 0), at + Vector2(0, k), at + Vector2(-k, 0)]),
						QuadBatch.corners(Rect2(0.4, 0.4, 0.2, 0.2)), e[1])


func _draw_marks() -> void:
	var b := QuadBatch.new(_marks.get_canvas_item())   # every mark and the view in one mesh
	var green := Color(0.50, 1.0, 0.45)
	var home := Vector2.ZERO
	for s in world.gen.sites:
		var m := _to_map(s["pos"])
		match s["kind"]:
			"city":
				if s["team"] == 0:
					home = m
				else:
					_mark(b, m, 3.6, Color(0.95, 0.24, 0.17), "disc")
			"pass":
				_mark(b, m, 3.0, green if Game.held(s["id"]) else Color(0.72, 0.90, 1.0), "box")
			"shrine":
				_mark(b, m, 4.4, green if Game.held(s["id"]) else Color(1.0, 0.84, 0.32), "gem")
			"heart":
				_mark(b, m, 6.0, Color(1.0, 0.60, 0.16), "gem")
			"behemoth":
				# grey while it is down for the day
				_mark(b, m, 4.6, Color(0.55, 0.5, 0.56) if Game.behemoth_down() else Color(0.86, 0.36, 0.95), "gem")
	for mm in Game.marches:
		_mark(b, _to_map(Game.march_pos(mm)), 3.2, Color.WHITE, "disc")
	_mark(b, home, 6.4, Color(0.34, 0.66, 1.0), "disc")
	b.dot(home, 2.6, Color.WHITE)
	# what the camera sees of the ground, its corners kept inside the ring
	var cam: Camera3D = world.cam
	var view: Vector2 = _marks.get_viewport_rect().size
	var pts: Array[Vector2] = []
	var mid := Vector2(SIZE, SIZE) * 0.5
	for c in [Vector2.ZERO, Vector2(view.x, 0), view, Vector2(0, view.y)]:
		var from := cam.project_ray_origin(c)
		var dir := cam.project_ray_normal(c)
		var t := -from.y / dir.y if dir.y < -0.05 else 900.0
		var g := from + dir * minf(t, 900.0)
		var q := _to_map(Vector2(g.x, g.z))
		pts.append(mid + (q - mid).limit_length(SIZE * 0.5 - 3.0))
	for i in 4:
		var p := pts[i]
		var q := pts[(i + 1) % 4]
		var n := (q - p).normalized().orthogonal()
		for e in [[2.2, Color(0, 0, 0, 0.45)], [1.0, Color(1.0, 0.97, 0.88, 0.95)]]:
			var o: Vector2 = n * float(e[0])
			b.add(QuadBatch.white().get_rid(), PackedVector2Array([p + o, q + o, q - o, p - o]), QuadBatch.corners(Rect2(0.4, 0.4, 0.2, 0.2)), e[1])
	b.flush()
	# the ring: its moulding stands at 12..25 of the 352 px picture
	var ring := UiSkin.tex("map_ring")
	if ring:
		var g := SIZE * 0.5 * 352.0 / (2.0 * (176.0 - 24.0)) * 2.0
		_marks.draw_texture_rect(ring, Rect2(mid - Vector2(g, g) * 0.5, Vector2(g, g)), false)


func _gui_input(e: InputEvent) -> void:
	var p := Vector2.ZERO
	var go := false
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_dragging = e.pressed
		p = e.position
		go = e.pressed
	elif e is InputEventMouseMotion and _dragging:
		p = e.position
		go = true
	elif e is InputEventScreenTouch:
		_dragging = e.pressed
		p = e.position
		go = e.pressed
	elif e is InputEventScreenDrag:
		p = e.position
		go = true
	if go:
		var w := _to_world(p)
		world.cam.look_at_point(Vector3(w.x, 0, w.y))
		accept_event()
