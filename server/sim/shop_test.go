package sim

import (
	"fmt"
	"testing"
	"time"

	"godseed/server/rules"
)

func (b *bench) buy(p *Player, product, token string) map[string]any {
	b.t.Helper()
	out, err := b.Credit(p.ID, Sale{Product: product, Token: token, Account: b.shopID(p)})
	if err != nil {
		b.t.Fatalf("%s: %v", product, err)
	}
	return out.(map[string]any)
}

func (b *bench) notSold(p *Player, code, product, token string) {
	b.t.Helper()
	n := len(b.bought)
	if _, err := b.Credit(p.ID, Sale{Product: product, Token: token}); err == nil || err.(*Err).Code != code || len(b.bought) != n {
		b.t.Fatalf("%s: got %v, want %s", product, err, code)
	}
}

func ichor(p *Player) int64 { return p.Stock[rules.Ichor] }

func TestPurchaseOnceAndBack(t *testing.T) {
	b := newBench(t)
	p, o := b.player("Saba", "ember"), b.player("Other", "tide")
	b.do(p, "age", obj{"adult": true})
	was := ichor(p)
	b.buy(p, "ichor_1000", "token-one")
	if out := b.buy(p, "ichor_1000", "token-one"); out["again"] != true || ichor(p) != was+1000 {
		t.Fatalf("credited twice: %v %d", out, ichor(p))
	}
	b.notSold(o, EOtherAccount, "ichor_1000", "token-one")
	b.notSold(p, ENotBought, "ichor_13000", "token-one")
	b.notSold(p, EBad, "troops_1000", "token-two")
	if _, err := b.Credit(p.ID, Sale{Product: "ichor_80", Token: "for-other", Account: b.shopID(o)}); err.(*Err).Code != EOtherAccount {
		t.Fatal(err)
	}
	if _, err := b.Credit(p.ID, Sale{Product: "ichor_80", Token: "used-up", Delivered: true}); err.(*Err).Code != ENotBought {
		t.Fatal(err)
	}
	// 300 are spent, then the money goes back: what is there is taken, the rest from what comes in
	b.do(p, "buy_look", obj{"id": "trail:frost"})
	b.refused(p, EOwned, "buy_look", obj{"id": "trail:frost"})
	left := ichor(p)
	if !b.Voided("token-one") || b.Voided("token-one") || b.Voided("never seen") {
		t.Fatal("voided")
	}
	if ichor(p) != 0 || p.Owe != 1000-left {
		t.Fatalf("%d Ichor, %d owed, %d were left", ichor(p), p.Owe, left)
	}
	b.sound()
	b.gift(p, Stock{rules.Ichor: 1000}, Units{})
	if ichor(p) != left || p.Owe != 0 {
		t.Fatalf("%d Ichor, %d owed", ichor(p), p.Owe)
	}
	b.notSold(p, ENotBought, "ichor_1000", "token-one")
	b.sound()
	b.restart()
	if len(b.tokens) != 1 {
		t.Fatal("forgotten at the restart")
	}
	p = b.players[p.ID]
	b.notSold(p, ENotBought, "ichor_1000", "token-one")
}

func TestLooks(t *testing.T) {
	b := newBench(t)
	p := b.player("Saba", "ember")
	b.do(p, "age", obj{"adult": true})
	b.refused(p, ENotFound, "wear", obj{"id": "look:ember", "on": true})
	b.buy(p, "look_ember", "one")
	if v := b.cityView(p)["l"]; fmt.Sprint(v) != "[look:ember]" {
		t.Fatal(v)
	}
	b.notSold(p, EOwned, "look_ember", "again")
	b.buy(p, "looks_all", "all")
	b.notSold(p, EOwned, "look_tide", "tide")
	b.Voided("all")
	if !has(p.Own, "look:ember") || has(p.Own, "look:tide") || len(p.Wear) != 1 {
		t.Fatalf("%v %v", p.Own, p.Wear)
	}
	b.gift(p, Stock{rules.Ichor: 1000}, Units{})
	b.do(p, "buy_look", obj{"id": "banner:rose"})
	b.do(p, "buy_look", obj{"id": "banner:ivory"})
	b.do(p, "buy_look", obj{"id": "trail:frost"})
	for _, x := range []string{"banner:rose", "banner:ivory", "trail:frost"} {
		b.do(p, "wear", obj{"id": x, "on": true})
	}
	if c, m := fmt.Sprint(p.worn(false)), fmt.Sprint(p.worn(true)); c != "[look:ember banner:ivory]" || m != "[banner:ivory trail:frost]" {
		t.Fatal(c, m)
	}
	b.do(p, "wear", obj{"id": "banner:ivory"})
	if len(p.Wear) != 2 {
		t.Fatal(p.Wear)
	}
	// looks bought in the one-player game come along, Ichor does not
	if _, err := b.Credit(p.ID, Sale{Product: "look_aurum", Token: "from the island", Delivered: true}); err != nil || !has(p.Own, "look:aurum") {
		t.Fatal(err)
	}
	// a deleted account's looks can be worn by the next one, nothing else
	b.buy(p, "ichor_80", "eighty")
	b.DeleteAccount(p.ID)
	b.sound()
	for _, u := range b.bought {
		if u.Player != 0 || u.Order != "" {
			t.Fatalf("%+v", u)
		}
	}
	q := b.player("Saba again", "ember")
	if out := b.buy(q, "look_ember", "one"); out["again"] != true || !has(q.Own, "look:ember") || b.monthSpent(q) != 0 {
		t.Fatal(out)
	}
	b.notSold(q, EOtherAccount, "ichor_80", "eighty")
	b.sound()
}

func TestPactTitheAndPass(t *testing.T) {
	b := newBench(t)
	p := b.player("Saba", "ember")
	b.do(p, "age", obj{"adult": true})
	b.pass(8 * 24 * time.Hour)
	b.raise(p, 1, obj2{})
	if b.builders(p) != 1 {
		t.Fatal(b.builders(p))
	}
	was := ichor(p)
	b.buy(p, pact, "pact")
	if b.builders(p) != 2 || ichor(p) != was+500 || !has(p.Own, founder) {
		t.Fatal("the Pact")
	}
	b.pass(7*24*time.Hour + time.Minute)
	if b.builders(p) != 1 {
		t.Fatal("the second builder stays")
	}
	b.notSold(p, EOwned, pact, "pact2")
	// the Tithe: 100 a day for 30 days, twice bought = 60 days, a day away is not lost
	was = ichor(p)
	b.buy(p, tithe, "tithe")
	if b.builders(p) != 2 || ichor(p) != was+100 {
		t.Fatal("the Tithe's first day")
	}
	b.pass(6 * 24 * time.Hour) // the sixth morning since then: six days have begun when it dawns
	if ichor(p) != was+600 {
		t.Fatalf("after six days %d", ichor(p)-was)
	}
	b.buy(p, tithe, "tithe2")
	if p.Tithe.Days != 60 {
		t.Fatal(p.Tithe)
	}
	b.Voided("tithe2")
	if p.Tithe.Days != 30 || p.Owe != 0 || ichor(p) != was+700 { // the seventh day had begun
		t.Fatal(p.Tithe, p.Owe)
	}
	b.Voided("tithe")
	if p.Tithe.Paid != 0 || ichor(p) != was || b.builders(p) != 1 {
		t.Fatal(p.Tithe, ichor(p)-was)
	}
	b.sound()
	// the Pass: bought side open for this Age only, then used up at Google
	p.Pass = 30 * rules.R.Shop.Pass.Step
	b.refused(p, ELocked, "pass_claim", obj{"step": 1, "paid": true})
	b.buy(p, pass, "pass")
	b.notSold(p, EOwned, pass, "pass2")
	was = ichor(p)
	for i := 1; i <= 30; i++ {
		b.do(p, "pass_claim", obj{"step": i, "paid": true})
	}
	won := ichor(p) - was
	if won < 1000 || !has(p.Own, "banner:pilgrim") {
		t.Fatal("the Pass gave", won)
	}
	for _, e := range b.Errands() {
		b.Told(e)
	}
	if l := b.Errands(); len(l) != 0 || b.tokens[Hash("pass")].Token == "" || b.tokens[Hash("pact")].Token != "" {
		t.Fatal(l)
	}
	b.lock()
	b.endPasses()
	b.unlock()
	if l := b.Errands(); len(l) != 1 || l[0].Token != "pass" || !l[0].Use {
		t.Fatal(l)
	}
	b.Told(b.Errands()[0])
	titles := len(p.Titles)
	b.Voided("pass")
	if ichor(p) != was || p.PassFor != 0 || has(p.Own, "banner:pilgrim") || len(p.Titles) != titles-1 {
		t.Fatalf("%d Ichor, was %d, owed %d, %v", ichor(p), was, p.Owe, p.Own)
	}
	b.sound()
	b.restart()
}

func TestUnder18(t *testing.T) {
	b := newBench(t)
	p := b.player("Young", "ember")
	b.notSold(p, ELimit, "ichor_13000", "big") // has not told: counts as under 18
	b.do(p, "age", obj{"adult": false})
	b.refused(p, EState, "age", obj{"adult": true})
	b.buy(p, "ichor_2200", "a")
	b.buy(p, "ichor_2200", "b")
	b.notSold(p, ELimit, "ichor_2200", "c")
	b.buy(p, "ichor_1000", "d")
	b.notSold(p, ELimit, "ichor_80", "e") // 49.97 + 0.99
	out := b.do(p, "shop", obj{})
	for _, x := range out["products"].([]any) {
		if x.(obj)["why"] == nil {
			t.Fatal(x)
		}
	}
	b.Voided("d")
	b.buy(p, "ichor_80", "e")
	b.pass(32 * 24 * time.Hour)
	b.buy(p, "ichor_2200", "c")
	b.SetAge("Young", true)
	b.buy(p, "ichor_13000", "big")
	b.sound()
}
