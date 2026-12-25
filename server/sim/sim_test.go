package sim

import (
	"encoding/json"
	"fmt"
	"math"
	"math/rand/v2"
	"testing"
	"time"

	"godseed/server/rules"
	"godseed/server/store"
	"godseed/server/worldmap"
)

var testMap = worldmap.Generate(7)

// bench is a world with a clock the test turns by hand.
type bench struct {
	*World
	t    testing.TB
	real time.Time
	keys int
	db   store.State // of restart()
}

func newBench(t testing.TB) *bench {
	b := &bench{t: t, real: time.Unix(1_800_000_000, 0)}
	w, err := New(Config{Seed: 7, Map: testMap, Clock: func() time.Time { return b.real }}, store.State{})
	if err != nil {
		t.Fatal(err)
	}
	b.World = w
	return b
}

func (b *bench) pass(d time.Duration) {
	b.real = b.real.Add(d)
	b.Tick()
}

func (b *bench) player(name, domain string) *Player {
	b.t.Helper()
	a, err := b.Register("device:"+name, false)
	if err != nil {
		b.t.Fatal(err)
	}
	if _, _, _, err := b.Exec(a.ID, "join", "", json.RawMessage(fmt.Sprintf(`{"name":%q,"domain":%q}`, name, domain))); err != nil {
		b.t.Fatal(err)
	}
	return b.players[a.ID]
}

func (b *bench) try(p *Player, cmd string, in any) (map[string]any, error) {
	raw, _ := json.Marshal(in)
	b.keys++
	out, _, _, err := b.Exec(p.ID, cmd, fmt.Sprintf("test-key-%d", b.keys), raw)
	var m map[string]any
	json.Unmarshal(out, &m)
	return m, err
}

func (b *bench) do(p *Player, cmd string, in any) map[string]any {
	b.t.Helper()
	m, err := b.try(p, cmd, in)
	if err != nil {
		b.t.Fatalf("%s %v: %v", cmd, in, err)
	}
	return m
}

func (b *bench) refused(p *Player, code, cmd string, in any) {
	b.t.Helper()
	b.lock()
	b.settle(p, b.now)
	b.unlock()
	before, _ := json.Marshal(p)
	_, err := b.try(p, cmd, in)
	if e, ok := err.(*Err); !ok || e.Code != code {
		b.t.Fatalf("%s %v: got %v, want %s", cmd, in, err, code)
	}
	if after, _ := json.Marshal(p); string(after) != string(before) {
		b.t.Fatalf("%s was refused but changed the city:\n%s\n%s", cmd, before, after)
	}
}

func (b *bench) sound() Totals {
	b.t.Helper()
	t, bad := b.Check()
	if len(bad) > 0 {
		b.t.Fatalf("the books are wrong: %v", bad)
	}
	return t
}

// gift hands goods and troops to a city, properly booked.
func (b *bench) gift(p *Player, s Stock, u Units) {
	b.lock()
	b.settle(p, b.now)
	p.Stock.Add(&s)
	p.In.Add(&s)
	p.Army.Add(&u)
	p.Made.Add(&u)
	b.touch(p)
	b.unlock()
}

func (b *bench) raise(p *Player, st int, lv map[string]int) {
	b.lock()
	b.settle(p, b.now)
	p.Faith = max(p.Faith, rules.R.StageFaith[st])
	was := b.speeds(p)
	p.B["sanctum"] = max(p.B["sanctum"], max(1, 5*st))
	for k, v := range lv {
		p.B[k] = v
	}
	b.rebase(p, was)
	b.touch(p)
	b.unlock()
}

func units(kv ...any) (u Units) {
	for i := 0; i < len(kv); i += 2 {
		u[rules.R.TroopIndex[kv[i].(string)]] = int64(kv[i+1].(int))
	}
	return
}

func goods(n int64) (s Stock) {
	for r := rules.Grain; r <= rules.Ore; r++ {
		s[r] = n
	}
	return
}

type obj = map[string]any

func (b *bench) nearest(p *Player, kind, maxLevel int) int {
	best, bd := -1, 9999
	for i, s := range b.Map.Sites {
		if d := worldmap.Dist(s.Pos, p.Pos); s.Kind == kind && s.Level <= maxLevel && d < bd && b.sites[i] == nil && b.Map.Ring(s.Pos) == worldmap.ROuter {
			best, bd = i, d
		}
	}
	return best
}

// ------------------------------------------------------------------------------------------------ battle

func TestBattleIsTheGames(t *testing.T) {
	won := 0
	for i, g := range rules.R.Golden {
		p := &Player{Domain: "ember", Army: g.Home, B: g.Levels, Tech: g.Research, Faith: g.Faith, Stock: g.Resources, In: g.Resources, Aspects: g.Aspects}
		w := &World{m: meta{Season: 1}, now: 1}
		// the game counts a champion with its flat share whatever their strength, and no Aspect of the body
		l := Lead{God: g.GodHome, Stage: stage(p), Attack: w.attack(p), Defence: w.defence(p)}
		if g.ChampionHome {
			p.Champs, p.Lead = map[string]*Champ{"Kael": g.Champion}, "Kael"
			a, d := marchBonus(g.Champion)
			l.Champion, l.Attack, l.Defence = rules.R.Battle.ChampionWorth, l.Attack*(1+a), l.Defence*(1-d)
		}
		def := Strength(&g.Home) * l.factor(w.wall(p))
		att := Strength(&g.Foes)
		if math.Abs(def-g.Ours) > 1e-6*g.Ours || math.Abs(att-g.Theirs) > 1e-6*g.Theirs {
			t.Fatalf("battle %d: strengths %f and %f, the game says %f and %f", i, def, att, g.Ours, g.Theirs)
		}
		r := Fight(att, def)
		lost := Fallen(&g.Home, r.DefLoses)
		hurt, _ := w.fall(p, &lost, fightHome)
		if r.Won != g.Won || lost != g.Lost || hurt != g.Wounded {
			t.Fatalf("battle %d: won %v lost %v wounded %v\nthe game: %v %v %v", i, r.Won, lost, hurt, g.Won, g.Lost, g.Wounded)
		}
		if r.Won {
			won++
			continue
		}
		if s := plunder(p, 1<<50); s != g.Plunder {
			t.Fatalf("battle %d: plunder %v, the game %v", i, s, g.Plunder)
		}
		if f := w.sack(p); f != g.FaithLost {
			t.Fatalf("battle %d: faith lost %d, the game %d", i, f, g.FaithLost)
		}
	}
	if won == 0 || won == len(rules.R.Golden) {
		t.Fatal("the examples are one-sided")
	}
}

func TestSackNeverTakesAStage(t *testing.T) {
	w := &World{m: meta{Season: 1}}
	r := rand.New(rand.NewPCG(1, 2))
	for i := 0; i < 5000; i++ {
		p := &Player{Faith: r.Int64N(700000), B: map[string]int{"sanctum": 1 + r.IntN(25)}}
		s := stage(p)
		for k := 0; k < 5; k++ {
			w.sack(p)
		}
		if stage(p) != s {
			t.Fatalf("fell from stage %d to %d", s, stage(p))
		}
	}
}

// ------------------------------------------------------------------------------------------------ the city

func TestCityTimeDoesNotDependOnHowOftenYouLook(t *testing.T) {
	run := func(step time.Duration) string {
		b := newBench(t)
		p := b.player("Saba", "ember")
		b.raise(p, 1, obj2{"academy": 3, "hospital": 2, "warcamp": 5, "barracks": 4})
		b.gift(p, goods(3000), units("Militia", 40))
		b.lock()
		p.Army = units("Militia", 20)
		p.Hurt = units("Militia", 28, "Slinger", 2)
		p.Made = units("Militia", 48, "Slinger", 2)
		b.touch(p)
		b.unlock()
		b.do(p, "train", obj{"type": "Militia", "n": 30})
		b.do(p, "train", obj{"type": "Slinger", "n": 9})
		b.do(p, "build", obj{"id": "farm"})
		b.do(p, "research", obj{"id": "masonry"})
		for d := time.Duration(0); d < 50*time.Hour; d += step {
			b.pass(step)
			if step < time.Hour {
				b.lock()
				b.settle(p, b.now)
				b.unlock()
			}
		}
		b.lock()
		b.settle(p, b.now)
		b.unlock()
		b.sound()
		for _, pr := range p.Prod { // the same line, whatever its starting point
			pr.Amt, pr.At = math.Round(pr.now(b.now)*1e6)/1e6, 0
		}
		p.Rev = 0
		p.Seen = 0
		js, _ := json.Marshal(p)
		return string(js)
	}
	once, often := run(50*time.Hour), run(97*time.Second)
	// 97 s steps end a little later than 50 h: use a step that fits as well
	exact := run(50 * time.Second)
	if once != exact {
		t.Fatalf("once: %s\noften: %s", once, exact)
	}
	_ = often
}

type obj2 = map[string]int

func TestStarvingStopsTrainingNotTroops(t *testing.T) {
	b := newBench(t)
	p := b.player("Saba", "ember")
	b.gift(p, goods(100000), units("Militia", 1000))
	b.do(p, "train", obj{"type": "Militia", "n": 400})
	b.lock()
	b.settle(p, b.now)
	d := p.Stock[rules.Grain] - 100
	p.Stock[rules.Grain] -= d
	p.Out[rules.Grain] += d
	b.touch(p)
	b.unlock()
	b.pass(10 * time.Hour)
	b.do(p, "collect", obj{"id": "lumbercamp"})
	if p.Starve == 0 || p.Stock[rules.Grain] != 0 {
		t.Fatal("not starving")
	}
	n := p.Army.Total()
	b.pass(5 * time.Hour)
	b.do(p, "collect", obj{"id": "temple"})
	if p.Army.Total() != n || n < 1000 {
		t.Fatalf("troops went from %d to %d while starving", n, p.Army.Total())
	}
	b.gift(p, goods(5000), Units{})
	at := p.TrainAt
	if at < b.now || at > b.now+13000 {
		t.Fatalf("training goes on at %d, now %d", at, b.now)
	}
	b.pass(time.Minute)
	b.do(p, "collect", obj{"id": "temple"})
	if p.Army.Total() <= n {
		t.Fatal("training did not go on")
	}
	b.sound()
}

func TestBuildingRules(t *testing.T) {
	b := newBench(t)
	p := b.player("Saba", "ember")
	b.refused(p, ELocked, "build", obj{"id": "farm"}) // the Sanctum first
	b.refused(p, EBad, "build", obj{"id": "castle"})
	b.refused(p, ELocked, "build", obj{"id": "quarry"})
	b.refused(p, ELocked, "build", obj{"id": "stormharbor"})
	have := p.Stock
	out := b.do(p, "build", obj{"id": "sanctum"})
	cost := rules.R.Buildings["sanctum"].Levels.Cost[2]
	have.Sub(&cost)
	if p.Stock != have {
		t.Fatalf("paid %v", p.Stock)
	}
	if d := int64(out["end"].(float64)) - b.now; d != int64(math.Round(rules.R.Buildings["sanctum"].Levels.Time[2]*1000)) {
		t.Fatalf("it takes %d ms", d)
	}
	b.refused(p, EBusy, "build", obj{"id": "sanctum"})
	b.pass(31 * time.Second)
	if p.B["sanctum"] != 2 {
		t.Fatal("not finished")
	}
	b.do(p, "build", obj{"id": "farm"})
	b.do(p, "build", obj{"id": "lumbercamp"})
	b.do(p, "build", obj{"id": "walls"})
	b.refused(p, EBusy, "build", obj{"id": "temple"}) // three builders in the first hour, not four
	b.refused(p, ELocked, "research", obj{"id": "drill"})
	b.refused(p, ELocked, "train", obj{"type": "Knights", "n": 1})
	b.refused(p, EBad, "train", obj{"type": "Militia", "n": -5})
	b.refused(p, EBad, "train", obj{"type": "Militia", "n": 0})
	b.refused(p, EPoor, "train", obj{"type": "Militia", "n": 500})
	b.sound()
}

func TestFaithRaisesTheGod(t *testing.T) {
	b := newBench(t)
	p := b.player("Saba", "tide")
	b.raise(p, 0, obj2{"sanctum": 4})
	b.lock()
	b.give(p, Stock{rules.Faith: 2500})
	b.touch(p)
	b.unlock()
	if stage(p) != 0 {
		t.Fatal("a stage needs the Sanctum at 5")
	}
	b.gift(p, goods(100000), Units{})
	b.do(p, "build", obj{"id": "sanctum"})
	b.pass(16 * time.Minute)
	if stage(p) != 1 {
		t.Fatal("no Sapling")
	}
	b.refused(p, ELocked, "domain", obj{"id": "ember"})
	b.do(p, "build", obj{"id": "sanctum"})
	b.sound()
}

// ------------------------------------------------------------------------------------------------ marches

func TestGatherAndRecall(t *testing.T) {
	b := newBench(t)
	p := b.player("Saba", "ember")
	n := b.nearest(p, worldmap.Node, 6)
	out := b.do(p, "march", obj{"kind": "gather", "site": n, "units": obj{"Militia": 6}})
	m := b.marches[int64(out["march"].(float64))]
	b.refused(p, ENoTroops, "march", obj{"kind": "gather", "site": n, "units": obj{"Militia": 1}})
	b.sound()
	b.pass(time.Duration(m.End-b.now) * time.Millisecond)
	if m.Phase != Working || b.siteState(n).Left != b.Map.Sites[n].Size()-m.Take.Sum() || m.Take.Sum() != min(6*120*12/10, b.Map.Sites[n].Size()) {
		t.Fatalf("phase %s, take %v", m.Phase, m.Take) // Age of Plenty: +20%
	}
	half := time.Duration(m.End-b.now) * time.Millisecond / 2
	b.pass(half)
	want := m.Take.Sum() / 2
	b.do(p, "recall", obj{"march": m.ID})
	if d := m.Loot.Sum() - want; d < -1 || d > 1 {
		t.Fatalf("half the time brought %d, want %d", m.Loot.Sum(), want)
	}
	if b.siteState(n).Left != b.Map.Sites[n].Size()-m.Loot.Sum() {
		t.Fatal("the rest is not in the field")
	}
	res := b.Map.Sites[n].Res
	before := p.Stock[res]
	b.pass(10 * time.Minute)
	if len(b.byOwner[p.ID]) != 0 || p.Army[0] != 6 || p.Stock[res] < before+m.Loot.Sum()-5 {
		t.Fatal("not home with the load")
	}
	// a field that is empty comes back whole
	b.gift(p, Stock{}, units("Militia", 24))
	b.do(p, "march", obj{"kind": "gather", "site": n, "units": obj{"Militia": 30}})
	b.pass(6 * time.Minute)
	if b.sites[n] != nil {
		t.Fatalf("field: %+v", b.siteState(n))
	}
	b.sound()
}

func TestHunt(t *testing.T) {
	b := newBench(t)
	p := b.player("Saba", "ember")
	b.gift(p, Stock{}, units("Militia", 24))
	n := b.nearest(p, worldmap.SLair, 1)
	b.do(p, "march", obj{"kind": "hunt", "site": n, "units": obj{"Militia": 30}})
	b.pass(10 * time.Minute)
	if p.Faith < 25 || p.Army[0]+p.Hurt[0] != 30 || len(p.mails) != 1 {
		t.Fatalf("faith %d, army %d, hurt %d", p.Faith, p.Army[0], p.Hurt[0])
	}
	if p.Dead.Total() != 0 {
		t.Fatal("nobody dies in a hunt")
	}
	b.sound()
}

func TestAttackPlunderAndShields(t *testing.T) {
	b := newBench(t)
	a, d := b.player("Attacker", "ember"), b.player("Defender", "tide")
	b.raise(a, 1, obj2{"warcamp": 25, "greatforge": 0})
	b.gift(a, goods(20000), units("Spearmen", 200, "Ram", 60))
	b.gift(d, goods(50000), units("Militia", 30))
	b.refused(a, EShield, "march", obj{"kind": "attack", "city": d.ID, "units": obj{"Spearmen": 100}})
	b.refused(a, ESelf, "march", obj{"kind": "attack", "city": a.ID, "units": obj{"Spearmen": 100}})
	b.refused(a, ENotAlly, "march", obj{"kind": "reinforce", "city": d.ID, "units": obj{"Spearmen": 100}})
	b.pass(72*time.Hour + time.Minute)
	b.gift(a, goods(30000), Units{})
	b.gift(d, goods(50000), Units{})
	a.Shield = b.now + 1000*3600
	b.refused(a, ETooMany, "march", obj{"kind": "attack", "city": d.ID, "units": obj{"Spearmen": 300}})
	b.refused(a, ENoTroops, "march", obj{"kind": "attack", "city": d.ID, "units": obj{"Spearmen": 201}})
	b.do(a, "march", obj{"kind": "attack", "city": d.ID, "units": obj{"Spearmen": 180, "Ram": 60}})
	if a.Shield != 0 {
		t.Fatal("an attack must end the attacker's shield")
	}
	m := b.owned(a)[0]
	if m.End-b.now > warning(d) {
		if len(b.incoming(d)) != 0 {
			t.Fatal("the Watchtower sees too far")
		}
		b.pass(time.Duration(m.End-b.now-warning(d)+1) * time.Millisecond)
	}
	if len(b.incoming(d)) != 1 {
		t.Fatal("the Watchtower did not see it coming")
	}
	have, faith := d.Stock, d.Faith
	b.pass(time.Duration(m.End-b.now) * time.Millisecond)
	if m.Phase != Homward || m.Spoil.Sum() == 0 || d.Wound == 0 || d.Faith > faith {
		t.Fatalf("no sack: %+v", m)
	}
	for r := rules.Grain; r <= rules.Ore; r++ {
		if most := int64(float64(have[r]-protected(d)) * 0.25); m.Spoil[r] > most || m.Spoil[r] == 0 {
			t.Errorf("%s: plundered %d, a quarter of the open part is %d", rules.ResName[r], m.Spoil[r], most)
		}
	}
	if c := carry(&m.Units); m.Spoil.Sum() > c || m.Spoil.Sum() < c-4 {
		t.Errorf("%d plundered, the army can carry %d", m.Spoil.Sum(), c)
	}
	if d.mails[0].Kind != "defence" || a.mails[0].Kind != "attack" {
		t.Fatal("no reports")
	}
	b.sound()
	b.pass(2 * time.Hour)
	if a.LootIn != d.LootOut || a.LootIn.Sum() == 0 {
		t.Fatal("the plunder did not come home")
	}
	b.sound()
	// a god two stages up may not
	b.raise(a, 2, nil)
	d.Shield = 0
	b.refused(a, EStageGap, "march", obj{"kind": "attack", "city": d.ID, "units": obj{"Spearmen": 50}})
}

func TestShieldAtArrivalTurnsTheMarch(t *testing.T) {
	b := newBench(t)
	a, d := b.player("Attacker", "ember"), b.player("Defender", "tide")
	b.pass(73 * time.Hour)
	b.do(a, "march", obj{"kind": "attack", "city": d.ID, "units": obj{"Militia": 3}})
	m := b.owned(a)[0]
	d.Shield = b.now + 3600*1000
	b.pass(time.Duration(m.End-b.now) * time.Millisecond)
	if m.Phase != Homward || m.Units.Total() != 3 || len(d.mails) != 0 {
		t.Fatal("a battle was fought under a shield")
	}
	b.sound()
}

func TestAlliancesReinforceAndPeace(t *testing.T) {
	b := newBench(t)
	a, c, x := b.player("Alba", "aurum"), b.player("Caro", "tide"), b.player("Xeno", "umbra")
	b.do(a, "alliance_new", obj{"name": "The Dawn", "tag": "DWN"})
	b.refused(x, ENameTaken, "alliance_new", obj{"name": "the dawn", "tag": "XXX"})
	b.refused(x, EName, "alliance_new", obj{"name": "Other", "tag": "TOOLONG"})
	id := a.Ally
	b.do(c, "alliance_join", obj{"alliance": id})
	b.do(a, "alliance_edit", obj{"open": false})
	if out := b.do(x, "alliance_join", obj{"alliance": id}); out["joined"] != false {
		t.Fatal("walked into a closed alliance")
	}
	b.refused(c, ERank, "alliance_answer", obj{"player": x.ID, "yes": true})
	b.refused(c, ERank, "alliance_kick", obj{"player": a.ID})
	b.do(a, "alliance_answer", obj{"player": x.ID, "yes": true})
	b.pass(73 * time.Hour)
	b.refused(a, EAlly, "march", obj{"kind": "attack", "city": c.ID, "units": obj{"Militia": 3}})
	out := b.do(a, "march", obj{"kind": "reinforce", "city": c.ID, "units": obj{"Militia": 6}})
	b.pass(30 * time.Minute)
	m := b.marches[int64(out["march"].(float64))]
	if m.Phase != Camped || len(c.guard) != 1 {
		t.Fatal("not stationed")
	}
	b.sound()
	// help: 1% or a minute off a timer, once each
	b.gift(c, goods(100000), Units{})
	b.raise(c, 1, nil)
	b.do(c, "build", obj{"id": "sanctum"})
	end := c.Build[0].End
	b.do(c, "help_ask", obj{"id": "sanctum"})
	b.do(a, "help_all", obj{})
	b.do(a, "help_all", obj{})
	b.do(x, "help_all", obj{})
	if cut := end - c.Build[0].End; cut != 120000 {
		t.Fatalf("two helps cut %d ms", cut)
	}
	// who leaves takes the troops along, and the leader's place is filled
	b.do(a, "alliance_leave", obj{})
	if m.Phase != Homward || len(c.guard) != 0 || b.allies[id].Members[c.ID].Rank != rankLead {
		t.Fatal("leaving did not send the troops home")
	}
	b.sound()
	b.pass(time.Hour)
	b.do(c, "alliance_leave", obj{})
	b.do(x, "alliance_leave", obj{})
	if len(b.allies) != 0 || len(b.tags) != 0 {
		t.Fatal("an empty alliance lives on")
	}
	b.sound()
}

func TestScoutReport(t *testing.T) {
	b := newBench(t)
	a, d := b.player("Scouter", "ember"), b.player("Target", "umbra")
	b.gift(d, Stock{}, units("Militia", 97))
	b.raise(d, 1, obj2{"watchtower": 4})
	b.do(a, "march", obj{"kind": "scout", "city": d.ID})
	b.pass(20 * time.Minute)
	var r struct {
		Exact bool
		Army  Units
	}
	json.Unmarshal(a.mails[0].Data, &r)
	if r.Exact || r.Army[0] == 103 || r.Army[0] < 70 || r.Army[0] > 135 {
		t.Fatalf("a lower Watchtower sees roughly: %+v", r)
	}
	if d.mails[0].Kind != "scouted" {
		t.Fatal("the target was not told")
	}
	b.raise(d, 2, obj2{"ossuary": 1})
	b.do(a, "march", obj{"kind": "scout", "city": d.ID})
	b.pass(20 * time.Minute)
	if s := string(a.mails[1].Data); json.Unmarshal([]byte(s), &map[string]any{}) != nil || !contains(s, `"veiled":true`) || contains(s, `"army"`) {
		t.Fatalf("the Ossuary hides nothing: %s", s)
	}
	b.sound()
}

func contains(s, sub string) bool {
	for i := 0; i+len(sub) <= len(s); i++ {
		if s[i:i+len(sub)] == sub {
			return true
		}
	}
	return false
}

// friends makes an alliance of n players, big enough to call rallies.
func (b *bench) friends(n int, tag string) []*Player {
	var out []*Player
	for i := range n {
		p := b.player(fmt.Sprintf("%s member %c", tag, 'A'+rune(i)), "ember")
		b.raise(p, 1, obj2{"warcamp": 20, "rallyhall": 5, "hospital": 10})
		b.gift(p, goods(1000), units("Spearmen", 200))
		if i == 0 {
			b.do(p, "alliance_new", obj{"name": "House " + tag, "tag": tag})
		} else {
			b.do(p, "alliance_join", obj{"alliance": out[0].Ally})
		}
		out = append(out, p)
	}
	return out
}

func TestRally(t *testing.T) {
	b := newBench(t)
	f := b.friends(3, "RAL")
	d := b.player("Defender", "tide")
	b.pass(73 * time.Hour)
	for _, p := range f {
		b.gift(p, goods(50000), Units{})
	}
	b.gift(d, goods(90000), units("Spearmen", 220))
	b.refused(f[0], EBad, "rally", obj{"city": d.ID, "units": obj{"Spearmen": 100}, "minutes": 7})
	b.refused(d, ELocked, "rally", obj{"city": f[0].ID, "units": obj{"Militia": 3}, "minutes": 15})
	b.refused(f[0], EBad, "march", obj{"kind": "rally", "city": d.ID, "units": obj{"Spearmen": 100}})
	out := b.do(f[0], "rally", obj{"city": d.ID, "units": obj{"Spearmen": 200}, "minutes": 60})
	id := int64(out["rally"].(float64))
	r := b.marches[id]
	b.refused(f[0], ESelf, "rally_join", obj{"rally": id, "units": obj{"Spearmen": 1}})
	b.refused(d, ENotAlly, "rally_join", obj{"rally": id, "units": obj{"Militia": 1}})
	b.do(f[1], "rally_join", obj{"rally": id, "units": obj{"Spearmen": 100}})
	b.refused(f[2], EFull, "rally_join", obj{"rally": id, "units": obj{"Spearmen": 101}}) // 100 + 5 x 60 = 400
	b.do(f[2], "rally_join", obj{"rally": id, "units": obj{"Spearmen": 100}})
	b.refused(f[1], EState, "rally_join", obj{"rally": id, "units": obj{"Spearmen": 1}})
	b.sound()
	if v := b.rallyViews(f[1]); len(v) != 1 || len(v[0].(map[string]any)["parts"].([]any)) != 3 {
		t.Fatalf("%v", v)
	}
	b.raise(d, 0, obj2{"watchtower": 25}) // sees more than two hours ahead
	b.pass(50 * time.Minute)
	if in := b.incoming(d); len(in) != 1 || in[0].(map[string]any)["rally"] != true {
		t.Fatalf("the Watchtower does not see the rally gather: %v", in)
	}
	// a restart while it gathers
	db := store.State{}
	store.Apply(db, b.Batch())
	w, err := New(Config{Clock: func() time.Time { return b.real }}, db)
	if err != nil {
		t.Fatal(err)
	}
	b.World = w
	for i := range f {
		f[i] = w.players[f[i].ID]
	}
	d, r = w.players[d.ID], w.marches[id]
	b.sound()
	b.pass(10*time.Minute + time.Second)
	if r.Phase != Outward || len(w.force(r)) != 3 || rallySize(r) != 400 {
		t.Fatalf("it did not leave as one: %s, %d", r.Phase, rallySize(r))
	}
	b.refused(f[1], EState, "recall", obj{"march": b.owned(f[1])[0].ID})
	b.sound()
	b.pass(time.Duration(r.End-b.now) * time.Millisecond)
	if d.Wound == 0 || r.Phase != Homward {
		t.Fatal("the city was not taken")
	}
	b.sound()
	b.pass(3 * time.Hour)
	b.sound()
	a, c := f[0].LootIn.Sum(), f[1].LootIn.Sum()
	if c == 0 || a < 2*c-8 || a > 2*c+8 || f[0].LootIn.Sum()+f[1].LootIn.Sum()+f[2].LootIn.Sum() != d.LootOut.Sum() {
		t.Fatalf("shares %d and %d of %d", a, c, d.LootOut.Sum())
	}
	if m := f[1].mails[len(f[1].mails)-1]; m.Kind != "attack" || !contains(string(m.Data), `"rally"`) {
		t.Fatalf("report: %s %s", m.Kind, m.Data)
	}
	// protected for eight hours, until it attacks itself
	b.refused(f[2], EShield, "march", obj{"kind": "attack", "city": d.ID, "units": obj{"Spearmen": 1}})
	b.do(d, "march", obj{"kind": "attack", "city": f[0].ID, "units": obj{"Militia": 1}})
	if d.Shield != 0 {
		t.Fatal("an attack must end the protection")
	}
}

func TestRallyOnALairCancelAndLeave(t *testing.T) {
	b := newBench(t)
	f := b.friends(3, "LAI")
	lair, small := -1, b.nearest(f[0], worldmap.SLair, 2)
	bd := 999
	for i, s := range b.Map.Sites {
		if dd := worldmap.Dist(s.Pos, f[0].Pos); s.Kind == worldmap.SLair && s.Level == 4 && dd < bd && b.Map.Ring(s.Pos) == worldmap.ROuter {
			lair, bd = i, dd
		}
	}
	b.refused(f[0], EBad, "rally", obj{"site": small, "units": obj{"Spearmen": 10}, "minutes": 15})
	id := int64(b.do(f[0], "rally", obj{"site": lair, "units": obj{"Spearmen": 10}, "minutes": 60})["rally"].(float64))
	b.do(f[1], "rally_join", obj{"rally": id, "units": obj{"Spearmen": 5}})
	b.do(f[2], "rally_join", obj{"rally": id, "units": obj{"Spearmen": 5}})
	b.pass(time.Minute)
	b.do(f[2], "alliance_leave", obj{})
	b.sound()
	b.do(f[0], "rally_cancel", obj{"rally": id})
	b.sound()
	b.pass(2 * time.Hour)
	if len(b.marches) != 0 || f[1].Army.Total() < 200 {
		t.Fatal("not everybody is home")
	}
	id = int64(b.do(f[0], "rally", obj{"site": lair, "units": obj{"Spearmen": 30}, "minutes": 60})["rally"].(float64))
	b.do(f[1], "rally_join", obj{"rally": id, "units": obj{"Spearmen": 10}})
	b.pass(60*time.Minute + time.Second)
	b.sound()
	if b.marches[id].Phase != Outward {
		t.Fatal("not on its way")
	}
	b.DeleteAccount(f[0].ID) // the caller is gone in the middle of the way
	b.sound()
	b.pass(3 * time.Hour)
	if len(b.marches) != 0 {
		t.Fatal("somebody never came home")
	}
	if b.allies[f[1].Ally].Members[f[1].ID].Rank != rankLead {
		t.Fatal("nobody leads the alliance")
	}
	b.sound()
}

func TestPlunderingAgainPaysLess(t *testing.T) {
	b := newBench(t)
	a, d := b.player("Attacker", "ember"), b.player("Defender", "tide")
	b.raise(a, 1, obj2{"warcamp": 25})
	b.pass(73 * time.Hour)
	var got []int64
	for range 4 {
		b.gift(a, goods(30000), units("Spearmen", 280))
		b.gift(d, goods(30000), Units{})
		b.lock()
		d.Shield = 0
		d.Stock[rules.Grain] = 20000
		d.In, d.Out = d.Stock, Stock{}
		d.In.Add(&d.LootOut)
		d.Out = d.LootOut
		b.unlock()
		before := d.LootOut.Sum()
		m := b.marches[int64(b.do(a, "march", obj{"kind": "attack", "city": d.ID, "units": obj{"Spearmen": 270}})["march"].(float64))]
		b.pass(time.Duration(m.End-b.now) * time.Millisecond)
		got = append(got, d.LootOut.Sum()-before)
		b.sound()
		b.pass(time.Hour)
	}
	if got[0] == 0 || got[1] > got[0]*6/10+20000 || got[2] == 0 || got[2] >= got[1] || got[3] != 0 {
		t.Fatalf("four times in a row: %v", got)
	}
}

// ------------------------------------------------------------------------------------------------ keys, places, deletion

func TestSameKeySpendsOnce(t *testing.T) {
	b := newBench(t)
	p := b.player("Saba", "ember")
	raw := json.RawMessage(`{"type":"Militia","n":3}`)
	_, _, rep, err := b.Exec(p.ID, "train", "one-key-1", raw)
	have := p.Stock
	_, _, rep2, err2 := b.Exec(p.ID, "train", "one-key-1", raw)
	if err != nil || err2 != nil || rep || !rep2 || p.Stock != have || len(p.Train) != 1 {
		t.Fatal("a repeated command was carried out twice", err, err2, rep, rep2)
	}
	if _, _, _, err := b.Exec(p.ID, "build", "one-key-1", json.RawMessage(`{"id":"sanctum"}`)); err.(*Err).Code != EKeyReused {
		t.Fatal(err)
	}
	if _, _, _, err := b.Exec(p.ID, "train", "", raw); err.(*Err).Code != ENeedKey {
		t.Fatal(err)
	}
	b.sound()
}

func TestCitiesKeepTheirDistance(t *testing.T) {
	b := newBench(t)
	n := 1500
	if testing.Short() {
		n = 300
	}
	for i := 0; i < n; i++ {
		b.player(fmt.Sprintf("Player %d", i), rules.R.Domains[i%5])
	}
	lo, hi := 1<<30, 0
	for _, c := range b.sectorN {
		lo, hi = min(lo, c), max(hi, c)
	}
	if hi-lo > 1 {
		t.Errorf("sectors have %v cities", b.sectorN)
	}
	for _, p := range b.players {
		if b.cityNear(p.Pos, rules.O.MinCityDist-1, p.ID) {
			t.Fatalf("city at %v is too near another", p.Pos)
		}
	}
	b.sound()
}

func TestTeleport(t *testing.T) {
	b := newBench(t)
	p, o := b.player("Saba", "ember"), b.player("Other", "ember")
	b.refused(p, ESpot, "teleport", obj{"q": 0, "r": 0})
	b.refused(p, ESpot, "teleport", obj{"q": 99999, "r": 0})
	b.refused(p, ESpot, "teleport", obj{"q": o.Pos.Q + 1, "r": o.Pos.R})
	h, _ := b.freeSpot()
	old := p.Pos
	b.do(p, "teleport", obj{"q": h.Q, "r": h.R})
	if p.Pos != h || b.cityAt[h] != p.ID || b.cityAt[old] != 0 {
		t.Fatal("not moved")
	}
	b.refused(p, EWait, "teleport", obj{"q": old.Q, "r": old.R})
	b.sound()
	b.pass(6 * 24 * time.Hour)
	b.do(p, "teleport", obj{"q": old.Q, "r": old.R}) // still a Seed
	b.raise(p, 1, nil)
	b.pass(time.Hour)
	b.refused(p, ELocked, "teleport", obj{"q": h.Q, "r": h.R})
}

func TestDeleteAccountLeavesNothing(t *testing.T) {
	b := newBench(t)
	a, d := b.player("Attacker", "ember"), b.player("Goneperson", "tide")
	b.do(a, "alliance_new", obj{"name": "The Dawn", "tag": "DWN"})
	b.do(d, "alliance_join", obj{"alliance": a.Ally})
	b.do(d, "chat", obj{"to": "world", "text": "my secret words"})
	b.do(a, "report", obj{"player": d.ID, "msg": b.chats["world"][0].ID, "why": "rude"})
	b.do(a, "block", obj{"player": d.ID})
	b.do(d, "march", obj{"kind": "reinforce", "city": a.ID, "units": obj{"Militia": 2}})
	b.do(a, "march", obj{"kind": "scout", "city": d.ID})
	b.do(a, "march", obj{"kind": "reinforce", "city": d.ID, "units": obj{"Militia": 1}})
	b.pass(20 * time.Minute)
	all := store.State{}
	apply := func() {
		bt := b.Batch()
		bt.Seq = 1
		store.Apply(all, bt)
	}
	apply()
	if raw, ok := b.Export(d.ID); !ok || !contains(string(raw), "my secret words") || !contains(string(raw), "Goneperson") {
		t.Fatal("the export misses something")
	}
	if !b.DeleteAccount(d.ID) {
		t.Fatal("not deleted")
	}
	apply()
	b.sound()
	for kind, rows := range all {
		for k, v := range rows {
			if kind != "world" && (contains(string(v), "Goneperson") || contains(string(v), "my secret words") || contains(string(v), "device:Goneperson")) {
				t.Errorf("%s %v still holds: %s", kind, k, v)
			}
		}
	}
	for _, m := range a.mails {
		if raw, _ := json.Marshal(b.mailView(m)); contains(string(raw), "Goneperson") {
			t.Error("a mail still shows the name")
		}
	}
	b.pass(time.Hour)
	if len(b.marches) != 0 {
		t.Fatal("marches to nowhere")
	}
	b.sound()
	if _, err := b.Register("device:Goneperson", false); err != nil {
		t.Fatal("the same phone cannot start again")
	}
}
