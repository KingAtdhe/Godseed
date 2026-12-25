// Package worldmap makes the hex world of a season from a seed and finds paths over it.
//
// Hexes are pointy-topped, in axial coordinates (q, r) with the Heart at (0, 0). On the ground a hex's centre is at
// x = q + r/2, z = r * sqrt(3)/2 (one unit = one tile), +z is south, as on the game's own island.
package worldmap

import "math"

// Hex is a tile.
type Hex struct{ Q, R int16 }

// H makes a Hex from ints.
func H(q, r int) Hex { return Hex{int16(q), int16(r)} }

// Dirs are the six neighbours.
var Dirs = [6]Hex{{1, 0}, {0, 1}, {-1, 1}, {-1, 0}, {0, -1}, {1, -1}}

func abs(a int) int {
	if a < 0 {
		return -a
	}
	return a
}

// Dist is the number of steps between two tiles.
func Dist(a, b Hex) int {
	dq, dr := int(a.Q)-int(b.Q), int(a.R)-int(b.R)
	return max(abs(dq), abs(dr), abs(dq+dr))
}

// Radius is the distance from the centre.
func (h Hex) Radius() int { return Dist(h, Hex{}) }

// XZ is the centre on the ground, in tiles.
func (h Hex) XZ() (x, z float64) {
	return float64(h.Q) + float64(h.R)/2, float64(h.R) * math.Sqrt(3) / 2
}

// Angle in degrees, 0..360: 0 = east, 90 = south.
func (h Hex) Angle() float64 {
	x, z := h.XZ()
	a := math.Atan2(z, x) * 180 / math.Pi
	if a < 0 {
		a += 360
	}
	return a
}

func round(q, r float64) Hex {
	s := -q - r
	rq, rr, rs := math.Round(q), math.Round(r), math.Round(s)
	dq, dr, ds := math.Abs(rq-q), math.Abs(rr-r), math.Abs(rs-s)
	if dq > dr && dq > ds {
		rq = -rr - rs
	} else if dr > ds {
		rr = -rq - rs
	}
	return Hex{int16(rq), int16(rr)}
}

// At is the tile under a point of the ground.
func At(x, z float64) Hex {
	r := z * 2 / math.Sqrt(3)
	return round(x-r/2, r)
}

func polar(ang, rad float64) Hex {
	a := ang * math.Pi / 180
	return At(math.Cos(a)*rad, math.Sin(a)*rad)
}

func angDist(a, b float64) float64 {
	d := math.Mod(math.Abs(a-b), 360)
	return min(d, 360-d)
}
