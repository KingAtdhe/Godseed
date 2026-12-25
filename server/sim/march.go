package sim

import (
	"math"

	"godseed/server/rules"
	"godseed/server/worldmap"
)

func (w *World) addMarch(m *March) {
	w.marches[m.ID] = m
	w.byOwner[m.Owner][m.ID] = m
	if m.Kind == Rally {
		m.crew = map[int64]*March{}
		if m.Phase == Calling || m.Phase == Outward {
			w.rallies[m.ID] = m
		}
	}
	if m.Phase == Camped {
		if h := w.players[m.Player]; h != nil {
			h.guard[m.ID] = m
		} else if m.Player == 0 {
			if w.posts[m.Site] == nil {
				w.posts[m.Site] = map[int64]*March{}
			}
			w.posts[m.Site][m.ID] = m
		}
	}
	if m.timed() {
		w.at(m.End, tMarch, m.ID)
	}
	if at, ok := m.strikes(); ok {
		if h := w.players[m.Player]; h != nil {
			w.at(max(w.now, at-warning(h)), tWarn, m.ID)
		}
	}
}

// timed: something happens to the march at its End.
func (m *March) timed() bool { return m.Phase != Camped && m.Phase != Waiting && m.Phase != Riding }

// strikes is when a march will attack somebody; ok is false when it will not.
func (m *March) strikes() (at int64, ok bool) {
	switch {
	case m.Phase == Calling:
		return m.Eta, true
	case m.Phase == Outward && (m.Kind == Attack || m.Kind == Rally):
		return m.End, true
	}
	return 0, false
}

func warning(p *Player) int64 {
	return int64((rules.R.City.Warning[p.B["watchtower"]] + p.cityTalent("warning")) * 1000)
}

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
	delete(w.rallies, m.ID)
	delete(w.posts[m.Site], m.ID)
	if r := w.marches[m.Rally]; r != nil {
		delete(r.crew, m.ID)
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

// pace is how many ms a march needs for one unit of path cost: the online world's march speed, the slowest troop's
// class speed, the player's bonuses.
func (w *World) pace(p *Player, kind string, u *Units) float64 {
	r := rules.R.World
	tiles := rules.O.MarchSpeed * w.marchSpeed(p)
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
	if m.End <= m.Start || now >= m.End || m.Phase == Working || m.Phase == Camped || m.Phase == Waiting {
		return c
	}
	return c * float64(max(0, now-m.Start)) / float64(m.End-m.Start)
}

// walked of any march, also of one that rides in a rally: its way to the rally's city and what the rally has done.
func (w *World) walked(m *March) float64 {
	if r := w.marches[m.Rally]; m.Phase == Riding && r != nil {
		return float64(m.Foot) + r.walked(w.now)
	}
	return m.walked(w.now)
}

// pos is where a march stands.
func (w *World) pos(m *March) (q, r float64) { return worldmap.Pos(m.Path, w.walked(m)) }

// sendHome turns a march around where it is. wait delays the start (never negative).
func (w *World) sendHome(m *March, wait int64) {
	if m.Phase == Homward {
		return
	}
	if h := w.players[m.Player]; h != nil {
		delete(h.guard, m.ID)
		w.meDue[h.ID] = true
	}
	back := worldmap.Back(m.Path, w.walked(m))
	if r := w.marches[m.Rally]; r != nil {
		delete(r.crew, m.ID)
	}
	delete(w.posts[m.Site], m.ID)
	m.Rally, m.Foot, m.Eta = 0, 0, 0
	delete(w.rallies, m.ID)
	m.Path, m.Phase = back, Homward
	m.Start = w.now + wait
	m.End = m.Start + w.hurry(w.players[m.Owner], msRound(float64(worldmap.Cost(back))*m.Pace))
	w.keepMarch(m)
	w.at(m.End, tMarch, m.ID)
}

// send starts a march; everything about the target has been checked.
func (w *World) send(p *Player, kind string, u Units, god bool, champ string, target int64, site int, to Hex) (*March, error) {
	r := rules.R
	for _, n := range u {
		if n < 0 || n > 1_000_000 {
			return nil, no(EBad, "a number of troops out of range")
		}
	}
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
		if kind != Hunt && kind != Attack && kind != Rally {
			return nil, no(EBad, "the god leads hunts and attacks only")
		}
		if p.GodOut != 0 || p.GodRest > w.now {
			return nil, no(EState, "the god is not at home")
		}
	}
	if champ != "" {
		if _, err := p.champ(champ); err != nil {
			return nil, err
		}
		if kind != Hunt && kind != Attack && kind != Rally && kind != Gather {
			return nil, no(EBad, "a champion leads hunts, attacks, rallies and gatherers")
		}
		if !w.champHome(p, champ) {
			return nil, no(EState, "this champion is not at home")
		}
	}
	path := w.way(p, p.Pos, to, site)
	veiled := false
	if path == nil && p.Veil > 0 { // Veilstep: through what the Hollow still hold
		g := w.gaps(nil)
		for i := 1; i <= 18; i++ {
			if h := w.heldBy(i); h != 0 && h != p.Ally {
				g &^= 1 << (i - 1)
			}
		}
		path, veiled = w.Map.Path(p.Pos, to, g), true
	}
	if path == nil {
		return nil, no(ENoPath, "there is no open way there")
	}
	if kind == Scout && !w.take(p, r.World.ScoutCost) {
		return nil, no(EPoor, "scouting costs %d grain", r.World.ScoutCost[rules.Grain])
	}
	if veiled {
		p.Veil--
	}
	m := &March{ID: w.id(), Owner: p.ID, Kind: kind, Phase: Outward, Units: u, God: god, Champ: champ, Player: target, Site: site,
		From: p.Pos, To: to, Path: path, Start: w.now, Pace: w.pace(p, kind, &u)}
	if god {
		m.Pace /= 1 + p.av("leviathan", 0)
	}
	m.End = m.Start + w.hurry(p, msRound(float64(worldmap.Cost(path))*m.Pace))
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
			if m.Player != 0 {
				w.attackAt(p, m)
			} else {
				w.takeAt(p, m)
			}
		case Reinforce:
			if m.Player != 0 {
				w.campAt(p, m)
			} else {
				w.postAt(p, m)
			}
		case Join:
			w.joinAt(p, m)
		case Rally:
			switch {
			case m.Player != 0:
				w.attackAt(p, m)
			case w.placeName(m.Site) != "":
				w.takeAt(p, m)
			case isBeast(w.Map, m.Site):
				w.beastAt(p, m)
			default:
				w.huntAt(p, m)
			}
		}
	case Calling:
		w.rallyLeaves(p, m)
	}
	w.touch(p)
}

// home: the troops are back, what they carry goes into the stores.
func (w *World) home(p *Player, m *March) {
	p.Army.Add(&m.Units)
	got := w.give(p, m.Loot)
	if m.Kind == Gather {
		w.note(p, "gather", m.Loot.Sum(), w.now)
	}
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
	if s.Back == 0 && s.Left == w.Map.Sites[id].Size() && s.Ally == 0 {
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
	k := w.gatherBonus(p) * (1 + p.cityTalent("carry"))
	if p.onAt("overgrowth", site.Pos, w.now) {
		k *= 1 + p.pv("overgrowth", 0)
	}
	n := min(int64(float64(carry(&m.Units))*k), st.Left)
	if st.Back > 0 || n <= 0 {
		w.turnBack(m, EEmpty)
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
		w.turnBack(m, EEmpty)
		return
	}
	w.Stats.Battles++
	lv := w.lairLevel(m.Site)
	lair := rules.R.Lairs[lv]
	army := w.force(m)
	ours := w.mustered(army, 1, true)
	foes := lair.Strength * w.curse(p, &m.To)
	res := Fight(ours, foes)
	won := !res.Won
	part := w.bleed(army, res.AttLoses, fightHunt)
	if won {
		k := w.age().Respawn
		if rules.R.PhaseOf(w.day()) == "tide" {
			k *= rules.R.Season.TideBack
		}
		w.setSite(m.Site, SiteState{Back: w.now + msRound(rules.R.World.LairRespawn*k*1000)})
	} else {
		w.godFell(p, m)
	}
	loot := split(lair.Loot, part)
	for i, x := range part {
		if won {
			loot[i][rules.Faith] = int64(float64(loot[i][rules.Faith]) * (1 + x.p.av("ashcaller", 0)))
			x.m.Loot.Add(&loot[i])
		}
		w.learn(x.p, x.m.Champ, lv, won)
		if won {
			w.note(x.p, "hunt", 1, w.now)
			if x.m.Champ != "" {
				w.note(x.p, "champion_win", 1, w.now)
			}
		}
		d := map[string]any{"won": won, "site": m.Site, "level": lv, "foes": lair.Garrison, "sent": x.sent, "wounded": x.hurt,
			"loot": x.m.Loot, "ours": int64(ours * 10), "theirs": int64(foes * 10)}
		w.mail(x.p, "hunt", w.rallyNote(d, m, part), d)
	}
	w.allHome(army)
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
		return no(EShield, "the city is under a shield")
	case stage(p)-stage(t) >= rules.O.StageGap:
		return no(EStageGap, "the city is %d stages below yours", stage(p)-stage(t))
	}
	return nil
}

func (w *World) attackAt(p *Player, m *March) {
	t := w.players[m.Player]
	if t == nil || t.Pos != m.To {
		w.turnBack(m, "gone")
		return
	}
	w.settle(t, w.now)
	army := w.force(m)
	for _, a := range army {
		if err := w.mayAttack(w.players[a.Owner], t); err != nil {
			if a == m {
				w.turnBack(m, err.(*Err).Code)
				return
			}
			w.push(a.Owner, "march", map[string]any{"march": a.ID, "why": err.(*Err).Code}) // this one alone may not
			w.sendHome(a, 0)
		}
	}
	army = w.force(m)
	w.Stats.Battles++
	mult := 1.0
	if p.B["greatforge"] > 0 {
		mult = rules.R.City.ForgeBreach
	}
	all := together(army)
	wall := w.wall(t)
	wall = 1 - (1-wall)*(1-w.breach(p, m, &all, mult)) // siege opens the walls, as in the game's fought battles
	att := w.mustered(army, 1, false) * w.curse(t, nil)
	def, guards := w.defend(t, wall, false)
	def *= w.curse(p, &t.Pos)
	res := Fight(att, def)

	part := w.bleed(army, res.AttLoses, fightField)
	defHome := t.Army
	defLost := Fallen(&t.Army, res.DefLoses)
	t.Army.Sub(&defLost)
	defHurt, defDead := w.fall(t, &defLost, fightHome)
	if w.champHome(t, t.Lead) {
		w.learn(t, t.Lead, p.B["sanctum"], res.Won)
	}
	w.learn(p, m.Champ, t.B["sanctum"], !res.Won)
	if !res.Won && m.Champ != "" {
		w.note(p, "champion_win", 1, w.now)
	}

	var helpers []map[string]any
	for _, x := range w.bleed(guards, res.DefLoses, fightField) {
		w.mail(x.p, "relief", []int64{t.ID, p.ID}, map[string]any{"won": res.Won, "host": t.ID, "foe": p.ID, "sent": x.sent, "wounded": x.hurt, "dead": x.dead})
		helpers = append(helpers, map[string]any{"id": x.p.ID, "sent": x.sent, "lost": x.lost})
		if x.m.Units.Total() == 0 {
			w.sendHome(x.m, 0)
		} else {
			w.keepMarch(x.m)
		}
		w.touch(x.p)
	}
	var faith int64
	var taken Stock
	if !res.Won {
		left := together(army)
		share := split(plunder(t, carry(&left)), part)
		for i, x := range part {
			k := w.again(x.p, t.ID)
			for r := range share[i] {
				x.m.Spoil[r] = int64(float64(share[i][r]) * k)
			}
			taken.Add(&x.m.Spoil)
			if x.m.Spoil.Sum() > 0 {
				x.p.Raids = append(x.p.Raids, Raid{t.ID, w.now})
			}
		}
		t.Stock.Sub(&taken)
		t.Out.Add(&taken)
		t.LootOut.Add(&taken)
		before := stage(t)
		faith = w.sack(t)
		w.staged(t, before)
		t.Shield, t.Sacked = w.now+int64(rules.O.SackShield*hour), true // time to get up again
	} else {
		w.godFell(p, m)
	}
	odds := map[string]any{"ours": int64(att * 10), "theirs": int64(def * 10)}
	var fell Units
	for _, x := range part {
		fell.Add(&x.lost)
		d := map[string]any{"won": !res.Won, "foe": t.ID, "at": t.Pos, "sent": x.sent, "wounded": x.hurt, "dead": x.dead,
			"foe_sent": defHome, "foe_lost": defLost, "helpers": helpers, "loot": x.m.Spoil, "odds": odds}
		w.mail(x.p, "attack", append(w.rallyNote(d, m, part), t.ID), d)
	}
	d := map[string]any{"won": res.Won, "foe": p.ID, "at": p.Pos, "sent": defHome, "wounded": defHurt, "dead": defDead,
		"foe_sent": all, "foe_lost": fell, "helpers": helpers, "loot": taken, "faith": faith,
		"odds": map[string]any{"ours": int64(def * 10), "theirs": int64(att * 10)}}
	w.mail(t, "defence", append(w.rallyNote(d, m, part), p.ID), d)
	w.allHome(army)
	w.cityChanged(t)
	w.touch(t)
}

// breach is how much of the walls an army opens: its siege, and half of them where the Kilnwalker leads.
func (w *World) breach(p *Player, m *March, all *Units, mult float64) float64 {
	b := Breach(all, mult)
	if m.God {
		b = min(1, b+p.av("kilnwalker", 0))
	}
	return b
}

// again is what a city still yields to somebody who plundered it before: all, half, a quarter, nothing within a day.
func (w *World) again(p *Player, city int64) float64 {
	n := 0
	keep := p.Raids[:0]
	for _, r := range p.Raids {
		if w.now-r.At < int64(rules.O.PlunderHours)*hour {
			keep = append(keep, r)
			if r.City == city {
				n++
			}
		}
	}
	p.Raids = keep
	if n >= len(rules.O.PlunderAgain) {
		return 0
	}
	return rules.O.PlunderAgain[n]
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
		if name := w.placeName(m.Site); name != "" {
			d["place"], d["from"] = name, st.Ally
			if st.Ally == 0 {
				host := rules.O.HollowHost[name]
				d["foes"], d["strength"] = hollow(w.place(m.Site).Garrison, host), int64(w.place(m.Site).Strength*host*10)
			} else {
				u := together(w.posted(m.Site))
				d["foes"], d["strength"] = u, int64(Strength(&u)*10)
			}
		} else if s.Kind == worldmap.Behemoth {
			for k, v := range w.beastView(m.Site) {
				d[k] = v
			}
		} else if s.Kind == worldmap.SLair {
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
