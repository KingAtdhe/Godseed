package e2e

import (
	"context"
	"encoding/json"
	"strings"
	"testing"
	"time"

	"godseed/server/gate"
	"godseed/server/internal/testdb"
	"godseed/server/ops"
	"godseed/server/play"
	"godseed/server/rules"
	"godseed/server/sim"
	"godseed/server/store"
)

type later struct{ d *play.Desk }

func (l *later) Buy(c context.Context, a int64, p, t string) (any, error) { return l.d.Buy(c, a, p, t) }

// TestShop buys over a real socket: once, twice, with Google away, and gives back.
func TestShop(t *testing.T) {
	l := &later{}
	s := serve(t, gate.Config{NoLimits: true, Shop: l})
	f := &play.Fake{}
	l.d = &play.Desk{W: s.w, V: f, Flush: func() error { return nil }, Every: 20 * time.Millisecond, Look: 50 * time.Millisecond}
	run, stop := context.WithCancel(context.Background())
	defer stop()
	go l.d.Run(run)
	a, b := s.player("Alba"), s.player("Bruno")
	s.must(a, "age", obj{"adult": true})
	var shop struct {
		Account  string
		Products []struct{ ID, Why string }
	}
	json.Unmarshal(s.must(a, "shop", obj{}), &shop)
	if len(shop.Account) != 40 || len(shop.Products) != 15 {
		t.Fatalf("%+v", shop)
	}
	in := obj{"product": "ichor_1000", "token": "GPA-token-of-Alba"}
	s.no(a, "not_bought", "purchase", in)
	f.Sell("ichor_1000", "GPA-token-of-Alba", play.Purchase{Account: shop.Account, Order: "GPA.1"})
	s.no(b, "other_account", "purchase", in)
	s.must(a, "purchase", in)
	if d := s.must(a, "purchase", in); !strings.Contains(string(d), `"again":true`) {
		t.Fatal(string(d))
	}
	have := func() int64 { m := a.Me(); return m.Stock.Have[rules.Ichor] }
	wait(t, "the Ichor", func() bool { return have() >= 1000 })
	wait(t, "Google to hear of it", func() bool { return f.Used("GPA-token-of-Alba") })
	f.IsDown(true)
	s.no(a, "unavailable", "purchase", obj{"product": "look_ember", "token": "GPA-token-two"})
	f.Sell("look_ember", "GPA-token-two", play.Purchase{})
	f.IsDown(false)
	s.must(a, "purchase", obj{"product": "look_ember", "token": "GPA-token-two"})
	me := a.Me()
	s.must(b, "sub", obj{"chunks": []int{(me.Who.R+256)>>5*17 + (me.Who.Q+256)>>5}})
	wait(t, "others to see the look", func() bool {
		for _, c := range b.Cities() {
			if c.ID == me.Who.ID && len(c.Looks) == 1 && c.Looks[0] == "look:ember" {
				return true
			}
		}
		return false
	})
	f.Refund("GPA-token-of-Alba")
	wait(t, "the refund", func() bool { return have() < 1000 })
	s.no(a, "not_bought", "purchase", in)
	s.sound()
}

// TestShopSurvivesACrash: what was answered is still there after a crash, and Google hears of it then.
func TestShopSurvivesACrash(t *testing.T) {
	dsn, dir := testdb.New(t), t.TempDir()
	f := &play.Fake{}
	open := func() (*sim.World, *play.Desk, *store.Store) {
		st, state, err := store.Open(ctx(t), dsn, dir, time.Hour, func(err error) { t.Error(err) })
		if err != nil {
			t.Fatal(err)
		}
		w, err := sim.New(sim.Config{Seed: 7, Map: land, Shop: true}, state)
		if err != nil {
			t.Fatal(err)
		}
		return w, &play.Desk{W: w, V: f, Flush: (&ops.Saver{W: w, S: st}).Flush}, st
	}
	w, d, st := open()
	a, _ := w.Register("device:x", false)
	if _, _, _, err := w.Exec(a.ID, "join", "", []byte(`{"name":"Buyer","domain":"ember"}`)); err != nil {
		t.Fatal(err)
	}
	f.Sell("ichor_450", "a-token-450", play.Purchase{})
	if _, err := d.Buy(ctx(t), a.ID, "ichor_450", "a-token-450"); err != nil {
		t.Fatal(err)
	}
	st.Crash()
	w, d, st = open()
	defer func() { st.Close() }()
	was := w.Sizes().Stock[rules.Ichor]
	if was < 450 || len(w.Errands()) != 1 {
		t.Fatal(was, w.Errands())
	}
	out, err := d.Buy(ctx(t), a.ID, "ichor_450", "a-token-450")
	if err != nil || out.(map[string]any)["again"] != true || w.Sizes().Stock[rules.Ichor] != was {
		t.Fatal(out, err)
	}
	d.Errands(ctx(t))
	if !f.Used("a-token-450") {
		t.Fatal("Google never heard of it")
	}
	if _, bad := w.Check(); bad != nil {
		t.Fatal(bad)
	}
}
