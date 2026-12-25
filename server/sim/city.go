package sim

import (
	"math"
	"slices"

	"godseed/server/names"
	"godseed/server/rules"
	"godseed/server/store"
	"godseed/server/worldmap"
)

const hour = 3600 * 1000

// ------------------------------------------------------------------------------------------------ what a city is worth

// stage of the god: from all Faith ever earned, but each stage needs the Sanctum at the last one's top level.
func stage(p *Player) int {
	s := 0
	for i, f := range rules.R.StageFaith {
		if p.Faith >= f {
			s = i
		}
	}
	for s > 0 && p.B["sanctum"] < 5*s {
		s--
	}
	return s
}

func tech(p *Player, id string) float64 {
	r := rules.R.Research[id]
	if r.Domain != "" && r.Domain != p.Domain {
		return 0
	}
	return float64(p.Tech[id]) * r.Per
}

// speeds are the bonuses that change how fast things in a city go.
type speeds struct {
	build, prod, heal float64
	train             [4]float64
}

var classes = [4]string{"infantry", "cavalry", "archers", "siege"}

func classOf(t int) int { return slices.Index(classes[:], rules.R.T[t].Cls) }

func (w *World) speeds(p *Player) speeds {
	c := rules.R.City
	s := speeds{build: (1 + tech(p, "masonry") + tech(p, "gildedlaw")) * (1 + p.av("magistrate", 1)),
		prod: (1 + p.cityTalent("production")) * (1 + tech(p, "husbandry") + tech(p, "deeproots")) * (1 + p.av("harvestheart", 1) + p.av("pearlkeeper", 1)),
		heal: c.HealSpeed[p.B["hospital"]]}
	train := 1 + p.av("magistrate", 0)
	if p.on("edict", p.At) {
		s.build *= 1 + p.pv("edict", 0)
		train *= 1 + p.pv("edict", 0)
	}
	if p.B["groveofbeasts"] > 0 {
		s.heal *= c.GroveHeal
	}
	for i, cl := range classes {
		s.train[i] = c.TrainSpeed[p.B[rules.R.ClassBuilding[cl]]] * train
	}
	return s
}

func (w *World) attack(p *Player) float64 {
	k := (1 + tech(p, "drill") + tech(p, "emberforged")) * (1 + p.av("warbrand", 0)) * (1 + p.av("radiant", 0))
	if p.on("warfire", w.now) {
		k *= 1 + p.pv("warfire", 0)
	}
	if p.on("worldtree", w.now) {
		k *= 1 + p.av("greencrown", 0)
	}
	return k
}
func (w *World) defence(p *Player) float64 {
	k := w.age().Defence * (1 - tech(p, "plate") - tech(p, "shroud"))
	if p.on("sunwardshield", w.now) {
		k *= 1 - p.avOr("bulwark", "sunwardshield")
	}
	if p.on("worldsmith", w.now) {
		k *= 1 - rules.R.Gods.Aspects["ember"][4][1].Amt[0]
	}
	return k
}
func (w *World) marchSpeed(p *Player) float64 {
	s := (1 + p.cityTalent("march")) * (1 + tech(p, "roads") + tech(p, "currents")) * (1 + p.av("wavecaller", 0))
	if p.B["stormharbor"] > 0 {
		s *= rules.R.City.HarborMarch
	}
	return s
}
func (w *World) gatherBonus(p *Player) float64 {
	k := w.age().Gather * (1 + p.cityTalent("gather")) * (1 + tech(p, "harvest")) * (1 + p.av("pearlkeeper", 0)) * (1 + p.av("harvestheart", 0))
	if p.on("edict", w.now) {
		k *= 1 + p.pv("edict", 0)
	}
	if p.on("overgrowth", w.now) {
		k *= 1 + p.av("wildbloom", 0)
	}
	return k
}

func marchSlots(p *Player) int { return rules.R.City.MarchSlots[stage(p)] }
func marchCap(p *Player) int64 {
	return rules.R.City.MarchCap[p.B["warcamp"]] + int64(tech(p, "logistics"))
}
func beds(p *Player) int64 {
	return max(0, bedsAll(p)-p.Hurt.Total())
}
func bedsAll(p *Player) int64 {
	return int64(float64(rules.R.City.Hospital[p.B["hospital"]]) * (1 + p.cityTalent("hospital")))
}
func protected(p *Player) int64 {
	return int64(float64(rules.R.City.Protected[p.B["storehouse"]]) * (1 + p.cityTalent("protect")))
}

func (w *World) builders(p *Player) int {
	c := rules.R.City
	switch age := w.now - p.Born; {
	case age < int64(c.NoviceSecs*1000) && w.m.Season <= 1:
		return c.NoviceBuild
	case age < int64(c.SecondDays)*day, p.Builder > w.now, p.titheOn(w.now):
		return 2
	}
	return 1
}

// capped is a timer on a player's first day: none over a minute in the first half hour, none over 30 on day 1.
func (w *World) capped(p *Player, secs float64) int64 {
	for _, c := range rules.R.City.TimerCaps {
		if float64(w.now-p.Born) < c[0]*1000 {
			return msRound(min(secs, c[1]) * 1000)
		}
	}
	return msRound(secs * 1000)
}

// upkeep is the Grain all of a player's troops eat in an hour.
func (w *World) upkeep(p *Player) (n int64) {
	for i, t := range rules.R.T {
		n += (p.Army[i] + p.Hurt[i]) * t.Upkeep
	}
	for _, m := range w.byOwner[p.ID] {
		for i, t := range rules.R.T {
			n += m.Units[i] * t.Upkeep
		}
	}
	return int64(float64(n) * (1 - p.av("forgeheart", 0)))
}

func (w *World) power(p *Player) int64 {
	n := 0
	for id, l := range p.B {
		n += rules.R.Buildings[id].Worth[l]
	}
	for id, l := range p.Tech {
		n += rules.R.Research[id].Worth[l]
	}
	u := p.Army
	u.Add(&p.Hurt)
	for _, m := range w.byOwner[p.ID] {
		u.Add(&m.Units)
	}
	return int64(float64(n) + Strength(&u)*rules.O.PowerTroop)
}

// ------------------------------------------------------------------------------------------------ goods

// give adds goods to a city and to its books. Faith grows with the player's bonuses and halves while the god is
// Wounded, as in the game; what is added is returned.
func (w *World) give(p *Player, s Stock) Stock {
	if s[rules.Faith] > 0 {
		k := w.age().Faith * (1 + tech(p, "devotion"))
		if p.on("worldtree", w.now) {
			k *= 1 + p.pv("worldtree", 0)
		}
		if p.on("edict", w.now) {
			k *= 1 + p.av("arbiter", 0)
		}
		if p.Wound > w.now {
			k *= 0.5
		}
		k *= w.lateFaith(p)
		s[rules.Faith] = int64(math.Round(float64(s[rules.Faith]) * k))
		p.Faith += s[rules.Faith]
		p.Keeper += s[rules.Faith]
	}
	p.Stock.Add(&s)
	p.In.Add(&s)
	return s
}

func (w *World) take(p *Player, s Stock) bool {
	if !p.Stock.Covers(&s) {
		return false
	}
	p.Stock.Sub(&s)
	p.Out.Add(&s)
	return true
}

// ------------------------------------------------------------------------------------------------ time in a city

// eat plays upkeep up to t. Whole numbers only, so it does not matter in how many steps the time passes.
func (w *World) eat(p *Player, t, up int64) {
	if t <= p.At {
		return
	}
	p.Debt += up * (t - p.At)
	n := p.Debt / hour
	p.Debt %= hour
	n = min(n, p.Stock[rules.Grain])
	p.Stock[rules.Grain] -= n
	p.Out[rules.Grain] += n
	p.At = t
}

// hunger starts or ends the time without Grain: training and healing stand still in it, nobody deserts.
func (w *World) hunger(p *Player, up int64) {
	dry := p.Stock[rules.Grain] <= 0 && up > 0
	switch {
	case dry && p.Starve == 0:
		p.Starve = p.At
	case !dry && p.Starve != 0:
		d := p.At - p.Starve
		if len(p.Train) > 0 {
			p.TrainAt += d
		}
		if p.HealAt > 0 {
			p.HealAt += d
		}
		p.Starve = 0
	}
}

// runs is the moment training and healing have got to: now, or when the Grain ran out. hunger() moves their timers
// on by the time that was lost.
func (p *Player) runs() int64 {
	if p.Starve != 0 {
		return p.Starve
	}
	return p.At
}

func firstHurt(p *Player) int {
	for i, n := range p.Hurt {
		if n > 0 {
			return i
		}
	}
	return -1
}

func (w *World) healTime(p *Player, t int) int64 {
	return msRound(max(1, rules.R.T[t].Time*rules.R.City.HealTime) * 1000 / w.speeds(p).heal)
}

func (w *World) unitTime(p *Player, b *Batch) int64 {
	return msRound(float64(b.Unit) / w.speeds(p).train[classOf(b.T)])
}

// settle plays a city up to t: what was built, researched, trained, healed and eaten since it was last looked at.
// The result is the same whether it is called once or a thousand times on the way.
func (w *World) settle(p *Player, t int64) {
	if t < p.At {
		return
	}
	up := w.upkeep(p)
	w.hunger(p, up)
	for {
		at, what := t+1, 0
		pick := func(when int64, k int) {
			if when < at {
				at, what = max(when, p.At), k
			}
		}
		for i, j := range p.Build {
			pick(j.End, 10+i)
		}
		if p.Study != nil {
			pick(p.Study.End, 1)
		}
		if p.Starve == 0 {
			if len(p.Train) > 0 {
				pick(p.TrainAt, 2)
			}
			if p.HealAt > 0 {
				pick(p.HealAt, 3)
			}
			if up > 0 { // the last Grain is eaten
				left := p.Stock[rules.Grain]*hour - p.Debt
				pick(p.At+(left+up-1)/up, 4)
			}
		}
		for _, e := range p.Effects {
			if e.ID == "edict" && e.Until > p.At {
				pick(e.Until, 5)
			}
		}
		if at > t {
			break
		}
		was := w.speeds(p)
		w.eat(p, at, up)
		switch {
		case what == 5:
			p.prune(at)
			w.rebase(p, was)
		case what >= 10:
			j := p.Build[what-10]
			p.Build = slices.Delete(p.Build, what-10, what-9)
			before := stage(p)
			p.B[j.ID] = j.To
			w.rebase(p, was)
			w.push(p.ID, "done", map[string]any{"build": j.ID, "to": j.To})
			w.staged(p, before)
		case what == 1:
			j := p.Study
			p.Study = nil
			p.Tech[j.ID] = j.To
			w.rebase(p, was)
			w.push(p.ID, "done", map[string]any{"research": j.ID, "to": j.To})
		case what == 2:
			w.trained(p, at)
		case what == 3:
			i := firstHurt(p)
			if i < 0 {
				p.HealAt = 0
				break
			}
			var c Stock
			if p.B["groveofbeasts"] == 0 {
				for r, v := range rules.R.T[i].Cost {
					c[r] = int64(math.Ceil(float64(v) * rules.R.City.HealCost))
				}
			}
			if w.take(p, c) {
				p.Hurt[i]--
				p.Army[i]++
				w.note(p, "heal", 1, at)
			}
			if i = firstHurt(p); i >= 0 {
				p.HealAt = at + w.healTime(p, i)
			} else {
				p.HealAt = 0
			}
		}
		up = w.upkeep(p)
		w.hunger(p, up)
	}
	w.eat(p, t, up)
	w.hunger(p, up)
}

// trained: the next troop of the queue is ready.
func (w *World) trained(p *Player, at int64) {
	b := p.Train[0]
	p.Army[b.T]++
	p.Made[b.T]++
	if b.N--; b.N == 0 {
		p.Train = p.Train[1:]
		w.push(p.ID, "done", map[string]any{"train": rules.R.Order[b.T]})
	}
	if len(p.Train) > 0 {
		p.TrainAt = at + w.unitTime(p, p.Train[0])
	}
}

// staged tells everybody when a god has grown.
func (w *World) staged(p *Player, before int) {
	if s := stage(p); s != before {
		w.cityChanged(p)
		if s > before {
			w.push(p.ID, "stage", map[string]any{"stage": s})
		}
	}
}

// rebase carries running work over to new speeds: production starts a new line from here, timers shrink or stretch.
func (w *World) rebase(p *Player, was speeds) {
	is := w.speeds(p)
	for id, l := range p.B {
		b := rules.R.Buildings[id]
		if b.Out == "" || l == 0 {
			continue
		}
		rate, room := b.Levels.Rate[l]*is.prod/60000, b.Levels.Store[l]
		pr := p.Prod[id]
		if pr == nil {
			p.Prod[id] = &Prod{0, p.At, rate, room}
		} else if pr.Rate != rate || pr.Cap != room {
			p.Prod[id] = &Prod{pr.now(p.At), p.At, rate, room}
		}
	}
	scale := func(end *int64, a, b float64, from int64) {
		if a != b && *end > from {
			*end = from + msRound(float64(*end-from)*a/b)
		}
	}
	for _, j := range p.Build {
		scale(&j.End, was.build, is.build, p.At)
	}
	if p.Study != nil {
		scale(&p.Study.End, was.build, is.build, p.At)
	}
	if len(p.Train) > 0 {
		c := classOf(p.Train[0].T)
		scale(&p.TrainAt, was.train[c], is.train[c], p.runs())
	}
	if p.HealAt > 0 {
		scale(&p.HealAt, was.heal, is.heal, p.runs())
	}
}

// touch notes that a player changed: it is saved, shown on the phone and, when others can see the difference, on the
// map; and the timer queue learns when to look again. p must be settled.
func (w *World) touch(p *Player) {
	p.payDebt()
	w.hunger(p, w.upkeep(p))
	if p.HealAt == 0 {
		if i := firstHurt(p); i >= 0 {
			p.HealAt = p.runs() + w.healTime(p, i)
		}
	}
	p.Rev++
	w.keep("players", p.ID, "")
	w.meDue[p.ID] = true
	w.reschedule(p)
	if pw := w.power(p); pw != p.shown {
		if d := math.Abs(float64(pw - p.shown)); d > 0.03*float64(p.shown) {
			p.shown = pw
			w.cityChanged(p)
		}
	}
}

func (w *World) reschedule(p *Player) {
	at := int64(math.MaxInt64)
	for _, j := range p.Build {
		at = min(at, j.End)
	}
	if p.Study != nil {
		at = min(at, p.Study.End)
	}
	if len(p.Train) > 0 && p.Starve == 0 {
		at = min(at, p.TrainAt+(p.Train[0].N-1)*w.unitTime(p, p.Train[0]))
	}
	if at != math.MaxInt64 && at != p.wake {
		p.wake = at
		w.at(at, tCity, p.ID)
	} else if at == math.MaxInt64 {
		p.wake = 0
	}
}

// ready fills in what older saves and new cities do not have yet.
func (p *Player) ready() {
	if p.Tech == nil {
		p.Tech = map[string]int{}
	}
	if len(p.Champs) == 0 {
		id := rules.R.Champions.First[p.Domain] // the first Epic champion of the domain joins at the start, as in the tutorial
		p.Champs, p.Lead = map[string]*Champ{id: newChamp()}, id
	}
	if p.Aspects == nil {
		p.Aspects = map[int]int{}
	}
	if p.Ranks == nil {
		p.Ranks = map[string]int{}
	}
	if p.Ready == nil {
		p.Ready = map[string]int64{}
	}
}

// ------------------------------------------------------------------------------------------------ a new city

// findSpots lists, sector by sector, the ground of the Outer Wilds a city can stand on, from the middle of the sector
// outward with some disorder: neighbours find each other from the first day.
func (w *World) findSpots() {
	near := map[Hex]bool{}
	for _, s := range w.Map.Sites {
		w.Map.Each(s.Pos, rules.O.SiteCityDist, func(h Hex) { near[h] = true })
	}
	type spot struct {
		h Hex
		k float64
	}
	var all [6][]spot
	w.Map.Each(Hex{}, w.Map.Rad-3, func(h Hex) {
		if w.Map.Ring(h) != worldmap.ROuter || h.Radius() < rules.O.Map.Wall1+8 || near[h] || !w.solidGround(h) {
			return
		}
		s := worldmap.Sector(h)
		x, z := h.XZ()
		ax, az := math.Cos(sectorAng(s))*188, math.Sin(sectorAng(s))*188
		mix := (uint64(uint16(h.Q))<<16 | uint64(uint16(h.R))) * 0x9E3779B97F4A7C15 >> 40
		all[s] = append(all[s], spot{h, math.Hypot(x-ax, z-az) + float64(mix%1000)/1000*24})
	})
	for s := range all {
		slices.SortFunc(all[s], func(a, b spot) int {
			switch {
			case a.k < b.k:
				return -1
			case a.k > b.k:
				return 1
			case a.h.Q != b.h.Q:
				return int(a.h.Q) - int(b.h.Q)
			}
			return int(a.h.R) - int(b.h.R)
		})
		w.spots[s] = make([]Hex, len(all[s]))
		for i, x := range all[s] {
			w.spots[s][i] = x.h
		}
	}
}

func sectorAng(s int) float64 { return float64((90+60*s)%360) * math.Pi / 180 }

// solidGround: the tile and all around it is open ground or forest.
func (w *World) solidGround(h Hex) bool {
	ok := true
	n := 0
	w.Map.Each(h, 1, func(x Hex) {
		n++
		if k := w.Map.Kind(x); k != worldmap.Plain && k != worldmap.Forest {
			ok = false
		}
	})
	return ok && n == 7
}

func (w *World) cityNear(h Hex, dist int, but int64) bool {
	hit := false
	w.Map.Each(h, dist, func(x Hex) {
		if id, ok := w.cityAt[x]; ok && id != but {
			hit = true
		}
	})
	return hit
}

// freeSpot is where the next city goes: the least crowded sector, the first free ground in it.
func (w *World) freeSpot() (Hex, bool) {
	order := []int{0, 1, 2, 3, 4, 5}
	slices.SortStableFunc(order, func(a, b int) int { return w.sectorN[a] - w.sectorN[b] })
	for _, s := range order {
		for i := w.cursor[s]; i < len(w.spots[s]); i++ {
			if h := w.spots[s][i]; !w.cityNear(h, rules.O.MinCityDist-1, 0) {
				w.cursor[s] = i
				return h, true
			}
		}
		w.cursor[s] = len(w.spots[s])
	}
	return Hex{}, false
}

// moved keeps the city index and the search for free ground right.
func (w *World) placeCity(p *Player, h Hex) {
	if w.cityAt[p.Pos] == p.ID {
		w.liftCity(p)
	}
	p.Pos = h
	w.cityAt[h] = p.ID
	w.sectorN[worldmap.Sector(h)]++
	w.cityChanged(p)
}

func (w *World) liftCity(p *Player) {
	delete(w.cityAt, p.Pos)
	s := worldmap.Sector(p.Pos)
	w.sectorN[s]--
	w.cursor[s] = 0
	w.cityGone(p)
}

// newPlayer founds a city.
func (w *World) newPlayer(a *Account, name, fold, domain string) (*Player, error) {
	h, ok := w.freeSpot()
	if !ok {
		return nil, no(EWorldFull, "no free ground left")
	}
	p := w.fresh(h)
	p.ID, p.Name, p.Domain, p.Bot = a.ID, name, domain, a.Bot
	p.Late = w.day() >= rules.O.LateDay
	w.adopt(p)
	w.settleIn(p)
	return p, nil
}

// fresh is a city as the game begins it, at a place.
func (w *World) fresh(h Hex) *Player {
	r := rules.R
	p := &Player{Pos: h, Born: w.now, Seen: w.now, At: w.now, B: map[string]int{}, Prod: map[string]*Prod{}, Tech: map[string]int{},
		Shield: w.now + int64(r.World.ShieldSecs*1000), Stock: r.Start.Resources, In: r.Start.Resources, Army: r.Start.Army, Made: r.Start.Army}
	for id, l := range r.StartBuildings {
		p.B[id] = l
	}
	return p
}

// settleIn puts a fresh city on the map and starts its production.
func (w *World) settleIn(p *Player) {
	if w.cityAt[p.Pos] != p.ID {
		w.cityAt[p.Pos] = p.ID
		w.sectorN[worldmap.Sector(p.Pos)]++
	}
	p.ready()
	w.rebase(p, w.speeds(p))
	p.shown = w.power(p)
	w.cityChanged(p)
	w.touch(p)
}

func (w *World) nameFree(name string, minLen, maxLen int) (string, string, error) {
	n, fold, err := names.Clean(name, minLen, maxLen)
	if err != nil {
		return "", "", no(EName, "%v", err)
	}
	if w.cfg.Filter.Rude(n) {
		return "", "", no(EName, "%v", names.ErrRude)
	}
	return n, fold, nil
}

// removePlayer takes a player and everything of theirs out of the world.
func (w *World) removePlayer(p *Player) {
	for _, m := range w.owned(p) { // a rally without its caller: everybody goes home from where they are
		if m.Kind == Rally && len(m.crew) > 0 {
			w.turnBack(m, "cancelled")
		}
	}
	for _, m := range w.byOwner[p.ID] {
		w.m.Void.Add(&m.Spoil)
		w.dropMarch(m)
	}
	for _, m := range p.guard { // allies' troops go home
		w.sendHome(m, 0)
	}
	w.m.Void.Sub(&p.LootOut)
	w.m.Void.Add(&p.LootIn)
	w.keepMeta()
	w.forget(p.ID)
	if a := w.allies[p.Ally]; a != nil {
		w.leave(a, p)
	}
	for _, a := range w.allies {
		if _, ok := a.Asks[p.ID]; ok {
			delete(a.Asks, p.ID)
			w.keep("alliances", a.ID, "")
		}
	}
	for _, m := range p.mails {
		w.dropExtra("mails", m.ID)
	}
	for c, l := range w.chats {
		w.chats[c] = slices.DeleteFunc(l, func(m *ChatMsg) bool {
			if m.From == p.ID {
				w.dropExtra("chats", m.ID)
			}
			return m.From == p.ID
		})
	}
	for _, r := range w.reports {
		if r.By == p.ID || r.About == p.ID {
			if r.By == p.ID {
				r.By = 0
			}
			if r.About == p.ID {
				r.About, r.Text = 0, ""
			}
			w.keep("reports", r.ID, "")
		}
	}
	for _, o := range w.players {
		o.Raids = slices.DeleteFunc(o.Raids, func(r Raid) bool { return r.City == p.ID })
		if i := slices.Index(o.Block, p.ID); i >= 0 {
			o.Block = slices.Delete(o.Block, i, i+1)
			w.keep("players", o.ID, "")
		}
	}
	w.liftCity(p)
	delete(w.names, names.Fold(p.Name))
	delete(w.players, p.ID)
	delete(w.byOwner, p.ID)
	delete(w.meDue, p.ID)
	w.drop("idem", p.ID, "")
	w.drop("players", p.ID, "")
	for k := range w.dirty { // answers kept a moment ago
		if k.Kind == "idem" && k.ID == p.ID {
			delete(w.dirty, k)
		}
	}
}

func (w *World) dropExtra(kind string, id int64) {
	k := store.Key{Kind: kind, ID: id}
	delete(w.extra, k)
	w.drop(kind, id, "")
}

func (w *World) keepExtra(kind string, id int64, v any) {
	w.extra[store.Key{Kind: kind, ID: id}] = v
	w.keep(kind, id, "")
}
