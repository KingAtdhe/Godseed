package worldmap

import (
	"bytes"
	"testing"
	"time"

	"godseed/server/rules"
)

var tm = Generate(7)

func TestSameSeedSameWorld(t *testing.T) {
	if b := Generate(7); b.Hash != tm.Hash || !bytes.Equal(b.Tiles, tm.Tiles) {
		t.Fatal("the same seed made two worlds")
	}
	if Generate(8).Hash == tm.Hash {
		t.Fatal("two seeds made the same world")
	}
}

func TestWorldLayout(t *testing.T) {
	for _, seed := range []uint64{1, 2, 3, 7, 99} {
		m := Generate(seed)
		n, kinds := 0, map[int]int{}
		for i := range m.Tiles {
			if h := m.hexAt(i); m.Inside(h) {
				n++
				if h != m.hexAt(m.idx(h)) {
					t.Fatal("index and hex disagree")
				}
			}
		}
		if n != 3*256*257+1 { // 197,377: the design's "about 197,000 tiles"
			t.Fatalf("seed %d: %d tiles", seed, n)
		}
		for _, s := range m.Sites {
			kinds[s.Kind]++
			if s.Kind < Pass1 && !m.Open(s.Pos) {
				t.Fatalf("seed %d: site on blocked ground", seed)
			}
		}
		o := rules.O.Map
		want := map[int]int{Node: o.Nodes["outer"] + o.Nodes["heart"] + o.Nodes["shrine"], SLair: o.Lairs["outer"] + o.Lairs["heart"] + o.Lairs["shrine"],
			Shrine: 36, Pass1: 6, Pass2: 6, Gate: 6, Heart: 1, Behemoth: 12}
		for k, v := range want {
			if kinds[k] != v {
				t.Errorf("seed %d: %d of %s, want %d", seed, kinds[k], KindName[k], v)
			}
		}
		// every open tile of a ring is reachable inside it, and no wall leaks while its gaps are closed
		at := map[int]Hex{}
		count := map[int]int{}
		for i := range m.Tiles {
			if m.cost[i] > 0 && m.gap[i] < 0 {
				at[m.Ring(m.hexAt(i))] = m.hexAt(i)
				count[m.Ring(m.hexAt(i))]++
			}
		}
		for ring, from := range at {
			seen := map[int]bool{m.idx(from): true}
			st := []Hex{from}
			for len(st) > 0 {
				h := st[len(st)-1]
				st = st[:len(st)-1]
				for _, d := range Dirs {
					x := H(int(h.Q+d.Q), int(h.R+d.R))
					if m.Open(x) && m.gap[m.idx(x)] < 0 && !seen[m.idx(x)] {
						if m.Ring(x) != ring && Dist(x, Hex{}) != 0 {
							// a wall's own rings straddle the border: only the far side counts
							for _, w := range []int{o.Wall1, o.Wall2, o.Wall3} {
								if (h.Radius() > w) != (x.Radius() > w) {
									t.Fatalf("seed %d: the wall at %d leaks at %v", seed, w, x)
								}
							}
						}
						seen[m.idx(x)] = true
						st = append(st, x)
					}
				}
			}
			if len(seen) != count[ring] {
				t.Errorf("seed %d: ring %s: %d of %d tiles reachable", seed, RingName[ring], len(seen), count[ring])
			}
		}
	}
}

func openHex(r *rng, m *Map, ring int) Hex {
	for {
		h := m.hexAt(r.n(len(m.Tiles)))
		if m.Open(h) && (ring < 0 || m.Ring(h) == ring) && m.gap[m.idx(h)] < 0 {
			return h
		}
	}
}

func TestPathsAreCheapestAndWalkable(t *testing.T) {
	r := rng(5)
	all := Gaps(1<<18 - 1)
	for i := 0; i < 12; i++ {
		a := openHex(&r, tm, -1)
		d := tm.flood(a)
		for j := 0; j < 25; j++ {
			b := openHex(&r, tm, -1)
			p := tm.Path(a, b, all)
			if p == nil || int(Cost(p)) != int(d[tm.idx(b)]) {
				t.Fatalf("%v to %v: cost %d, the cheapest is %d", a, b, Cost(p), d[tm.idx(b)])
			}
			for k := 1; k < len(p); k++ {
				if c := tm.line(p[k-1].H, p[k].H, all, 1<<30); c < 0 || c > int(p[k].C-p[k-1].C) {
					t.Fatalf("leg %d of %v to %v is not walkable for its price", k, a, b)
				}
			}
		}
	}
}

func TestClosedPassesStopMarches(t *testing.T) {
	r := rng(9)
	for i := 0; i < 40; i++ {
		out, in := openHex(&r, tm, ROuter), openHex(&r, tm, RHeart)
		if tm.Path(out, in, 0) != nil {
			t.Fatal("a march went through a closed wall")
		}
		p := tm.Path(out, in, 1<<2) // only the third outer Pass is open
		if p == nil {
			t.Fatal("no way through the open Pass")
		}
		through := false
		for k := 1; k < len(p); k++ {
			n := Dist(p[k-1].H, p[k].H)
			for s := 0; s <= n; s++ {
				f := float64(s) / float64(n)
				h := round(float64(p[k-1].H.Q)+float64(p[k].H.Q-p[k-1].H.Q)*f+1e-6, float64(p[k-1].H.R)+float64(p[k].H.R-p[k-1].H.R)*f+2e-6)
				if g := tm.gap[tm.idx(h)]; g == 2 {
					through = true
				} else if g >= 0 {
					t.Fatalf("went through closed gap %d", g)
				}
			}
		}
		if !through {
			t.Fatal("did not use the open Pass")
		}
		if tm.Path(out, openHex(&r, tm, RShrine), 1<<2) != nil {
			t.Fatal("went through the inner wall")
		}
	}
}

func TestBundle(t *testing.T) {
	b := tm.Bundle()
	t.Logf("land bundle: %d bytes", len(b))
	m, err := FromBundle(b)
	if err != nil {
		t.Fatal(err)
	}
	if m.Hash != tm.Hash || len(m.Sites) != len(tm.Sites) || !bytes.Equal(m.cost, tm.cost) {
		t.Fatal("the land changed on its way through the bundle")
	}
	for i := range m.gap {
		if m.gap[i] != tm.gap[i] {
			t.Fatalf("gap at %v: %d, was %d", m.hexAt(i), m.gap[i], tm.gap[i])
		}
	}
	b[len(b)/2] ^= 1
	if _, err := FromBundle(b); err == nil {
		t.Fatal("a damaged bundle was accepted")
	}
}

func TestPosAndBack(t *testing.T) {
	r := rng(3)
	for i := 0; i < 200; i++ {
		p := tm.Path(openHex(&r, tm, ROuter), openHex(&r, tm, ROuter), 0)
		if len(p) < 2 {
			continue
		}
		c := r.f() * float64(Cost(p))
		q, rr := Pos(p, c)
		b := Back(p, c)
		if b[len(b)-1].H != p[0].H {
			t.Fatal("the way back does not lead home")
		}
		if d := Dist(b[0].H, round(q, rr)); d > 0 {
			t.Fatal("the way back starts somewhere else")
		}
		for k := 1; k < len(b); k++ {
			if b[k].C <= b[k-1].C {
				t.Fatal("costs do not rise on the way back")
			}
		}
	}
}

// TestPathSpeed prints how long searches take: near targets as in play, and anywhere in the Outer Wilds.
func TestPathSpeed(t *testing.T) {
	r := rng(11)
	run := func(name string, pick func() (Hex, Hex)) {
		n := 400
		var worst, sum time.Duration
		for i := 0; i < n; i++ {
			a, b := pick()
			t0 := time.Now()
			tiles := tm.search(a, b, 1<<18-1)
			tm.corners(tiles, 1<<18-1)
			d := time.Since(t0)
			sum += d
			worst = max(worst, d)
		}
		t.Logf("%s: mean %v, worst %v", name, sum/time.Duration(n), worst)
		if sum/time.Duration(n) > 60*time.Millisecond {
			t.Errorf("%s: too slow", name)
		}
	}
	run("within 40 tiles", func() (Hex, Hex) {
		for {
			a := openHex(&r, tm, ROuter)
			b := H(int(a.Q)+r.n(81)-40, int(a.R)+r.n(81)-40)
			if Dist(a, b) <= 40 && tm.Open(b) && tm.Ring(b) == ROuter {
				return a, b
			}
		}
	})
	run("anywhere in the Outer Wilds", func() (Hex, Hex) { return openHex(&r, tm, ROuter), openHex(&r, tm, ROuter) })
	run("anywhere in the world", func() (Hex, Hex) { return openHex(&r, tm, -1), openHex(&r, tm, -1) })
}
