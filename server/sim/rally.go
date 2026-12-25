package sim

import (
	"math"
	"slices"

	"godseed/server/rules"
	"godseed/server/worldmap"
)

// A rally is one march made of several. Its owner calls it on a target and keeps their part at home until it leaves;
// allies send theirs to that city (Kind Join). When the time is up everybody who is there leaves as one march: the
// owner's march carries the path, the others ride along. Troops stay in the march of the player they belong to the
// whole time, so nobody's troops are ever in two places. After the battle everybody walks home on their own.

// force is everybody who fights in a march: the march itself and, in a rally, those riding along.
func (w *World) force(m *March) []*March {
	out := []*March{m}
	if m.Kind == Rally {
		var l []*March
		for _, c := range m.crew {
			if c.Phase == Riding {
				l = append(l, c)
			}
		}
		sortMarches(l)
		out = append(out, l...)
	}
	return out
}

func together(l []*March) (u Units) {
	for _, m := range l {
		u.Add(&m.Units)
	}
	return
}

// mustered is the strength of an army: everybody's troops with their own research, under the first one's god and champion.
func (w *World) mustered(army []*March, wall float64, hollow bool) (s float64) {
	head := w.players[army[0].Owner]
	top := w.lead(head, army[0].God, army[0].Champ, hollow)
	for _, m := range army {
		o := w.players[m.Owner]
		l := top
		if o != head { // own research and powers, the caller's god and champion
			l.Attack, l.Defence, l.Health = top.Attack/w.attack(head)*w.attack(o), top.Defence/w.defence(head)*w.defence(o), w.hearty(o)
		}
		s += w.troops(o, &m.Units) * l.factor(wall)
	}
	return
}

// share is one player's part in a battle.
type share struct {
	m                      *March
	p                      *Player
	sent, lost, hurt, dead Units
}

// bleed takes everybody's losses out of an army. Every owner is settled first and has to be touched afterwards.
func (w *World) bleed(army []*March, part float64, kind int) []share {
	out := make([]share, len(army))
	for i, m := range army {
		p := w.players[m.Owner]
		w.settle(p, w.now)
		x := share{m: m, p: p, sent: m.Units, lost: Fallen(&m.Units, part)}
		m.Units.Sub(&x.lost)
		all := x.lost
		if k := w.walkers(p); k > 0 { // some get up again and go on with the march
			for i, n := range all {
				up := min(n, int64(math.Round(float64(n)*k)))
				m.Units[i] += up
				x.lost[i] -= up
			}
		}
		x.hurt, x.dead = w.fallOf(p, &x.lost, &all, kind)
		out[i] = x
	}
	return out
}

// split divides goods by the troops each one sent. What does not divide goes to the first ones: nothing is lost.
func split(s Stock, part []share) []Stock {
	out := make([]Stock, len(part))
	var all int64
	for _, x := range part {
		all += x.sent.Total()
	}
	if all == 0 {
		return out
	}
	for r, n := range s {
		left := n
		for i, x := range part {
			out[i][r] = int64(float64(n) * float64(x.sent.Total()) / float64(all))
			left -= out[i][r]
		}
		for i := 0; left > 0; i = (i + 1) % len(part) {
			out[i][r]++
			left--
		}
	}
	return out
}

// rallyNote adds to a report whose rally it was; it returns the players the report names.
func (w *World) rallyNote(d map[string]any, m *March, part []share) []int64 {
	if m.Kind != Rally {
		return nil
	}
	var who []int64
	var n int64
	for _, x := range part {
		who = append(who, x.p.ID)
		n += x.sent.Total()
	}
	d["rally"] = map[string]any{"by": m.Owner, "with": who, "troops": n}
	return who
}

// allHome sends an army home; the ones riding along first, because they stand where the rally stands.
func (w *World) allHome(army []*March) {
	for i := len(army) - 1; i >= 0; i-- {
		w.sendHome(army[i], 0)
		w.touch(w.players[army[i].Owner])
	}
}

// turnBack sends a march and everybody in it home without a fight.
func (w *World) turnBack(m *March, why string) {
	var l []*March
	for _, c := range m.crew {
		l = append(l, c)
	}
	sortMarches(l)
	for _, x := range append([]*March{m}, l...) {
		w.push(x.Owner, "march", map[string]any{"march": x.ID, "why": why})
	}
	ally := w.allies[w.players[m.Owner].Ally]
	for _, x := range l {
		o := w.players[x.Owner]
		w.settle(o, w.now)
		w.sendHome(x, 0)
		w.touch(o)
	}
	w.sendHome(m, 0)
	if m.Kind == Rally && ally != nil {
		w.toAllyMe(ally)
	}
}

func rallyRoom(p *Player) int64 {
	if p.B["rallyhall"] == 0 {
		return 0
	}
	return rules.O.RallyBase + rules.O.RallyLevel*int64(p.B["rallyhall"])
}

// rallySize counts the troops in a rally and on their way to it.
func rallySize(m *March) int64 {
	n := m.Units.Total()
	for _, c := range m.crew {
		n += c.Units.Total()
	}
	return n
}

func cRally(w *World, p *Player, in *struct {
	Site  *int   `json:"site"`
	City  int64  `json:"city"`
	Units Units  `json:"units"`
	God   bool   `json:"god"`
	Champ string `json:"champion"`
	Mins  int    `json:"minutes"`
}) (any, error) {
	if !slices.Contains(rules.O.RallyMins, in.Mins) {
		return nil, no(EBad, "a rally gathers for 15, 30 or 60 minutes")
	}
	if p.B["rallyhall"] == 0 {
		return nil, no(ELocked, "build the Rally Hall")
	}
	a := w.allies[p.Ally]
	if a == nil {
		return nil, no(ENotAlly, "you are in no alliance")
	}
	for _, m := range w.rallies {
		if m.Owner == p.ID && m.Phase == Calling {
			return nil, no(EBusy, "your last rally is still gathering")
		}
	}
	to, site, err := w.aim(p, Rally, in.Site, in.City, 0)
	if err != nil {
		return nil, err
	}
	m, err := w.send(p, Rally, in.Units, in.God, in.Champ, in.City, site, to)
	if err != nil {
		return nil, err
	}
	m.Eta = w.now + int64(in.Mins)*60000 + (m.End - m.Start)
	m.Path, m.Phase, m.End = []worldmap.Pt{{H: p.Pos}}, Calling, w.now+int64(in.Mins)*60000
	w.rallies[m.ID] = m
	w.at(m.End, tMarch, m.ID)
	if t := w.players[m.Player]; t != nil {
		w.at(max(w.now, m.Eta-warning(t)), tWarn, m.ID)
	}
	w.keepMarch(m)
	for id := range a.Members {
		if id != p.ID {
			w.push(id, "rally", map[string]any{"rally": m.ID, "by": p.ID, "name": p.Name, "leaves": m.End})
		}
	}
	w.toAllyMe(a)
	return map[string]any{"rally": m.ID, "leaves": m.End, "room": rallyRoom(p) - in.Units.Total()}, nil
}

type inRally struct {
	Rally int64 `json:"rally"`
	Units Units `json:"units"`
}

func cRallyJoin(w *World, p *Player, in *inRally) (any, error) {
	r := w.rallies[in.Rally]
	if r == nil || r.Phase != Calling {
		return nil, no(ENotFound, "no such rally")
	}
	h := w.players[r.Owner]
	if h.ID == p.ID {
		return nil, no(ESelf, "it is your own rally")
	}
	if p.Ally == 0 || p.Ally != h.Ally {
		return nil, no(ENotAlly, "only allies can join")
	}
	for _, c := range r.crew {
		if c.Owner == p.ID {
			return nil, no(EState, "you are in it already")
		}
	}
	for _, n := range in.Units {
		if n < 0 || n > 1_000_000 {
			return nil, no(EBad, "a number of troops out of range")
		}
	}
	if r.Player != 0 {
		t := w.players[r.Player]
		if t == nil {
			return nil, no(ENotFound, "its target is gone")
		}
		w.settle(t, w.now)
		if err := w.mayAttack(p, t); err != nil {
			return nil, err
		}
	}
	if left := rallyRoom(h) - rallySize(r); in.Units.Total() > left {
		return nil, no(EFull, "there is room for %d", max(0, left))
	}
	// is it there in time?
	if path := w.Map.Path(p.Pos, h.Pos, w.gaps(p)); path == nil {
		return nil, no(ENoPath, "there is no open way there")
	} else if w.now+msRound(float64(worldmap.Cost(path))*w.pace(p, Join, &in.Units)) > r.End {
		return nil, no(ELate, "your troops would arrive after it has left")
	}
	m, err := w.send(p, Join, in.Units, false, "", r.Owner, 0, h.Pos)
	if err != nil {
		return nil, err
	}
	m.Rally = r.ID
	r.crew[m.ID] = m
	w.toAllyMe(w.allies[p.Ally])
	return map[string]any{"march": m.ID, "end": m.End}, nil
}

func cRallyCancel(w *World, p *Player, in *inRally) (any, error) {
	r := w.rallies[in.Rally]
	if r == nil || r.Owner != p.ID {
		return nil, no(ENotFound, "no such rally")
	}
	if r.Phase != Calling {
		return nil, no(EState, "it has left: recall it")
	}
	w.turnBack(r, "cancelled")
	return nil, nil
}

// joinAt: a march has reached the city its rally gathers in.
func (w *World) joinAt(p *Player, m *March) {
	r := w.rallies[m.Rally]
	h := w.players[m.Player]
	if r == nil || r.Phase != Calling || h == nil || h.Pos != m.To {
		w.push(p.ID, "march", map[string]any{"march": m.ID, "why": ELate})
		w.sendHome(m, 0)
		return
	}
	m.Phase = Waiting
	w.keepMarch(m)
	if a := w.allies[p.Ally]; a != nil {
		w.toAllyMe(a)
	}
}

// rallyLeaves: the time is up. Whoever is there goes; who comes later goes home.
func (w *World) rallyLeaves(p *Player, m *March) {
	if err := w.stillThere(p, m); err != nil {
		w.turnBack(m, err.(*Err).Code)
		return
	}
	w.Stats.Rallies++
	path := w.way(p, p.Pos, m.To, m.Site)
	if path == nil {
		w.turnBack(m, ENoPath)
		return
	}
	all := m.Units
	var crew []*March
	for _, c := range m.crew {
		if c.Phase == Waiting {
			crew = append(crew, c)
			all.Add(&c.Units)
		}
	}
	sortMarches(crew)
	m.Path, m.Phase, m.Eta = path, Outward, 0
	m.Pace = w.pace(p, Rally, &all)
	m.Start, m.End = w.now, w.now+w.hurry(p, msRound(float64(worldmap.Cost(path))*m.Pace))
	w.keepMarch(m)
	w.at(m.End, tMarch, m.ID)
	for _, c := range crew {
		c.Foot = worldmap.Cost(c.Path)
		c.Path = append(slices.Clone(c.Path), nil...)
		for _, pt := range path[1:] { // the way home leads back through the rally's city
			c.Path = append(c.Path, worldmap.Pt{H: pt.H, C: c.Foot + pt.C})
		}
		c.Phase, c.Start, c.End = Riding, m.Start, m.End
		w.keepMarch(c)
	}
	for _, x := range append([]*March{m}, crew...) {
		if m.Player != 0 || w.heldBy(m.Site) != 0 {
			w.dropShield(w.players[x.Owner])
		}
	}
	if a := w.allies[p.Ally]; a != nil {
		w.toAllyMe(a)
	}
	w.meDue[m.Player] = true
}

// dropShield: attacking anybody ends one's own protection.
func (w *World) dropShield(p *Player) {
	if p.Shield > w.now {
		p.Shield = 0
		w.cityChanged(p)
		w.keep("players", p.ID, "")
		w.meDue[p.ID] = true
	}
}

// stillThere: may this march's target be attacked now?
func (w *World) stillThere(p *Player, m *March) error {
	if m.Player != 0 {
		t := w.players[m.Player]
		if t == nil || t.Pos != m.To {
			return no("gone", "the city is gone")
		}
		w.settle(t, w.now)
		return w.mayAttack(p, t)
	}
	if w.placeName(m.Site) != "" {
		return w.mayTake(p, m.Site)
	}
	if w.siteState(m.Site).Back > 0 {
		return no(EEmpty, "nothing is there")
	}
	return nil
}

// rallyViews are the rallies of a player's alliance.
func (w *World) rallyViews(p *Player) []any {
	out := []any{}
	if p.Ally == 0 {
		return out
	}
	var l []*March
	for _, m := range w.rallies {
		if w.players[m.Owner].Ally == p.Ally {
			l = append(l, m)
		}
	}
	sortMarches(l)
	for _, m := range l {
		h := w.players[m.Owner]
		var crew []*March
		for _, c := range m.crew {
			crew = append(crew, c)
		}
		sortMarches(crew)
		parts := []any{map[string]any{"march": m.ID, "by": h.ID, "name": h.Name, "n": m.Units.Total(), "ph": Waiting}}
		for _, c := range crew {
			x := map[string]any{"march": c.ID, "by": c.Owner, "name": w.players[c.Owner].Name, "n": c.Units.Total(), "ph": c.Phase}
			if c.Phase == Outward {
				x["end"] = c.End
			}
			parts = append(parts, x)
		}
		v := map[string]any{"id": m.ID, "by": h.ID, "name": h.Name, "ph": m.Phase, "leaves": m.End, "room": max(0, rallyRoom(h)-rallySize(m)), "parts": parts,
			"to": map[string]any{"q": m.To.Q, "r": m.To.R, "site": m.Site, "city": m.Player}}
		if t := w.players[m.Player]; t != nil {
			v["target"] = t.Name
		}
		if m.Phase == Outward {
			v["end"] = m.End
			delete(v, "leaves")
		}
		out = append(out, v)
	}
	return out
}
