class_name QuadBatch
extends RefCounted
## Textured rectangles gathered into one mesh per texture. Godot starts a new draw call each time the texture changes, so plates
## and letters drawn in turn cost two calls a plaque; a triangle list per texture is one call however long it is.
## Textures are drawn in the order they were first used. `claim` starts a new layer when something overlaps what is
## already in this one, so what is drawn later still lies on top.
## Takes no game state.

static var _index := PackedInt32Array()      # 0 1 2 0 2 3, 4 5 6 4 6 7, ...
static var _white: ImageTexture

var _order: Array[RID] = []
var _pts := {}        # texture RID -> PackedVector2Array, 4 corners a quad
var _uvs := {}
var _cols := {}
var _claimed: Array[Rect2] = []
var ci: RID


func _init(canvas_item: RID) -> void:
	ci = canvas_item


static func quad_index(quads: int) -> PackedInt32Array:
	var have := _index.size() / 6
	if have < quads:
		var want := maxi(quads, have * 2 + 64)
		_index.resize(want * 6)
		for i in range(have, want):
			var v := i * 4
			var k := i * 6
			_index[k] = v
			_index[k + 1] = v + 1
			_index[k + 2] = v + 2
			_index[k + 3] = v
			_index[k + 4] = v + 2
			_index[k + 5] = v + 3
	return _index.slice(0, quads * 6)


static func white() -> Texture2D:
	if _white == null:
		var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_white = ImageTexture.create_from_image(img)
	return _white


## The room something takes: if it touches anything already here, that is drawn first.
func claim(r: Rect2) -> void:
	for c in _claimed:
		if c.intersects(r):
			flush()
			break
	_claimed.append(r)


func _slot(tex: RID) -> void:
	if not _pts.has(tex):
		_order.append(tex)
		_pts[tex] = PackedVector2Array()
		_uvs[tex] = PackedVector2Array()
		_cols[tex] = PackedColorArray()


## Ready corners (4 a quad) moved by `at`, in one colour.
func add(tex: RID, pts: PackedVector2Array, uvs: PackedVector2Array, col: Color, at: Vector2 = Vector2.ZERO) -> void:
	_slot(tex)
	_pts[tex].append_array(pts if at == Vector2.ZERO else Transform2D(0.0, at) * pts)
	_uvs[tex].append_array(uvs)
	var c := PackedColorArray()
	c.resize(pts.size())
	c.fill(col)
	_cols[tex].append_array(c)


func rect(t: Texture2D, r: Rect2, col: Color = Color.WHITE) -> void:
	add(t.get_rid(), corners(r), corners(Rect2(0, 0, 1, 1)), col)


func box(r: Rect2, col: Color) -> void:
	rect(white(), r, col)


## A small filled disc (map dots).
func dot(at: Vector2, radius: float, col: Color) -> void:
	var p := PackedVector2Array()
	for k in 12:   # three corners of the rim and the middle make each quad
		p.append(at)
		for j in 3:
			p.append(at + Vector2.from_angle(TAU * (k * 2 + j) / 24.0) * radius)
	var u := PackedVector2Array()
	u.resize(p.size())
	u.fill(Vector2(0.5, 0.5))
	add(white().get_rid(), p, u, col)


## A plate: its two ends in proportion to the height, the middle stretched (see PlateBox).
## `part` = the piece of the texture that holds it (0..1), when several pictures share one (see `stack`).
func plate(r: Rect2, t: Texture2D, cap_px: float, col: Color = Color.WHITE, part: Rect2 = Rect2(0, 0, 1, 1)) -> void:
	var g := plate_quads(r, t.get_size() * part.size, cap_px)
	if part.size != Vector2.ONE:
		g[1] = Transform2D(Vector2(part.size.x, 0), Vector2(0, part.size.y), part.position) * (g[1] as PackedVector2Array)
	add(t.get_rid(), g[0], g[1], col)


## Pictures under each other in one texture, so that things made of them can lie over each other in any
## order and still be one draw call: [texture, part of the first, part of the second, ...]
static func stack(pics: Array[Texture2D]) -> Array:
	var tall := 0
	for t in pics:
		tall += t.get_height() + 4
	var wide := 0
	for t in pics:
		wide = maxi(wide, t.get_width() + 4)
	var img := Image.create(wide, tall, false, Image.FORMAT_RGBA8)
	var parts: Array = []
	var y := 2
	for t in pics:
		var one := t.get_image()
		if one.is_compressed():
			one.decompress()
		one.clear_mipmaps()
		one.convert(Image.FORMAT_RGBA8)
		var h := one.get_height()
		var w := one.get_width()
		for by in range(-2, 3):   # the edges again outside the edges, as a texture of its own would give
			for bx in [-2, -1, 1, 2, 0]:
				img.blit_rect(one, Rect2i(0, 0, w, h), Vector2i(2 + bx, y + by))
		img.blit_rect(one, Rect2i(0, 0, w, h), Vector2i(2, y))
		parts.append(Rect2(2.0 / wide, float(y) / tall, float(w) / wide, float(h) / tall))
		y += h + 4
	return [ImageTexture.create_from_image(img)] + parts


static func corners(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


static func plate_quads(r: Rect2, ts: Vector2, cap_px: float) -> Array:
	var c := minf(cap_px * r.size.y / ts.y, r.size.x * 0.5)
	var u := cap_px / ts.x
	var p := corners(Rect2(r.position, Vector2(c, r.size.y)))
	var uv := corners(Rect2(0, 0, u, 1))
	if r.size.x > 2.0 * c:
		p.append_array(corners(Rect2(r.position.x + c, r.position.y, r.size.x - 2.0 * c, r.size.y)))
		uv.append_array(corners(Rect2(u, 0, 1.0 - 2.0 * u, 1)))
	p.append_array(corners(Rect2(r.end.x - c, r.position.y, c, r.size.y)))
	uv.append_array(corners(Rect2(1.0 - u, 0, u, 1)))
	return [p, uv]


func flush() -> void:
	for tex in _order:
		RenderingServer.canvas_item_add_triangle_array(ci, quad_index(_pts[tex].size() / 4), _pts[tex], _cols[tex],
				_uvs[tex], PackedInt32Array(), PackedFloat32Array(), tex)
	_order.clear()
	_pts.clear()
	_uvs.clear()
	_cols.clear()
	_claimed.clear()
