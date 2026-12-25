package sim

import (
	"math"

	"godseed/server/rules"
	"godseed/server/worldmap"
)

// Places are what alliances hold: the twelve Passes, the shrines, and in Ascension the Gates and the Heart. Until
// somebody takes them the Hollow do. Whoever wins the battle holds the place for their alliance and stays there as its
// garrison; other members can send more. A held Pass or Gate lets the holder's members through and nobody else.

// placeName is the key of a site's kind in rules.json "places", "" for fields and lairs.
func (w *World) placeName(site int) string {
	if k := w.Map.Sites[site].Kind; k >= worldmap.Shrine && k <= worldmap.Heart {
		return worldmap.KindName[k]
	}
	return ""
}

func (w *World) place(site int) *rules.Place { return rules.R.Places[w.placeName(site)] }

// eachPlace goes through them all: they are the first sites of the list.
func (w *World) eachPlace(f func(site int, s *SiteState)) {
	for i := range w.Map.Sites {
		k := w.Map.Sites[i].Kind
		if k < worldmap.Shrine {
			return
		}
		if k <= worldmap.Heart {
			f(i, w.sites[i])
		}
	}
}

// opened: has the day come on which this kind of place can be taken?
func (w *World) opened(kind int) bool {
	d := w.day()
	switch kind {
	case worldmap.Pass1:
		return d >= rules.R.Season.OuterPass
	case worldmap.Pass2, worldmap.Shrine:
		return d >= rules.R.Season.InnerDay
	}
	return rules.R.PhaseOf(d) == "ascension"
}

// gaps are the Passes and Gates a player's marches may go through: those their alliance holds. For nil it is those
// whose day has come.
func (w *World) gaps(p *Player) (g worldmap.Gaps) {
	for i := 1; i <= 18; i++ {
		if !w.opened(w.Map.Sites[i].Kind) {
			continue
		}
		if s := w.sites[i]; p == nil || s != nil && s.Ally != 0 && s.Ally == p.Ally {
			g |= 1 << (i - 1)
		}
	}
	return
}

// way finds a path for a player to a tile. When that is a Pass or Gate itself, its own gap does not stop the march
// that comes to take it.
func (w *World) way(p *Player, from, to Hex, site int) []worldmap.Pt {
	g := w.gaps(p)
	if site >= 1 && site <= 18 {
		g |= 1 << (site - 1)
	}
	return w.Map.Path(from, to, g)
}

func (w *World) heldBy(site int) int64 {
	if s := w.sites[site]; s != nil {
		return s.Ally
	}
	return 0
}

// gatesOf counts the Gates of an alliance.
func (w *World) gatesOf(a int64) (n int) {
	w.eachPlace(func(i int, s *SiteState) {
		if s != nil && a != 0 && s.Ally == a && w.Map.Sites[i].Kind == worldmap.Gate {
			n++
		}
	})
	return
}

// mayTake: may this player's troops attack the place now?
func (w *World) mayTake(p *Player, site int) error {
	k := w.Map.Sites[site].Kind
	switch {
	case !w.opened(k):
		return no(ELocked, "its day has not come")
	case p.Ally == 0:
		return no(ENotAlly, "only an alliance can hold it")
	case w.heldBy(site) == p.Ally:
		return no(EAlly, "your alliance holds it")
	case k == worldmap.Heart && w.gatesOf(p.Ally) < rules.O.HeartGates:
		return no(ELocked, "the Heart needs %d Gates", rules.O.HeartGates)
	}
	return nil
}

// posted are the marches that guard a place, always in the same order.
func (w *World) posted(site int) []*March {
	out := make([]*March, 0, len(w.posts[site]))
	for _, m := range w.posts[site] {
		out = append(out, m)
	}
	sortMarches(out)
	return out
}

func (w *World) postRoom(site int) int64 {
	n := rules.O.GarrisonMax[w.placeName(site)]
	for _, m := range w.posts[site] {
		n -= m.Units.Total()
	}
	return max(0, n)
}

// post makes a march a garrison where it stands. When there is no room it goes home.
func (w *World) post(m *March, site int) {
	m.Champ = ""
	if m.God { // gods and champions win places, they do not guard them
		m.God = false
		w.players[m.Owner].GodOut = 0
	}
	if m.Units.Total() == 0 || w.postRoom(site) < m.Units.Total() {
		w.sendHome(m, 0)
		return
	}
	if r := w.marches[m.Rally]; r != nil {
		delete(r.crew, m.ID)
	}
	delete(w.rallies, m.ID)
	m.Kind, m.Phase, m.Rally, m.Foot, m.Player, m.Site = Reinforce, Camped, 0, 0, 0, site
	m.Start, m.End = w.now, w.now
	if w.posts[site] == nil {
		w.posts[site] = map[int64]*March{}
	}
	w.posts[site][m.ID] = m
	w.keepMarch(m)
}

// hand gives a place to an alliance (0 = back to the Hollow) and tells both sides.
func (w *World) hand(site int, to int64, by int64) {
	w.score() // Dominion up to now belongs to the old holder
	from := w.heldBy(site)
	st := SiteState{}
	if to != 0 {
		st.Ally, st.Since = to, w.now
	}
	w.setSite(site, st)
	news := map[string]any{"site": site, "alliance": to, "was": from, "by": by}
	if p := w.players[by]; p != nil {
		news["name"] = p.Name
	}
	if a := w.allies[to]; a != nil {
		news["tag"] = a.Tag
	}
	for _, id := range []int64{from, to} {
		if a := w.allies[id]; a != nil {
			for _, m := range w.memberIDs(a) {
				w.push(m, "place", news)
			}
			w.toAllyMe(a)
		}
	}
	w.held++
	if from != 0 && w.Map.Sites[site].Kind == worldmap.Gate { // the Heart is only held with enough Gates
		for i := range w.Map.Sites[:1] {
			if h := w.heldBy(i); h == from && w.gatesOf(h) < rules.O.HeartGates {
				w.free(i, 0)
			}
		}
	}
}

// free sends the garrison home and gives the place back to the Hollow.
func (w *World) free(site int, by int64) {
	for _, m := range w.posted(site) {
		o := w.players[m.Owner]
		w.settle(o, w.now)
		w.sendHome(m, 0)
		w.touch(o)
	}
	w.hand(site, 0, by)
}

// takeAt: a march or rally has reached a place it wants.
func (w *World) takeAt(p *Player, m *March) {
	if err := w.mayTake(p, m.Site); err != nil {
		w.turnBack(m, err.(*Err).Code)
		return
	}
	for _, a := range w.force(m)[1:] {
		if o := w.players[a.Owner]; o.Ally != p.Ally { // has left the alliance on the way
			w.push(o.ID, "march", map[string]any{"march": a.ID, "why": ENotAlly})
			w.sendHome(a, 0)
		}
	}
	w.Stats.Battles++
	w.Stats.Sieges++
	army := w.force(m)
	all := together(army)
	pl := w.place(m.Site)
	name := w.placeName(m.Site)
	from := w.heldBy(m.Site)
	mult := 1.0
	if p.B["greatforge"] > 0 {
		mult = rules.R.City.ForgeBreach
	}
	wall := 1 - pl.Walls*(1-w.breach(p, m, &all, mult))
	att := w.mustered(army, 1, from == 0)
	def := 0.0
	guards := w.posted(m.Site)
	foes := any(nil)
	if from == 0 {
		host := rules.O.HollowHost[name]
		def = pl.Strength * host * Lead{Attack: 1, Defence: 1}.factor(wall)
		foes = hollow(pl.Garrison, host)
	} else {
		for _, g := range guards {
			o := w.players[g.Owner]
			def += w.troops(o, &g.Units) * w.lead(o, false, "", false).factor(wall)
		}
		u := together(guards)
		foes = u
	}
	def *= w.curse(p, &m.To)
	res := Fight(att, def)
	w.learn(p, m.Champ, pl.Level, !res.Won)
	if from != 0 && len(guards) == 0 {
		res = Result{Attackers: att} // nobody is there
	}
	won := !res.Won
	part := w.bleed(army, res.AttLoses, fightField)
	held := w.bleed(guards, res.DefLoses, fightField)
	loot := make([]Stock, len(part))
	if won && from == 0 { // only the Hollow leave something: two alliances cannot trade a place for prizes
		loot = split(pl.Loot, part)
	}
	var fell, theirs Units
	for _, x := range part {
		fell.Add(&x.lost)
	}
	for _, x := range held {
		theirs.Add(&x.lost)
	}
	odds := map[string]any{"ours": int64(att * 10), "theirs": int64(def * 10)}
	for i, x := range part {
		loot[i][rules.Faith] = int64(float64(loot[i][rules.Faith]) * (1 + x.p.av("ashcaller", 0)))
		x.m.Loot.Add(&loot[i])
		d := map[string]any{"side": "attack", "won": won, "site": m.Site, "place": name, "from": from, "sent": x.sent, "wounded": x.hurt, "dead": x.dead,
			"foes": foes, "foe_lost": theirs, "loot": loot[i], "odds": odds}
		w.mail(x.p, "siege", w.rallyNote(d, m, part), d)
	}
	for _, x := range held {
		w.mail(x.p, "siege", []int64{p.ID}, map[string]any{"side": "defence", "won": !won, "site": m.Site, "place": name, "foe": p.ID, "from": p.Ally,
			"sent": x.sent, "wounded": x.hurt, "dead": x.dead, "foes": all, "foe_lost": fell, "odds": map[string]any{"ours": odds["theirs"], "theirs": odds["ours"]}})
	}
	if !won {
		w.godFell(p, m)
		for _, x := range held {
			if x.m.Units.Total() == 0 {
				w.sendHome(x.m, 0)
			} else {
				w.keepMarch(x.m)
			}
			w.touch(x.p)
		}
		w.allHome(army)
		return
	}
	for _, g := range guards {
		w.sendHome(g, 0)
		w.touch(w.players[g.Owner])
	}
	w.hand(m.Site, p.Ally, p.ID)
	for _, x := range part {
		w.note(x.p, "capture", 1, w.now)
		if x.m.Champ != "" {
			w.note(x.p, "champion_win", 1, w.now)
		}
	}
	for i := len(army) - 1; i >= 0; i-- { // the riders first, then the march they ride with
		w.post(army[i], m.Site)
		w.touch(w.players[army[i].Owner])
	}
}

// hollow is a garrison of the Hollow, `host` times as many; its boss stays one.
func hollow(g map[string]int64, host float64) map[string]int64 {
	out := map[string]int64{}
	for k, n := range g {
		if rules.R.Hollow[k].Boss {
			out[k] = n
		} else {
			out[k] = int64(math.Round(float64(n) * host))
		}
	}
	return out
}

// postAt: reinforcements have reached a place of their alliance.
func (w *World) postAt(p *Player, m *March) {
	if a := w.heldBy(m.Site); a == 0 || a != p.Ally {
		w.turnBack(m, ENotAlly)
		return
	}
	if w.postRoom(m.Site) < m.Units.Total() {
		w.turnBack(m, EFull)
		return
	}
	w.post(m, m.Site)
}

// shrineDay pays the Faith of the shrines: every member gets it for each hour since yesterday that the alliance held
// one and they were in it.
func (w *World) shrineDay() {
	pay := map[int64]int64{}
	since := w.now - day
	w.eachPlace(func(i int, s *SiteState) {
		if s == nil || s.Ally == 0 || w.Map.Sites[i].Kind != worldmap.Shrine {
			return
		}
		a := w.allies[s.Ally]
		for id, m := range a.Members {
			hours := (w.now - max(since, s.Since, m.World)) / hour
			pay[id] += max(0, hours) * rules.R.Places["shrine"].FaithHour
		}
	})
	for _, id := range w.playerIDs() {
		if n := pay[id]; n > 0 {
			p := w.players[id]
			w.settle(p, w.now)
			before := stage(p)
			got := w.give(p, Stock{rules.Faith: n})
			w.staged(p, before)
			w.push(id, "shrines", map[string]any{"faith": got[rules.Faith]})
			w.touch(p)
		}
	}
}

// placeViews are places as the map shows them.
func (w *World) placeView(site int) map[string]any {
	v := map[string]any{"i": site, "a": 0}
	if s := w.sites[site]; s != nil && s.Ally != 0 {
		v["a"], v["s"] = s.Ally, s.Since
		if a := w.allies[s.Ally]; a != nil {
			v["t"] = a.Tag
		}
	}
	return v
}

func cPlace(w *World, p *Player, in *struct {
	Site int `json:"site"`
}) (any, error) {
	if in.Site >= 0 && in.Site < len(w.Map.Sites) && isBeast(w.Map, in.Site) {
		return w.beastView(in.Site), nil
	}
	if in.Site < 0 || in.Site >= len(w.Map.Sites) || w.placeName(in.Site) == "" {
		return nil, no(ENotFound, "no such place")
	}
	v := w.placeView(in.Site)
	pl := w.place(in.Site)
	v["place"], v["level"], v["open"] = w.placeName(in.Site), pl.Level, w.opened(w.Map.Sites[in.Site].Kind)
	if a := w.allies[w.heldBy(in.Site)]; a != nil {
		v["name"] = a.Name
		if a.ID == p.Ally {
			l := []any{}
			for _, m := range w.posted(in.Site) {
				l = append(l, map[string]any{"march": m.ID, "by": m.Owner, "name": w.players[m.Owner].Name, "units": m.Units})
			}
			v["guards"], v["room"] = l, w.postRoom(in.Site)
		}
	} else {
		host := rules.O.HollowHost[w.placeName(in.Site)]
		v["foes"], v["strength"] = hollow(pl.Garrison, host), int64(pl.Strength*host*10)
	}
	return v, nil
}
