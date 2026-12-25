package sim

import (
	"bytes"
	"encoding/json"
	"math"
	"slices"
	"strconv"
	"time"

	"godseed/server/rules"
	"godseed/server/worldmap"
)

func itoa(n int64) string { return strconv.FormatInt(n, 10) }

// The world is seen in chunks of 32 x 32 tiles: chunk = ((r + 256) / 32) * 17 + (q + 256) / 32.
const (
	chunkSide = 17
	NChunks   = chunkSide * chunkSide
	MaxSubs   = 36
)

func (w *World) chunkOf(h Hex) int {
	return (int(h.R)+w.Map.Rad)>>5*chunkSide + (int(h.Q)+w.Map.Rad)>>5
}

// chunk is what stands in one of them. Ver counts its published changes; delta is the last one.
type chunk struct {
	Ver    uint32
	cities map[int64]bool // changed since the last publication
	left   map[int64]bool
	sites  map[int]bool
	delta  json.RawMessage
	has    map[int64]bool // cities here
	worn   map[int]bool   // sites here that are not as the season began
}

// Watcher is one signed-in phone as the world sees it. Send must not block: it is called under the world's lock.
type Watcher struct {
	Player int64
	Send   func(kind string, data json.RawMessage)

	subs  map[int]uint32 // chunk -> version the phone has (0 = nothing yet)
	seen  map[int64]uint32
	me    map[string][]byte
	fresh time.Time
	world bool // it shows the world chat now
	quiet bool // the phone is away for a moment: no map, the rest is kept for it
}

// Quiet stops the map for a phone that lost its connection. Rewatch starts it again.
func (w *World) Quiet(x *Watcher) {
	w.lock()
	x.quiet = true
	w.unlock()
}

// Watch adds a phone. A second one for the same player takes the first one's place.
func (w *World) Watch(player int64, send func(string, json.RawMessage)) *Watcher {
	x := &Watcher{Player: player, Send: send, subs: map[int]uint32{}, seen: map[int64]uint32{}, me: map[string][]byte{}}
	w.lock()
	defer w.unlock()
	w.watch[player] = x
	return x
}

// Rewatch puts a phone that came back in place again: it first gets everything about itself that changed.
func (w *World) Rewatch(x *Watcher, all bool) {
	w.lock()
	defer w.unlock()
	w.watch[x.Player] = x
	x.quiet = false
	if all {
		x.me = map[string][]byte{}
		x.seen = map[int64]uint32{}
		x.subs = map[int]uint32{}
	}
	w.meDue[x.Player] = true
}

// Unwatch forgets a phone.
func (w *World) Unwatch(x *Watcher) {
	w.lock()
	defer w.unlock()
	if w.watch[x.Player] == x {
		delete(w.watch, x.Player)
	}
	if p := w.players[x.Player]; p != nil {
		p.Seen = w.now
		w.keep("players", p.ID, "")
	}
}

func (w *World) push(player int64, kind string, data any) {
	if x := w.watch[player]; x != nil {
		raw, _ := json.Marshal(data)
		x.Send(kind, raw)
	}
}

func (w *World) toAll(kind string, data any) {
	raw, _ := json.Marshal(data)
	for _, x := range w.watch {
		x.Send(kind, raw)
	}
}

// Notice sends a line from the operators to everybody.
func (w *World) Notice(text string) {
	w.lock()
	defer w.unlock()
	w.toAll("notice", map[string]any{"text": text})
}

// ------------------------------------------------------------------------------------------------ yourself

// flushMe sends every phone the parts of its own state that changed.
func (w *World) flushMe() {
	for id := range w.meDue {
		if x := w.watch[id]; x != nil {
			w.sendMe(x)
		}
	}
	clear(w.meDue)
}

func (w *World) sendMe(x *Watcher) {
	p := w.players[x.Player]
	if p == nil {
		return
	}
	var out bytes.Buffer
	out.WriteByte('{')
	for _, s := range w.me(p) {
		raw, err := json.Marshal(s.v)
		if err != nil {
			continue
		}
		news := raw
		if st, ok := s.v.(stockView); ok { // that time went on is no news: the phone works out upkeep by itself
			st.At = 0
			news, _ = json.Marshal(st)
		}
		if bytes.Equal(x.me[s.k], news) {
			continue
		}
		x.me[s.k] = news
		if out.Len() > 1 {
			out.WriteByte(',')
		}
		out.WriteString(`"` + s.k + `":`)
		out.Write(raw)
	}
	if out.Len() == 1 {
		return
	}
	out.WriteByte('}')
	x.Send("me", out.Bytes())
}

type stockView struct {
	At       int64 `json:"at"`
	Have     Stock `json:"have"`
	Upkeep   int64 `json:"upkeep"`
	Starving bool  `json:"starving"`
}

type section struct {
	k string
	v any
}

func jobView(j *Job) map[string]any {
	v := map[string]any{"id": j.ID, "to": j.To, "start": j.Start, "end": j.End, "total": j.Total}
	if j.Ask {
		v["helps"] = len(j.By)
		v["asked"] = true
	}
	return v
}

// me is everything a player knows about their own city, in sections: a section is sent again when it changed.
func (w *World) me(p *Player) []section {
	builds := []any{}
	for _, j := range p.Build {
		builds = append(builds, jobView(j))
	}
	var study any
	if p.Study != nil {
		study = jobView(p.Study)
	}
	trains := []any{}
	at := p.TrainAt
	for i, b := range p.Train {
		u := w.unitTime(p, b)
		if i > 0 {
			at += u
		}
		trains = append(trains, map[string]any{"type": rules.R.Order[b.T], "n": b.N, "next": at, "unit": u, "end": at + (b.N-1)*u})
		at += (b.N - 1) * u
	}
	prod := map[string]any{}
	for id, pr := range p.Prod {
		prod[id] = []any{math.Round(pr.Amt*1000) / 1000, pr.At, math.Round(pr.Rate*60000*1000) / 1000, pr.Cap}
	}
	marches := []any{}
	for _, m := range w.owned(p) {
		v := w.marchView(m)
		v["units"], v["carry"], v["god"], v["champion"] = m.Units, m.cargo(), m.God, m.Champ
		v["to"] = map[string]any{"q": m.To.Q, "r": m.To.R, "site": m.Site, "city": m.Player}
		marches = append(marches, v)
	}
	guests := []any{}
	for _, g := range w.guards(p) {
		guests = append(guests, map[string]any{"march": g.ID, "by": g.Owner, "name": w.players[g.Owner].Name, "units": g.Units})
	}
	st := stage(p)
	next := int64(0)
	if st < 4 {
		next = rules.R.StageFaith[st+1]
	}
	ally := map[string]any(nil)
	if a := w.allies[p.Ally]; a != nil {
		_, open := w.openHelp(p)
		ally = map[string]any{"id": a.ID, "name": a.Name, "tag": a.Tag, "rank": a.Members[p.ID].Rank, "size": len(a.Members), "help": len(open)}
		if a.Members[p.ID].Rank >= rankOffice {
			ally["asks"] = len(a.Asks)
		}
	}
	powers, effects := w.divineViews(p)
	last := int64(0)
	if n := len(p.mails); n > 0 {
		last = p.mails[n-1].ID
	}
	return []section{
		{"who", map[string]any{"id": p.ID, "name": p.Name, "domain": p.Domain, "q": p.Pos.Q, "r": p.Pos.R, "born": p.Born, "shield": p.Shield, "sacked": p.Sacked && p.Shield > w.now, "bot": p.Bot}},
		{"god", map[string]any{"stage": st, "faith": p.Faith, "next": next, "wounded": p.Wound, "out": p.GodOut, "rest": p.GodRest, "double": w.lateFaith(p) > 1}},
		{"power", w.power(p)},
		{"aspects", map[string]any{"picks": p.Aspects, "body": p.body(), "holds": p.BodySet, "rebirths": rules.R.Gods.Rebirths - p.Reborn}},
		{"powers", powers},
		{"effects", effects},
		{"champions", w.champView(p)},
		{"lead", p.Lead},
		{"stock", stockView{p.At, p.Stock, w.upkeep(p), p.Starve != 0}},
		{"prod", prod},
		{"levels", p.B},
		{"build", builds},
		{"tech", p.Tech},
		{"study", study},
		{"army", p.Army},
		{"wounded", map[string]any{"units": p.Hurt, "next": p.HealAt}},
		{"train", trains},
		{"marches", marches},
		{"guests", guests},
		{"incoming", w.incoming(p)},
		{"rallies", w.rallyViews(p)},
		{"way", uint32(w.gaps(p))},
		{"fame", map[string]any{"keeper": keeperLevel(p), "earned": p.Keeper, "titles": append([]Title{}, p.Titles...), "pantheon": append([]God{}, p.Pantheon...)}},
		{"limits", map[string]any{"slots": marchSlots(p), "march": marchCap(p), "beds": bedsAll(p), "builders": w.builders(p),
			"protected": protected(p), "guests": embassy(p), "rally": rallyRoom(p), "sanctum": min(rules.R.MaxLevel, 5*(st+1)), "ichor_minutes": w.ichorLeft(p)}},
		{"rites", w.ritesView(p)},
		{"pass", map[string]any{"points": p.Pass, "step": w.passStep(p), "got": append([]string{}, p.PassGot...), "bought": p.PassFor == w.m.Season}},
		{"shop", w.shopView(p)},
		{"ally", ally},
		{"mail", map[string]any{"unread": unread(p), "last": last}},
	}
}

// cargo is everything a march has with it, plus what it is loading.
func (m *March) cargo() Stock {
	s := m.Loot
	s.Add(&m.Spoil)
	s.Add(&m.Take)
	return s
}

func (w *World) owned(p *Player) []*March {
	out := make([]*March, 0, 5)
	for _, m := range w.byOwner[p.ID] {
		out = append(out, m)
	}
	sortMarches(out)
	return out
}

// incoming are the attacks the Watchtower sees.
func (w *World) incoming(p *Player) []any {
	out := []any{}
	var l []*March
	for _, m := range w.marches {
		at, ok := m.strikes()
		if !ok || at-w.now > warning(p) {
			continue
		}
		if m.Player == p.ID || m.Player == 0 && p.Ally != 0 && w.heldBy(m.Site) == p.Ally {
			l = append(l, m)
		}
	}
	if p.Swarm > w.now && p.Swarm-w.now <= warning(p) && p.Shield < p.Swarm {
		out = append(out, map[string]any{"march": 0, "by": 0, "name": "", "end": p.Swarm, "size": 3, "hollow": true})
	}
	sortMarches(l)
	for _, m := range l {
		o := w.players[m.Owner]
		at, _ := m.strikes()
		v := map[string]any{"march": m.ID, "by": o.ID, "name": o.Name, "end": at, "size": sizeClass(m)}
		if m.Player == 0 {
			v["site"] = m.Site
		}
		if m.Kind == Rally {
			v["rally"] = true
			if m.Phase == Calling {
				v["leaves"] = m.End
			}
		}
		out = append(out, v)
	}
	return out
}

// sizeClass is what can be seen of a foreign march: 0 a handful (under 25), 1 under 100, 2 under 250, 3 more.
func sizeClass(m *March) int {
	n := rallySize(m)
	switch {
	case n < 25:
		return 0
	case n < 100:
		return 1
	case n < 250:
		return 2
	}
	return 3
}

// ------------------------------------------------------------------------------------------------ the map

func domainIndex(d string) int { return slices.Index(rules.R.Domains, d) }

// cityView is a city as everybody sees it.
func (w *World) cityView(p *Player) map[string]any {
	v := map[string]any{"i": p.ID, "n": p.Name, "d": domainIndex(p.Domain), "q": p.Pos.Q, "r": p.Pos.R, "s": stage(p), "p": w.power(p)}
	if p.Shield > w.now {
		v["w"] = p.Shield
	}
	if a := w.allies[p.Ally]; a != nil {
		v["a"], v["t"] = a.ID, a.Tag
	}
	if p.Bot {
		v["b"] = 1
	}
	if stage(p) >= 2 {
		v["y"] = p.Body
	}
	if l := p.worn(false); len(l) > 0 {
		v["l"] = l
	}
	return v
}

func (w *World) chunk(i int) *chunk {
	c := &w.chunks[i]
	if c.has == nil {
		c.Ver, c.has, c.worn = 1, map[int64]bool{}, map[int]bool{}
		c.cities, c.left, c.sites = map[int64]bool{}, map[int64]bool{}, map[int]bool{}
	}
	return c
}

func (w *World) cityChanged(p *Player) {
	c := w.chunk(w.chunkOf(p.Pos))
	c.has[p.ID], c.cities[p.ID] = true, true
	delete(c.left, p.ID)
}

func (w *World) cityGone(p *Player) {
	c := w.chunk(w.chunkOf(p.Pos))
	delete(c.has, p.ID)
	delete(c.cities, p.ID)
	c.left[p.ID] = true
}

func (w *World) siteChanged(id int) {
	c := w.chunk(w.chunkOf(w.Map.Sites[id].Pos))
	c.sites[id] = true
	if w.sites[id] != nil {
		c.worn[id] = true
	} else {
		delete(c.worn, id)
	}
	w.keep("sites", int64(id), "")
}

func (w *World) sitesView(ids map[int]bool) [][3]int64 {
	out := make([][3]int64, 0, len(ids))
	for id := range ids {
		if w.placeName(id) != "" {
			continue
		}
		s := w.siteState(id)
		out = append(out, [3]int64{int64(id), s.Left, s.Back})
	}
	slices.SortFunc(out, func(a, b [3]int64) int { return int(a[0] - b[0]) })
	return out
}

func (w *World) placesView(ids map[int]bool) []any {
	var l []int
	for id := range ids {
		if w.placeName(id) != "" {
			l = append(l, id)
		}
	}
	slices.Sort(l)
	out := make([]any, 0, len(l))
	for _, id := range l {
		out = append(out, w.placeView(id))
	}
	return out
}

func (w *World) citiesView(ids map[int64]bool) []any {
	l := make([]int64, 0, len(ids))
	for id := range ids {
		l = append(l, id)
	}
	slices.Sort(l)
	out := make([]any, 0, len(l))
	for _, id := range l {
		if p := w.players[id]; p != nil {
			out = append(out, w.cityView(p))
		}
	}
	return out
}

// publish closes the second for every chunk that changed.
func (w *World) publish() {
	for i := range w.chunks {
		c := &w.chunks[i]
		if len(c.cities)+len(c.left)+len(c.sites) == 0 {
			continue
		}
		gone := make([]int64, 0, len(c.left))
		for id := range c.left {
			gone = append(gone, id)
		}
		slices.Sort(gone)
		c.Ver++
		v := map[string]any{"c": i, "v": c.Ver}
		if len(c.cities) > 0 {
			v["cities"] = w.citiesView(c.cities)
		}
		if len(gone) > 0 {
			v["gone"] = gone
		}
		if len(c.sites) > 0 {
			if l := w.sitesView(c.sites); len(l) > 0 {
				v["sites"] = l
			}
			if l := w.placesView(c.sites); len(l) > 0 {
				v["places"] = l
			}
		}
		c.delta, _ = json.Marshal(v)
		clear(c.cities)
		clear(c.left)
		clear(c.sites)
	}
	for i := range w.grid {
		w.grid[i] = w.grid[i][:0]
	}
	for _, m := range w.marches {
		switch m.Phase {
		case Camped, Calling, Waiting, Riding: // in a city, or seen as the rally
			continue
		}
		q, r := w.pos(m)
		h := hexRound(q, r)
		if w.Map.Inside(h) {
			i := w.chunkOf(h)
			w.grid[i] = append(w.grid[i], m)
		}
	}
}

func hexRound(q, r float64) Hex { return worldmap.H(int(math.Round(q)), int(math.Round(r))) }

func (w *World) snapshot(i int) json.RawMessage {
	c := w.chunk(i)
	v := map[string]any{"c": i, "v": c.Ver, "full": true, "cities": w.citiesView(c.has), "sites": w.sitesView(c.worn)}
	if l := w.placesView(c.worn); len(l) > 0 {
		v["places"] = l
	}
	raw, _ := json.Marshal(v)
	return raw
}

// marchView is a march as others see it: way, start and end, whose it is and roughly how big. Phase "work" stands
// still at the end of the way.
func (w *World) marchView(m *March) map[string]any {
	path := make([]int32, 0, 3*len(m.Path))
	for _, p := range m.Path {
		path = append(path, int32(p.H.Q), int32(p.H.R), p.C)
	}
	v := map[string]any{"i": m.ID, "o": m.Owner, "k": m.Kind, "ph": m.Phase, "p": path, "s": m.Start, "e": m.End, "z": sizeClass(m)}
	if p := w.players[m.Owner]; p != nil {
		v["n"], v["d"] = p.Name, domainIndex(p.Domain)
		if l := p.worn(true); len(l) > 0 {
			v["l"] = l
		}
		if a := w.allies[p.Ally]; a != nil {
			v["a"], v["t"] = a.ID, a.Tag
		}
	}
	if m.God {
		v["g"] = 1
	}
	return v
}

type eye struct {
	h   Hex
	rad int
}

func citySight(p *Player) int { return rules.O.CitySight + rules.O.CitySightLv*p.B["watchtower"] }

// eyes are the places a player sees marches from: the own city and marches, and the cities of the alliance (until
// alliances have territory of their own).
func (w *World) eyes(p *Player) []eye {
	out := []eye{{h: p.Pos, rad: citySight(p)}}
	for _, m := range w.byOwner[p.ID] {
		q, r := w.pos(m)
		rad := rules.O.MarchSight
		if m.Kind == Scout {
			rad = rules.O.ScoutSight
		}
		out = append(out, eye{h: hexRound(q, r), rad: rad})
	}
	if a := w.allies[p.Ally]; a != nil {
		for id := range a.Members {
			if o := w.players[id]; o != nil && id != p.ID {
				out = append(out, eye{h: o.Pos, rad: citySight(o)})
			}
		}
		w.eachPlace(func(i int, s *SiteState) {
			if s != nil && s.Ally == a.ID {
				out = append(out, eye{h: w.Map.Sites[i].Pos, rad: rules.O.PlaceSight})
			}
		})
	}
	return out
}

// look brings one phone's picture of the map up to date.
func (w *World) look(x *Watcher) {
	p := w.players[x.Player]
	if p == nil {
		return
	}
	var land []json.RawMessage
	ids := make([]int, 0, len(x.subs))
	for i := range x.subs {
		ids = append(ids, i)
	}
	slices.Sort(ids)
	for _, i := range ids {
		c := w.chunk(i)
		switch have := x.subs[i]; {
		case have == c.Ver:
			continue
		case have != 0 && have == c.Ver-1 && c.delta != nil:
			land = append(land, c.delta)
		default:
			land = append(land, w.snapshot(i))
		}
		x.subs[i] = c.Ver
	}
	var marches []any
	now := map[int64]bool{}
	if len(ids) > 0 {
		eyes := w.eyes(p)
		for _, i := range ids {
			for _, m := range w.grid[i] {
				if m.Owner == p.ID || w.marches[m.ID] != m {
					continue
				}
				q, r := w.pos(m)
				h := hexRound(q, r)
				for _, e := range eyes {
					if worldmap.Dist(h, e.h) <= e.rad {
						now[m.ID] = true
						if x.seen[m.ID] != m.Ver {
							x.seen[m.ID] = m.Ver
							marches = append(marches, w.marchView(m))
						}
						break
					}
				}
			}
		}
	}
	var gone []int64
	for id := range x.seen {
		if !now[id] {
			gone = append(gone, id)
			delete(x.seen, id)
		}
	}
	if len(land)+len(marches)+len(gone) == 0 {
		return
	}
	v := map[string]any{}
	if len(land) > 0 {
		v["chunks"] = land
	}
	if len(marches) > 0 {
		v["marches"] = marches
	}
	if len(gone) > 0 {
		slices.Sort(gone)
		v["lost"] = gone
	}
	raw, _ := json.Marshal(v)
	x.Send("map", raw)
}

// Look runs the map for the phones whose turn it is: call it ten times a second with 0..9. Every phone gets one
// message a second at most, and the lock is never held for all of them at once.
func (w *World) Look(slice int, real time.Time) {
	t := time.Now()
	w.lock()
	defer w.unlock()
	if slice == 0 {
		w.publish()
		if rules.R.PhaseOf(w.day()) == "ascension" && (real.Sub(w.stoodAt) > time.Minute || w.held != w.stood && real.Sub(w.stoodAt) > 5*time.Second) {
			w.stoodAt, w.stood = real, w.held
			w.toAll("standings", w.standingsView())
		}
	}
	for id, x := range w.watch {
		if int(id%10) != slice || x.quiet {
			continue
		}
		w.look(x)
		if real.Sub(x.fresh) > 15*time.Second { // now and then the city by itself: training, healing, upkeep
			x.fresh = real
			if p := w.players[id]; p != nil {
				w.settle(p, w.now)
				if p.titheOn(w.now) { // the Tithe's collectors, while the game is open
					w.payTithe(p)
					cCollect(w, p, &inID{})
					w.touch(p)
				}
				w.sendMe(x)
			}
		}
	}
	w.Stats.MaxHold = max(w.Stats.MaxHold, time.Since(t))
}

func (w *World) seasonView() map[string]any {
	d := w.day()
	return map[string]any{"season": w.m.Season, "day": min(d, rules.R.Season.Length), "phase": rules.R.PhaseOf(d), "begin": w.m.Begin, "next": w.nextDay(),
		"age": rules.R.Season.AgeOrder[(w.m.Season-1)%len(rules.R.Season.AgeOrder)], "open": uint32(w.gaps(nil))}
}

// overviewView is the whole world at a glance: five numbers a city, [id, q, r, domain + 8 * stage, alliance]. It is made at
// most every ten seconds, however many ask.
func (w *World) overviewView() json.RawMessage {
	real := w.cfg.Clock().UnixMilli()
	if w.overview != nil && real-w.overAt < 10000 && real >= w.overAt {
		return w.overview
	}
	ids := make([]int64, 0, len(w.players))
	for id := range w.players {
		ids = append(ids, id)
	}
	slices.Sort(ids)
	flat := make([]int64, 0, 5*len(ids))
	tags := map[int64]string{}
	for _, id := range ids {
		p := w.players[id]
		flat = append(flat, id, int64(p.Pos.Q), int64(p.Pos.R), int64(domainIndex(p.Domain)+8*stage(p)), p.Ally)
	}
	for id, a := range w.allies {
		tags[id] = a.Tag
	}
	places := []int64{}
	w.eachPlace(func(i int, s *SiteState) {
		if s != nil && s.Ally != 0 {
			places = append(places, int64(i), s.Ally)
		}
	})
	w.overview, _ = json.Marshal(map[string]any{"cities": flat, "tags": tags, "places": places})
	w.overAt = real
	return w.overview
}
