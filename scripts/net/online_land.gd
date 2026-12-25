class_name OnlineLand
extends RefCounted
## The online world's land (PROTOCOL.md section 4): hexes of radius 256 and the list of sites. Kept as a file by its hash.

const RADIUS := 256
const TILE := 6.0            # metres a tile: the scale of the island, its cities, trees and troops
enum {OUTSIDE, OPEN, FOREST, MOUNTAIN, RIVER, BRIDGE, FORD, PASS_GAP, GATE_GAP}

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


func tile(q: int, r: int) -> int:
	if maxi(maxi(absi(q), absi(r)), absi(q + r)) > RADIUS or tiles.is_empty():
		return 0
	return tiles[(r + 256) * width + q + 257]


func ground(q: int, r: int) -> int:
	return tile(q, r) & 15


func sector(q: int, r: int) -> int:
	return tile(q, r) >> 4
