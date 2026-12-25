package worldmap

import (
	"math"
	"sync"
)

// Paths are the cheapest ones (A*), found quickly with landmarks: for a handful of tiles the cost to every other tile
// is worked out once, and the triangle inequality then tells the search how far it still is at least, mountains and
// rivers included. The costs hold with every Pass open, so they stay true lower bounds while some are closed.

// Pt is a corner of a path. C is the cost from the start up to here, in units (CostTile a tile of open ground).
type Pt struct {
	H Hex
	C int32
}

// Gaps is a set of open Passes and Gates: bit 0-5 outer Passes, 6-11 inner Passes, 12-17 Gates (site id - 1).
type Gaps uint32

const noWay = math.MaxUint16

type scratch struct {
	stamp []uint32
	g     []uint16
	from  []uint8
	turn  uint32
	bkt   [][]int32
}

type pathPool struct {
	pool  sync.Pool
	mu    sync.Mutex
	cache map[pathKey][]Pt
	Hits  int64
	Miss  int64
}

type pathKey struct {
	a, b Hex
	g    Gaps
}

const pathCacheMax = 20000

func (m *Map) landmarks() {
	var at []Hex
	for k := 0; k < 6; k++ {
		at = append(at, m.nearOpen(polar(float64(60*k)+8, float64(m.Rad)*0.95), ROuter), m.nearOpen(polar(float64(60*k)-8, float64(m.Rad)*0.8), ROuter))
	}
	at = append(at, m.nearOpen(polar(0, 120), RHeart), m.nearOpen(polar(120, 120), RHeart), m.nearOpen(polar(240, 120), RHeart), Hex{})
	m.marks = make([][]uint16, len(at))
	var wg sync.WaitGroup
	sem := make(chan struct{}, 2)
	for i, h := range at {
		wg.Go(func() {
			sem <- struct{}{}
			m.marks[i] = m.flood(h)
			<-sem
		})
	}
	wg.Wait()
	m.path.pool.New = func() any {
		return &scratch{stamp: make([]uint32, len(m.Tiles)), g: make([]uint16, len(m.Tiles)), from: make([]uint8, len(m.Tiles))}
	}
	m.path.cache = map[pathKey][]Pt{}
}

func (m *Map) nearOpen(at Hex, ring int) Hex {
	for d := 0; ; d++ {
		found, out := false, at
		m.Each(at, d, func(h Hex) {
			if !found && m.cost[m.idx(h)] > 0 && m.Ring(h) == ring {
				found, out = true, h
			}
		})
		if found {
			return out
		}
	}
}

func (m *Map) dirs() [6]int { return [6]int{1, m.W, m.W - 1, -1, -m.W, -m.W + 1} }

// flood is Dijkstra from one tile over the whole world, every gap open.
func (m *Map) flood(from Hex) []uint16 {
	d := make([]uint16, len(m.Tiles))
	for i := range d {
		d[i] = noWay
	}
	bkt := make([][]int32, 1<<14)
	s := m.idx(from)
	d[s] = 0
	bkt[0] = append(bkt[0], int32(s))
	dirs := m.dirs()
	for c := 0; c < len(bkt); c++ {
		for k := 0; k < len(bkt[c]); k++ {
			i := int(bkt[c][k])
			if int(d[i]) != c {
				continue
			}
			for _, o := range dirs {
				j := i + o
				if j < 0 || j >= len(d) || m.cost[j] == 0 {
					continue
				}
				if n := c + int(m.cost[i]) + int(m.cost[j]); n < int(d[j]) && n < len(bkt) {
					d[j] = uint16(n)
					bkt[n] = append(bkt[n], int32(j))
				}
			}
		}
	}
	return d
}

// Open tells whether a march may stand on the tile.
func (m *Map) Open(h Hex) bool { return m.Inside(h) && m.cost[m.idx(h)] > 0 }

// Path finds the way from a to b. nil when there is none (a Pass on the way is closed). The result is shared:
// do not change it.
func (m *Map) Path(a, b Hex, open Gaps) []Pt {
	if !m.Open(a) || !m.Open(b) {
		return nil
	}
	if !m.wallsOpen(a, b, open) {
		return nil
	}
	key := pathKey{a, b, open}
	m.path.mu.Lock()
	p, ok := m.path.cache[key]
	if ok {
		m.path.Hits++
	} else {
		m.path.Miss++
	}
	m.path.mu.Unlock()
	if ok {
		return p
	}
	p = m.corners(m.search(a, b, open), open)
	m.path.mu.Lock()
	if len(m.path.cache) >= pathCacheMax { // drop a quarter, whichever come first
		n := 0
		for k := range m.path.cache {
			delete(m.path.cache, k)
			if n++; n > pathCacheMax/4 {
				break
			}
		}
	}
	m.path.cache[key] = p
	m.path.mu.Unlock()
	return p
}

// PathStats returns cache hits and misses.
func (m *Map) PathStats() (hits, miss int64) {
	m.path.mu.Lock()
	defer m.path.mu.Unlock()
	return m.path.Hits, m.path.Miss
}

// wallsOpen: is there an open gap in every wall between the two tiles' rings?
func (m *Map) wallsOpen(a, b Hex, open Gaps) bool {
	ra, rb := m.Ring(a), m.Ring(b)
	for r := min(ra, rb); r < max(ra, rb); r++ { // the wall between ring r and r+1: Gates, inner, outer
		if open>>(uint(2-r)*6)&63 == 0 {
			return false
		}
	}
	return true
}

func (m *Map) search(a, b Hex, open Gaps) []int32 {
	s := m.path.pool.Get().(*scratch)
	defer m.path.pool.Put(s)
	s.turn++
	if s.turn == 0 {
		clear(s.stamp)
		s.turn = 1
	}
	for i := range s.bkt {
		s.bkt[i] = s.bkt[i][:0]
	}
	src, dst := m.idx(a), m.idx(b)
	// the four landmarks that say most about this pair
	type mk struct {
		d []uint16
		t int
	}
	var use [4]mk
	var gain [4]int
	for _, d := range m.marks {
		if d[src] == noWay || d[dst] == noWay {
			continue
		}
		v := abs(int(d[src]) - int(d[dst]))
		for i := range gain {
			if use[i].d == nil || v > gain[i] {
				copy(use[i+1:], use[i:3])
				copy(gain[i+1:], gain[i:3])
				use[i], gain[i] = mk{d, int(d[dst])}, v
				break
			}
		}
	}
	h := func(i int) int {
		best := Dist(m.hexAt(i), b) * CostTile
		for k := range use {
			if use[k].d != nil {
				if v := abs(int(use[k].d[i]) - use[k].t); v > best {
					best = v
				}
			}
		}
		return best
	}
	base := h(src)
	push := func(f, i int) {
		f -= base
		for f >= len(s.bkt) {
			s.bkt = append(s.bkt, nil)
		}
		s.bkt[f] = append(s.bkt[f], int32(i))
	}
	s.stamp[src], s.g[src], s.from[src] = s.turn, 0, 255
	push(base, src)
	dirs := m.dirs()
	for f := 0; f < len(s.bkt); f++ {
		for len(s.bkt[f]) > 0 {
			n := len(s.bkt[f]) - 1
			i := int(s.bkt[f][n])
			s.bkt[f] = s.bkt[f][:n]
			g := int(s.g[i])
			if g+h(i)-base < f {
				continue // reached more cheaply since
			}
			if i == dst {
				var out []int32
				for j := dst; ; {
					out = append(out, int32(j))
					if s.from[j] == 255 {
						break
					}
					j -= dirs[s.from[j]]
				}
				for x, y := 0, len(out)-1; x < y; x, y = x+1, y-1 {
					out[x], out[y] = out[y], out[x]
				}
				return out
			}
			for k, o := range dirs {
				j := i + o
				if j < 0 || j >= len(m.cost) || m.cost[j] == 0 {
					continue
				}
				if p := m.gap[j]; p >= 0 && open>>uint(p)&1 == 0 {
					continue
				}
				ng := g + int(m.cost[i]) + int(m.cost[j])
				if s.stamp[j] == s.turn && int(s.g[j]) <= ng {
					continue
				}
				s.stamp[j], s.g[j], s.from[j] = s.turn, uint16(ng), uint8(k)
				push(ng+h(j), j)
			}
		}
	}
	return nil
}

// line walks the straight line between two tiles and returns its cost, or -1 when something is in the way.
func (m *Map) line(a, b Hex, open Gaps, limit int) int {
	n := Dist(a, b)
	c, last := 0, int(m.cost[m.idx(a)])
	for i := 1; i <= n; i++ {
		t := float64(i) / float64(n)
		// a hair off the exact middle, so that a line along an edge always falls on the same side
		h := round(float64(a.Q)+float64(b.Q-a.Q)*t+1e-6, float64(a.R)+float64(b.R-a.R)*t+2e-6)
		k := m.idx(h)
		if m.cost[k] == 0 || (m.gap[k] >= 0 && open>>uint(m.gap[k])&1 == 0) {
			return -1
		}
		if c += last + int(m.cost[k]); c > limit {
			return -1
		}
		last = int(m.cost[k])
	}
	return c
}

// corners keeps only the tiles where the march turns: between two of them it walks a straight line that costs no more
// than the tiles it replaces.
func (m *Map) corners(tiles []int32, open Gaps) []Pt {
	if tiles == nil {
		return nil
	}
	cost := make([]int32, len(tiles))
	for i := 1; i < len(tiles); i++ {
		cost[i] = cost[i-1] + int32(m.cost[tiles[i-1]]) + int32(m.cost[tiles[i]])
	}
	out := []Pt{{m.hexAt(int(tiles[0])), 0}}
	for i := 0; i < len(tiles)-1; {
		best, miss := i+1, 0
		for j := i + 2; j < len(tiles) && miss < 4; j++ {
			if m.line(m.hexAt(int(tiles[i])), m.hexAt(int(tiles[j])), open, int(cost[j]-cost[i])) >= 0 {
				best, miss = j, 0
			} else {
				miss++
			}
		}
		out = append(out, Pt{m.hexAt(int(tiles[best])), cost[best]})
		i = best
	}
	return out
}

// Pos is where a march is after `c` cost units of a path, in axial coordinates.
func Pos(p []Pt, c float64) (q, r float64) {
	if len(p) == 0 {
		return 0, 0
	}
	if c <= 0 {
		return float64(p[0].H.Q), float64(p[0].H.R)
	}
	for i := 1; i < len(p); i++ {
		if c <= float64(p[i].C) {
			a, b := p[i-1], p[i]
			t := (c - float64(a.C)) / float64(b.C-a.C)
			return float64(a.H.Q) + float64(b.H.Q-a.H.Q)*t, float64(a.H.R) + float64(b.H.R-a.H.R)*t
		}
	}
	l := p[len(p)-1].H
	return float64(l.Q), float64(l.R)
}

// Cost is a path's whole cost.
func Cost(p []Pt) int32 {
	if len(p) == 0 {
		return 0
	}
	return p[len(p)-1].C
}

// Back is the way home from `c` units along a path: the same corners in reverse, starting where the march is.
func Back(p []Pt, c float64) []Pt {
	full := Cost(p)
	if c >= float64(full) {
		c = float64(full)
	}
	q, r := Pos(p, c)
	out := []Pt{{round(q, r), 0}}
	for i := len(p) - 1; i >= 0; i-- {
		if d := c - float64(p[i].C); d > 0 {
			out = append(out, Pt{p[i].H, int32(math.Ceil(d))})
		}
	}
	if len(out) == 1 {
		out = append(out, Pt{p[0].H, 1})
	}
	return out
}
