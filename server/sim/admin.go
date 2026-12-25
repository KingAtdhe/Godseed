package sim

import (
	"godseed/server/names"
	"godseed/server/rules"
)

// What operators can do. Only the separate local port reaches these.

func (w *World) find(name string) *Player { return w.players[w.names[names.Fold(name)]] }

// Ban keeps an account out until a unix time (0 = lift it). It returns the account's id.
func (w *World) Ban(name string, until int64) (int64, bool) {
	w.lock()
	defer w.unlock()
	p := w.find(name)
	if p == nil {
		return 0, false
	}
	w.accounts[p.ID].Banned = until
	w.keep("accounts", p.ID, "")
	return p.ID, true
}

// Mute keeps a player out of the chat until a unix time (0 = lift it).
func (w *World) Mute(name string, until int64) bool {
	w.lock()
	defer w.unlock()
	p := w.find(name)
	if p == nil {
		return false
	}
	w.accounts[p.ID].Muted = until
	w.keep("accounts", p.ID, "")
	return true
}

// Grant gives goods to a player (support, tests); they are booked like everything else.
func (w *World) Grant(name string, s Stock, u Units) bool {
	w.lock()
	defer w.unlock()
	p := w.find(name)
	if p == nil {
		return false
	}
	for r := range s {
		if s[r] < 0 {
			return false
		}
	}
	w.settle(p, w.now)
	before := stage(p)
	p.Stock.Add(&s)
	p.In.Add(&s)
	p.Faith += s[rules.Faith]
	p.Army.Add(&u)
	p.Made.Add(&u)
	w.staged(p, before)
	w.touch(p)
	return true
}

// Raise sets buildings to at least a level (support, tests).
func (w *World) Raise(name string, levels map[string]int) bool {
	w.lock()
	defer w.unlock()
	p := w.find(name)
	if p == nil {
		return false
	}
	w.settle(p, w.now)
	before, was := stage(p), w.speeds(p)
	for id, l := range levels {
		if b := rules.R.Buildings[id]; b != nil && (b.Domain == "" || b.Domain == p.Domain) {
			p.B[id] = max(p.B[id], min(l, rules.R.MaxLevel))
			for i, j := range p.Build { // not to be built back down
				if j.ID == id {
					p.Build = append(p.Build[:i], p.Build[i+1:]...)
					break
				}
			}
		}
	}
	w.rebase(p, was)
	w.staged(p, before)
	w.touch(p)
	return true
}

// Reports lists what players complained about, newest last.
func (w *World) Reports() []map[string]any {
	w.lock()
	defer w.unlock()
	out := []map[string]any{}
	for _, r := range w.reports {
		n := w.nameList([]int64{r.By, r.About})
		out = append(out, map[string]any{"id": r.ID, "at": r.At, "by": n[r.By], "about": n[r.About], "why": r.Why, "text": r.Text})
	}
	return out
}

// CloseReport takes a complaint off the list.
func (w *World) CloseReport(id int64) bool {
	w.lock()
	defer w.unlock()
	if w.reports[id] == nil {
		return false
	}
	delete(w.reports, id)
	w.drop("reports", id, "")
	return true
}

// Sizes for the metrics.
type Sizes struct {
	Accounts, Players, Marches, Alliances, Watching, Timers, Mails int
	Day                                                            int
	Stats                                                          Stats
	Stock                                                          Stock
}

// Sizes counts things. It is cheap enough for a scrape every few seconds.
func (w *World) Sizes() Sizes {
	w.mu.Lock()
	defer w.mu.Unlock()
	s := Sizes{Accounts: len(w.accounts), Players: len(w.players), Marches: len(w.marches), Alliances: len(w.allies),
		Watching: len(w.watch), Timers: len(w.timers), Day: w.day(), Stats: w.Stats}
	for _, p := range w.players {
		s.Mails += len(p.mails)
		s.Stock.Add(&p.Stock)
	}
	w.Stats.MaxHold = 0
	return s
}
