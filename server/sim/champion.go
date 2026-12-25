package sim

import (
	"math"

	"godseed/server/rules"
)

// Champions grow as in the game (Champions.gd): recruited and starred with Sigils, levels from battles, gear from Relics
// and Ore, talents from level 10. In the automatic battle a champion at the head of an army is worth the game's flat
// share of it; online.json "champion_growth" says how much their own strength (level, stars, weapon, armour, Kinship)
// adds to that. Charm, passives and field talents work for the whole army, as in the game; garrison and gathering
// talents of the lead champion work for the city.

type Champ = rules.Champ

func newChamp() *Champ {
	c := &Champ{Lv: 1, Stars: 1, Gear: map[string]int{}, Talents: map[string]int{}}
	for _, s := range rules.R.Champions.Slots {
		c.Gear[s] = 0
	}
	return c
}

func talent(c *Champ, key string) (v float64) {
	if c == nil {
		return 0
	}
	for t, n := range c.Talents {
		if d := rules.R.Champions.Talents[t]; d != nil && d.Key == key {
			v += d.Per * float64(n)
		}
	}
	return
}

// cityTalent is a talent of the lead champion.
func (p *Player) cityTalent(key string) float64 { return talent(p.Champs[p.Lead], key) }

func talentPoints(c *Champ) int {
	n := max(0, c.Lv-rules.R.Champions.TalentFrom+1)
	for _, k := range c.Talents {
		n -= k
	}
	return n
}

// might is the champion's own strength next to a fresh one of another domain (= 1): the square root of health x damage.
func might(id string, c *Champ, domain string) float64 {
	r := rules.R.Champions
	base := (1 + r.LevelPower*float64(c.Lv-1)) * (1 + r.StarPower*float64(c.Stars-1))
	if r.List[id].Domain == domain {
		base *= 1 + r.Kinship
	}
	set := 99
	for _, s := range r.Slots {
		set = min(set, c.Gear[s])
	}
	if set >= 2 {
		base *= 1 + r.SetPower*float64(set)
	}
	hp := base * (1 + r.ArmorPower*float64(c.Gear["armor"]))
	dmg := base * (1 + r.WeaponPower*float64(c.Gear["weapon"])) * (1 + talent(c, "dmg"))
	return math.Sqrt(hp * dmg)
}

// marchBonus is what a champion adds to everybody they lead.
func marchBonus(c *Champ) (attack, defence float64) {
	r := rules.R.Champions
	attack = r.CharmAttack*float64(c.Gear["charm"]) + talent(c, "attack")
	defence = talent(c, "defence")
	for s, b := range r.Passives {
		if c.Stars >= s {
			attack += b.Attack
			defence += b.Defence
		}
	}
	return
}

// worth is what a champion at the head of an army is worth, as a share of it.
func worth(p *Player, id string) float64 {
	c := p.Champs[id]
	if c == nil {
		return 0
	}
	return rules.R.Battle.ChampionWorth * (1 + rules.O.ChampGrowth*(might(id, c, p.Domain)-1))
}

func (w *World) champHome(p *Player, id string) bool {
	if p.Champs[id] == nil {
		return false
	}
	for _, m := range w.byOwner[p.ID] {
		if m.Champ == id {
			return false
		}
	}
	return true
}

// learn gives a champion the experience of a battle (Champions.battle_xp).
func (w *World) learn(p *Player, id string, level int, won bool) {
	c := p.Champs[id]
	if c == nil {
		return
	}
	r := rules.R.Champions
	xp := r.XPLost
	if won {
		xp = r.XPWon
	}
	c.XP += xp * max(1, level)
	was := c.Lv
	for c.Lv < r.MaxLevel && c.XP >= r.XPNeed[c.Lv] {
		c.XP -= r.XPNeed[c.Lv]
		c.Lv++
	}
	if c.Lv > was {
		w.push(p.ID, "champion", map[string]any{"id": id, "level": c.Lv})
	}
}

func (w *World) champView(p *Player) map[string]any {
	out := map[string]any{}
	for id, c := range p.Champs {
		need := 0
		if c.Lv < rules.R.Champions.MaxLevel {
			need = rules.R.Champions.XPNeed[c.Lv]
		}
		out[id] = map[string]any{"lv": c.Lv, "xp": c.XP, "need": need, "stars": c.Stars, "gear": c.Gear, "talents": c.Talents, "points": talentPoints(c),
			"out": !w.champHome(p, id)}
	}
	return out
}

// ------------------------------------------------------------------------------------------------ commands

func (p *Player) champ(id string) (*Champ, error) {
	if rules.R.Champions.List[id] == nil {
		return nil, no(EBad, "no such champion")
	}
	if c := p.Champs[id]; c != nil {
		return c, nil
	}
	return nil, no(ELocked, "recruit them first")
}

func cChampRecruit(w *World, p *Player, in *inID) (any, error) {
	d := rules.R.Champions.List[in.ID]
	if d == nil {
		return nil, no(EBad, "no such champion")
	}
	if p.Champs[in.ID] != nil {
		return nil, no(EMax, "already in your service")
	}
	if !w.take(p, Stock{rules.Sigils: rules.R.Champions.Recruit[d.Rarity]}) {
		return nil, no(EPoor, "needs %d Sigils", rules.R.Champions.Recruit[d.Rarity])
	}
	p.Champs[in.ID] = newChamp()
	if p.Lead == "" {
		p.Lead = in.ID
	}
	return nil, nil
}

func cChampStar(w *World, p *Player, in *inID) (any, error) {
	c, err := p.champ(in.ID)
	if err != nil {
		return nil, err
	}
	if c.Stars >= rules.R.Champions.MaxStars {
		return nil, no(EMax, "five stars")
	}
	if !w.take(p, Stock{rules.Sigils: rules.R.Champions.StarCost[c.Stars]}) {
		return nil, no(EPoor, "needs %d Sigils", rules.R.Champions.StarCost[c.Stars])
	}
	c.Stars++
	return map[string]any{"stars": c.Stars}, nil
}

func cChampGear(w *World, p *Player, in *struct {
	ID   string `json:"id"`
	Slot string `json:"slot"`
}) (any, error) {
	c, err := p.champ(in.ID)
	if err != nil {
		return nil, err
	}
	r := rules.R.Champions
	if !has(r.Slots, in.Slot) {
		return nil, no(EBad, "no such slot")
	}
	t := c.Gear[in.Slot] + 1
	if t >= len(r.GearCost) {
		return nil, no(EMax, "highest tier")
	}
	if p.B["forge"] < r.Forge[t] {
		return nil, no(ELocked, "needs Forge level %d", r.Forge[t])
	}
	if !w.take(p, r.GearCost[t]) {
		return nil, no(EPoor, "needs %d Relics and %d Ore", r.GearCost[t][rules.Relics], r.GearCost[t][rules.Ore])
	}
	c.Gear[in.Slot] = t
	return map[string]any{"tier": t}, nil
}

func has(l []string, s string) bool {
	for _, x := range l {
		if x == s {
			return true
		}
	}
	return false
}

func cChampTalent(w *World, p *Player, in *struct {
	ID     string `json:"id"`
	Talent string `json:"talent"`
}) (any, error) {
	c, err := p.champ(in.ID)
	if err != nil {
		return nil, err
	}
	if rules.R.Champions.Talents[in.Talent] == nil {
		return nil, no(EBad, "no such talent")
	}
	if talentPoints(c) <= 0 {
		return nil, no(EPoor, "no talent points: one a level from level %d", rules.R.Champions.TalentFrom)
	}
	if c.Talents[in.Talent] >= rules.R.Champions.TalentMax {
		return nil, no(EMax, "highest rank")
	}
	c.Talents[in.Talent]++
	return nil, nil
}

func cChampReset(w *World, p *Player, in *inID) (any, error) {
	c, err := p.champ(in.ID)
	if err != nil {
		return nil, err
	}
	if len(c.Talents) == 0 {
		return nil, no(EState, "nothing to reset")
	}
	if !w.take(p, Stock{rules.Ichor: rules.R.Champions.ResetIchor}) {
		return nil, no(EPoor, "needs %d Ichor", rules.R.Champions.ResetIchor)
	}
	c.Talents = map[string]int{}
	return nil, nil
}

func cChampLead(w *World, p *Player, in *inID) (any, error) {
	if _, err := p.champ(in.ID); err != nil {
		return nil, err
	}
	p.Lead = in.ID
	return nil, nil
}
