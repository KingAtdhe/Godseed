class_name OnlineLand
extends RefCounted
## The online world's land (PROTOCOL.md section 4): hexes of radius 256 and the list of sites. Kept as a file by its hash.

const RADIUS := 256
const TILE := 6.0            # metres a tile: the scale of the island, its cities, trees and troops
enum {OUTSIDE, OPEN, FOREST, MOUNTAIN, RIVER, BRIDGE, FORD, PASS_GAP, GATE_GAP}
const DIR := "user://online"

var hash := ""
var tiles := PackedByteArray()
var width := 514
var kinds: Array = []
var sectors: Array = []
var goods: Array = []
var sites: Array = []        # site id -> [kind, level, good, q, r]


static func to_ground(q: float, r: float) -> Vector3:
	return Vector3((q + r * 0.5) * TILE, 0.0, r * 0.8660254 * TILE)


static func to_tile(p: Vector3) -> Vector2i:
	var r := p.z / (0.8660254 * TILE)
	var q := p.x / TILE - r * 0.5
	var s := -q - r
	var rq := roundf(q); var rr := roundf(r); var rs := roundf(s)
	if absf(rq - q) > absf(rr - r) and absf(rq - q) > absf(rs - s):
		rq = -rr - rs
	elif absf(rr - r) > absf(rs - s):
		rr = -rq - rs
	return Vector2i(int(rq), int(rr))


static func chunk_of(q: int, r: int) -> int:
	return ((r + 256) >> 5) * 17 + ((q + 256) >> 5)


## Steps between two tiles.
static func dist(a: Vector2i, b: Vector2i) -> int:
	var d := a - b
	return maxi(maxi(absi(d.x), absi(d.y)), absi(d.x + d.y))


func tile(q: int, r: int) -> int:
	if maxi(maxi(absi(q), absi(r)), absi(q + r)) > RADIUS or tiles.is_empty():
		return 0
	return tiles[(r + 256) * width + q + 257]


func ground(q: int, r: int) -> int:
	return tile(q, r) & 15


func sector(q: int, r: int) -> int:
	return tile(q, r) >> 4


# ------------------------------------------------------------------------------------------------------ sites

## A site in plain words of the program: {id, kind, level, good, q, r}; empty when there is none of that number.
func site(id: int) -> Dictionary:
	if id < 0 or id >= sites.size():
		return {}
	var s: Array = sites[id]
	var kind := String(kinds[int(s[0])]) if int(s[0]) < kinds.size() else ""
	return {"id": id, "kind": kind, "level": int(s[1]), "good": String(goods[int(s[2])]) if kind == "node" and int(s[2]) < goods.size() else "",
			"q": int(s[3]), "r": int(s[4])}


## What a whole field holds.
static func field_size(level: int) -> int:
	return 500 + 350 * level


## Which of the four rings a tile lies in: 0 Godwell, 1 Shrine ring, 2 Heartlands, 3 Outer Wilds.
static func ring(q: int, r: int) -> int:
	var d := dist(Vector2i(q, r), Vector2i.ZERO)
	return 0 if d < 24 else (1 if d < 80 else (2 if d < 160 else 3))


## What the straight way between two tiles costs, in tiles of open ground: forest counts for a quarter more. The real way
## goes round mountains and rivers and through the Passes: the server finds it, this is for "about".
func way(from: Vector2i, to: Vector2i) -> float:
	var n := dist(from, to)
	var out := 0.0
	var round_ := false
	for i in range(1, n + 1):
		var p := Vector2(from).lerp(Vector2(to), float(i) / n)
		match ground(roundi(p.x), roundi(p.y)):
			FOREST:
				out += 1.25
			MOUNTAIN, RIVER:
				round_ = true
				out += 1.6
			_:
				out += 1.0
	return out + (4.0 if round_ else 0.0)


# ------------------------------------------------------------------------------------------------------ the file

static func path_of(h: String) -> String:
	return "%s/land_%s.bin" % [DIR, h.validate_filename()]


## The land of that hash from this phone's files, or null.
static func kept(h: String) -> OnlineLand:
	if h == "" or not FileAccess.file_exists(path_of(h)):
		return null
	var l := read(FileAccess.get_file_as_bytes(path_of(h)))
	return l if l != null and l.hash == h else null


## Out of the gzip file the server gives; null when it is not whole.
static func read(zip: PackedByteArray) -> OnlineLand:
	var raw := zip
	if zip.size() > 2 and zip[0] == 0x1f and zip[1] == 0x8b:      # (some client may have unpacked it already)
		raw = zip.decompress_dynamic(8 << 20, FileAccess.COMPRESSION_GZIP)
	var nl := raw.find(10)
	if nl < 2:
		return null
	var head: Variant = JSON.parse_string(raw.slice(0, nl).get_string_from_utf8())
	if not head is Dictionary:
		return null
	var l := OnlineLand.new()
	l.hash = String(head.get("hash", ""))
	l.width = int(head.get("w", 514))
	l.tiles = raw.slice(nl + 1)
	l.kinds = head.get("kinds", [])
	l.sectors = head.get("sectors", [])
	l.goods = head.get("res", [])
	l.sites = head.get("sites", [])
	if int(head.get("radius", 0)) != RADIUS or l.tiles.size() != l.width * (2 * RADIUS + 1):
		return null
	return l


## Keeps the file; older seasons' lands go.
static func keep(h: String, zip: PackedByteArray) -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	for f in DirAccess.get_files_at(DIR):
		if f.begins_with("land_"):
			DirAccess.remove_absolute(DIR + "/" + f)
	var f := FileAccess.open(path_of(h), FileAccess.WRITE)
	if f:
		f.store_buffer(zip)
