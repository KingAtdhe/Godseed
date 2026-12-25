package sim

import (
	"math"

	"godseed/server/rules"
)

// The battle is the game's own automatic one (Game.strength, defence_strength and _auto_defend): two strengths, the
// bigger one wins, a defender wins a tie, and each side loses a share that depends on how close it was. There is no
// chance in it: the same armies always give the same result. TestBattleIsTheGames fights the game's own examples.

// Strength of troops as the game weighs them.
func Strength(u *Units) (s float64) {
	for i, t := range rules.R.T {
		s += float64(u[i]) * t.Weight
	}
	return
}

// Lead is what a side adds to its troops.
type Lead struct {
	God      bool
	Stage    int
	GodPower float64 // of the god's body, 0 = 1
	Champion float64 // the share a champion adds
	Attack   float64 // 1.1 = 10% more damage
	Defence  float64 // 0.9 = 10% less damage taken
	Health   float64 // 1.1 = 10% more, 0 = 1
}

func (l Lead) factor(wall float64) float64 {
	k := 1.0
	if l.God {
		g := rules.R.Battle.GodWorth[l.Stage]
		if l.GodPower > 0 {
			g *= l.GodPower
		}
		k += g
	}
	k += l.Champion
	if l.Health == 0 {
		l.Health = 1
	}
	return k * math.Sqrt(l.Attack*l.Health/(l.Defence*wall))
}

// Result of a battle.
type Result struct {
	Won                 bool // the defender held
	AttLoses, DefLoses  float64
	Attackers, Defender float64
}

// Fight decides a battle between two strengths.
func Fight(att, def float64) Result {
	b := rules.R.Battle
	share := func(theirs, ours float64, won bool) float64 {
		k := b.LoseShare
		if won {
			k = b.WinShare
		}
		return min(max(theirs/max(ours, 1)*k, 0), b.MaxShare)
	}
	won := def >= att
	return Result{won, share(def, att, !won), share(att, def, won), att, def}
}

// Fallen are the troops a side loses.
func Fallen(u *Units, share float64) (lost Units) {
	for i, n := range u {
		lost[i] = min(n, int64(math.Round(float64(n)*share)))
	}
	return
}

// Breach is how much of a city's walls the attackers' siege breaks (0..1): all of them when a tenth of the army,
// weighed by tier, is siege (UnitDefs.breach).
func Breach(u *Units, mult float64) float64 {
	all, siege := 0.0, 0.0
	for i, t := range rules.R.T {
		v := float64(u[i]) * float64(t.Tier)
		all += v
		if t.Cls == "siege" {
			siege += v
		}
	}
	return min(1, max(0, siege*mult/max(1, all*0.1)))
}

// kinds of fight for the losses
const (
	fightHunt = iota
	fightHome
	fightField
)

// fall sorts a player's losses into wounded and dead, by the design's table: every loss of a hunt is wounded; at home
// everybody is while the Hospital has beds; in the field 60%, while it has beds.
func (w *World) fall(p *Player, lost *Units, kind int) (hurt, dead Units) {
	return w.fallOf(p, lost, lost, kind)
}

// fallOf is the same when some of the fallen walk home by themselves: `lost` are the others, `all` everybody who fell.
func (w *World) fallOf(p *Player, lost, all *Units, kind int) (hurt, dead Units) {
	room := beds(p)
	for i, n := range lost {
		h := n
		switch kind {
		case fightHome:
			h = min(n, room)
		case fightField:
			h = min(n, room, int64(math.Round(float64(all[i])*rules.R.Battle.FieldWounded)))
		}
		if kind != fightHunt {
			room -= h
		}
		hurt[i], dead[i] = h, n-h
	}
	p.Hurt.Add(&hurt)
	p.Dead.Add(&dead)
	p.Last = &LastFight{w.now, *all, dead}
	return
}

// plunder is what a sacked city can lose: a quarter of everything above what the Storehouse hides, no more than the
// victors can carry.
func plunder(p *Player, carry int64) (s Stock) {
	var sum int64
	for r := rules.Grain; r <= rules.Ore; r++ {
		s[r] = int64(float64(max(0, p.Stock[r]-protected(p))) * rules.R.Battle.Plunder)
		sum += s[r]
	}
	if sum > carry {
		left := carry
		for r := rules.Grain; r <= rules.Ore; r++ {
			s[r] = min(left, int64(float64(s[r])*float64(carry)/float64(sum)))
			left -= s[r]
		}
	}
	return
}

func carry(u *Units) (n int64) {
	for i, t := range rules.R.T {
		n += u[i] * t.Carry
	}
	return
}

// sack wounds the god: some of the Faith on the way to the next stage is gone, a stage never.
func (w *World) sack(p *Player) (faith int64) {
	p.Wound = w.now + int64(rules.R.World.WoundSecs*1000)
	if st := stage(p); st < 4 {
		faith = max(0, int64(float64(p.Faith-rules.R.StageFaith[st])*rules.R.Battle.FaithLost))
		p.Faith -= faith
	}
	return
}
