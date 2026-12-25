package worldmap

import (
	"bytes"
	"compress/gzip"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"io"
	"math"
	"sort"

	"godseed/server/rules"
)

// What stands on a tile (the low 4 bits of a terrain byte; the high 4 are the sector's land).
const (
	Void     = iota // outside the world
	Plain           // open ground
	Forest          // slows marches (online.json forest_speed)
	Mountain        // blocks
	River           // blocks
	Bridge          // a way over a river
	Ford            // a way over a river
	PassGap         // the gap in a mountain wall where a Pass stands: open or closed, see Map.Pass
	GateGap         // the same in the Godwell's own wall: the six Gates
)

// Site kinds.
const (
	Node = iota
	SLair
	Shrine
	Pass1 // outer wall
	Pass2 // inner wall
	Gate
	Heart
	Behemoth // a lair only a rally can beat
)

var KindName = []string{"node", "lair", "shrine", "pass1", "pass2", "gate", "heart", "behemoth"}

const (
	RGodwell = iota
	RShrine
	RHeart
	ROuter
)

var RingName = []string{"godwell", "shrine", "heart", "outer"}

// Site is a fixed place of the world. Its id is its index in Map.Sites and never changes in a season.
type Site struct {
	Kind  int
	Level int
	Res   rules.Res // of a Node
	Pos   Hex
}

func (s Site) MarshalJSON() ([]byte, error) {
	return json.Marshal([5]int{s.Kind, s.Level, int(s.Res), int(s.Pos.Q), int(s.Pos.R)})
}

func (s *Site) UnmarshalJSON(b []byte) error {
	var a [5]int
	if err := json.Unmarshal(b, &a); err != nil {
		return err
	}
	*s = Site{a[0], a[1], rules.Res(a[2]), H(a[3], a[4])}
	return nil
}

// Size is how much a full field holds.
func (s Site) Size() int64 {
	if s.Kind != Node {
		return 0
	}
	return rules.R.World.NodeSize[s.Level]
}

// Map is a world's land. It does not change during a season, so everybody may read it without a lock.
type Map struct {
	Seed  uint64
	Rad   int
	W     int    // width of a row: 2 Rad + 2 (an empty column at the front keeps rows from touching)
	Tiles []byte // 2 Rad + 1 rows, index (r+Rad)*W + q+Rad+1
	Sites []Site
	Hash  string // of tiles and sites: clients keep the land on disk under this name

	cost  []uint8 // 0 = blocked, else half the cost of crossing the tile
	gap   []int8  // which gap stands on the tile (0..17), -1 = none
	marks [][]uint16
	path  pathPool
}

// A step costs half of the tile it leaves and half of the tile it enters, so a way costs the same in both directions.
const (
	costPlain = 4             // half a tile of open ground
	CostTile  = 2 * costPlain // a whole one
)

func costForest() uint8 { return uint8(math.Round(costPlain / rules.O.ForestSpeed)) }

func (m *Map) idx(h Hex) int     { return (int(h.R)+m.Rad)*m.W + int(h.Q) + m.Rad + 1 }
func (m *Map) hexAt(i int) Hex   { return H(i%m.W-m.Rad-1, i/m.W-m.Rad) }
func (m *Map) Inside(h Hex) bool { return h.Radius() <= m.Rad }

// Kind of ground at a tile.
func (m *Map) Kind(h Hex) int {
	if !m.Inside(h) {
		return Void
	}
	return int(m.Tiles[m.idx(h)] & 15)
}

// Sector 0..5, in the order of rules.json "sectors".
func Sector(h Hex) int {
	a := h.Angle()
	best, bd := 0, 999.0
	for i := 0; i < 6; i++ {
		if d := angDist(a, sectorAng(i)); d < bd-1e-9 {
			best, bd = i, d
		}
	}
	return best
}

func sectorAng(i int) float64 { return math.Mod(90+60*float64(i), 360) }

// Ring of a tile.
func (m *Map) Ring(h Hex) int {
	c := rules.O.Map
	switch d := h.Radius(); {
	case d < c.Wall3:
		return RGodwell
	case d < c.Wall2:
		return RShrine
	case d < c.Wall1:
		return RHeart
	}
	return ROuter
}

// rng is splitmix64: the same numbers on every machine.
type rng uint64

func (r *rng) next() uint64 {
	*r += 0x9E3779B97F4A7C15
	z := uint64(*r)
	z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9
	z = (z ^ (z >> 27)) * 0x94D049BB133111EB
	return z ^ (z >> 31)
}
func (r *rng) n(n int) int    { return int(r.next() % uint64(n)) }
func (r *rng) f() float64     { return float64(r.next()>>11) / (1 << 53) }
func (r *rng) in(a []int) int { return a[0] + r.n(a[1]-a[0]+1) }

// noise is value noise with two octaves, 0..1.
func noise(seed uint64, x, z, scale float64) float64 {
	at := func(ix, iz int) float64 {
		r := rng(seed ^ uint64(uint32(ix))*0x9E3779B185EBCA87 ^ uint64(uint32(iz))*0xC2B2AE3D27D4EB4F)
		return r.f()
	}
	one := func(x, z float64) float64 {
		fx, fz := math.Floor(x), math.Floor(z)
		ix, iz := int(fx), int(fz)
		u, v := x-fx, z-fz
		u, v = u*u*(3-2*u), v*v*(3-2*v)
		a := at(ix, iz)*(1-u) + at(ix+1, iz)*u
		b := at(ix, iz+1)*(1-u) + at(ix+1, iz+1)*u
		return a*(1-v) + b*v
	}
	return one(x/scale, z/scale)*0.67 + one(x/scale*2.1+17, z/scale*2.1+31)*0.33
}

// Generate makes the world of a seed.
func Generate(seed uint64) *Map {
	c := rules.O.Map
	m := &Map{Seed: seed, Rad: c.Radius, W: 2*c.Radius + 2}
	m.Tiles = make([]byte, m.W*(2*m.Rad+1))
	m.gap = make([]int8, len(m.Tiles))
	for i := range m.gap {
		m.gap[i] = -1
	}
	keep := make([]bool, len(m.Tiles)) // ground the scattered mountains must leave free
	var gaps []Site
	set := func(h Hex, k int) {
		i := m.idx(h)
		m.Tiles[i] = m.Tiles[i]&0xF0 | byte(k)
	}
	clearAt := func(at Hex, rad int) {
		each(at, rad, func(h Hex) {
			if m.Inside(h) {
				keep[m.idx(h)] = true
			}
		})
	}

	// land: open ground, forests, scattered mountains
	raw := make([]byte, m.W*(2*m.Rad+1))
	for i := range m.Tiles {
		h := m.hexAt(i)
		if !m.Inside(h) {
			continue
		}
		sec := Sector(h)
		x, z := h.XZ()
		k := Plain
		wood := map[string]float64{"forest": 0.47, "marsh": 0.62, "snow": 0.6, "steppe": 0.7, "grass": 0.6}[rules.R.World.Sectors[sec]]
		if noise(seed^1, x, z, 9) > wood {
			k = Forest
		}
		rock := map[string]float64{"snow": 0.70, "steppe": 0.78, "marsh": 0.80}[rules.R.World.Sectors[sec]]
		if rock == 0 {
			rock = 0.75
		}
		if m.Ring(h) == RGodwell {
			k, rock = Plain, 0.72
		}
		if noise(seed^2, x, z, 13) > rock {
			k = Mountain
		}
		raw[i] = byte(k)
		m.Tiles[i] = byte(sec<<4 | k)
	}

	// the mountain walls, three tiles thick and rough at the foot, with six gaps each
	walls := []struct {
		rad  int
		ang  float64
		tile int
		kind int
		lv   int
	}{{c.Wall1, 30, PassGap, Pass1, 6}, {c.Wall2, 0, PassGap, Pass2, 10}, {c.Wall3, 30, GateGap, Gate, 14}}
	for wi, w := range walls {
		var centre [6]Hex
		for k := 0; k < 6; k++ {
			ang := w.ang + 60*float64(k)
			best := math.Inf(1)
			for r := float64(w.rad) * 0.84; r <= float64(w.rad)*1.02; r += 0.25 {
				h := polar(ang, r)
				if h.Radius() == w.rad {
					x, z := h.XZ()
					a := ang * math.Pi / 180
					if lat := math.Abs(x*math.Sin(a) - z*math.Cos(a)); lat < best-1e-9 {
						best, centre[k] = lat, h
					}
				}
			}
			gaps = append(gaps, Site{Kind: w.kind, Level: w.lv, Pos: centre[k]})
			clearAt(centre[k], 7)
		}
		for i := range m.Tiles {
			h := m.hexAt(i)
			if !m.Inside(h) {
				continue
			}
			d := abs(h.Radius() - w.rad)
			if d > 5 {
				continue
			}
			x, z := h.XZ()
			gap, near := -1, 99.0
			for k := 0; k < 6; k++ {
				if a := w.ang + 60*float64(k); angDist(h.Angle(), a) < 30 {
					a *= math.Pi / 180
					if lat := math.Abs(x*math.Sin(a) - z*math.Cos(a)); lat < near {
						gap, near = k, lat
					}
				}
			}
			switch {
			case d <= 1 && near <= 1.3:
				set(h, w.tile)
				m.gap[i] = int8(wi*6 + gap)
				keep[i] = true
			case d <= 1:
				set(h, Mountain)
				raw[i] = Mountain
				keep[i] = false
			case near > 6 && noise(seed^3, x, z, 5) > 0.35+0.09*float64(d-2):
				set(h, Mountain)
			}
		}
	}
	// a wall must stand whole: what is on its three rings and is no gap is mountain for good
	solid := func(h Hex) bool {
		for _, w := range walls {
			if abs(h.Radius()-w.rad) <= 1 && m.gap[m.idx(h)] < 0 {
				return true
			}
		}
		return false
	}

	// rivers: in the Outer Wilds on the borders of the sectors, three more in the Heartlands
	river := func(ang float64, from, to int, salt uint64, over []int) {
		h := polar(ang, float64(from))
		for h.Radius() != from { // polar is round, rings are hexagons
			x, z := h.XZ()
			f := float64(from) / float64(max(1, h.Radius()))
			h = At(x*f, z*f)
			if h.Radius() < from {
				h = step(h, 1, ang)
			} else if h.Radius() > from {
				h = step(h, -1, ang)
			}
		}
		var line []Hex
		for h.Radius() <= to && m.Inside(h) {
			line = append(line, h)
			x, z := h.XZ()
			a := ang * math.Pi / 180
			want := (noise(seed^salt, float64(h.Radius()), 0, 18) - 0.5) * 26
			best, bd := h, math.Inf(1)
			for _, dv := range Dirs {
				n := H(int(h.Q+dv.Q), int(h.R+dv.R))
				if n.Radius() != h.Radius()+1 {
					continue
				}
				nx, nz := n.XZ()
				lat := nz*math.Cos(a) - nx*math.Sin(a)
				if d := math.Abs(lat - want); d < bd-1e-9 {
					best, bd = n, d
				}
			}
			_, _ = x, z
			if best == h || !m.Inside(best) {
				break
			}
			h = best
		}
		for i, t := range line {
			k := River
			for j, o := range over {
				if j%2 == 0 && i == o {
					k = Bridge
				}
				if j%2 == 1 && i >= o && i < o+3 {
					k = Ford
				}
			}
			set(t, k)
			keep[m.idx(t)] = true
			if k != River {
				each(t, 3, func(n Hex) {
					if m.Inside(n) && !solid(n) {
						keep[m.idx(n)] = true
					}
				})
			}
		}
	}
	for k := 0; k < 6; k++ {
		river(float64(60*k), c.Wall1+2, c.Radius, uint64(10+k), []int{14, 30, 48, 62, 80})
	}
	for k := 0; k < 3; k++ {
		river(float64(15+120*k), c.Wall2+2, c.Wall1-2, uint64(20+k), []int{12, 24, 40, 52, 66})
	}

	// give back the ground that must stay open
	for i := range m.Tiles {
		if keep[i] && m.Tiles[i]&15 == Mountain && !solid(m.hexAt(i)) {
			m.Tiles[i] = m.Tiles[i]&0xF0 | Plain
		}
	}
	clearAt(Hex{}, 6)
	each(Hex{}, 6, func(h Hex) { set(h, Plain) })

	m.finish()
	m.fillPockets()
	m.finish()
	m.Sites = append([]Site{{Kind: Heart, Level: 18}}, gaps...)
	m.scatter(rng(seed ^ 0x51735))
	m.hash()
	m.landmarks()
	return m
}

func step(h Hex, by int, ang float64) Hex {
	best, bd := h, math.Inf(1)
	for _, d := range Dirs {
		n := H(int(h.Q+d.Q), int(h.R+d.R))
		if n.Radius() == h.Radius()+by {
			if a := angDist(n.Angle(), ang); a < bd {
				best, bd = n, a
			}
		}
	}
	return best
}

// each calls f for every tile within rad of h.
func each(h Hex, rad int, f func(Hex)) {
	for dq := -rad; dq <= rad; dq++ {
		for dr := max(-rad, -dq-rad); dr <= min(rad, -dq+rad); dr++ {
			f(H(int(h.Q)+dq, int(h.R)+dr))
		}
	}
}

// Each calls f for every tile of the world within rad of h.
func (m *Map) Each(h Hex, rad int, f func(Hex)) {
	each(h, rad, func(n Hex) {
		if m.Inside(n) {
			f(n)
		}
	})
}

// finish works out the path costs.
func (m *Map) finish() {
	m.cost = make([]uint8, len(m.Tiles))
	cf := costForest()
	for i, t := range m.Tiles {
		switch t & 15 {
		case Plain, Bridge, Ford, PassGap, GateGap:
			m.cost[i] = costPlain
		case Forest:
			m.cost[i] = cf
		}
	}
}

// fillPockets turns ground that cannot be reached inside its own ring into mountain, so that every open tile of a
// ring can be walked to from every other one without a Pass.
func (m *Map) fillPockets() {
	seen := make([]int32, len(m.Tiles))
	size := map[int32]int{}
	ring := map[int32]int{}
	id := int32(0)
	for i := range m.Tiles {
		if m.cost[i] == 0 || seen[i] != 0 || m.gap[i] >= 0 {
			continue
		}
		id++
		seen[i] = id
		ring[id] = m.Ring(m.hexAt(i))
		st := []int{i}
		for len(st) > 0 {
			j := st[len(st)-1]
			st = st[:len(st)-1]
			size[id]++
			h := m.hexAt(j)
			for _, d := range Dirs {
				n := H(int(h.Q+d.Q), int(h.R+d.R))
				if !m.Inside(n) {
					continue
				}
				if k := m.idx(n); seen[k] == 0 && m.cost[k] > 0 && m.gap[k] < 0 {
					seen[k] = id
					st = append(st, k)
				}
			}
		}
	}
	best := map[int]int32{}
	for i, n := range size {
		if b, ok := best[ring[i]]; !ok || n > size[b] || (n == size[b] && i < b) {
			best[ring[i]] = i
		}
	}
	for i := range m.Tiles {
		if seen[i] != 0 && best[ring[seen[i]]] != seen[i] {
			m.Tiles[i] = m.Tiles[i]&0xF0 | Mountain
		}
	}
}

// scatter places shrines, resource fields and Hollow lairs.
func (m *Map) scatter(r rng) {
	c := rules.O.Map
	taken := map[Hex]bool{}
	var spots []Hex
	put := func(s Site) {
		m.Sites = append(m.Sites, s)
		spots = append(spots, s.Pos)
		each(s.Pos, 2, func(h Hex) { taken[h] = true })
	}
	for _, s := range m.Sites {
		each(s.Pos, 4, func(h Hex) { taken[h] = true })
	}
	open := func(h Hex) bool {
		return m.Inside(h) && h.Radius() < m.Rad-1 && m.cost[m.idx(h)] > 0 && m.Kind(h) <= Forest && !taken[h]
	}
	for s := 0; s < 6; s++ { // six shrines a sector: an arc at three depths
		for k := 0; k < c.Shrines; k++ {
			depth := []float64{0.3, 0.55, 0.8}[k%3]
			rad := float64(c.Wall3) + depth*float64(c.Wall2-c.Wall3)
			ang := sectorAng(s) + []float64{-14, 14}[k/3%2] + float64(k%3-1)*4
			at := polar(ang, rad*0.95)
			for d := 0; ; d++ {
				found := false
				each(at, d, func(h Hex) {
					if !found && open(h) && m.Ring(h) == RShrine {
						at, found = h, true
					}
				})
				if found {
					break
				}
			}
			put(Site{Kind: Shrine, Level: 8, Pos: at})
		}
	}
	for _, g := range []struct {
		name string
		ring int
		rad  float64
		turn float64
	}{{"outer", ROuter, 0.5, 20}, {"heart", RHeart, 0.5, -20}} { // a Behemoth in every sector, off the straight way to the Pass
		lo, hi := float64(c.Wall1), float64(c.Radius)
		if g.ring == RHeart {
			lo, hi = float64(c.Wall2), float64(c.Wall1)
		}
		for s := 0; s < 6; s++ {
			for k := 0; k < c.Behemoths[g.name]; k++ {
				at := polar(sectorAng(s)+g.turn-float64(k)*2*g.turn, (lo+(hi-lo)*g.rad)*0.92)
				for d := 0; d < 40; d++ {
					found := false
					each(at, d, func(h Hex) {
						if !found && open(h) && m.Ring(h) == g.ring {
							at, found = h, true
						}
					})
					if found {
						put(Site{Kind: Behemoth, Level: rules.R.Behemoth.Level, Pos: at})
						break
					}
				}
			}
		}
	}
	rings := []struct {
		name   string
		id     int
		lo, hi int
	}{{"outer", ROuter, c.Wall1 + 6, c.Radius - 2}, {"heart", RHeart, c.Wall2 + 6, c.Wall1 - 6}, {"shrine", RShrine, c.Wall3 + 4, c.Wall2 - 6}}
	for _, g := range rings {
		var all []Hex
		each(Hex{}, g.hi, func(h Hex) {
			if h.Radius() >= g.lo && open(h) {
				all = append(all, h)
			}
		})
		sort.Slice(all, func(i, j int) bool { return m.idx(all[i]) < m.idx(all[j]) })
		for i := len(all) - 1; i > 0; i-- {
			j := r.n(i + 1)
			all[i], all[j] = all[j], all[i]
		}
		want := []int{Node, SLair}
		left := []int{c.Nodes[g.name], c.Lairs[g.name]}
		for _, h := range all {
			if left[0]+left[1] == 0 {
				break
			}
			if taken[h] {
				continue
			}
			k := 0
			if r.n(left[0]+left[1]) >= left[0] {
				k = 1
			}
			left[k]--
			s := Site{Kind: want[k], Pos: h}
			// the nearer the rim, the lower the level: new cities start among the easy ones
			depth := 1 - float64(h.Radius()-g.lo)/float64(g.hi-g.lo)
			pick := func(lv []int) int {
				return min(lv[1], lv[0]+int((depth*0.6+r.f()*0.5)*float64(lv[1]-lv[0]+1)))
			}
			if k == 0 {
				s.Level = pick(rules.R.World.NodeLevels[g.name])
				pool := nodePool(rules.R.World.Sectors[Sector(h)], g.id)
				s.Res = pool[r.n(len(pool))]
			} else {
				s.Level = pick(rules.R.World.LairLevels[g.name])
			}
			put(s)
		}
	}
}

// nodePool is what grows in a land (WorldGen._node_res).
func nodePool(land string, ring int) []rules.Res {
	g, t, s := rules.Grain, rules.Timber, rules.Stone
	pool := []rules.Res{g, g, t, t, s}
	switch land {
	case "snow":
		pool = []rules.Res{s, s, t}
	case "forest":
		pool = []rules.Res{t, t, t, g}
	case "marsh":
		pool = []rules.Res{t, g, s}
	case "steppe":
		pool = []rules.Res{g, g, g, s}
	}
	if ring != ROuter {
		pool = append(pool, rules.Ore, rules.Ore)
	}
	return pool
}

func (m *Map) hash() {
	h := sha256.New()
	h.Write(m.Tiles)
	b, _ := json.Marshal(m.Sites)
	h.Write(b)
	m.Hash = hex.EncodeToString(h.Sum(nil))[:16]
}

// Bundle is the land as clients download it (GET /v1/land): gzip of one JSON line with the sites, a newline, then the
// raw tiles. It is also what the database keeps, so a running season never depends on the generator.
type bundleHead struct {
	V       int      `json:"v"`
	Seed    string   `json:"seed"`
	Radius  int      `json:"radius"`
	W       int      `json:"w"`
	Hash    string   `json:"hash"`
	Kinds   []string `json:"kinds"`
	Sectors []string `json:"sectors"`
	Res     []string `json:"res"`
	Sites   []Site   `json:"sites"`
}

func (m *Map) Bundle() []byte {
	var b bytes.Buffer
	z, _ := gzip.NewWriterLevel(&b, 9)
	js, _ := json.Marshal(bundleHead{1, fmt.Sprint(m.Seed), m.Rad, m.W, m.Hash, KindName, rules.R.World.Sectors, rules.ResName[:], m.Sites})
	z.Write(js)
	z.Write([]byte{'\n'})
	z.Write(m.Tiles)
	z.Close()
	return b.Bytes()
}

// FromBundle reads what Bundle wrote.
func FromBundle(b []byte) (*Map, error) {
	z, err := gzip.NewReader(bytes.NewReader(b))
	if err != nil {
		return nil, err
	}
	raw, err := io.ReadAll(z)
	if err != nil {
		return nil, err
	}
	nl := bytes.IndexByte(raw, '\n')
	if nl < 0 {
		return nil, fmt.Errorf("land: no header")
	}
	var h bundleHead
	if err := json.Unmarshal(raw[:nl], &h); err != nil {
		return nil, err
	}
	m := &Map{Rad: h.Radius, W: h.W, Tiles: raw[nl+1:], Sites: h.Sites}
	fmt.Sscan(h.Seed, &m.Seed)
	if m.W != 2*m.Rad+2 || len(m.Tiles) != m.W*(2*m.Rad+1) {
		return nil, fmt.Errorf("land: wrong size")
	}
	if m.hash(); m.Hash != h.Hash {
		return nil, fmt.Errorf("land: damaged (hash %s, want %s)", m.Hash, h.Hash)
	}
	m.gap = make([]int8, len(m.Tiles))
	for i := range m.gap {
		m.gap[i] = -1
	}
	for g, s := range m.Sites {
		if s.Kind >= Pass1 && s.Kind <= Gate { // sites 1..18 are the gaps in order
			m.Each(s.Pos, 3, func(n Hex) {
				if k := m.Kind(n); k == PassGap || k == GateGap {
					m.gap[m.idx(n)] = int8(g - 1)
				}
			})
		}
	}
	m.finish()
	m.landmarks()
	return m, nil
}
