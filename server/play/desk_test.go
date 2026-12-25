package play

import (
	"context"
	"errors"
	"sync"
	"testing"

	"godseed/server/sim"
	"godseed/server/store"
	"godseed/server/worldmap"
)

func world(t *testing.T) (*sim.World, int64) {
	w, err := sim.New(sim.Config{Seed: 7, Map: worldmap.Generate(7), Shop: true}, store.State{})
	if err != nil {
		t.Fatal(err)
	}
	a, _ := w.Register("device:x", false)
	if _, _, _, err := w.Exec(a.ID, "join", "", []byte(`{"name":"Buyer","domain":"ember"}`)); err != nil {
		t.Fatal(err)
	}
	return w, a.ID
}

func code(err error) string {
	var e *sim.Err
	if errors.As(err, &e) {
		return e.Code
	}
	return ""
}

func TestDesk(t *testing.T) {
	w, id := world(t)
	f := &Fake{}
	disk := error(nil)
	d := &Desk{W: w, V: f, Flush: func() error { return disk }}
	c := context.Background()
	f.Sell("ichor_1000", "a-token-1", Purchase{})
	// twenty phones at once with the same token: credited once
	goods := func() int64 { s := w.Sizes().Stock; return s.Sum() }
	before := goods()
	var wg sync.WaitGroup
	for range 20 {
		wg.Go(func() {
			if _, err := d.Buy(c, id, "ichor_1000", "a-token-1"); err != nil {
				t.Error(err)
			}
		})
	}
	wg.Wait()
	if got := goods() - before; got != 1000 {
		t.Fatalf("credited %d", got)
	}
	if f.Told("a-token-1") {
		t.Fatal("told too early")
	}
	disk = errors.New("full")
	d.Errands(c)
	if f.Told("a-token-1") {
		t.Fatal("Google was told of what is not on disk")
	}
	disk = nil
	f.IsDown(true)
	d.Errands(c)
	if len(w.Errands()) != 1 {
		t.Fatal("an errand was lost")
	}
	if _, err := d.Buy(c, id, "ichor_80", "a-token-2"); code(err) != sim.EUnavailable {
		t.Fatal(err)
	}
	f.IsDown(false)
	d.Errands(c)
	if !f.Used("a-token-1") || len(w.Errands()) != 0 {
		t.Fatal("not used up")
	}
	f.Sell("ichor_80", "a-token-2", Purchase{State: Pending})
	f.Sell("look_tide", "a-token-3", Purchase{State: Cancelled})
	f.Sell("look_ember", "a-token-4", Purchase{})
	for tok, want := range map[string][2]string{"a-token-2": {"ichor_80", sim.EPending}, "a-token-3": {"look_tide", sim.ENotBought}, "a-token-9": {"look_tide", sim.ENotBought},
		"bad": {"look_tide", sim.EBad}, "bad token": {"look_tide", sim.EBad}, "a-token-1": {"army", sim.EBad}} {
		if _, err := d.Buy(c, id, want[0], tok); code(err) != want[1] {
			t.Errorf("%s: %v", tok, err)
		}
	}
	if _, err := d.Buy(c, id, "look_ember", "a-token-4"); err != nil {
		t.Fatal(err)
	}
	d.Errands(c)
	if !f.Told("a-token-4") || f.Used("a-token-4") {
		t.Fatal("a look is kept, not used up")
	}
	f.Refund("a-token-1")
	f.Refund("a-token-4")
	d.Refunds(c)
	d.Refunds(c)
	if d.Refunded.Load() != 2 {
		t.Fatal(d.Refunded.Load())
	}
	if got := goods() - before; got != 0 {
		t.Fatalf("%d left", got)
	}
	if _, bad := w.Check(); bad != nil {
		t.Fatal(bad)
	}
}
