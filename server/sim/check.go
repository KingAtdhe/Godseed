package sim

import (
	"fmt"

	"godseed/server/names"
	"godseed/server/rules"
	"godseed/server/worldmap"
)

// Totals are the sums of a world: what the crash test compares.
type Totals struct {
	Accounts, Players, Marches, Alliances int
	Stock, In, Out, Plunder               Stock
	Troops, Dead                          int64
	Season, Day, Held                     int
	Purchases                             int
}

// Check looks for anything that cannot be: negative goods, troops that came from nowhere, goods that vanished between
// two cities, indexes that disagree. It returns every fault it finds (nil = the books are right).
func (w *World) Check() (Totals, []string) {
	w.lock()
	defer w.unlock()
	var t Totals
	var bad []string
	no := func(f string, a ...any) {
		if len(bad) < 50 {
			bad = append(bad, fmt.Sprintf(f, a...))
		}
	}
	t.Accounts, t.Players, t.Marches, t.Alliances = len(w.accounts), len(w.players), len(w.marches), len(w.allies)
	void := w.m.Void
	t.Season, t.Day = w.m.Season, w.day()
	w.eachPlace(func(_ int, s *SiteState) {
		if s != nil && s.Ally != 0 {
			t.Held++
		}
	})
	var transit Stock
	for _, m := range w.marches {
		transit.Add(&m.Spoil)
		o := w.players[m.Owner]
		if o == nil || w.byOwner[m.Owner][m.ID] != m {
			no("march %d has no owner", m.ID)
			continue
		}
		if m.God != (o.GodOut == m.ID) {
			no("march %d and player %d disagree about the god", m.ID, o.ID)
		}
		for i, n := range m.Units {
			if n < 0 {
				no("march %d has %d of troop %d", m.ID, n, i)
			}
		}
		for r := range m.Loot {
			if m.Loot[r] < 0 || m.Spoil[r] < 0 || m.Take[r] < 0 {
				no("march %d carries less than nothing", m.ID)
			}
		}
		if m.Phase == Camped && m.Player == 0 {
			if w.posts[m.Site][m.ID] != m || w.heldBy(m.Site) == 0 || w.heldBy(m.Site) != o.Ally {
				no("march %d guards place %d, which its alliance does not hold", m.ID, m.Site)
			}
		} else if m.Phase == Camped && (w.players[m.Player] == nil || w.players[m.Player].guard[m.ID] != m) {
			no("march %d camps nowhere", m.ID)
		}
		if m.Rally != 0 {
			if r := w.marches[m.Rally]; r == nil || r.crew[m.ID] != m || m.Phase == Riding && r.Phase != Outward {
				no("march %d (%s) is in a rally that does not know it", m.ID, m.Phase)
			}
		} else if m.Phase == Riding || m.Phase == Waiting {
			no("march %d is %s without a rally", m.ID, m.Phase)
		}
		for id := range m.crew {
			if x := w.marches[id]; x == nil || x.Rally != m.ID {
				no("rally %d has a march %d that is not in it", m.ID, id)
			}
		}
		if m.timed() && m.End < w.now {
			no("march %d was due %d ms ago", m.ID, w.now-m.End)
		}
	}
	var in, out Stock
	for _, p := range w.players {
		t.Stock.Add(&p.Stock)
		t.In.Add(&p.In)
		t.Out.Add(&p.Out)
		in.Add(&p.LootIn)
		out.Add(&p.LootOut)
		for r := range p.Stock {
			if p.Stock[r] < 0 {
				no("player %d has %d %s", p.ID, p.Stock[r], rules.ResName[r])
			}
			if p.Stock[r] != p.In[r]-p.Out[r] {
				no("player %d: %s %d, books say %d", p.ID, rules.ResName[r], p.Stock[r], p.In[r]-p.Out[r])
			}
		}
		have := p.Army
		have.Add(&p.Hurt)
		for _, m := range w.byOwner[p.ID] {
			have.Add(&m.Units)
		}
		t.Troops += have.Total()
		t.Dead += p.Dead.Total()
		have.Add(&p.Dead)
		for i := range have {
			if p.Army[i] < 0 || p.Hurt[i] < 0 || p.Dead[i] < 0 {
				no("player %d has a negative number of troop %d", p.ID, i)
			}
			if have[i] != p.Made[i] {
				no("player %d: %d of troop %d, %d were made", p.ID, have[i], i, p.Made[i])
			}
		}
		if x := p.Tithe; p.Owe < 0 || p.Owe > 0 && p.Stock[rules.Ichor] > 0 || x != nil && (x.Paid < 0 || x.Paid > x.Days) {
			no("player %d: owes %d, has %d Ichor, Tithe %+v", p.ID, p.Owe, p.Stock[rules.Ichor], x)
		}
		if p.GodOut != 0 && w.marches[p.GodOut] == nil {
			no("player %d: the god is on a march that is not there", p.ID)
		}
		if w.cityAt[p.Pos] != p.ID || w.names[names.Fold(p.Name)] != p.ID || w.accounts[p.ID] == nil {
			no("player %d is not in the indexes", p.ID)
		}
		if a := w.allies[p.Ally]; p.Ally != 0 && (a == nil || a.Members[p.ID] == nil) {
			no("player %d is in an alliance that does not know them", p.ID)
		}
		if !w.Map.Inside(p.Pos) || w.Map.Ring(p.Pos) != worldmap.ROuter {
			no("city %d stands outside the Outer Wilds", p.ID)
		}
		if len(w.byOwner[p.ID]) > 5 || len(p.idem) != len(p.keys) {
			no("player %d: %d marches, %d keys, %d answers", p.ID, len(w.byOwner[p.ID]), len(p.keys), len(p.idem))
		}
	}
	for id, u := range w.bought {
		t.Purchases++
		if u.ID != id || w.tokens[u.Hash] != u || u.Player != 0 && w.players[u.Player] == nil {
			no("purchase %d is not in the indexes", id)
		}
		if u.Todo != "" && u.Token == "" || u.Void != 0 && u.Token != "" {
			no("purchase %d: %s", id, u.Todo)
		}
	}
	if len(w.tokens) != len(w.bought) {
		no("%d purchases, %d tokens", len(w.bought), len(w.tokens))
	}
	t.Plunder = out
	for r := range in {
		if out[r]-in[r]-transit[r]-void[r] != 0 {
			no("plunder: %s %d taken, %d home, %d on the way, %d void", rules.ResName[r], out[r], in[r], transit[r], void[r])
		}
	}
	for id, a := range w.allies {
		lead := 0
		for m, x := range a.Members {
			if p := w.players[m]; p == nil || p.Ally != id {
				no("alliance %d has a member %d who is not", id, m)
			}
			if x.Rank == rankLead {
				lead++
			}
		}
		if lead != 1 || len(a.Members) > rules.O.AllianceMax {
			no("alliance %d has %d leaders and %d members", id, lead, len(a.Members))
		}
	}
	for id, l := range w.posts {
		var n int64
		for _, m := range l {
			n += m.Units.Total()
			if w.marches[m.ID] != m || m.Phase != Camped || m.Site != id {
				no("place %d has a guard %d that is not there", id, m.ID)
			}
		}
		if n > rules.O.GarrisonMax[w.placeName(id)] {
			no("place %d holds %d troops", id, n)
		}
	}
	for id, s := range w.sites {
		if s.Ally != 0 && (w.allies[s.Ally] == nil || w.placeName(id) == "") {
			no("site %d is held by %d", id, s.Ally)
		}
		if s.Left < 0 || s.Left > w.Map.Sites[id].Size() || s.Back > 0 && s.Back < w.now {
			no("site %d: %+v", id, *s)
		}
	}
	return t, bad
}
