class_name Minimap
extends Control
## The world in a corner: the island painted once from WorldGen (sea, sectors, mountain walls, the Godwell), with
## live dots for your city, rival lords, Passes, shrines (gold, green once held), marches, and the camera's view.
## Tap or drag on it to look there.

const SIZE := 260.0
const RES := 128
const HALF := 180.0

var world: Node3D        # WorldMap
var _tex: ImageTexture
var _dragging := false
var _t := 0.0
var _seen := Vector3.INF     # the camera at the last drawing


func _ready() -> void:
	custom_minimum_size = Vector2(SIZE, SIZE)
	size = Vector2(SIZE, SIZE)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_paint()


func _paint() -> void:
	var gen: WorldGen = world.gen
	var img := Image.create(RES, RES, false, Image.FORMAT_RGBA8)
	var cols := {"grass": Color(0.42, 0.56, 0.27), "forest": Color(0.24, 0.4, 0.2), "marsh": Color(0.33, 0.38, 0.27),
			"steppe": Color(0.7, 0.6, 0.38), "snow": Color(0.88, 0.9, 0.93), "ember": Color(0.3, 0.15, 0.1)}
	for y in RES:
		for x in RES:
			var wx := (x + 0.5) / RES * HALF * 2.0 - HALF
			var wz := (y + 0.5) / RES * HALF * 2.0 - HALF
			var p := Vector2(wx, wz)
			var c := Color(0.16, 0.36, 0.55, 0.92)
			if p.length() < WorldGen.ISLAND_R:
				var h := gen.height_at(wx, wz)
				if h < 0.05:
					c = Color(0.2, 0.42, 0.6)
				else:
					c = cols.get(gen.biome_at(p), cols["grass"])
					if h > 7.0:
						c = c.lerp(Color(0.55, 0.53, 0.5), clampf((h - 7.0) / 6.0, 0.0, 0.8))
					if gen.core_mask(wx, wz) > 0.6 and h < WorldGen.LAVA_Y + 0.15:
						c = Color(0.95, 0.42, 0.1)
			img.set_pixel(x, y, c)
	_tex = ImageTexture.create_from_image(img)


func _to_map(p: Vector2) -> Vector2:
	return (p + Vector2(HALF, HALF)) / (HALF * 2.0) * SIZE


func _to_world(m: Vector2) -> Vector2:
	return m / SIZE * HALF * 2.0 - Vector2(HALF, HALF)


## Drawn again when the camera moves, and five times a second for the marches.
func _process(d: float) -> void:
	_t -= d
	var now := Vector3(world.cam.focus.x, world.cam.distance, world.cam.focus.z)
	if _t <= 0.0 or now != _seen:
		_t = 0.2
		_seen = now
		queue_redraw()


func _draw() -> void:
	draw_texture_rect(_tex, Rect2(Vector2.ZERO, Vector2(SIZE, SIZE)), false)
	var b := QuadBatch.new(get_canvas_item())   # every dot and the view in one mesh
	for s in world.gen.sites:
		var m := _to_map(s["pos"])
		match s["kind"]:
			"city":
				b.dot(m, 6.0 if s["team"] == 0 else 4.0, Color(0.3, 0.6, 1.0) if s["team"] == 0 else Color(0.9, 0.25, 0.2))
			"pass":
				b.box(Rect2(m - Vector2(3.5, 3.5), Vector2(7, 7)), Color(0.5, 1.0, 0.5) if Game.held(s["id"]) else Color(0.6, 0.85, 1.0))
			"shrine":
				b.dot(m, 3.5, Color(0.5, 1.0, 0.5) if Game.held(s["id"]) else Color(1.0, 0.85, 0.35))
			"heart":
				b.dot(m, 5.0, Color(1.0, 0.55, 0.15))
			"behemoth":
				# grey while it is down for the day
				b.dot(m, 4.5, Color(0.55, 0.5, 0.56) if Game.behemoth_down() else Color(0.85, 0.3, 0.9))
	for mm in Game.marches:
		var p := _to_map(Game.march_pos(mm))
		b.dot(p, 4.0, Color.WHITE)
		b.dot(p, 2.5, Color(0.3, 0.6, 1.0))
	# camera view: roughly the ground the camera sees around its focus
	var cam: RTSCamera = world.cam
	var f := _to_map(Vector2(cam.focus.x, cam.focus.z))
	var r := cam.distance * 0.75 / (HALF * 2.0) * SIZE
	var view := Rect2(f - Vector2(r * 1.6, r), Vector2(r * 3.2, r * 2.0)).intersection(Rect2(0, 0, SIZE, SIZE))
	if view.has_area():
		var ink := Color(1, 1, 1, 0.9)
		var o := view.grow(1.0)
		b.box(Rect2(o.position, Vector2(o.size.x, 2)), ink)
		b.box(Rect2(o.position.x, o.end.y - 2, o.size.x, 2), ink)
		b.box(Rect2(o.position.x, o.position.y + 2, 2, o.size.y - 4), ink)
		b.box(Rect2(o.end.x - 2, o.position.y + 2, 2, o.size.y - 4), ink)
	b.flush()
	# the gilt frame: its moulding runs 12..35 px in from the edges of the 300 px picture
	var fr := UiSkin.tex("map_frame")
	if fr:
		draw_texture_rect(fr, Rect2(-28, -28, SIZE + 56, SIZE + 56), false)
	else:
		draw_rect(Rect2(-4, -4, SIZE + 8, SIZE + 8), Color(0.08, 0.07, 0.07), false, 4.0)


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
