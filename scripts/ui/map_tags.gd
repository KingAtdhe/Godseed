class_name MapTags
extends RefCounted
## Names over the map and the city (interface round 50): a small picture of the kind, the name, the level in a gem. All of one
## frame are gathered, laid out by worth (`prio`) and drawn in a few calls: one that would lie on another shows only its picture
## and level; when even that has no room it is left out. Nothing stands under the HUD (`blockers`).
## Takes no game state.

var items: Array = []        # [point, icon or null, words, level text, letter colour, face colour, prio, faded]
var fs := 18
static var _pad := 9.0


func add(p: Vector2, icon: Texture2D, words: String, level: String, col: Color, face: Color, prio: int, faded := false) -> void:
	items.append([p, icon, words, level, col, face, prio, faded])


func draw(ci: RID, view: Rect2, blockers: Array) -> void:
	var font := ThemeDB.fallback_font
	var hud: Array[Rect2] = []
	for c in blockers:
		if is_instance_valid(c) and c is Control and (c as Control).is_visible_in_tree():
			var r := (c as Control).get_global_rect()
			if r.get_area() > 4.0 and r.get_area() < view.get_area() * 0.6:
				hud.append(r.grow(3.0))
	items.sort_custom(func(a, b): return a[6] > b[6] if a[6] != b[6] else a[0].y > b[0].y)
	var taken: Array[Rect2] = []
	var out := []
	var h := fs + 9.0
	var g := h + 9.0        # the gem and the picture stand a little proud of the tag
	for it in items:
		for small in [false, true]:
			var words: String = "" if small else it[2]
			if small and it[1] == null and it[3] == "":
				continue
			var line: FastText.Line = FastText.line(font, words, fs) if words != "" else null
			var w := (g * 0.86 if it[1] != null else 0.0) + (line.size.x + _pad * 2.0 if line else 0.0) + (g * 0.80 if it[3] != "" else 0.0)
			w = maxf(w, g)
			var r := Rect2(it[0] - Vector2(w * 0.5, g * 0.5), Vector2(w, g))
			if not view.encloses(r):
				if not view.intersects(r):
					break
				r.position = r.position.clamp(view.position, view.end - r.size)
			var free := true
			for o in taken:
				if o.intersects(r):
					free = false
					break
			if free:
				for o in hud:
					if o.intersects(r):
						free = false
						break
			if free:
				taken.append(r.grow(2.0))
				out.append([it, r, line])
				break
	if out.is_empty():
		return
	var b := QuadBatch.new(ci)
	var face := UiSkin.tex("plaque_face")
	var rim := UiSkin.tex("plaque_rim")
	for o in out:
		var it: Array = o[0]
		var r: Rect2 = o[1]
		var a := 0.62 if it[7] else 1.0
		var l := r.position.x + (g * 0.42 if it[1] != null else 0.0)
		var e := r.end.x - (g * 0.42 if it[3] != "" else 0.0)
		if o[2] != null and e - l > 8.0:
			var pr := Rect2(l, r.position.y + (g - h) * 0.5, e - l, h)
			b.plate(pr, face, 40.0, Color(it[5], 0.90 * a))
			b.plate(pr, rim, 40.0, Color(1, 1, 1, a))
	var gem := UiSkin.tex("gem")
	var ink := Color(0.03, 0.015, 0.01, 0.9)
	for o in out:
		var it: Array = o[0]
		var r: Rect2 = o[1]
		var a := 0.62 if it[7] else 1.0
		if it[3] != "":
			b.rect(gem, Rect2(r.end.x - g - 1.0, r.position.y - 1.0, g + 2.0, g + 2.0), Color(1, 1, 1, a))
	for o in out:
		var it: Array = o[0]
		var r: Rect2 = o[1]
		var a := 0.62 if it[7] else 1.0
		if it[1] != null:
			var s := g + 3.0
			b.rect(it[1], Rect2(r.position.x - 2.0, r.position.y - 2.0, s, s), Color(1, 1, 1, a))
	for o in out:
		var it: Array = o[0]
		var r: Rect2 = o[1]
		var a := 0.75 if it[7] else 1.0
		var y := r.position.y + g * 0.5 + fs * 0.36
		if o[2] != null:
			var x := r.position.x + (g * 0.86 if it[1] != null else 0.0) + _pad
			(o[2] as FastText.Line).draw(b, Vector2(x + 1, y + 1.5), ink)
			(o[2] as FastText.Line).draw(b, Vector2(x, y), Color(it[4], a))
		if it[3] != "":
			var n := FastText.line(font, it[3], fs - (0 if String(it[3]).length() < 3 else 3))
			var at := Vector2(r.end.x - g * 0.5 - n.size.x * 0.5, y)
			n.draw(b, at + Vector2(1, 1.5), ink)
			n.draw(b, at, Color(1.0, 0.92, 0.70, a))
	b.flush()
