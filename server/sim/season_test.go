package sim

import (
	"testing"
	"time"

	"godseed/server/rules"
	"godseed/server/worldmap"
)

func (b *bench) give0(site int, p *Player) {
	b.lock()
	b.hand(site, p.Ally, p.ID)
	b.unlock()
}

func TestDominionAndTheNextAge(t *testing.T) {
	b := newBench(t)
	f, e := b.friends(2, "WIN"), b.friends(2, "SEC")
	lone := b.player("Lone", "umbra")
	b.SetDay(43)
	gate := 13
	b.refused(f[0], ELocked, "march", obj{"kind": "attack", "site": 0, "units": obj{"Spearmen": 1}}) // the Heart needs two Gates
	b.give0(gate, f[0])
	b.give0(gate+1, f[0])
	b.give0(0, f[0])
	b.give0(gate+2, e[0])
	b.pass(100 * time.Minute)
	b.lock()
	l := b.standings()
	b.unlock()
	if len(l) != 2 || l[0].Tag != "WIN" || l[0].Dominion != 800 || l[1].Dominion != 100 || !l[0].Heart {
		t.Fatalf("100 minutes of two Gates and the Heart: %+v", l)
	}
	b.give0(gate, e[0]) // with one Gate left the Heart is lost
	if b.heldBy(0) != 0 {
		t.Fatal("the Heart is held with one Gate")
	}
	b.sound()
	b.pass(100 * time.Minute)
	b.restart()
	at := func(p *Player) *Player { return b.players[p.ID] }
	b.pass(12 * 24 * time.Hour) // to the Interregnum
	win, sec := at(f[0]), at(e[1])
	if d := b.day(); d != 55 && d != 54 {
		t.Fatalf("day %d", d)
	}
	b.pass(24 * time.Hour)
	if b.m.Crowned != 1 || len(b.records) != 1 {
		t.Fatal("the Age was not decided")
	}
	// WIN has 900 + one Gate for the rest, SEC 100 + two Gates: SEC wins in the long run
	if r := b.records[1]; r.Standings[0].Tag != "SEC" || len(r.Gods) != 2 {
		t.Fatalf("%+v", r)
	}
	if sec.Titles[0].Title != "Ascended" || win.Titles[0].Title != "Exalted" || at(lone).Titles != nil || at(lone).Stock[rules.Ichor] != rules.O.RestIchor {
		t.Fatal("rewards", sec.Titles, win.Titles, at(lone).Stock)
	}
	var end int64
	_, end = b.ascension()
	if want := (end - b.dayStart(43)) / 60000; b.records[1].Standings[0].Dominion+b.records[1].Standings[1].Dominion > 3*want+1000 {
		t.Fatalf("more Dominion than minutes: %+v", b.records[1].Standings)
	}
	b.sound()

	old, land := sec.Pos, b.Map.Hash
	ich := sec.Stock[rules.Ichor]
	b.do(win, "chat", obj{"to": "world", "text": "good game"})
	b.pass(48 * time.Hour)
	if b.m.Season != 2 || b.day() > 2 || b.Map.Hash == land || len(b.marches) != 0 {
		t.Fatalf("season %d day %d", b.m.Season, b.day())
	}
	if sec.B["sanctum"] != 1 || sec.Stock[rules.Ichor] != ich || sec.Titles == nil || len(sec.Pantheon) != 1 || b.allies[sec.Ally].Dominion != 0 || sec.Shield == 0 {
		t.Fatalf("what carries over is wrong: %+v", sec)
	}
	if b.cityAt[sec.Pos] != sec.ID || sec.Pos == old && b.Map.Kind(old) == worldmap.Mountain {
		t.Fatal("no new city")
	}
	b.sound()
	b.restart()
	b.sound()
	if n, _ := b.Land(); len(n) == 0 || b.Map.Hash == land || b.seasonView()["age"] != "ash" {
		t.Fatal("the new land did not survive the restart")
	}
	for i := range b.players {
		b.do(b.players[i], "build", obj{"id": "sanctum"})
	}
	b.pass(time.Hour)
	b.sound()
}

func TestTheTide(t *testing.T) {
	b := newBench(t)
	f := b.friends(2, "TID")
	weak := b.player("Weak", "umbra")
	b.pass(73 * time.Hour)
	b.gift(f[0], goods(20000), units("Knights", 400))
	b.gift(weak, goods(50000), Units{})
	pass := b.nearPlace(f[0], worldmap.Pass1)
	b.SetDay(35)
	b.give0(pass, f[0])
	b.pass(24*time.Hour + 2*time.Second)
	if f[0].Swarm == 0 || b.lairLevel(b.nearest(f[0], worldmap.SLair, 1)) != 3 {
		t.Fatal("no Tide")
	}
	b.restart()
	f[0], weak = b.players[f[0].ID], b.players[weak.ID]
	saw := false
	for range 24 {
		b.pass(time.Hour)
		for _, x := range b.incoming(weak) {
			saw = saw || x.(map[string]any)["hollow"] == true
		}
	}
	_ = saw
	kinds := map[string]string{}
	for _, p := range []*Player{f[0], weak} {
		for _, m := range p.mails {
			if m.Kind == "swarm" {
				kinds[p.Name] = string(m.Data)
			}
		}
	}
	if !contains(kinds["TID member A"], `"won":true`) || !contains(kinds["Weak"], `"won":`) {
		t.Fatalf("%v", kinds)
	}
	b.sound()
	b.pass(6 * 24 * time.Hour)
	if b.heldBy(pass) != 0 {
		t.Fatal("a Pass without a garrison outlived the Tide")
	}
	b.sound()
}
