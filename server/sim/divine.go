package sim

import (
	"math"
	"slices"

	"godseed/server/rules"
	"godseed/server/worldmap"
)

// Aspects and divine powers with the game's numbers (divine.gd, Game._bonus, army_mods, site_mod). The game acts them
// out in fought battles; here only numbers meet, so each effect becomes a factor of strength. Strength grows with the
// square root of damage and health, and falls with the square root of the damage taken. Effects that last for seconds
// of a battle count for their share of online.json "fight_secs". Durations and recharges are the design's real ones.
//
// Not used here because they only move pictures: that enemies walk slower (Tidal Surge, Undertow), Wraithlord's fading.

// Effect is a power at work. A targeted one covers the tiles within R of At.
type Effect struct {
	ID     string  `json:"id"`
	Until  int64   `json:"until"`
	Target bool    `json:"t,omitempty"`
	At     Hex     `json:"at"`
	R      float64 `json:"r,omitempty"`
}

// Fallenof is a player's last battle, for Grave Call.
type LastFight struct {
	At   int64 `json:"at"`
	Lost Units `json:"lost"`
	Dead Units `json:"dead"`
}

func (p *Player) body() string { return rules.R.Gods.Bodies[p.Domain][p.Body] }

// aspect tells whether a player has an Aspect, and its numbers.
func (p *Player) aspect(id string) ([]float64, bool) {
	t := rules.R.Gods.Aspects[p.Domain]
	for st, pick := range p.Aspects {
		if a := t[st][pick]; a.ID == id {
			return a.Amt, true
		}
	}
	if a := t[2][p.Body]; a.ID == id && stage(p) >= 2 { // the Awakened Aspect is the body
		return a.Amt, true
	}
	return nil, false
}

func (p *Player) av(id string, i int) float64 {
	if a, ok := p.aspect(id); ok && i < len(a) {
		return a[i]
	}
	return 0
}

func (p *Player) hasAspect(id string) bool { _, ok := p.aspect(id); return ok }

func (p *Player) rank(id string) int { return max(1, p.Ranks[id]) }

// pv is number i of a power's effect at its rank.
func (p *Player) pv(id string, i int) float64 {
	return rules.R.Gods.Powers[id].Amt[i] * (1 + 0.1*float64(p.rank(id)-1))
}

// avOr is a power's effect with the number of the Aspect that replaces it.
func (p *Player) avOr(aspect, power string) float64 {
	if a, ok := p.aspect(aspect); ok {
		return a[0] * (1 + 0.1*float64(p.rank(power)-1))
	}
	return p.pv(power, 0)
}

// on: is a power of this player at work at a moment?
func (p *Player) on(id string, t int64) bool {
	for _, e := range p.Effects {
		if e.ID == id && e.Until > t {
			return true
		}
	}
	return false
}

// onAt: is one at work on this tile?
func (p *Player) onAt(id string, h Hex, t int64) bool {
	for _, e := range p.Effects {
		if e.ID == id && e.Until > t && e.Target && float64(worldmap.Dist(e.At, h)) <= e.R {
			return true
		}
	}
	return false
}

// hearty is what an army's health is worth more: healing during the battle.
func (w *World) hearty(p *Player) float64 {
	regen := 0.0
	if p.on("thornwall", w.now) {
		regen = p.pv("thornwall", 0)
		if p.hasAspect("bloomward") {
			regen *= 2
		}
	}
	if p.on("worldtree", w.now) {
		regen += p.pv("worldtree", 1)
	}
	k := 1 + regen*rules.O.FightSecs
	if p.on("judgment", w.now) {
		k *= 1 + p.av("dawnbringer", 0)
	}
	return k
}

// troops weighs an army with what a player's god does for single classes.
func (w *World) troops(p *Player, u *Units) (s float64) {
	arc, cav := math.Sqrt(1+p.av("wavecaller", 1)), math.Sqrt(1+p.av("beastfriend", 0))
	inf := p.av("shieldbearer", 0)
	siege := 1.0
	if p.B["greatforge"] > 0 {
		siege = math.Sqrt(rules.R.City.ForgeBreach)
	}
	for i, t := range rules.R.T {
		if u[i] == 0 {
			continue
		}
		v := float64(u[i]) * t.Weight
		switch t.Cls {
		case "archers":
			v *= arc
		case "cavalry":
			v *= cav
		case "infantry":
			v *= math.Sqrt((100 + t.Def*(1+inf)) / (100 + t.Def))
		case "siege":
			v *= siege
		}
		s += v
	}
	return
}

// godPower is the god's own share of an army, made bigger by its body.
func (p *Player) godPower(hollow bool) float64 {
	k := 1 + p.av("flameborn", 0) + p.av("reaper", 0)
	if hollow {
		k *= 1 + p.av("huntmother", 0)
	}
	return math.Sqrt(k / (1 - p.av("elderwood", 0) - p.av("sunknight", 0)))
}

// curse is what a player's powers leave of an enemy's strength, on a tile (nil = wherever they fight).
func (w *World) curse(p *Player, at *Hex) float64 {
	def, hp, dmg, out := 1.0, 1.0, 1.0, 0.0
	unaware := p.av("whisperer", 0)
	if at != nil {
		if p.onAt("meteorbrand", *at, w.now) {
			def *= 1 - p.pv("meteorbrand", 0)
			hp *= 1 - p.av("pyrelord", 0)
		}
		if p.onAt("cataclysm", *at, w.now) {
			hp *= 1 - p.avOr("suneater", "cataclysm")
		}
		if p.onAt("tidalsurge", *at, w.now) {
			dmg *= 1 - p.pv("tidalsurge", 1)
			hp *= 1 - p.av("deepcrown", 0)
			dmg *= 1 - p.av("skyrender", 0)
		}
		if p.onAt("eclipse", *at, w.now) {
			dmg *= 1 - p.avOr("endlessnight", "eclipse")
		}
		if p.onAt("judgment", *at, w.now) {
			out = p.avOr("highsun", "judgment")
		}
	}
	if p.on("stormroad", w.now) {
		dmg *= 1 - p.av("undertow", 1)
	}
	if p.on("fogbank", w.now) {
		unaware = max(unaware, p.avOr("maelstrom", "fogbank"))
	}
	if p.on("veilstep", w.now) {
		unaware = max(unaware, p.avOr("nightveil", "veilstep"))
	}
	dmg *= 1 - min(1, unaware/rules.O.FightSecs)
	return math.Sqrt(def*hp*dmg) * (1 - out)
}

// lead is what stands at the head of a player's army: the god and a champion, with everything that works for all.
func (w *World) lead(p *Player, god bool, champ string, hollow bool) Lead {
	l := Lead{God: god, Stage: stage(p), GodPower: p.godPower(hollow), Attack: w.attack(p), Defence: w.defence(p), Health: w.hearty(p)}
	if c := p.Champs[champ]; c != nil {
		a, d := marchBonus(c)
		l.Champion = worth(p, champ)
		l.Attack *= 1 + a
		l.Defence *= 1 - d
	}
	return l
}

// walkers is the share of the fallen of a march that get up and walk home with it.
func (w *World) walkers(p *Player) float64 {
	k := p.av("gravekeeper", 0)
	if p.on("eclipse", w.now) {
		k += p.av("deathless", 0)
	}
	return k
}

// hurry is how long a way of `ms` takes while Stormroad lasts.
func (w *World) hurry(p *Player, ms int64) int64 {
	k := 1 + p.pvOr0("stormroad")
	for _, e := range p.Effects {
		if e.ID == "stormroad" && e.Until > w.now {
			left := e.Until - w.now
			if fast := int64(float64(ms) / k); fast <= left {
				return max(1, fast)
			}
			return left + ms - int64(float64(left)*k)
		}
	}
	return ms
}

func (p *Player) pvOr0(id string) float64 {
	if rules.R.Gods.Powers[id].Domain != p.Domain {
		return 0
	}
	return p.pv(id, 0)
}

// rush makes the marches that are on their way now faster (or not: the rest of the way is worked out again). A march's
// position stays what it is: Start moves so that the line through it and the new End is right.
func (w *World) rush(p *Player) {
	for _, m := range w.owned(p) {
		if m.Phase != Outward && m.Phase != Homward || m.End <= w.now {
			continue
		}
		f := float64(w.now-m.Start) / float64(m.End-m.Start)
		end := w.now + w.hurry(p, m.End-w.now)
		m.Start, m.End = int64((float64(w.now)-f*float64(end))/(1-f)), end
		w.keepMarch(m)
		w.at(m.End, tMarch, m.ID)
		if m.Kind == Rally {
			for _, c := range m.crew {
				if c.Phase == Riding {
					c.Start, c.End = m.Start, m.End
					w.keepMarch(c)
				}
			}
		}
	}
}

func (w *World) recharge(p *Player, id string) int64 {
	r := rules.R.Gods.Powers[id]
	return int64(r.Hours * hour * rules.O.PowerRecharge * (1 - p.av("tempest", 0)) * (1 - tech(p, "litany")) * (1 - 0.1*float64(p.rank(id)-1)) * w.age().Recharge)
}

func (p *Player) lasts(id string) int64 {
	k := 1.0
	for _, x := range [][2]string{{"fogbank", "maelstrom"}, {"worldtree", "worldroot"}} {
		if x[0] == id && p.hasAspect(x[1]) {
			k = 2
		}
	}
	for _, x := range [][2]string{{"eclipse", "endlessnight"}, {"sunwardshield", "bulwark"}} {
		if x[0] == id && p.hasAspect(x[1]) {
			k = 1.5
		}
	}
	return int64(rules.R.Gods.Powers[id].Mins * 60000 * rules.O.PowerDuration * k)
}

func (p *Player) area(id string) float64 {
	a := rules.R.Gods.Powers[id].Area
	if id == "cataclysm" && p.hasAspect("suneater") {
		return 3
	}
	if id == "tidalsurge" && p.hasAspect("deepcrown") {
		return 2.5
	}
	return a
}

func (w *World) divineViews(p *Player) (powers, effects []any) {
	powers, effects = []any{}, []any{}
	for _, id := range rules.R.Gods.Order[p.Domain] {
		powers = append(powers, map[string]any{"id": id, "rank": p.rank(id), "open": stage(p) >= rules.R.Gods.Powers[id].Stage, "ready": p.Ready[id]})
	}
	for _, e := range p.Effects {
		if e.Until > w.now {
			v := map[string]any{"id": e.ID, "until": e.Until}
			if e.Target {
				v["q"], v["r"], v["area"] = e.At.Q, e.At.R, e.R
			}
			effects = append(effects, v)
		}
	}
	return
}

// ------------------------------------------------------------------------------------------------ commands

func cAspect(w *World, p *Player, in *struct {
	Stage int `json:"stage"`
	Pick  int `json:"pick"`
}) (any, error) {
	if in.Stage < 1 || in.Stage > 4 || in.Pick < 0 || in.Pick > 1 {
		return nil, no(EBad, "stages 1 to 4, pick 0 or 1")
	}
	if stage(p) < in.Stage {
		return nil, no(ELocked, "the god must grow first")
	}
	if in.Stage == 2 {
		if p.BodySet {
			return nil, no(EState, "this pick holds")
		}
		p.Body, p.BodySet = in.Pick, true
	} else {
		if _, ok := p.Aspects[in.Stage]; ok {
			return nil, no(EState, "this pick holds")
		}
		p.Aspects[in.Stage] = in.Pick
	}
	w.cityChanged(p)
	return nil, nil
}

func cRebirth(w *World, p *Player, in *struct {
	Stage int `json:"stage"`
}) (any, error) {
	if p.Reborn >= rules.R.Gods.Rebirths {
		return nil, no(EMax, "no Rite of Rebirth left this season")
	}
	if in.Stage == 2 && p.BodySet {
		p.Body = 1 - p.Body
	} else if pick, ok := p.Aspects[in.Stage]; ok {
		p.Aspects[in.Stage] = 1 - pick
	} else {
		return nil, no(EState, "nothing was picked there")
	}
	p.Reborn++
	w.cityChanged(p)
	return nil, nil
}

func (p *Player) power(id string) (*rules.Power, error) {
	d := rules.R.Gods.Powers[id]
	if d == nil {
		return nil, no(EBad, "no such power")
	}
	if d.Domain != p.Domain {
		return nil, no(ELocked, "not your god's power")
	}
	return d, nil
}

func cPowerRank(w *World, p *Player, in *inID) (any, error) {
	if _, err := p.power(in.ID); err != nil {
		return nil, err
	}
	if stage(p) < 4 {
		return nil, no(ELocked, "ranks open at Ascendant")
	}
	n := p.rank(in.ID) + 1
	if n >= len(rules.R.Gods.RankCost) {
		return nil, no(EMax, "highest rank")
	}
	if !w.take(p, Stock{rules.Faith: rules.R.Gods.RankCost[n]}) {
		return nil, no(EPoor, "needs %d Faith", rules.R.Gods.RankCost[n])
	}
	p.Ranks[in.ID] = n
	return map[string]any{"rank": n}, nil
}

func cCast(w *World, p *Player, in *struct {
	ID   string `json:"id"`
	Site *int   `json:"site"`
	City int64  `json:"city"`
}) (any, error) {
	d, err := p.power(in.ID)
	if err != nil {
		return nil, err
	}
	switch {
	case stage(p) < d.Stage:
		return nil, no(ELocked, "wakes at %s", rules.R.Stages[d.Stage])
	case p.Wound > w.now:
		return nil, no(EState, "the god is Wounded")
	case p.Ready[in.ID] > w.now:
		return nil, no(EWait, "recharging for %d s", (p.Ready[in.ID]-w.now)/1000+1)
	}
	e := Effect{ID: in.ID, Until: w.now + p.lasts(in.ID)}
	var victim *Player
	hostile := false
	switch d.Target {
	case "node":
		if in.Site == nil || *in.Site < 0 || *in.Site >= len(w.Map.Sites) || w.Map.Sites[*in.Site].Kind != worldmap.Node {
			return nil, no(EBad, "choose a field")
		}
		e.Target, e.At = true, w.Map.Sites[*in.Site].Pos
	case "hollow":
		if (in.Site != nil) == (in.City != 0) {
			return nil, no(EBad, "choose a place or a city")
		}
		if in.City != 0 {
			if victim = w.players[in.City]; victim == nil {
				return nil, no(ENotFound, "no such city")
			}
			w.settle(victim, w.now)
			if err := w.mayAttack(p, victim); err != nil {
				return nil, err
			}
			e.At, hostile = victim.Pos, true
		} else {
			s := *in.Site
			if s < 0 || s >= len(w.Map.Sites) || w.Map.Sites[s].Kind == worldmap.Node {
				return nil, no(EBad, "choose a place or a city")
			}
			if h := w.heldBy(s); h != 0 {
				if h == p.Ally {
					return nil, no(EAlly, "your alliance holds it")
				}
				hostile = true
			}
			e.At = w.Map.Sites[s].Pos
		}
		e.Target, e.R = true, p.area(in.ID)
	}
	out := map[string]any{"until": e.Until}
	switch in.ID {
	case "overgrowth":
		w.setSite(*in.Site, SiteState{Left: w.Map.Sites[*in.Site].Size()})
	case "gravecall":
		l := p.Last
		if l == nil || w.now-l.At > int64(rules.R.Gods.GraveMins*60000*rules.O.PowerDuration) {
			return nil, no(EEmpty, "no battle within the last %d minutes", int(rules.R.Gods.GraveMins*rules.O.PowerDuration))
		}
		share := p.avOr("soulbinder", "gravecall")
		var up Units
		for i, n := range l.Lost {
			k := int64(math.Ceil(float64(n) * share)) // the dead first, then the wounded
			dead := min(k, l.Dead[i], p.Dead[i])
			bed := min(k-dead, p.Hurt[i])
			p.Dead[i] -= dead
			p.Hurt[i] -= bed
			up[i] = dead + bed
		}
		if up.Total() == 0 {
			return nil, no(EEmpty, "nobody fell in your last battle")
		}
		p.Army.Add(&up)
		p.Last = nil
		out["raised"] = up
	case "veilstep":
		p.Veil = 1
		if p.hasAspect("nightveil") {
			p.Veil = 2
		}
	}
	if e.Until > w.now {
		p.Effects = append(p.Effects, e)
	}
	if in.ID == "cataclysm" && p.hasAspect("worldsmith") {
		p.Effects = append(p.Effects, Effect{ID: "worldsmith", Until: w.now + int64(rules.R.Gods.WorldsmithMins*60000*rules.O.PowerDuration)})
	}
	if in.ID == "stormroad" {
		w.rush(p)
	}
	p.Ready[in.ID] = w.now + w.recharge(p, in.ID)
	w.note(p, "power", 1, w.now)
	out["ready"] = p.Ready[in.ID]
	if hostile {
		w.dropShield(p)
	}
	if victim != nil {
		w.push(victim.ID, "cast", map[string]any{"power": in.ID, "by": p.ID, "name": p.Name, "until": e.Until})
	}
	return out, nil
}

// prune forgets effects that are over. Those that change the city's speed end at their own time inside settle.
func (p *Player) prune(t int64) {
	p.Effects = slices.DeleteFunc(p.Effects, func(e Effect) bool { return e.Until <= t })
}
