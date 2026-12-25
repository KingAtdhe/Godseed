package sim

import (
	"fmt"
	"log/slog"
	"math"
	"slices"
	"time"

	"godseed/server/rules"
	"godseed/server/worldmap"
)

// The season: 56 days with the same calendar every time (season.gd, GDD "Seasons and endgame"). The Hollow Tide in
// week 6 sends swarms against cities and held places; in Ascension the Gates and the Heart earn Dominion; on day 55
// the Age is decided and rewarded; after day 56 the next one begins on new land.

// Title is what a player won in an Age.
type Title struct {
	Season int    `json:"season"`
	Age    string `json:"age"`
	Title  string `json:"title"`
}

// God is a line of a player's Pantheon.
type God struct {
	Season   int    `json:"season"`
	Age      string `json:"age"`
	Domain   string `json:"domain"`
	Body     string `json:"body,omitempty"`
	Stage    int    `json:"stage"`
	Faith    int64  `json:"faith"`
	Rank     int    `json:"rank,omitempty"` // of the alliance, 0 = it earned no Dominion
	Dominion int64  `json:"dominion"`
	Title    string `json:"title,omitempty"`
}

// Record is how an Age ended.
type Record struct {
	Season    int        `json:"season"`
	Age       string     `json:"age"`
	Standings []Standing `json:"standings"`
	Gods      []Statue   `json:"gods"` // of the winners: they stand on the rim of the Ages to come
}

type Standing struct {
	ID       int64  `json:"id"`
	Name     string `json:"name"`
	Tag      string `json:"tag"`
	Dominion int64  `json:"dominion"`
	Gates    int    `json:"gates"`
	Heart    bool   `json:"heart"`
}

type Statue struct {
	Player int64  `json:"player"`
	Domain string `json:"domain"`
	Body   string `json:"body,omitempty"`
	Stage  int    `json:"stage"`
}

func (w *World) dayStart(d int) int64 { return w.m.Begin + int64(d-1)*day }

// ascension is the time in which Dominion is earned.
func (w *World) ascension() (from, to int64) {
	for _, p := range rules.R.Season.Phases {
		if p.ID == "ascension" {
			return w.dayStart(p.From), w.dayStart(p.To + 1)
		}
	}
	return 0, 0
}

// score brings every alliance's Dominion up to now. It is called before anything changes hands, so each moment counts
// for whoever held the place in it. Dominion is kept in points x ms.
func (w *World) score() {
	a, b := w.ascension()
	from, to := max(a, w.m.Scored), min(b, w.now)
	w.m.Scored = max(w.m.Scored, w.now)
	if to <= from {
		return
	}
	w.eachPlace(func(i int, s *SiteState) {
		pts := rules.O.Dominion[w.placeName(i)]
		if s == nil || pts == 0 {
			return
		}
		if al := w.allies[s.Ally]; al != nil {
			al.Dominion += pts * (to - from)
			w.keep("alliances", al.ID, "")
		}
	})
}

func (w *World) standings() []Standing {
	w.score()
	out := []Standing{}
	for _, a := range w.allies {
		if g := w.gatesOf(a.ID); a.Dominion > 0 || g > 0 {
			out = append(out, Standing{a.ID, a.Name, a.Tag, a.Dominion / 60000, g, w.heldBy(0) == a.ID})
		}
	}
	slices.SortFunc(out, func(x, y Standing) int {
		if d := w.allies[y.ID].Dominion - w.allies[x.ID].Dominion; d != 0 {
			return int(d / max(1, max(d, -d)))
		}
		return int(x.ID - y.ID)
	})
	return out
}

func (w *World) standingsView() any {
	l := w.standings()
	return map[string]any{"standings": l[:min(len(l), 10)], "ends": func() int64 { _, to := w.ascension(); return to }()}
}

// dawn is what a new day brings.
func (w *World) dawn() {
	d := w.day()
	w.score()
	w.tidy()
	w.payTithes()
	if d > rules.R.Season.Length {
		w.newSeason()
		return
	}
	w.countMedian()
	w.shrineDay()
	switch rules.R.PhaseOf(d) {
	case "tide":
		w.callSwarms()
	case "interregnum":
		w.crown()
	}
}

// chance is a number 0..1 that is the same however often this moment is played.
func (w *World) chance(what string, id int64) float64 {
	h := uint64(14695981039346656037)
	for _, c := range []byte(fmt.Sprint(w.m.Seed, w.m.Season, w.now, what, id)) {
		h = (h ^ uint64(c)) * 1099511628211
	}
	h ^= h >> 31
	h *= 0x9E3779B97F4A7C15
	return float64(h>>11) / (1 << 53)
}

// ------------------------------------------------------------------------------------------------ the Hollow Tide

// callSwarms sends one swarm to every city some time in the day that begins, and lets the Hollow try to win places back.
func (w *World) callSwarms() {
	for _, id := range w.playerIDs() {
		p := w.players[id]
		p.Swarm = w.now + 2*hour + int64(w.chance("swarm", id)*20*hour)
		w.at(p.Swarm, tSwarm, id)
		w.keep("players", id, "")
	}
	for t := w.now; t < w.now+day; t += int64(rules.R.Season.TideEvery * 1000) {
		w.at(t+hour, tTide, 0)
	}
}

// swarmStrength is what comes: a share of the whole army's strength that grows with the days, at least a lair's worth.
func (w *World) swarmStrength(p *Player) float64 {
	d := w.day()
	s := rules.R.Season
	from := 0
	for _, x := range s.Phases {
		if x.ID == "tide" {
			from = x.From
		}
	}
	k := s.Horde[0] + (s.Horde[1]-s.Horde[0])*min(1, max(0, float64(d-from)/6))
	u := p.Army
	for _, m := range w.byOwner[p.ID] {
		u.Add(&m.Units)
	}
	return max(rules.R.Lairs[s.HordeLv].Strength, Strength(&u)*k)
}

// defend is the strength of a city: its army with god, champion, research and walls, and its guests.
func (w *World) defend(t *Player, wall float64, hollow bool) (def float64, guards []*March) {
	def = w.troops(t, &t.Army) * w.homeLead(t, hollow).factor(wall)
	guards = w.guards(t)
	for _, g := range guards {
		o := w.players[g.Owner]
		def += w.troops(o, &g.Units) * w.lead(o, false, "", hollow).factor(wall)
	}
	return
}

func (w *World) homeLead(t *Player, hollow bool) Lead {
	champ := ""
	if w.champHome(t, t.Lead) {
		champ = t.Lead
	}
	return w.lead(t, t.GodOut == 0 && t.GodRest <= w.now, champ, hollow)
}

// wall is what the Walls (and the lead champion, when home) leave of the damage.
func (w *World) wall(t *Player) float64 {
	k := rules.R.City.WallGuard[t.B["walls"]]
	if w.champHome(t, t.Lead) {
		k -= t.cityTalent("home_def")
	}
	return max(0.5, k)
}

func (w *World) swarmAt(p *Player) {
	p.Swarm = 0
	if p.Shield > w.now {
		w.keep("players", p.ID, "")
		return
	}
	w.settle(p, w.now)
	w.Stats.Battles++
	att := w.swarmStrength(p)
	def, guards := w.defend(p, w.wall(p), true)
	att *= w.curse(p, nil)
	res := Fight(att, def)
	if w.champHome(p, p.Lead) {
		w.learn(p, p.Lead, rules.R.Season.HordeLv, res.Won)
	}
	home := p.Army
	lost := Fallen(&p.Army, res.DefLoses)
	p.Army.Sub(&lost)
	hurt, dead := w.fall(p, &lost, fightHome)
	for _, x := range w.bleed(guards, res.DefLoses, fightField) {
		w.mail(x.p, "relief", []int64{p.ID}, map[string]any{"won": res.Won, "host": p.ID, "foe": 0, "sent": x.sent, "wounded": x.hurt, "dead": x.dead})
		if x.m.Units.Total() == 0 {
			w.sendHome(x.m, 0)
		} else {
			w.keepMarch(x.m)
		}
		w.touch(x.p)
	}
	var loot Stock
	var faith int64
	before := stage(p)
	if res.Won {
		from := w.day() - (rules.R.Season.Length - 21 + 1) // day 36 of 56 = the first
		loot = w.give(p, rules.R.Season.HordePay[min(max(from, 0), len(rules.R.Season.HordePay)-1)])
	} else {
		loot = plunder(p, math.MaxInt64)
		p.Stock.Sub(&loot)
		p.Out.Add(&loot) // the Hollow eat it
		faith = w.sack(p)
		p.Shield, p.Sacked = w.now+int64(rules.O.SackShield*hour), true
	}
	w.staged(p, before)
	w.mail(p, "swarm", nil, map[string]any{"won": res.Won, "sent": home, "wounded": hurt, "dead": dead, "loot": loot, "faith": faith,
		"odds": map[string]any{"ours": int64(def * 10), "theirs": int64(att * 10)}})
	w.cityChanged(p)
	w.touch(p)
}

// tideAt: every eight hours of the Tide the Hollow march on some of the Passes and shrines that alliances hold.
func (w *World) tideAt() {
	if rules.R.PhaseOf(w.day()) != "tide" {
		return
	}
	w.eachPlace(func(i int, s *SiteState) {
		if s == nil || s.Ally == 0 || w.chance("tide", int64(i)) >= rules.O.TideShare {
			return
		}
		w.Stats.Battles++
		pl, name := w.place(i), w.placeName(i)
		lw := rules.R.Battle.LevelWorth
		att := pl.Strength * rules.O.HollowHost[name] * lw[min(pl.Level+rules.R.Season.TideUp, len(lw)-1)] / lw[pl.Level]
		def := 0.0
		guards := w.posted(i)
		for _, g := range guards {
			o := w.players[g.Owner]
			def += w.troops(o, &g.Units) * w.lead(o, false, "", true).factor(1-pl.Walls)
		}
		res := Fight(att, def)
		if len(guards) == 0 {
			res.Won = false
		}
		for _, x := range w.bleed(guards, res.DefLoses, fightField) {
			w.mail(x.p, "siege", nil, map[string]any{"side": "defence", "won": res.Won, "site": i, "place": name, "foe": 0, "from": 0, "sent": x.sent, "wounded": x.hurt,
				"dead": x.dead, "foes": hollow(pl.Garrison, rules.O.HollowHost[name]), "odds": map[string]any{"ours": int64(def * 10), "theirs": int64(att * 10)}})
			if x.m.Units.Total() == 0 {
				w.sendHome(x.m, 0)
			} else {
				w.keepMarch(x.m)
			}
			w.touch(x.p)
		}
		if !res.Won {
			w.free(i, 0)
		}
	})
}

// ------------------------------------------------------------------------------------------------ the end

// crown decides the Age: ranks by Dominion, rewards, titles, the Pantheon and the record.
func (w *World) crown() {
	if w.m.Crowned >= w.m.Season {
		return
	}
	w.m.Crowned = w.m.Season
	l := w.standings()
	rank := map[int64]int{}
	var ranked []Standing
	for _, s := range l {
		if w.allies[s.ID].Dominion > 0 {
			ranked = append(ranked, s)
			rank[s.ID] = len(ranked)
		}
	}
	age := rules.R.Season.AgeOrder[(w.m.Season-1)%len(rules.R.Season.AgeOrder)]
	rec := &Record{Season: w.m.Season, Age: age, Standings: ranked[:min(len(ranked), 10)], Gods: []Statue{}}
	for _, id := range w.playerIDs() {
		p := w.players[id]
		w.settle(p, w.now)
		n := rank[p.Ally]
		pay, title := rules.O.RestIchor, ""
		if n > 0 {
			r := rules.R.Season.Rewards[min(n, len(rules.R.Season.Rewards))-1]
			pay, title = r.Ichor, r.Title
			p.Titles = append(p.Titles, Title{w.m.Season, age, title})
		}
		var dom int64
		if a := w.allies[p.Ally]; a != nil {
			dom = a.Dominion / 60000
		}
		p.Pantheon = append(p.Pantheon, God{w.m.Season, age, p.Domain, p.body(), stage(p), p.Faith, n, dom, title})
		if n == 1 {
			rec.Gods = append(rec.Gods, Statue{id, p.Domain, p.body(), stage(p)})
		}
		w.give(p, Stock{rules.Ichor: pay})
		d := map[string]any{"season": w.m.Season, "age": age, "rank": n, "of": len(ranked), "dominion": dom, "title": title, "ichor": pay}
		if len(ranked) > 0 {
			d["winner"] = ranked[0]
		}
		w.mail(p, "age", nil, d)
		w.touch(p)
	}
	w.records[rec.Season] = rec
	w.keep("records", int64(rec.Season), "")
	w.toAll("age_over", w.recordView(rec))
	slog.Info("the Age is decided", "season", w.m.Season, "alliances", len(ranked))
}

func (w *World) recordView(r *Record) map[string]any {
	gods := []any{}
	for _, g := range r.Gods {
		if p := w.players[g.Player]; p != nil { // a deleted account leaves no statue
			gods = append(gods, map[string]any{"name": p.Name, "domain": g.Domain, "body": g.Body, "stage": g.Stage})
		}
	}
	return map[string]any{"season": r.Season, "age": r.Age, "standings": r.Standings, "gods": gods}
}

// newSeason begins the next Age: new land, new cities. What a player keeps is what the design says carries over:
// champions, looks, Ichor and speed-ups, Keeper level, titles and the Pantheon; names, alliances, mail and chat stay too.
func (w *World) newSeason() {
	t := time.Now()
	w.crown() // nobody may miss it, whatever the calendar did
	for _, m := range w.marches {
		w.drop("marches", m.ID, "")
	}
	w.marches, w.rallies, w.posts = map[int64]*March{}, map[int64]*March{}, map[int]map[int64]*March{}
	for id := range w.sites {
		w.keep("sites", int64(id), "") // gone from the map below: the batch deletes it
	}
	w.sites = map[int]*SiteState{}
	w.endPasses()
	w.m.Season++
	w.m.Begin += int64(rules.R.Season.Length) * day
	if w.m.Begin > w.now || w.now-w.m.Begin >= day { // the calendar was moved by hand
		w.m.Begin = w.now
	}
	w.m.Scored, w.m.Void, w.m.Median = w.now, Stock{}, 0
	w.m.Land = w.m.Seed ^ uint64(w.m.Season)*0x9E3779B97F4A7C15
	w.Map = worldmap.Generate(w.m.Land)
	w.land, w.landKept, w.m.Hash = w.Map.Bundle(), false, w.Map.Hash
	w.cityAt, w.sectorN, w.cursor, w.spots = map[Hex]int64{}, [6]int{}, [6]int{}, [6][]Hex{}
	w.findSpots()
	w.timers = nil
	w.at(w.nextDay(), tDay, 0)
	for i := range w.chunks {
		v := w.chunks[i].Ver
		w.chunks[i] = chunk{}
		w.chunk(i).Ver = v + 2 // every phone needs a fresh picture
		w.grid[i] = nil
	}
	for _, a := range w.allies {
		a.Dominion = 0
		w.keep("alliances", a.ID, "")
	}
	for _, id := range w.playerIDs() {
		w.refound(w.players[id])
	}
	w.overview, w.overAt = nil, 0
	w.held++
	w.keepMeta()
	w.toAll("new_season", map[string]any{"season": w.seasonView(), "land": w.m.Hash})
	slog.Info("a new Age", "season", w.m.Season, "players", len(w.players), "took_ms", time.Since(t).Milliseconds())
}

// refound gives a player a new city for the new Age.
func (w *World) refound(p *Player) {
	h, ok := w.freeSpot()
	if !ok { // more players than ground: cannot happen while the land has room for them all
		slog.Error("no ground for a city in the new Age", "player", p.ID)
		return
	}
	q := w.fresh(h)
	q.ID, q.Name, q.Domain, q.Bot, q.Seen, q.Ally, q.Block, q.Rev = p.ID, p.Name, p.Domain, p.Bot, p.Seen, p.Ally, p.Block, p.Rev
	q.Titles, q.Pantheon, q.Keeper = p.Titles, p.Pantheon, p.Keeper
	q.Champs, q.Lead, q.Own = p.Champs, p.Lead, p.Own
	q.IchorWeek, q.IchorMins = p.IchorWeek, p.IchorMins
	q.Age, q.Wear, q.Builder, q.Tithe, q.Owe = p.Age, p.Wear, p.Builder, p.Tithe, p.Owe
	for _, r := range []rules.Res{rules.Ichor, rules.Speed5, rules.Speed60, rules.Speed480} {
		q.Stock[r], q.In[r] = q.Stock[r]+p.Stock[r], q.In[r]+p.Stock[r]
	}
	q.idem, q.keys, q.mails, q.guard = p.idem, p.keys, p.mails, map[int64]*March{}
	*p = *q
	w.byOwner[p.ID] = map[int64]*March{}
	w.settleIn(p)
}

func cStandings(w *World, p *Player, _ *nothing) (any, error) { return w.standingsView(), nil }

func cRecords(w *World, p *Player, _ *nothing) (any, error) {
	out := []any{}
	for s := w.m.Season; s > 0 && len(out) < 20; s-- {
		if r := w.records[s]; r != nil {
			out = append(out, w.recordView(r))
		}
	}
	return map[string]any{"records": out}, nil
}

// keeperLevel is the player's own rank over all Ages (titles and banners only).
func keeperLevel(p *Player) int { return min(max(1+int(math.Sqrt(float64(p.Keeper)/150)), 1), 50) }

// Records are the Ages that have been decided.
func (w *World) Records() []Record {
	w.lock()
	defer w.unlock()
	var out []Record
	for s := 1; s <= w.m.Season; s++ {
		if r := w.records[s]; r != nil {
			out = append(out, *r)
		}
	}
	return out
}
