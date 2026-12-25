package sim

import (
	"encoding/json"
	"slices"
	"sort"

	"godseed/server/names"
	"godseed/server/rules"
)

func sortMarches(l []*March) { sort.Slice(l, func(i, j int) bool { return l[i].ID < l[j].ID }) }

// ------------------------------------------------------------------------------------------------ mail

// mail puts a report into a mailbox. who are the players it names (by id: a deleted account leaves no name behind).
func (w *World) mail(p *Player, kind string, who []int64, data any) {
	raw, _ := json.Marshal(data)
	m := &Mail{ID: w.id(), Owner: p.ID, At: w.cfg.Clock().Unix(), Kind: kind, Who: who, Data: raw}
	p.mails = append(p.mails, m)
	w.keepExtra("mails", m.ID, m)
	for len(p.mails) > rules.R.World.MailKeep {
		i := max(0, slices.IndexFunc(p.mails, func(o *Mail) bool { return o.Kind == "hunt" })) // hunts make room first
		w.dropExtra("mails", p.mails[i].ID)
		p.mails = slices.Delete(p.mails, i, i+1)
	}
	w.meDue[p.ID] = true
	w.push(p.ID, "mail", w.mailView(m))
}

func (w *World) mailView(m *Mail) map[string]any {
	v := map[string]any{"i": m.ID, "at": m.At, "k": m.Kind, "r": m.Read, "d": m.Data}
	if len(m.Who) > 0 {
		v["names"] = w.nameList(m.Who)
	}
	return v
}

func (w *World) nameList(ids []int64) map[int64]string {
	out := map[int64]string{}
	for _, id := range ids {
		if p := w.players[id]; p != nil {
			out[id] = p.Name
		}
	}
	return out
}

func unread(p *Player) (n int) {
	for _, m := range p.mails {
		if !m.Read {
			n++
		}
	}
	return
}

// ------------------------------------------------------------------------------------------------ alliances

const (
	rankNew    = 1
	rankOffice = 4 // Hierophants accept and send away
	rankLead   = 5
)

func (w *World) enter(a *Alliance, p *Player, rank int) {
	a.Members[p.ID] = &Member{rank, w.cfg.Clock().Unix(), w.now}
	for _, o := range w.allies {
		if _, ok := o.Asks[p.ID]; ok {
			delete(o.Asks, p.ID)
			w.keep("alliances", o.ID, "")
		}
	}
	p.Ally = a.ID
	w.keep("alliances", a.ID, "")
	w.cityChanged(p)
	w.touch(p)
	w.toAllyMe(a)
}

func (w *World) toAllyMe(a *Alliance) {
	for id := range a.Members {
		w.meDue[id] = true
	}
}

// leave takes a player out of an alliance. Troops lent in either direction go home; the last one out closes it.
func (w *World) leave(a *Alliance, p *Player) {
	was := a.Members[p.ID]
	delete(a.Members, p.ID)
	p.Ally = 0
	for _, m := range w.guards(p) {
		w.sendHome(m, 0)
	}
	for _, m := range w.owned(p) {
		switch {
		case m.Phase == Camped, m.Kind == Join && (m.Phase == Outward || m.Phase == Waiting):
			w.sendHome(m, 0)
		case m.Kind == Rally && m.Phase == Calling:
			w.turnBack(m, "cancelled")
		}
	}
	for _, j := range append(slices.Clone(p.Build), p.Study) {
		if j != nil {
			j.Ask = false
		}
	}
	w.cityChanged(p)
	w.keep("players", p.ID, "")
	w.meDue[p.ID] = true
	if len(a.Members) == 0 {
		w.eachPlace(func(i int, s *SiteState) {
			if s != nil && s.Ally == a.ID {
				w.free(i, 0)
			}
		})
		delete(w.allies, a.ID)
		delete(w.tags, names.Fold(a.Name))
		delete(w.tags, "#"+names.Fold(a.Tag))
		w.drop("alliances", a.ID, "")
		for _, c := range w.chats[allyChan(a.ID)] {
			w.dropExtra("chats", c.ID)
		}
		delete(w.chats, allyChan(a.ID))
		return
	}
	if was != nil && was.Rank == rankLead { // the highest and longest-serving member takes over
		var next int64
		for _, id := range w.memberIDs(a) {
			m, n := a.Members[id], a.Members[next]
			if n == nil || m.Rank > n.Rank || m.Rank == n.Rank && m.At < n.At {
				next = id
			}
		}
		a.Members[next].Rank = rankLead
	}
	w.keep("alliances", a.ID, "")
	w.toAllyMe(a)
}

func (w *World) memberIDs(a *Alliance) []int64 {
	out := make([]int64, 0, len(a.Members))
	for id := range a.Members {
		out = append(out, id)
	}
	slices.Sort(out)
	return out
}

// openHelp lists the timers of an alliance that p can still help with.
func (w *World) openHelp(p *Player) (out []*Player, jobs []*Job) {
	a := w.allies[p.Ally]
	if a == nil {
		return
	}
	for _, id := range w.memberIDs(a) {
		o := w.players[id]
		if o == nil || id == p.ID {
			continue
		}
		for _, j := range append(slices.Clone(o.Build), o.Study) {
			if j != nil && j.Ask && len(j.By) < rules.O.HelpMax && !slices.Contains(j.By, p.ID) {
				out, jobs = append(out, o), append(jobs, j)
			}
		}
	}
	return
}

// ------------------------------------------------------------------------------------------------ chat

func allyChan(id int64) string { return "ally:" + itoa(id) }

func (w *World) say(p *Player, channel, text string) *ChatMsg {
	text, _ = w.cfg.Filter.Clean(text)
	m := &ChatMsg{ID: w.id(), Chan: channel, From: p.ID, At: w.cfg.Clock().Unix(), Text: text}
	l := append(w.chats[channel], m)
	w.keepExtra("chats", m.ID, m)
	old := m.At - int64(rules.O.ChatDays)*86400
	for len(l) > rules.O.ChatKeep || len(l) > 0 && l[0].At < old {
		w.dropExtra("chats", l[0].ID)
		l = l[1:]
	}
	w.chats[channel] = l
	raw, _ := json.Marshal(w.chatView(m))
	for id, x := range w.watch {
		o := w.players[id]
		if o == nil || channel == "world" && !x.world || channel != "world" && o.Ally != p.Ally || slices.Contains(o.Block, p.ID) {
			continue
		}
		x.Send("chat", raw)
	}
	return m
}

func (w *World) chatView(m *ChatMsg) map[string]any {
	v := map[string]any{"i": m.ID, "c": "world", "f": m.From, "at": m.At, "t": m.Text}
	if m.Chan != "world" {
		v["c"] = "ally"
	}
	if p := w.players[m.From]; p != nil {
		v["n"] = p.Name
		if a := w.allies[p.Ally]; a != nil {
			v["tag"] = a.Tag
		}
	}
	return v
}
