package sim

import (
	"encoding/json"
	"fmt"
	"math/rand/v2"
	"os"
	"strconv"
	"testing"
	"time"

	"godseed/server/rules"
	"godseed/server/store"
	"godseed/server/worldmap"
)

// randomly is a player with no sense who presses everything.
func randomly(b *bench, r *rand.Rand, ps []*Player) {
	p := ps[r.IntN(len(ps))]
	o := ps[r.IntN(len(ps))]
	if b.players[p.ID] == nil {
		return
	}
	any1 := func(m map[string]int) string {
		k := 0
		for _, id := range rules.R.ResearchOrder {
			if k == r.IntN(len(rules.R.ResearchOrder)) {
				return id
			}
			k++
		}
		return "drill"
	}
	some := func() obj {
		u := obj{}
		for i, n := range p.Army {
			if n > 0 && r.IntN(2) == 0 {
				u[rules.R.Order[i]] = 1 + r.Int64N(n+n/4+1)
			}
		}
		return u
	}
	builds := []string{"sanctum", "sanctum", "farm", "lumbercamp", "walls", "barracks", "hospital", "academy", "quarry", "embassy", "warcamp", "warcamp", "storehouse", "greatforge", "watchtower", "stables"}
	troops := rules.R.Order
	sites := b.Map.Sites
	near := func(kind int) int {
		for i := 0; i < 400; i++ {
			if s := r.IntN(len(sites)); sites[s].Kind == kind && worldmap.Dist(sites[s].Pos, p.Pos) < 60 {
				return s
			}
		}
		return r.IntN(len(sites))
	}
	someMarch := func() int64 {
		for id := range b.byOwner[p.ID] {
			return id
		}
		return r.Int64N(5000)
	}
	switch r.IntN(49) {
	case 46: // the shop: known tokens come again, from others too
		ids := []string{"ichor_80", "ichor_6000", "starter_pact", "temple_tithe", "season_pass", "look_ember", "looks_all"}
		b.try(p, "age", obj{"adult": r.IntN(4) > 0})
		b.Credit(p.ID, Sale{Product: ids[r.IntN(len(ids))], Token: fmt.Sprint("token ", r.IntN(300)), Delivered: r.IntN(9) == 0})
	case 47:
		if r.IntN(3) == 0 {
			b.Voided(fmt.Sprint("token ", r.IntN(300)))
		}
		if l := b.Errands(); len(l) > 5 {
			b.Told(l[r.IntN(len(l))])
		}
	case 48:
		b.try(p, "buy_look", obj{"id": any1(map[string]int{"banner:rose": 1, "banner:ivory": 1, "trail:frost": 1})})
		b.try(p, "wear", obj{"id": append(p.Own, "x")[0], "on": r.IntN(3) > 0})
		b.try(p, "pass_claim", obj{"step": 1 + r.IntN(3), "paid": true})
	case 42:
		for _, x := range b.ritesAt(p, b.now).List {
			b.try(p, "rite_claim", obj{"id": x.ID})
		}
		b.try(p, "rite_all", obj{})
		b.try(p, "pass_claim", obj{"step": 1 + r.IntN(5)})
	case 43, 44:
		for _, tg := range []string{"build:sanctum", "build:farm", "research", "train"} {
			b.try(p, "speedup", obj{"target": tg, "item": []string{"m5", "h1", "h8"}[r.IntN(3)], "n": 1 + r.IntN(4)})
			if r.IntN(3) == 0 {
				b.try(p, "finish", obj{"target": tg})
			}
		}
	case 45:
		b.try(p, "rally", obj{"site": near(worldmap.Behemoth), "units": some(), "minutes": 15})
	case 36, 37:
		ids := rules.R.Gods.Order[p.Domain]
		in := obj{"id": ids[r.IntN(3)]}
		if r.IntN(2) == 0 {
			in["city"] = o.ID
		} else {
			in["site"] = near(r.IntN(2))
		}
		b.try(p, "cast", in)
	case 38:
		b.try(p, "aspect", obj{"stage": 1 + r.IntN(4), "pick": r.IntN(2)})
		if r.IntN(4) == 0 {
			b.try(p, "rebirth", obj{"stage": 1 + r.IntN(4)})
		}
	case 39:
		b.try(p, "champion_recruit", obj{"id": rules.R.Champions.Order[r.IntN(25)]})
		for id, c := range p.Champs {
			c.Lv = max(c.Lv, r.IntN(30))
			b.try(p, "champion_star", obj{"id": id})
			b.try(p, "champion_gear", obj{"id": id, "slot": []string{"weapon", "armor", "charm"}[r.IntN(3)]})
			for t := range rules.R.Champions.Talents {
				b.try(p, "champion_talent", obj{"id": id, "talent": t})
				break
			}
			b.try(p, "champion_lead", obj{"id": id})
			break
		}
	case 40, 41:
		for id := range p.Champs {
			b.try(p, "march", obj{"kind": "attack", "city": o.ID, "units": some(), "champion": id, "god": r.IntN(2) == 0})
			break
		}
	case 30, 31, 32: // places
		site := 1 + r.IntN(18+36)
		u, left := obj{}, marchCap(p)
		for i := len(rules.R.T) - 1; i >= 0; i-- {
			if n := min(p.Army[i], left); n > 0 {
				u[rules.R.Order[i]] = n
				left -= n
			}
		}
		for i := 0; i < 55 && r.IntN(3) > 0; i++ { // mostly one that can be reached
			if b.mayTake(p, i) == nil && r.IntN(3) == 0 && b.way(p, p.Pos, b.Map.Sites[i].Pos, i) != nil {
				site = i
				break
			}
		}
		if r.IntN(2) == 0 {
			b.try(p, "rally", obj{"site": site, "units": u, "minutes": 15})
		} else {
			b.try(p, "march", obj{"kind": "attack", "site": site, "units": u, "god": r.IntN(2) == 0})
		}
	case 33, 34:
		for i := 0; i < 55; i++ {
			if b.heldBy(i) == p.Ally && r.IntN(2) == 0 {
				b.try(p, "march", obj{"kind": "reinforce", "site": i, "units": some()})
				break
			}
		}
	case 35:
		b.try(p, "march", obj{"kind": "scout", "site": r.IntN(60)})
	case 26, 27: // rallies
		u := some()
		if r.IntN(3) == 0 {
			b.try(p, "rally", obj{"site": near(worldmap.SLair), "units": u, "minutes": []int{15, 30, 60}[r.IntN(3)]})
		} else {
			b.try(p, "rally", obj{"city": o.ID, "units": u, "god": r.IntN(2) == 0, "minutes": []int{15, 30, 60}[r.IntN(3)]})
		}
	case 28, 29:
		for _, m := range b.rallies {
			if r.IntN(12) == 0 {
				b.try(p, "rally_cancel", obj{"rally": m.ID})
			} else {
				b.try(p, "rally_join", obj{"rally": m.ID, "units": some()})
			}
			break
		}
	case 0, 1, 2:
		b.try(p, "build", obj{"id": builds[r.IntN(len(builds))]})
	case 3:
		b.try(p, "research", obj{"id": any1(nil)})
	case 4, 5, 6:
		b.try(p, "train", obj{"type": troops[r.IntN(8)*5%len(troops)], "n": 1 + r.IntN(60)})
	case 7, 8:
		b.try(p, "collect", obj{})
	case 9, 10, 11:
		b.try(p, "march", obj{"kind": "gather", "site": near(worldmap.Node), "units": some()})
	case 12, 13:
		b.try(p, "march", obj{"kind": "hunt", "site": near(worldmap.SLair), "units": some(), "god": r.IntN(2) == 0})
	case 14, 15, 16:
		u, left := obj{}, marchCap(p) // as many as may go, siege first
		for i := len(rules.R.T) - 1; i >= 0; i-- {
			if n := min(p.Army[i], left); n > 0 {
				u[rules.R.Order[i]] = n
				left -= n
			}
		}
		b.try(p, "march", obj{"kind": "attack", "city": o.ID, "units": u, "god": r.IntN(2) == 0})
	case 17:
		b.try(p, "march", obj{"kind": "scout", "city": o.ID})
	case 18, 19:
		b.try(p, "march", obj{"kind": "reinforce", "city": o.ID, "units": some()})
	case 20:
		b.try(p, "recall", obj{"march": someMarch()})
	case 21:
		if p.Ally == 0 && len(b.allies) < 6 {
			b.try(p, "alliance_new", obj{"name": fmt.Sprint("House ", r.IntN(100000)), "tag": fmt.Sprintf("%04d", r.IntN(9999))})
		} else if r.IntN(12) == 0 {
			b.try(p, "alliance_leave", obj{})
		} else if r.IntN(8) == 0 {
			b.try(p, "alliance_kick", obj{"player": o.ID})
		}
	case 22:
		b.try(p, "alliance_join", obj{"alliance": o.Ally})
		for id := range p.guard {
			if r.IntN(3) == 0 {
				b.try(p, "send_home", obj{"march": id})
			}
			break
		}
	case 23:
		for _, j := range p.Build {
			b.try(p, "help_ask", obj{"id": j.ID})
		}
		b.try(p, "help_all", obj{})
	case 24:
		h, _ := b.freeSpot()
		b.try(p, "teleport", obj{"q": h.Q, "r": h.R})
	case 25:
		b.try(p, "domain", obj{"id": rules.R.Domains[r.IntN(5)]})
	}
}

// level brings every city up to now, so that two pictures of one moment can be compared.
func (b *bench) level() Totals {
	b.lock()
	for _, p := range b.players {
		b.settle(p, b.now)
	}
	b.unlock()
	return b.sound()
}

// TestRandomPlay lets forty senseless players at each other for weeks and checks the books all the time: no negative
// stock, no troop from nowhere or lost without a grave, no goods made or destroyed on the way between two cities.
// Every so often the world is stored, thrown away and opened again. SEEDS=n plays more worlds.
func TestRandomPlay(t *testing.T) {
	seeds := 4
	if n, err := strconv.Atoi(os.Getenv("SEEDS")); err == nil {
		seeds = n
	}
	var spoils int64
	for seed := range seeds {
		r := rand.New(rand.NewPCG(uint64(seed), 77))
		b := newBench(t)
		db := store.State{}
		var ps []*Player
		for i := 0; i < 40; i++ {
			p := b.player(fmt.Sprintf("Seed %d", i), rules.R.Domains[i%5])
			b.gift(p, func() Stock {
				s := goods(200000)
				s[rules.Sigils], s[rules.Relics] = 60, 60
				s[rules.Ichor], s[rules.Speed60] = 500, 5
				return s
			}(), units("Militia", 20+i*3, "Slinger", i))
			if i%3 > 0 {
				b.raise(p, 1+i%2, obj2{"warcamp": 8 + i%2*12, "hospital": 5, "embassy": 2, "academy": 5, "farm": 9, "stables": 1, "rallyhall": 1 + i%4})
			}
			ps = append(ps, p)
		}
		b.pass(73 * time.Hour)
		b.SetDay([]int{16, 37, 44, 53, 1, 30}[seed%6]) // another part of the season each time, two go on into the next one
		steps := 4000
		if testing.Short() {
			steps = 800
		}
		for i := 0; i < steps; i++ {
			randomly(b, r, ps)
			if r.IntN(3) == 0 {
				b.pass(time.Duration(r.ExpFloat64() * float64(4*time.Minute)))
			}
			if r.IntN(150) == 0 {
				if q := ps[r.IntN(len(ps))]; b.players[q.ID] == nil {
					continue
				} else {
					b.gift(q, goods(20000), units("Knights", r.IntN(150), "Ram", r.IntN(20)))
				}
			}
			if r.IntN(200) == 0 {
				b.pass(time.Duration(r.IntN(30)) * time.Hour)
			}
			if i%50 == 0 {
				b.sound()
			}
			if i%700 == 350 { // one gives up, with marches out and guests in
				b.DeleteAccount(ps[r.IntN(len(ps))].ID)
				b.sound()
			}
			if i%333 == 0 {
				if bt := b.Batch(); bt != nil {
					store.Apply(db, bt)
				}
				was := b.level()
				now := b.now
				w, err := New(Config{Clock: func() time.Time { return b.real }}, db)
				if err != nil {
					t.Fatal(err)
				}
				w.Stats.Battles += b.Stats.Battles
				w.Stats.Rallies += b.Stats.Rallies
				w.Stats.Sieges += b.Stats.Sieges
				w.Stats.Marches += b.Stats.Marches
				w.Stats.Commands += b.Stats.Commands
				w.Stats.Refused += b.Stats.Refused
				b.World = w
				if got := b.level(); got != was || b.now != now {
					t.Fatalf("seed %d: the world changed while it was stored:\n%+v\n%+v", seed, was, got)
				}
				for k, p := range ps {
					if q := w.players[p.ID]; q != nil {
						ps[k] = q
					}
				}
			}
		}
		tot := b.sound()
		s := b.Stats
		rl := 0
		for range b.rallies {
			rl++
		}
		t.Logf("seed %d, season %d: %d rallies fought, %d open, %d sieges; %d battles, %d marches, %d commands (%d refused), %d troops, %d dead, plunder %v", seed, b.m.Season, s.Rallies, rl, s.Sieges, s.Battles, s.Marches, s.Commands, s.Refused, tot.Troops, tot.Dead, tot.Plunder)
		spoils += tot.Plunder.Sum()
		if tot.Dead == 0 && b.m.Season == 1 { // a new Age begins without graves
			t.Error("nothing happened in this world")
		}
	}
	if spoils == 0 {
		t.Error("no city was ever plundered")
	}
}

// TestLaterTimers: a restart after an outage plays what was due in the meantime, in order.
func TestRestartPlaysWhatWasMissed(t *testing.T) {
	b := newBench(t)
	p := b.player("Saba", "ember")
	n := b.nearest(p, worldmap.Node, 6)
	b.do(p, "march", obj{"kind": "gather", "site": n, "units": obj{"Militia": 6}})
	b.do(p, "build", obj{"id": "sanctum"})
	b.do(p, "train", obj{"type": "Militia", "n": 5})
	db := store.State{}
	store.Apply(db, b.Batch())
	b.real = b.real.Add(3 * time.Hour)
	w, err := New(Config{Clock: func() time.Time { return b.real }}, db)
	if err != nil {
		t.Fatal(err)
	}
	b.World = w
	b.Tick()
	p = w.players[p.ID]
	if p.B["sanctum"] != 2 || p.Army[0] != 11 || len(w.marches) != 0 || p.In.Sum() <= rules.R.Start.Resources.Sum() {
		t.Fatalf("after the restart: %+v", p)
	}
	b.sound()
	// a clock that was set back does not turn the world back
	was := w.now
	store.Apply(db, func() *store.Batch { b.touch(p); return b.Batch() }())
	b.real = b.real.Add(-48 * time.Hour)
	w, err = New(Config{Clock: func() time.Time { return b.real }}, db)
	if err != nil {
		t.Fatal(err)
	}
	w.Tick()
	if w.now < was {
		t.Fatalf("time went from %d to %d", was, w.now)
	}
}

func TestOldThingsGoAway(t *testing.T) {
	b := newBench(t)
	p := b.player("Saba", "ember")
	b.Register("device:nobody", false)
	b.do(p, "chat", obj{"to": "world", "text": "hello"})
	for range 9 {
		b.pass(24 * time.Hour)
	}
	if len(b.accounts) != 1 || len(b.chats["world"]) != 0 || len(p.keys) != 0 || len(p.idem) != 0 {
		t.Fatalf("%d accounts, %d lines, %d keys", len(b.accounts), len(b.chats["world"]), len(p.keys))
	}
	// and a machine whose clock is a year ahead does not end the season
	db := store.State{}
	store.Apply(db, b.Batch())
	b.real = b.real.Add(365 * 24 * time.Hour)
	w, err := New(Config{Clock: func() time.Time { return b.real }}, db)
	if err != nil {
		t.Fatal(err)
	}
	w.Tick()
	if d := w.day(); d != 10+7 {
		t.Fatalf("day %d", d)
	}
}

// FuzzCommand throws names and payloads at the command table: nothing may panic, and the books must stay right.
func FuzzCommand(f *testing.F) {
	b := newBench(f)
	p, o := b.player("Saba", "ember"), b.player("Other", "tide")
	b.gift(p, goods(1e6), units("Militia", 100))
	b.pass(80 * time.Hour)
	b.Watch(p.ID, func(string, json.RawMessage) {})
	for _, c := range Commands() {
		f.Add(c, `{}`)
	}
	f.Add("march", fmt.Sprintf(`{"kind":"attack","city":%d,"units":{"Militia":5}}`, o.ID))
	f.Add("march", `{"kind":"gather","site":30,"units":{"Militia":-5}}`)
	f.Add("march", `{"kind":"gather","site":-1,"units":{"Militia":9223372036854775807,"Slinger":9223372036854775807}}`)
	f.Add("train", `{"type":"Militia","n":1e3}`)
	f.Add("sub", `{"chunks":[1,2,288],"have":{"1":4294967296}}`)
	f.Add("teleport", `{"q":-109,"r":240}`)
	f.Add("chat", `{"to":"world","text":"\u0000\u202e"}`)
	n := 0
	f.Fuzz(func(t *testing.T, name, payload string) {
		n++
		b.t = t
		b.Exec(p.ID, name, fmt.Sprintf("fuzz-key-%d", n), json.RawMessage(payload))
		b.real = b.real.Add(time.Second)
		if n%20 == 0 {
			b.sound()
		}
		if n%5000 == 0 { // must be storable whatever was written
			if bt := b.Batch(); bt != nil {
				if _, err := json.Marshal(bt); err != nil {
					t.Fatal(err)
				}
			}
		}
	})
}
