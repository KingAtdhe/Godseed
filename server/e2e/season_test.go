package e2e

import (
	"context"
	"fmt"
	"os"
	"strconv"
	"sync"
	"testing"
	"time"

	"godseed/server/bot"
	"godseed/server/gate"
	"godseed/server/rules"
)

func army(knights, engines int) (u rules.Units) {
	u[rules.R.TroopIndex["Knights"]], u[rules.R.TroopIndex["Trebuchet"]] = int64(knights), int64(engines)
	return
}

// TestSeason plays a whole Age and the beginning of the next with bots over real sockets, and checks the books every
// two seconds on the way. By itself it is a short one; SEASON_BOTS=200 SEASON_SPEED=12000 is the long one (7 minutes).
func TestSeason(t *testing.T) {
	bots, speed := 40, 100000.0
	if n, err := strconv.Atoi(os.Getenv("SEASON_BOTS")); err == nil {
		bots = n
	}
	if x, err := strconv.ParseFloat(os.Getenv("SEASON_SPEED"), 64); err == nil {
		speed = x
	}
	s := serve(t, gate.Config{NoLimits: true})
	s.w.SetSpeed(speed)
	limit := time.Duration(60*86400/speed*1.5+60) * time.Second
	run, stop := context.WithTimeout(context.Background(), limit)
	defer stop()
	var wg sync.WaitGroup
	for i := range bots {
		b := bot.New(bot.Options{URL: s.url, Land: land, Seed: uint64(i), Think: 150 * time.Millisecond, Name: fmt.Sprint("Bot ", i), Domain: rules.R.Domains[i%5], Drop: 0.002})
		if err := b.Start(run); err != nil {
			t.Fatal(err)
		}
		wg.Go(func() {
			if err := b.Run(run); err != nil {
				t.Error(err)
			}
		})
	}
	seen := map[int]string{}
	for checks := 0; ; checks++ {
		if run.Err() != nil {
			t.Fatal("the season did not end in time")
		}
		time.Sleep(2 * time.Second)
		tot, bad := s.w.Check()
		if len(bad) > 0 {
			t.Fatalf("season %d day %d: the books are wrong: %v", tot.Season, tot.Day, bad)
		}
		if checks%3 == 0 { // time runs far too fast for the bots to grow: lend them armies
			l := min(25, 1+tot.Day/2)
			for i := range bots {
				s.w.Raise(fmt.Sprint("Bot ", i), map[string]int{"sanctum": l, "warcamp": l, "rallyhall": l, "stables": l, "hospital": l, "walls": l / 2, "storehouse": l / 3})
				s.w.Grant(fmt.Sprint("Bot ", i), rules.Stock{rules.Grain: 60000, rules.Timber: 60000, rules.Stone: 40000, rules.Ore: 5000, rules.Faith: int64(200 * l)},
					army(i%5*3*l, i%5*l/2))
			}
		}
		seen[tot.Season*100+tot.Day] = fmt.Sprintf("troops %d, dead %d, marches %d, held %d", tot.Troops, tot.Dead, tot.Marches, tot.Held)
		if tot.Season == 2 && tot.Day >= 3 {
			t.Logf("%d checks; %+v", checks, s.w.Sizes().Stats)
			break
		}
	}
	stop()
	wg.Wait()
	r := s.w.Records()
	if len(r) != 1 {
		t.Fatalf("%d records", len(r))
	}
	t.Logf("%+v", r[0])
	if len(r[0].Standings) == 0 && bots >= 200 {
		t.Error("nobody earned any Dominion")
	}
	for _, d := range []int{107, 120, 136, 142, 150, 156, 202} {
		for k := d; k < d+3; k++ {
			if x, ok := seen[k]; ok {
				t.Logf("season %d day %d: %s", k/100, k%100, x)
				break
			}
		}
	}
}
