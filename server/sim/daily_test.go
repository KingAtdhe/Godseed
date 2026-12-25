package sim

import (
	"testing"
	"time"

	"godseed/server/rules"
	"godseed/server/worldmap"
)

func TestRites(t *testing.T) {
	b := newBench(t)
	p, o := b.player("Saba", "ember"), b.player("Other", "ember")
	r := b.ritesAt(p, b.now)
	if len(r.List) != 5 || r.List[0].ID != "hunt" {
		t.Fatalf("%+v", r)
	}
	if q := b.ritesAt(o, b.now); q.List[3] != r.List[3] {
		t.Fatal("two players alike have different Rites")
	}
	b.refused(p, ELocked, "rite_claim", obj{"id": "hunt"})
	b.refused(p, ELocked, "rite_all", obj{})
	b.gift(p, goods(50000), units("Militia", 34))
	for _, l := range r.List {
		b.lock()
		b.note(p, rules.R.Rites.Pool[l.ID].Event, l.Goal+3, b.now)
		b.unlock()
	}
	ich, grain := p.Stock[rules.Ichor], p.Stock[rules.Grain]
	for _, l := range r.List {
		b.do(p, "rite_claim", obj{"id": l.ID})
		b.refused(p, EState, "rite_claim", obj{"id": l.ID})
	}
	b.do(p, "rite_all", obj{})
	b.refused(p, EState, "rite_all", obj{})
	if p.Stock[rules.Ichor]-ich != 5*5+25 || p.Stock[rules.Grain]-grain < 5*400 || p.Pass != 80 || p.Stock[rules.Speed5] != 5 {
		t.Fatalf("rewards: %v, pass %d", p.Stock, p.Pass)
	}
	b.refused(p, ELocked, "pass_claim", obj{"step": 1})
	p.Pass = 550
	b.do(p, "pass_claim", obj{"step": 5})
	b.refused(p, EState, "pass_claim", obj{"step": 5})
	b.refused(p, ELocked, "pass_claim", obj{"step": 5, "paid": true})
	b.pass(25 * time.Hour)
	if q := b.ritesAt(p, b.now); q.Day == r.Day || q.All || q.List[0].N != 0 {
		t.Fatal("yesterday's Rites")
	}
	// what one really does counts
	b.do(p, "collect", obj{})
	b.do(p, "build", obj{"id": "sanctum"})
	b.do(p, "train", obj{"type": "Militia", "n": 7})
	b.pass(time.Minute)
	b.sound()
	b.restart()
}

func TestSpeedupsAndIchor(t *testing.T) {
	b := newBench(t)
	p := b.player("Saba", "ember")
	b.pass(8 * 24 * time.Hour)
	b.raise(p, 2, obj2{"barracks": 1})
	b.gift(p, goods(3000000), Units{})
	b.gift(p, Stock{rules.Speed5: 3, rules.Speed480: 9, rules.Ichor: 5000}, Units{})
	b.do(p, "build", obj{"id": "sanctum"}) // level 11: four hours
	left := p.Build[0].End - b.now
	b.refused(p, EPoor, "speedup", obj{"target": "build:sanctum", "item": "h1"})
	b.refused(p, ENotFound, "speedup", obj{"target": "build:farm", "item": "m5"})
	b.do(p, "speedup", obj{"target": "build:sanctum", "item": "m5", "n": 2})
	if d := left - (p.Build[0].End - b.now); d != 600000 {
		t.Fatalf("two of five minutes cut %d ms", d)
	}
	if out := b.do(p, "speedup", obj{"target": "build:sanctum", "item": "h8", "n": 5}); out["used"].(float64) != 1 || p.B["sanctum"] != 11 {
		t.Fatalf("one is enough: %v, Sanctum %d", out, p.B["sanctum"])
	}
	// the training queue, with a rest that carries on to the next troop
	b.do(p, "train", obj{"type": "Militia", "n": 40})
	b.do(p, "train", obj{"type": "Slinger", "n": 40})
	n := p.Army.Total()
	b.do(p, "speedup", obj{"target": "train", "item": "m5"})
	if got := p.Army.Total() - n; got != 25 { // 300 s at 12 s each
		t.Fatalf("five minutes trained %d", got)
	}
	ich := p.Stock[rules.Ichor]
	out := b.do(p, "finish", obj{"target": "train"})
	if len(p.Train) != 0 || p.Army.Total()-n != 80 || ich-p.Stock[rules.Ichor] != int64(out["cost"].(float64)) || out["cost"].(float64) != 11 {
		t.Fatalf("finished for %v, %d troops", out, p.Army.Total()-n)
	}
	// at most 48 hours a week
	for i := 0; i < 20; i++ {
		b.gift(p, goods(3000000), Units{})
		b.gift(p, Stock{rules.Ichor: 3000}, Units{})
		b.raise(p, 3, nil)
		b.do(p, "build", obj{"id": "sanctum"})
		if _, err := b.try(p, "finish", obj{"target": "build:sanctum"}); err != nil {
			if err.(*Err).Code != EWeek || b.ichorLeft(p) > 48*60-1000 {
				t.Fatal(err, b.ichorLeft(p))
			}
			b.pass(7 * 24 * time.Hour)
			if b.ichorLeft(p) != 48*60 {
				t.Fatal("a new week")
			}
			b.sound()
			return
		}
	}
	t.Fatal("no weekly limit")
}

func TestLateJoinersEarnDouble(t *testing.T) {
	b := newBench(t)
	var old []*Player
	for _, n := range []string{"Old one", "Old two", "Old three"} {
		p := b.player(n, "ember")
		b.raise(p, 2, nil)
		old = append(old, p)
	}
	b.pass(20 * 24 * time.Hour)
	p := b.player("Newcomer", "ember")
	give := func(p *Player) int64 {
		b.lock()
		defer b.unlock()
		was := p.Faith
		b.give(p, Stock{rules.Faith: 100})
		return p.Faith - was
	}
	if x, y := give(p), give(old[0]); x != 2*y {
		t.Fatalf("a newcomer gets %d, the others %d", x, y)
	}
	b.raise(p, 2, nil)
	if x, y := give(p), give(old[0]); x != y {
		t.Fatalf("at the median it is over: %d and %d", x, y)
	}
	b.sound()
}

func TestBehemothNeedsARally(t *testing.T) {
	b := newBench(t)
	f := b.friends(3, "BEH")
	for _, p := range f {
		b.gift(p, goods(1000), units("Knights", 150))
	}
	s := b.nearPlace(f[0], worldmap.Behemoth)
	b.refused(f[0], EBad, "march", obj{"kind": "attack", "site": s, "units": obj{"Knights": 100}})
	b.refused(f[0], EBad, "march", obj{"kind": "hunt", "site": s, "units": obj{"Knights": 100}})
	v := b.do(f[0], "place", obj{"site": s})
	id := b.do(f[0], "rally", obj{"site": s, "units": obj{"Knights": 150}, "minutes": 60})["rally"].(float64)
	b.do(f[1], "rally_join", obj{"rally": id, "units": obj{"Knights": 100}})
	b.do(f[2], "rally_join", obj{"rally": id, "units": obj{"Knights": 100}})
	b.pass(60*time.Minute + time.Second)
	b.arrive(id)
	b.sound()
	m := f[1].mails[len(f[1].mails)-1]
	if m.Kind != "hunt" || !contains(string(m.Data), `"won":true`) || !contains(string(m.Data), v["behemoth"].(string)) {
		t.Fatalf("%s %s", m.Kind, m.Data)
	}
	b.pass(6 * time.Hour)
	if f[0].Stock[rules.Relics] == 0 || f[0].Stock[rules.Relics] < f[1].Stock[rules.Relics] || f[0].Dead.Total() != 0 {
		t.Fatalf("prizes %d and %d", f[0].Stock[rules.Relics], f[1].Stock[rules.Relics])
	}
	b.refused(f[0], EEmpty, "rally", obj{"site": s, "units": obj{"Knights": 100}, "minutes": 60})
	b.pass(24 * time.Hour)
	b.do(f[0], "rally", obj{"site": s, "units": obj{"Knights": 50}, "minutes": 60})
	b.sound()
}
