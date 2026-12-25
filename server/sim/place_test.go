package sim

import (
	"testing"
	"time"

	"godseed/server/rules"
	"godseed/server/store"
	"godseed/server/worldmap"
)

func (b *bench) nearPlace(p *Player, kind int) int {
	best, bd := -1, 9999
	for i, s := range b.Map.Sites {
		if d := worldmap.Dist(s.Pos, p.Pos); s.Kind == kind && d < bd {
			best, bd = i, d
		}
	}
	return best
}

// arrive lets the time pass until a march has got where it goes.
func (b *bench) arrive(id float64) *March {
	m := b.marches[int64(id)]
	b.pass(time.Duration(m.End-b.now) * time.Millisecond)
	return m
}

func (b *bench) restart() {
	b.t.Helper()
	was := b.level()
	if b.db == nil {
		b.db = store.State{}
	}
	if bt := b.Batch(); bt != nil {
		store.Apply(b.db, bt)
	}
	w, err := New(Config{Clock: func() time.Time { return b.real }}, b.db)
	if err != nil {
		b.t.Fatal(err)
	}
	b.World = w
	if got := b.level(); got != was {
		b.t.Fatalf("the world changed while it was stored:\n%+v\n%+v", was, got)
	}
}

func TestAlliancesHoldPasses(t *testing.T) {
	b := newBench(t)
	f := b.friends(3, "PAS")
	x := b.player("Stranger", "tide")
	pass := b.nearPlace(f[0], worldmap.Pass1)
	b.refused(f[0], ELocked, "march", obj{"kind": "attack", "site": pass, "units": obj{"Spearmen": 100}})
	b.SetDay(5)
	b.refused(x, ENotAlly, "march", obj{"kind": "attack", "site": pass, "units": obj{"Militia": 1}})
	b.refused(f[1], ENotAlly, "march", obj{"kind": "reinforce", "site": pass, "units": obj{"Spearmen": 1}})
	inside := -1 // a field behind the wall
	for i, s := range b.Map.Sites {
		if s.Kind == worldmap.Node && b.Map.Ring(s.Pos) == worldmap.RHeart && worldmap.Dist(s.Pos, b.Map.Sites[pass].Pos) < 25 {
			inside = i
			break
		}
	}
	b.refused(f[0], ENoPath, "march", obj{"kind": "gather", "site": inside, "units": obj{"Spearmen": 1}})

	// one march is not enough for the Guardians, a rally is
	m := b.arrive(b.do(f[0], "march", obj{"kind": "attack", "site": pass, "units": obj{"Spearmen": 40}})["march"].(float64))
	if m.Phase != Homward || b.heldBy(pass) != 0 {
		t.Fatal("forty men took a Pass")
	}
	b.pass(3 * time.Hour)
	b.sound()
	for _, p := range f {
		b.gift(p, goods(5000), units("Spearmen", 120))
	}
	id := b.do(f[0], "rally", obj{"site": pass, "units": obj{"Spearmen": 150}, "minutes": 60})["rally"].(float64)
	b.do(f[1], "rally_join", obj{"rally": id, "units": obj{"Spearmen": 120}})
	b.do(f[2], "rally_join", obj{"rally": id, "units": obj{"Spearmen": 120}})
	b.pass(60*time.Minute + time.Second)
	r := b.arrive(id)
	b.sound()
	if b.heldBy(pass) != f[0].Ally || r.Phase != Camped || len(b.posts[pass]) != 3 {
		t.Fatalf("the Pass is held by %d, %d guards", b.heldBy(pass), len(b.posts[pass]))
	}
	if f[0].Shield <= b.now {
		t.Fatal("taking a place from the Hollow must not end the shield")
	}
	b.refused(f[1], EAlly, "march", obj{"kind": "attack", "site": pass, "units": obj{"Spearmen": 1}})
	b.restart()
	for i := range f {
		f[i] = b.players[f[i].ID]
	}
	x = b.players[x.ID]
	// members go through, others do not
	b.do(f[1], "march", obj{"kind": "gather", "site": inside, "units": obj{"Spearmen": 5}})
	b.refused(x, ENoPath, "march", obj{"kind": "gather", "site": inside, "units": obj{"Militia": 1}})
	if v := b.do(f[2], "place", obj{"site": pass}); len(v["guards"].([]any)) != 3 {
		t.Fatalf("%v", v)
	}
	if v := b.do(x, "place", obj{"site": pass}); v["guards"] != nil {
		t.Fatal("a stranger sees the garrison")
	}

	// another alliance takes it
	e := b.friends(2, "ENE")
	for _, p := range e {
		b.gift(p, goods(5000), units("Knights", 400))
	}
	id = b.do(e[0], "rally", obj{"site": pass, "units": obj{"Knights": 230}, "minutes": 60})["rally"].(float64)
	b.do(e[1], "rally_join", obj{"rally": id, "units": obj{"Knights": 170}})
	b.pass(60*time.Minute + time.Second)
	if e[1].Shield > b.now {
		t.Fatal("attacking an alliance's place must end the shield")
	}
	if b.marches[int64(id)].End-b.now > warning(f[2]) {
		b.pass(time.Duration(b.marches[int64(id)].End-b.now-warning(f[2])+1) * time.Millisecond)
	}
	if len(b.incoming(f[2])) != 1 {
		t.Fatal("the holders are not warned")
	}
	b.arrive(id)
	b.sound()
	if b.heldBy(pass) != e[0].Ally {
		t.Fatal("not taken")
	}
	if f[0].mails[len(f[0].mails)-1].Kind != "siege" {
		t.Fatal("the holders got no report")
	}
	b.pass(6 * time.Hour)
	b.sound()

	// who leaves takes the troops along; an alliance that ends loses its places
	b.do(e[1], "alliance_leave", obj{})
	b.sound()
	if len(b.posts[pass]) != 1 {
		t.Fatalf("%d guards", len(b.posts[pass]))
	}
	b.do(e[0], "alliance_leave", obj{})
	if b.heldBy(pass) != 0 || len(b.posts[pass]) != 0 {
		t.Fatal("nobody's alliance holds a Pass")
	}
	b.pass(6 * time.Hour)
	b.sound()
}

func TestShrinesPayFaithEveryDay(t *testing.T) {
	b := newBench(t)
	f := b.friends(3, "SHR")
	b.SetDay(15)
	s := b.nearPlace(f[0], worldmap.Shrine)
	b.lock() // no need to fight the way in here
	b.hand(s, f[0].Ally, f[0].ID)
	b.unlock()
	start := f[0].Faith
	b.do(f[2], "alliance_leave", obj{})
	b.pass(12 * time.Hour)
	b.do(f[2], "alliance_join", obj{"alliance": f[0].Ally})
	b.pass(12*time.Hour + time.Second)
	hour := float64(rules.R.Places["shrine"].FaithHour)
	if got := f[0].Faith - start; got != int64(24*hour) && got != int64(23*hour) {
		t.Fatalf("a day pays %d", got)
	}
	if got := f[2].Faith - start; got <= 0 || got > int64(12*hour) {
		t.Fatalf("half a day pays %d", got)
	}
	b.sound()
}
