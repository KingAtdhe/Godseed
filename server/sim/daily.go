package sim

import (
	"fmt"
	"math"
	"slices"
	"time"

	"godseed/server/rules"
	"godseed/server/worldmap"
)

// Daily Rites, the Season Pass's steps, speed-ups and Ichor, and the Behemoths: what makes a day.

// Rites are a player's quests of one day.
type Rites struct {
	Day  int      `json:"day"` // days since the world began, not of the season
	List []RiteOf `json:"list"`
	All  bool     `json:"all,omitempty"` // the Rite of the Day was taken
}

type RiteOf struct {
	ID   string `json:"id"`
	N    int64  `json:"n"`
	Goal int64  `json:"goal"`
	Got  bool   `json:"got,omitempty"`
}

func (w *World) dayOf(t int64) int { return w.m.Season*1000 + int((t-w.m.Begin)/day) + 1 }

// ritesAt are a player's Rites on the day of a moment: those they have, or new ones (which are not stored here).
// Hunting is always one of them, the rest is drawn by the day, the same for everybody who can do them.
func (w *World) ritesAt(p *Player, t int64) Rites {
	d := w.dayOf(t)
	if p.Rites != nil && p.Rites.Day == d {
		return *p.Rites
	}
	pool, st := rules.R.Rites, stage(p)
	var ids []string
	for _, id := range pool.Order {
		if r := pool.Pool[id]; r.Stage <= st && (r.Needs == "" || p.B[r.Needs] > 0) && id != "hunt" {
			ids = append(ids, id)
		}
	}
	x := uint64(d) * 0x9E3779B97F4A7C15
	for i := len(ids) - 1; i > 0; i-- {
		x ^= x >> 31
		x *= 0xBF58476D1CE4E5B9
		j := int(x >> 33 % uint64(i+1))
		ids[i], ids[j] = ids[j], ids[i]
	}
	out := Rites{Day: d}
	for _, id := range append([]string{"hunt"}, ids...)[:min(pool.PerDay, len(ids)+1)] {
		r := pool.Pool[id]
		out.List = append(out.List, RiteOf{ID: id, Goal: int64(r.Goal + r.Grow*float64(st))})
	}
	return out
}

// note counts something a player did at a moment towards the day's Rites.
func (w *World) note(p *Player, event string, n int64, t int64) {
	if n <= 0 {
		return
	}
	r := w.ritesAt(p, t)
	for i := range r.List {
		x := &r.List[i]
		if rules.R.Rites.Pool[x.ID].Event == event && x.N < x.Goal {
			x.N = min(x.Goal, x.N+n)
		}
	}
	p.Rites = &r
}

func cRiteClaim(w *World, p *Player, in *inID) (any, error) {
	r := w.ritesAt(p, w.now)
	for i := range r.List {
		x := &r.List[i]
		if x.ID != in.ID {
			continue
		}
		if x.Got {
			return nil, no(EState, "taken already")
		}
		if x.N < x.Goal {
			return nil, no(ELocked, "%d of %d", x.N, x.Goal)
		}
		x.Got = true
		p.Rites = &r
		p.Pass += rules.R.Shop.Pass.Rite
		before := stage(p)
		got := w.give(p, rules.R.Rites.Reward[before][p.B["sanctum"]])
		w.staged(p, before)
		return map[string]any{"got": got}, nil
	}
	return nil, no(ENotFound, "not one of today's Rites")
}

func cRiteAll(w *World, p *Player, _ *nothing) (any, error) {
	r := w.ritesAt(p, w.now)
	if r.All {
		return nil, no(EState, "taken already")
	}
	for _, x := range r.List {
		if !x.Got {
			return nil, no(ELocked, "all of today's Rites first")
		}
	}
	r.All = true
	p.Rites = &r
	p.Pass += rules.R.Shop.Pass.Rites
	before := stage(p)
	got := w.give(p, rules.R.Rites.Bonus[before][p.B["sanctum"]])
	w.staged(p, before)
	return map[string]any{"got": got}, nil
}

func (w *World) ritesView(p *Player) map[string]any {
	r := w.ritesAt(p, w.now)
	return map[string]any{"list": r.List, "all": r.All, "ends": w.nextDay()}
}

// ------------------------------------------------------------------------------------------------ the Season Pass

func (w *World) passStep(p *Player) int {
	return min(p.Pass/rules.R.Shop.Pass.Step, len(rules.R.Shop.Pass.Steps)-1)
}

func cPassClaim(w *World, p *Player, in *struct {
	Step int  `json:"step"`
	Paid bool `json:"paid"`
}) (any, error) {
	if in.Step < 1 || in.Step >= len(rules.R.Shop.Pass.Steps) {
		return nil, no(EBad, "no such step")
	}
	if in.Step > w.passStep(p) {
		return nil, no(ELocked, "not climbed yet")
	}
	if in.Paid && p.PassFor != w.m.Season {
		return nil, no(ELocked, "this side needs the Season Pass")
	}
	key := fmt.Sprintf("f%d", in.Step)
	g := rules.R.Shop.Pass.Steps[in.Step].Free
	if in.Paid {
		key, g = fmt.Sprintf("p%d", in.Step), rules.R.Shop.Pass.Steps[in.Step].Paid
	}
	if has(p.PassGot, key) {
		return nil, no(EState, "taken already")
	}
	p.PassGot = append(p.PassGot, key)
	got := map[string]any{"got": w.give(p, g.Goods)}
	if g.Own != "" {
		p.own(g.Own)
		got["own"] = g.Own
	}
	if g.Title != "" {
		p.Titles = append(p.Titles, Title{w.m.Season, w.ageID(), g.Title})
		got["title"] = g.Title
	}
	return got, nil
}

func (p *Player) own(what string) {
	if !has(p.Own, what) {
		p.Own = append(p.Own, what)
	}
}

func (w *World) ageID() string {
	o := rules.R.Season.AgeOrder
	return o[(w.m.Season-1)%len(o)]
}

// ------------------------------------------------------------------------------------------------ speed-ups and Ichor

// timer finds a running timer by its name: "build:<id>", "research" or "train" (the whole queue). left is the time to go.
func (w *World) timer(p *Player, target string) (left int64, cut func(ms int64), err error) {
	switch {
	case target == "research" && p.Study != nil:
		j := p.Study
		return j.End - w.now, func(ms int64) { j.End = max(w.now, j.End-ms) }, nil
	case target == "train" && len(p.Train) > 0:
		if p.Starve != 0 {
			return 0, nil, no(EState, "training stands still without Grain")
		}
		at := p.TrainAt
		for i, b := range p.Train {
			u := w.unitTime(p, b)
			if i > 0 {
				at += u
			}
			at += (b.N - 1) * u
		}
		return at - w.now, func(ms int64) {
			for ms > 0 && len(p.Train) > 0 {
				if first := p.TrainAt - w.now; first > ms {
					p.TrainAt -= ms
					return
				} else {
					ms -= max(0, first)
				}
				w.trained(p, w.now)
			}
		}, nil
	}
	for _, j := range p.Build {
		if target == "build:"+j.ID {
			return j.End - w.now, func(ms int64) { j.End = max(w.now, j.End-ms) }, nil
		}
	}
	return 0, nil, no(ENotFound, "no such timer")
}

func cSpeedup(w *World, p *Player, in *struct {
	Target string `json:"target"`
	Item   string `json:"item"`
	N      int64  `json:"n"`
}) (any, error) {
	secs := rules.R.Shop.Speedups[in.Item]
	res, ok := rules.ResByName(in.Item)
	if secs == 0 || !ok {
		return nil, no(EBad, "no such speed-up")
	}
	if in.N == 0 {
		in.N = 1
	}
	if in.N < 1 || in.N > 1000 {
		return nil, no(EBad, "1 to 1000 at a time")
	}
	left, cut, err := w.timer(p, in.Target)
	if err != nil {
		return nil, err
	}
	ms := int64(secs * 1000)
	if n := (left + ms - 1) / ms; in.N > n { // more would be wasted
		in.N = max(1, n)
	}
	var cost Stock
	cost[res] = in.N
	if !w.take(p, cost) {
		return nil, no(EPoor, "not enough of them")
	}
	cut(ms * in.N)
	w.settle(p, w.now)
	return map[string]any{"used": in.N}, nil
}

func (w *World) ichorWeek() int { return w.dayOf(w.now) / 7 }

// ichorLeft is how many minutes can still be finished with Ichor this week.
func (w *World) ichorLeft(p *Player) int64 {
	if p.IchorWeek != w.ichorWeek() {
		return rules.R.Shop.WeekMins
	}
	return max(0, rules.R.Shop.WeekMins-p.IchorMins)
}

// cFinish ends a timer now for Ichor: 1 a minute, at most 48 hours a week.
func cFinish(w *World, p *Player, in *struct {
	Target string `json:"target"`
}) (any, error) {
	left, cut, err := w.timer(p, in.Target)
	if err != nil {
		return nil, err
	}
	cost := max(1, (left+59999)/60000)
	if cost > w.ichorLeft(p) {
		return nil, no(EWeek, "only %d minutes can still be finished this week", w.ichorLeft(p))
	}
	if !w.take(p, Stock{rules.Ichor: cost}) {
		return nil, no(EPoor, "needs %d Ichor", cost)
	}
	if p.IchorWeek != w.ichorWeek() {
		p.IchorWeek, p.IchorMins = w.ichorWeek(), 0
	}
	p.IchorMins += cost
	cut(left + 1000)
	w.settle(p, w.now)
	return map[string]any{"cost": cost}, nil
}

// ------------------------------------------------------------------------------------------------ late joiners

// median is the middle god stage of the world's players: late joiners earn double Faith until they are there.
func (w *World) countMedian() {
	var l []int
	for _, p := range w.players {
		l = append(l, stage(p))
	}
	if len(l) == 0 {
		return
	}
	slices.Sort(l)
	w.m.Median = l[len(l)/2]
}

func (w *World) lateFaith(p *Player) float64 {
	if p.Late && stage(p) < w.m.Median {
		return rules.O.LateFaith
	}
	return 1
}

// ------------------------------------------------------------------------------------------------ Behemoths

// beast is what waits in a Behemoth's lair today: stronger as the world's gods grow.
func (w *World) beast(site int) (name string, foes map[string]int64, strength float64, loot Stock) {
	r := rules.R.Behemoth
	x := r.ByStage[w.m.Median]
	name = r.Names[(w.dayOf(w.now)+site)%len(r.Names)]
	foes = hollow(x.Host, rules.O.BehemothHost)
	foes[name] = 1
	loot = x.Loot
	if d := time.UnixMilli(w.now).UTC().Weekday(); d == time.Saturday || d == time.Sunday { // the weekend's Behemoth Raid
		for i := range loot {
			loot[i] = int64(float64(loot[i]) * r.Weekend)
		}
	}
	return name, foes, x.Strength * rules.O.BehemothHost, loot
}

// beastAt: a rally has reached a Behemoth. Everybody in it who has had none today gets a prize: it is as many prizes
// as there are such players (up to a limit), divided by the troops they sent.
func (w *World) beastAt(p *Player, m *March) {
	st := w.siteState(m.Site)
	if st.Back > 0 {
		w.turnBack(m, EEmpty)
		return
	}
	w.Stats.Battles++
	name, foes, strength, prize := w.beast(m.Site)
	army := w.force(m)
	ours := w.mustered(army, 1, true)
	theirs := strength * w.curse(p, &m.To)
	res := Fight(ours, theirs)
	won := !res.Won
	part := w.bleed(army, res.AttLoses, fightHunt)
	loot := make([]Stock, len(part))
	if won {
		w.setSite(m.Site, SiteState{Back: w.nextDay()})
		var fresh []share
		var at []int
		for i, x := range part {
			if x.p.Beast != w.dayOf(w.now) {
				fresh, at = append(fresh, x), append(at, i)
				x.p.Beast = w.dayOf(w.now)
			}
		}
		if len(fresh) > 0 {
			for i, s := range split(prize.Times(int64(min(len(fresh), rules.O.BehemothMax))), fresh) {
				s[rules.Faith] = int64(float64(s[rules.Faith]) * (1 + fresh[i].p.av("ashcaller", 0)))
				loot[at[i]] = s
			}
		}
	} else {
		w.godFell(p, m)
	}
	for i, x := range part {
		x.m.Loot.Add(&loot[i])
		w.learn(x.p, x.m.Champ, rules.R.Behemoth.Level, won)
		if won && x.m.Champ != "" {
			w.note(x.p, "champion_win", 1, w.now)
		}
		d := map[string]any{"won": won, "site": m.Site, "level": rules.R.Behemoth.Level, "behemoth": name, "foes": foes, "sent": x.sent, "wounded": x.hurt,
			"loot": loot[i], "ours": int64(ours * 10), "theirs": int64(theirs * 10)}
		w.mail(x.p, "hunt", w.rallyNote(d, m, part), d)
	}
	w.allHome(army)
}

func (w *World) beastView(site int) map[string]any {
	name, foes, strength, loot := w.beast(site)
	st := w.siteState(site)
	return map[string]any{"i": site, "place": "behemoth", "level": rules.R.Behemoth.Level, "behemoth": name, "foes": foes, "strength": int64(math.Round(strength * 10)),
		"loot": loot, "back": st.Back, "open": st.Back == 0}
}

func isBeast(m *worldmap.Map, site int) bool { return m.Sites[site].Kind == worldmap.Behemoth }
