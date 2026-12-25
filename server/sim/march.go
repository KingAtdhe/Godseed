package sim

import (
	"math"

	"godseed/server/rules"
	"godseed/server/worldmap"
)

func (w *World) addMarch(m *March) {
	w.marches[m.ID] = m
	w.byOwner[m.Owner][m.ID] = m
	if m.Phase == Camped {
		if h := w.players[m.Player]; h != nil {
			h.guard[m.ID] = m
		}
		return
	}
	w.at(m.End, tMarch, m.ID)
	if m.Kind == Attack && m.Phase == Outward {
		if h := w.players[m.Player]; h != nil {
			w.at(max(w.now, m.End-warning(h)), tWarn, m.ID)
		}
	}
}

func warning(p *Player) int64 { return int64(rules.R.City.Warning[p.B["watchtower"]] * 1000) }

func (w *World) dropMarch(m *March) {
	delete(w.marches, m.ID)
	if o := w.byOwner[m.Owner]; o != nil {
		delete(o, m.ID)
	}
	if h := w.players[m.Player]; h != nil {
		if h.guard[m.ID] != nil {
			delete(h.guard, m.ID)
		}
		w.meDue[h.ID] = true
	}
	w.drop("marches", m.ID, "")
}

func (w *World) keepMarch(m *March) {
	m.Ver++
	w.keep("marches", m.ID, "")
	w.meDue[m.Owner] = true
	if m.Player != 0 {
		w.meDue[m.Player] = true
	}
}

// pace is how many ms a march needs for one unit of path cost: the game's march speed, the slowest troop's class
// speed, the player's bonuses. The game's world has 6 m to a tile and marches walk 6 m a second.
func (w *World) pace(p *Player, kind string, u *Units) float64 {
	r := rules.R.World
	tiles := r.MarchSpeed / r.Tile * w.marchSpeed(p)
	if kind == Scout {
		tiles *= r.ScoutSpeed * (1 + r.ScoutTower*float64(p.B["watchtower"]))
	} else {
		slow := math.Inf(1)
		for i, n := range u {
			if n > 0 {
				slow = min(slow, rules.R.T[i].Speed)
			}
		}
		if math.IsInf(slow, 1) {
			slow = 1
		}
		tiles *= slow
	}
	return 1000 / tiles / worldmap.CostTile
}

// cost of the way walked so far.
func (m *March) walked(now int64) float64 {
	c := float64(worldmap.Cost(m.Path))
	if m.End <= m.Start || now >= m.End || m.Phase == Working || m.Phase == Camped {
		return c
	}
	return c * float64(max(0, now-m.Start)) / float64(m.End-m.Start)
}

// pos is the tile a march stands on.
func (m *March) pos(now int64) (q, r float64) { return worldmap.Pos(m.Path, m.walked(now)) }

// sendHome turns a march around where it is. wait delays the start (never negative).
func (w *World) sendHome(m *March, wait int64) {
	if m.Phase == Homward {
		return
	}
	if h := w.players[m.Player]; h != nil {
		delete(h.guard, m.ID)
		w.meDue[h.ID] = true
	}
	back := worldmap.Back(m.Path, m.walked(w.now))
	m.Path, m.Phase = back, Homward
	m.Start = w.now + wait
	m.End = m.Start + msRound(float64(worldmap.Cost(back))*m.Pace)
	w.keepMarch(m)
	w.at(m.End, tMarch, m.ID)
}

// send starts a march; everything about the target has been checked.
func (w *World) send(p *Player, kind string, u Units, god bool, target int64, site int, to Hex) (*March, error) {
	r := rules.R
	if len(w.byOwner[p.ID]) >= marchSlots(p) {
		return nil, no(ESlots, "all %d march slots are in use", marchSlots(p))
	}
	n := u.Total()
	if kind == Scout {
		if n != 0 || god {
			return nil, no(EBad, "scouts ride alone")
		}
	} else if n == 0 {
		return nil, no(ENoTroops, "a march needs troops")
	}
	if n > marchCap(p) {
		return nil, no(ETooMany, "a march holds %d troops", marchCap(p))
	}
	if !p.Army.Covers(&u) {
		return nil, no(ENoTroops, "these troops are not at home")
	}
	if god {
		if stage(p) < 2 {
			return nil, no(ELocked, "the god leads marches from Awakened on")
		}
		if kind != Hunt && kind != Attack {
			return nil, no(EBad, "the god leads hunts and attacks only")
		}
		if p.GodOut != 0 || p.GodRest > w.now {
			return nil, no(EState, "the god is not at home")
		}
	}
	path := w.Map.Path(p.Pos, to, w.gaps(p))
	if path == nil {
		return nil, no(ENoPath, "there is no open way there")
	}
	if kind == Scout && !w.take(p, r.World.ScoutCost) {
		return nil, no(EPoor, "scouting costs %d grain", r.World.ScoutCost[rules.Grain])
	}
	m := &March{ID: w.id(), Owner: p.ID, Kind: kind, Phase: Outward, Units: u, God: god, Player: target, Site: site,
		From: p.Pos, To: to, Path: path, Start: w.now, Pace: w.pace(p, kind, &u)}
	m.End = m.Start + msRound(float64(worldmap.Cost(path))*m.Pace)
	p.Army.Sub(&u)
	if god {
		p.GodOut = m.ID
	}
	w.addMarch(m)
	w.keepMarch(m)
	w.touch(p)
	w.Stats.Marches++
	return m, nil
}

// marchDue: a march has reached the end of its path, or of its work.
func (w *World) marchDue(m *March) {
	p := w.players[m.Owner]
	w.settle(p, w.now)
	switch m.Phase {
	case Homward:
		w.home(p, m)
	case Working: // the field is done
		m.Loot.Add(&m.Take)
		m.Take = Stock{}
		w.sendHome(m, 0)
	case Outward:
		switch m.Kind {
		case Gather:
			w.gatherAt(p, m)
		case Hunt:
			w.huntAt(p, m)
		case Scout:
			w.scoutAt(p, m)
		case Attack:
			w.attackAt(p, m)
		case Reinforce:
			w.campAt(p, m)
		}
	}
	w.touch(p)
}

// home: the troops are back, what they carry goes into the stores.
func (w *World) home(p *Player, m *March) {
	p.Army.Add(&m.Units)
	got := w.give(p, m.Loot)
	p.Stock.Add(&m.Spoil)
	p.In.Add(&m.Spoil)
	p.LootIn.Add(&m.Spoil)
	got.Add(&m.Spoil)
	if m.God {
		p.GodOut = 0
	}
	w.dropMarch(m)
	w.push(p.ID, "home", map[string]any{"march": m.ID, "got": got})
}

// ------------------------------------------------------------------------------------------------ fields

func (w *World) siteState(id int) SiteState {
	if s := w.sites[id]; s != nil {
		return *s
	}
	return SiteState{Left: w.Map.Sites[id].Size()}
}

func (w *World) setSite(id int, s SiteState) {
	if s.Back == 0 && s.Left == w.Map.Sites[id].Size() {
		delete(w.sites, id)
	} else {
		w.sites[id] = &s
		if s.Back > 0 {
			w.at(s.Back, tSite, int64(id))
		}
	}
	w.siteChanged(id)
}

func (w *World) gatherAt(p *Player, m *March) {
	r := rules.R.World
	site := w.Map.Sites[m.Site]
	st := w.siteState(m.Site)
	n := min(int64(float64(carry(&m.Units))*w.gatherBonus(p)), st.Left)
	if st.Back > 0 || n <= 0 {
		w.push(p.ID, "march", map[string]any{"march": m.ID, "why": "empty"})
		w.sendHome(m, 0)
		return
	}
	st.Left -= n
	if st.Left == 0 {
		st.Back = w.now + int64(r.NodeRespawn*1000)
	}
	w.setSite(m.Site, st)
	m.Take = Stock{}
	m.Take[site.Res] = n
	m.Phase = Working
	m.Start = w.now
	m.End = w.now + msRound((r.GatherBase+float64(n)/r.GatherRate)*1000)
	w.keepMarch(m)
	w.at(m.End, tMarch, m.ID)
}

// stopGather: called home early, the troops bring what they have loaded so far; the rest stays in the field.
func (w *World) stopGather(m *March) {
	share := float64(w.now-m.Start) / float64(max(1, m.End-m.Start))
	res := w.Map.Sites[m.Site].Res
	all := m.Take[res]
	got := min(all, int64(float64(all)*share))
	m.Loot[res] += got
	m.Take = Stock{}
	st := w.siteState(m.Site)
	if left := all - got; left > 0 {
		st.Left = min(w.Map.Sites[m.Site].Size(), st.Left+left)
		st.Back = 0
		w.setSite(m.Site, st)
	}
}

// ------------------------------------------------------------------------------------------------ lairs

func (w *World) lairLevel(id int) int {
	l := w.Map.Sites[id].Level
	if rules.R.PhaseOf(w.day()) == "tide" {
		l += 2
	}
	return min(l, len(rules.R.Lairs)-1)
}

func (w *World) huntAt(p *Player, m *March) {
	st := w.siteState(m.Site)
	if st.Back > 0 {
		w.push(p.ID, "march", map[string]any{"march": m.ID, "why": "empty"})
		w.sendHome(m, 0)
		return
	}
	w.Stats.Battles++
	lv := w.lairLevel(m.Site)
	lair := rules.R.Lairs[lv]
	ours := Strength(&m.Units) * Lead{God: m.God, Stage: stage(p), Attack: w.attack(p), Defence: w.defence(p)}.factor(1)
	res := Fight(ours, lair.Strength)
	sent := m.Units
	lost := Fallen(&m.Units, res.AttLoses)
	m.Units.Sub(&lost)
	hurt, _ := fall(p, &lost, fightHunt)
	won := !res.Won
	if won {
		m.Loot.Add(&lair.Loot)
		k := w.age().Respawn
		if rules.R.PhaseOf(w.day()) == "tide" {
			k *= 0.4 // Season.TIDE_RESPAWN
		}
		w.setSite(m.Site, SiteState{Back: w.now + msRound(rules.R.World.LairRespawn*k*1000)})
	} else {
		w.godFell(p, m)
	}
	w.mail(p, "hunt", nil, map[string]any{"won": won, "site": m.Site, "level": lv, "foes": lair.Garrison, "sent": sent, "wounded": hurt,
		"loot": m.Loot, "ours": int64(ours * 10), "theirs": int64(lair.Strength * 10)})
	w.sendHome(m, 0)
}

// godFell: beaten in the field, the god walks no further and rests.
func (w *World) godFell(p *Player, m *March) {
	if m.God {
		m.God = false
		p.GodOut = 0
		p.GodRest = w.now + int64(rules.R.World.HeroRest*1000)
	}
}

// ------------------------------------------------------------------------------------------------ other cities

// target checks that a march may fight a city now: used when it leaves and again when it arrives.
func (w *World) mayAttack(p, t *Player) error {
	switch {
	case t.ID == p.ID:
		return no(ESelf, "that is your own city")
	case p.Ally != 0 && p.Ally == t.Ally:
		return no(EAlly, "that is an ally")
	case t.Shield > w.now:
		return no(EShield, "the city is under a newcomer shield")
	case stage(p)-stage(t) >= rules.O.StageGap:
		return no(EStageGap, "the city is %d stages below yours", stage(p)-stage(t))
	}
	return nil
}

func (w *World) attackAt(p *Player, m *March) {
	t := w.players[m.Player]
	if t == nil || t.Pos != m.To {
		w.push(p.ID, "march", map[string]any{"march": m.ID, "why": "gone"})
		w.sendHome(m, 0)
		return
	}
	w.settle(t, w.now)
	if err := w.mayAttack(p, t); err != nil {
		w.push(p.ID, "march", map[string]any{"march": m.ID, "why": err.(*Err).Code})
		w.sendHome(m, 0)
		return
	}
	w.Stats.Battles++
	mult := 1.0
	if p.B["greatforge"] > 0 {
		mult = rules.R.City.ForgeBreach
	}
	wall := rules.R.City.WallGuard[t.B["walls"]]
	wall = 1 - (1-wall)*(1-Breach(&m.Units, mult)) // siege opens the walls, as in the game's fought battles
	att := Strength(&m.Units) * Lead{God: m.God, Stage: stage(p), Attack: w.attack(p), Defence: w.defence(p)}.factor(1)
	godHome := t.GodOut == 0 && t.GodRest <= w.now
	def := Strength(&t.Army) * Lead{God: godHome, Stage: stage(t), Attack: w.attack(t), Defence: w.defence(t)}.factor(wall)
	for _, g := range w.guards(t) {
		o := w.players[g.Owner]
		def += Strength(&g.Units) * Lead{Attack: w.attack(o), Defence: w.defence(o)}.factor(wall)
	}
	res := Fight(att, def)

	attSent, defHome := m.Units, t.Army
	attLost := Fallen(&m.Units, res.AttLoses)
	m.Units.Sub(&attLost)
	attHurt, attDead := fall(p, &attLost, fightField)
	defLost := Fallen(&t.Army, res.DefLoses)
	t.Army.Sub(&defLost)
	defHurt, defDead := fall(t, &defLost, fightHome)

	var helpers []map[string]any
	for _, g := range w.guards(t) {
		o := w.players[g.Owner]
		w.settle(o, w.now)
		sent := g.Units
		lost := Fallen(&g.Units, res.DefLoses)
		g.Units.Sub(&lost)
		hurt, dead := fall(o, &lost, fightField)
		w.mail(o, "relief", []int64{t.ID, p.ID}, map[string]any{"won": res.Won, "host": t.ID, "foe": p.ID, "sent": sent, "wounded": hurt, "dead": dead})
		helpers = append(helpers, map[string]any{"id": o.ID, "sent": sent, "lost": lost})
		if g.Units.Total() == 0 {
			w.sendHome(g, 0)
		} else {
			w.keepMarch(g)
		}
		w.touch(o)
	}
	var faith int64
	if !res.Won {
		m.Spoil = plunder(t, carry(&m.Units))
		t.Stock.Sub(&m.Spoil)
		t.Out.Add(&m.Spoil)
		t.LootOut.Add(&m.Spoil)
		before := stage(t)
		faith = w.sack(t)
		w.staged(t, before)
	} else {
		w.godFell(p, m)
	}
	odds := map[string]any{"ours": int64(att * 10), "theirs": int64(def * 10)}
	w.mail(p, "attack", []int64{t.ID}, map[string]any{"won": !res.Won, "foe": t.ID, "at": t.Pos, "sent": attSent, "wounded": attHurt, "dead": attDead,
		"foe_sent": defHome, "foe_lost": defLost, "helpers": helpers, "loot": m.Spoil, "odds": odds})
	w.mail(t, "defence", []int64{p.ID}, map[string]any{"won": res.Won, "foe": p.ID, "at": p.Pos, "sent": defHome, "wounded": defHurt, "dead": defDead,
		"foe_sent": attSent, "foe_lost": attLost, "helpers": helpers, "loot": m.Spoil, "faith": faith,
		"odds": map[string]any{"ours": int64(def * 10), "theirs": int64(att * 10)}})
	w.sendHome(m, 0)
	w.cityChanged(t)
	w.touch(t)
}

// guards of a city, always in the same order.
func (w *World) guards(p *Player) []*March {
	out := make([]*March, 0, len(p.guard))
	for _, g := range p.guard {
		out = append(out, g)
	}
	sortMarches(out)
	return out
}

func (w *World) scoutAt(p *Player, m *March) {
	defer w.sendHome(m, 0)
	if m.Player == 0 {
		st := w.siteState(m.Site)
		s := w.Map.Sites[m.Site]
		d := map[string]any{"site": m.Site, "kind": s.Kind, "level": s.Level}
		if s.Kind == worldmap.SLair {
			lv := w.lairLevel(m.Site)
			d["level"], d["foes"], d["strength"], d["back"] = lv, rules.R.Lairs[lv].Garrison, int64(rules.R.Lairs[lv].Strength*10), st.Back
		} else {
			d["left"], d["back"] = st.Left, st.Back
		}
		w.mail(p, "scout", nil, d)
		return
	}
	t := w.players[m.Player]
	if t == nil || t.Pos != m.To {
		w.push(p.ID, "march", map[string]any{"march": m.ID, "why": "gone"})
		return
	}
	w.settle(t, w.now)
	// a Watchtower at least as high as theirs sees everything; a lower one gives rounded guesses
	exact := p.B["watchtower"] >= t.B["watchtower"]
	see := func(n int64) int64 {
		if exact || n == 0 {
			return n
		}
		step := max(1, int64(float64(n)*rules.O.ScoutBlur))
		return max(1, (n+step/2)/step*step)
	}
	army := t.Army
	for i := range army {
		army[i] = see(army[i])
	}
	var help int64
	for _, g := range t.guard {
		help += g.Units.Total()
	}
	stock := t.Stock
	for i := range stock {
		stock[i] = see(stock[i])
	}
	stock[rules.Faith], stock[rules.Ichor], stock[rules.Sigils], stock[rules.Relics] = 0, 0, 0, 0
	d := map[string]any{"city": t.ID, "at": t.Pos, "exact": exact, "stage": stage(t), "stock": stock, "hidden": protected(t),
		"walls": t.B["walls"], "army": army, "guests": see(help), "strength": see(int64(Strength(&t.Army) * 10))}
	if t.B["ossuary"] > 0 { // Umbra hides its numbers from scouts
		delete(d, "army")
		delete(d, "strength")
		d["veiled"] = true
	}
	w.mail(p, "scout", []int64{t.ID}, d)
	w.mail(t, "scouted", []int64{p.ID}, map[string]any{"by": p.ID, "at": p.Pos})
	w.touch(t)
}

func embassy(p *Player) int64 {
	return rules.O.EmbassyBase + rules.O.EmbassyLv*int64(p.B["embassy"])
}

func (w *World) guestRoom(t *Player) int64 {
	n := embassy(t)
	for _, g := range t.guard {
		n -= g.Units.Total()
	}
	return n
}

func (w *World) campAt(p *Player, m *March) {
	t := w.players[m.Player]
	why := ""
	switch {
	case t == nil || t.Pos != m.To:
		why = "gone"
	case p.Ally == 0 || p.Ally != t.Ally:
		why = ENotAlly
	case w.guestRoom(t) < m.Units.Total():
		why = EFull
	}
	if why != "" {
		w.push(p.ID, "march", map[string]any{"march": m.ID, "why": why})
		w.sendHome(m, 0)
		return
	}
	m.Phase = Camped
	t.guard[m.ID] = m
	w.keepMarch(m)
	w.push(t.ID, "relief", map[string]any{"march": m.ID, "by": p.ID})
}
