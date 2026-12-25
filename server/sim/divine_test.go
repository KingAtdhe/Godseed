package sim

import (
	"math"
	"testing"
	"time"

	"godseed/server/rules"
	"godseed/server/worldmap"
)

func TestChampionsGrow(t *testing.T) {
	b := newBench(t)
	p := b.player("Saba", "ember")
	first := rules.R.Champions.First["ember"]
	if p.Lead != first || p.Champs[first] == nil || rules.R.Champions.List[first].Rarity != "Epic" {
		t.Fatalf("the first champion: %v", p.Champs)
	}
	b.refused(p, EPoor, "champion_recruit", obj{"id": "Kael"})
	b.refused(p, EPoor, "champion_star", obj{"id": first})
	b.refused(p, ELocked, "champion_star", obj{"id": "Kael"})
	b.refused(p, ELocked, "champion_gear", obj{"id": first, "slot": "weapon"})
	b.refused(p, EPoor, "champion_talent", obj{"id": first, "talent": "vanguard"})
	b.gift(p, Stock{rules.Sigils: 500, rules.Relics: 500, rules.Ore: 5000, rules.Ichor: 50}, units("Militia", 100))
	b.do(p, "champion_recruit", obj{"id": "Kael"})
	b.do(p, "champion_star", obj{"id": "Kael"})
	b.raise(p, 2, obj2{"forge": 13, "warcamp": 5})
	b.do(p, "champion_gear", obj{"id": "Kael", "slot": "charm"})
	b.do(p, "champion_gear", obj{"id": "Kael", "slot": "weapon"})
	if a, _ := marchBonus(p.Champs["Kael"]); math.Abs(a-0.07) > 1e-9 { // star 2: 5%, charm 1: 2%
		t.Fatalf("march bonus %f", a)
	}
	if worth(p, "Kael") <= worth(p, first) || math.Abs(worth(p, "nobody")) > 0 {
		t.Fatal("a stronger champion must be worth more")
	}
	// leading a hunt teaches, and nobody leads two marches
	lair := b.nearest(p, worldmap.SLair, 2)
	b.do(p, "march", obj{"kind": "hunt", "site": lair, "units": obj{"Militia": 60}, "champion": "Kael"})
	b.refused(p, EState, "march", obj{"kind": "gather", "site": b.nearest(p, worldmap.Node, 3), "units": obj{"Militia": 1}, "champion": "Kael"})
	b.pass(time.Hour)
	if c := p.Champs["Kael"]; c.XP+c.Lv*1000 <= 1000 {
		t.Fatalf("no experience: %+v", c)
	}
	p.Champs["Kael"].Lv = 12
	b.do(p, "champion_talent", obj{"id": "Kael", "talent": "steward"})
	b.do(p, "champion_talent", obj{"id": "Kael", "talent": "mender"})
	rate := p.Prod["farm"].Rate
	b.do(p, "champion_lead", obj{"id": "Kael"})
	if k := p.Prod["farm"].Rate / rate; math.Abs(k-1.02) > 1e-9 {
		t.Fatalf("the Steward makes the farm %f times as fast", k)
	}
	b.do(p, "champion_reset", obj{"id": "Kael"})
	if p.Prod["farm"].Rate != rate || p.Stock[rules.Ichor] != 0 {
		t.Fatal("reset")
	}
	b.restart()
	b.sound()
}

func TestAspectsAndPowers(t *testing.T) {
	b := newBench(t)
	p := b.player("Saba", "aurum")
	b.refused(p, ELocked, "aspect", obj{"stage": 1, "pick": 0})
	b.refused(p, ELocked, "cast", obj{"id": "sunwardshield"})
	b.raise(p, 3, obj2{"barracks": 1})
	b.gift(p, goods(200000), Units{})
	b.do(p, "train", obj{"type": "Militia", "n": 100})
	next := p.TrainAt - b.now
	b.do(p, "aspect", obj{"stage": 1, "pick": 0}) // Magistrate: training 10% faster
	if d := float64(next) / float64(p.TrainAt-b.now); math.Abs(d-1.1) > 0.01 {
		t.Fatalf("training is %f times as fast", d)
	}
	b.refused(p, EState, "aspect", obj{"stage": 1, "pick": 1})
	b.refused(p, ELocked, "cast", obj{"id": "judgment"})
	b.refused(p, ELocked, "cast", obj{"id": "warfire"})
	b.do(p, "cast", obj{"id": "edict"})
	b.refused(p, EWait, "cast", obj{"id": "edict"})
	fast := b.speeds(p).train[0]
	b.pass(5 * time.Hour) // Edict lasts four
	b.lock()
	b.settle(p, b.now)
	b.unlock()
	if s := b.speeds(p).train[0]; math.Abs(fast/s-1.1) > 1e-9 {
		t.Fatalf("the Edict does not end: %f and %f", fast, s)
	}
	was := b.defence(p)
	b.do(p, "cast", obj{"id": "sunwardshield"})
	if k := b.defence(p) / was; math.Abs(k-0.8) > 1e-9 {
		t.Fatalf("Sunward Shield lets %f through", k)
	}
	b.do(p, "rebirth", obj{"stage": 1})
	if !p.hasAspect("shieldbearer") {
		t.Fatal("no rebirth")
	}
	b.refused(p, EMax, "rebirth", obj{"stage": 1})
	b.sound()
	b.restart()
}

func TestStormroadAndGraveCall(t *testing.T) {
	b := newBench(t)
	p := b.player("Tide", "tide")
	b.raise(p, 1, nil)
	m := b.marches[int64(b.do(p, "march", obj{"kind": "gather", "site": b.nearest(p, worldmap.Node, 3), "units": obj{"Militia": 2}})["march"].(float64))]
	b.pass(time.Duration(m.End-m.Start) * time.Millisecond / 4)
	q, r := b.pos(m)
	left := m.End - b.now
	b.do(p, "cast", obj{"id": "stormroad"})
	if q2, r2 := b.pos(m); math.Hypot(q2-q, r2-r) > 0.1 || absDiff(m.End-b.now, left/2) > 5 {
		t.Fatalf("the march jumped from %f,%f to %f,%f or takes %d instead of %d", q, r, q2, r2, m.End-b.now, left/2)
	}
	b.pass(time.Hour)
	b.sound()

	u, d := b.player("Umbra", "umbra"), b.player("Fort", "tide")
	b.raise(u, 3, nil)
	b.raise(d, 2, nil)
	b.pass(73 * time.Hour)
	b.gift(d, Stock{}, units("Knights", 300))
	b.gift(u, goods(5000), units("Militia", 40))
	b.refused(u, EEmpty, "cast", obj{"id": "gravecall"})
	x := b.marches[int64(b.do(u, "march", obj{"kind": "attack", "city": d.ID, "units": obj{"Militia": 40}})["march"].(float64))]
	b.pass(time.Duration(x.End-b.now) * time.Millisecond)
	dead := u.Dead.Total()
	out := b.do(u, "cast", obj{"id": "gravecall"})
	if out["raised"] == nil || u.Dead.Total() >= dead || dead == 0 {
		t.Fatalf("%v, %d dead of %d", out, u.Dead.Total(), dead)
	}
	b.sound()
}

func absDiff(a, b int64) int64 { return max(a-b, b-a) }

func TestCursesNeedATarget(t *testing.T) {
	b := newBench(t)
	p, o := b.player("Ember", "ember"), b.player("Other", "tide")
	b.raise(p, 1, nil)
	b.refused(p, EBad, "cast", obj{"id": "meteorbrand"})
	b.refused(p, EShield, "cast", obj{"id": "meteorbrand", "city": o.ID})
	l := b.nearest(p, worldmap.SLair, 4)
	b.do(p, "cast", obj{"id": "meteorbrand", "site": l})
	at := b.Map.Sites[l].Pos
	if k := b.curse(p, &at); math.Abs(k-math.Sqrt(0.85)) > 1e-9 {
		t.Fatalf("a branded lair keeps %f of its strength", k)
	}
	if b.curse(p, &p.Pos) != 1 || b.curse(o, &at) != 1 {
		t.Fatal("the brand works elsewhere or for others")
	}
	if p.Shield == 0 {
		t.Fatal("a power against the Hollow must not end the shield")
	}
	b.pass(73 * time.Hour)
	o.Shield, p.Shield = 0, b.now+1e9
	b.do(p, "cast", obj{"id": "meteorbrand", "city": o.ID})
	if p.Shield != 0 {
		t.Fatal("a power against a player must end the shield")
	}
}

func TestVeilstepPassesTheHollow(t *testing.T) {
	b := newBench(t)
	p := b.player("Umbra", "umbra")
	b.raise(p, 1, nil)
	b.SetDay(5)
	pass := b.nearPlace(p, worldmap.Pass1)
	inside := -1
	for i, s := range b.Map.Sites {
		if s.Kind == worldmap.Node && b.Map.Ring(s.Pos) == worldmap.RHeart && worldmap.Dist(s.Pos, b.Map.Sites[pass].Pos) < 25 {
			inside = i
			break
		}
	}
	go1 := obj{"kind": "gather", "site": inside, "units": obj{"Militia": 1}}
	b.refused(p, ENoPath, "march", go1)
	b.do(p, "cast", obj{"id": "veilstep"})
	b.do(p, "march", go1)
	b.refused(p, ENoPath, "march", go1) // one march only
	b.pass(3 * time.Hour)
	if len(b.marches) != 0 {
		t.Fatal("it never came home")
	}
	b.sound()
}
