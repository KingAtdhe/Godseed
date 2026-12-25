package sim

import (
	"container/heap"
	"encoding/json"
	"errors"
	"fmt"
	"log/slog"
	"math"
	"slices"
	"sort"
	"sync"
	"time"

	"godseed/server/names"
	"godseed/server/rules"
	"godseed/server/store"
	"godseed/server/worldmap"
)

const (
	day     = 86400 * 1000
	maxAway = 7 * day // the longest time that is made up for after a restart
)

// Keeper takes batches of changes for safe keeping (store.Store, or nothing in tests).
type Keeper interface {
	Append(*store.Batch) error
}

// Config of a world.
type Config struct {
	Seed   uint64
	Speed  float64          // world seconds a real second (1; more for tests)
	Filter names.Filter     // chat and names
	Clock  func() time.Time // real time; tests set their own
	Shop   bool             // purchases can be checked here
	Map    *worldmap.Map    // land made before (tests); nil = from the seed
}

// World is one world. All exported methods are safe to call from any goroutine.
type World struct {
	Map  *worldmap.Map
	land []byte

	mu  sync.Mutex
	cfg Config
	m   meta
	now int64 // world time everything has been played up to

	anchorReal  time.Time // the clock: world time = anchorWorld + (real - anchorReal) * speed
	anchorWorld int64

	accounts map[int64]*Account
	byKey    map[string]int64
	players  map[int64]*Player
	names    map[string]int64 // folded name -> player
	marches  map[int64]*March
	byOwner  map[int64]map[int64]*March
	rallies  map[int64]*March // Kind Rally, from the call to the way back
	sites    map[int]*SiteState
	posts    map[int]map[int64]*March // garrisons of places
	held     int64                    // rises when a place changes hands
	stood    int64                    // held, when the standings were last sent
	stoodAt  time.Time
	allies   map[int64]*Alliance
	tags     map[string]int64 // folded tag or name -> alliance
	chats    map[string][]*ChatMsg
	reports  map[int64]*Report
	records  map[int]*Record
	bought   map[int64]*Purchase
	tokens   map[string]*Purchase // by the hash of the token

	cityAt  map[Hex]int64
	sectorN [6]int
	spots   [6][]Hex
	cursor  [6]int

	timers timerHeap
	watch  map[int64]*Watcher
	meDue  map[int64]bool
	chunks [NChunks]chunk
	grid   [NChunks][]*March

	overAt   int64 // real ms the overview was made
	overview json.RawMessage

	dirty    map[store.Key]bool
	extra    map[store.Key]any // mail and chat lines to be written
	gone     map[store.Key]bool
	landKept bool
	broken   error // the journal cannot be written: nothing may change any more

	// Counters for /metrics.
	Stats Stats
}

// Stats are plain numbers read under the lock.
type Stats struct {
	Battles, Rallies, Sieges, Marches, Timers, Commands, Refused, Replayed int64
	MaxHold                                                                time.Duration
}

type timer struct {
	at   int64
	kind uint8
	id   int64
}

const (
	tCity = iota
	tMarch
	tSite
	tWarn
	tDay
	tSwarm
	tTide
)

type timerHeap []timer

func (h timerHeap) Len() int { return len(h) }
func (h timerHeap) Less(i, j int) bool {
	a, b := h[i], h[j]
	if a.at != b.at {
		return a.at < b.at
	}
	if a.kind != b.kind {
		return a.kind < b.kind
	}
	return a.id < b.id
}
func (h timerHeap) Swap(i, j int) { h[i], h[j] = h[j], h[i] }
func (h *timerHeap) Push(x any)   { *h = append(*h, x.(timer)) }
func (h *timerHeap) Pop() any {
	o := *h
	x := o[len(o)-1]
	*h = o[:len(o)-1]
	return x
}

func (w *World) at(t int64, kind uint8, id int64) { heap.Push(&w.timers, timer{t, kind, id}) }

// New opens a world: from a stored state, or a fresh one when the state is empty.
func New(cfg Config, st store.State) (*World, error) {
	if cfg.Speed <= 0 {
		cfg.Speed = 1
	}
	if cfg.Filter == nil {
		cfg.Filter = names.NewWords("")
	}
	if cfg.Clock == nil {
		cfg.Clock = time.Now
	}
	w := &World{cfg: cfg, accounts: map[int64]*Account{}, byKey: map[string]int64{}, players: map[int64]*Player{},
		names: map[string]int64{}, marches: map[int64]*March{}, byOwner: map[int64]map[int64]*March{}, rallies: map[int64]*March{}, posts: map[int]map[int64]*March{}, sites: map[int]*SiteState{},
		allies: map[int64]*Alliance{}, tags: map[string]int64{}, chats: map[string][]*ChatMsg{}, reports: map[int64]*Report{}, records: map[int]*Record{}, bought: map[int64]*Purchase{}, tokens: map[string]*Purchase{},
		cityAt: map[Hex]int64{}, watch: map[int64]*Watcher{}, meDue: map[int64]bool{}, extra: map[store.Key]any{}, dirty: map[store.Key]bool{}, gone: map[store.Key]bool{}}
	real := cfg.Clock()
	if raw, ok := st["world"][store.Key{Kind: "world", ID: 1}]; ok {
		if err := json.Unmarshal(raw, &w.m); err != nil {
			return nil, fmt.Errorf("world row: %w", err)
		}
		var land []byte
		if err := json.Unmarshal(st["world"][store.Key{Kind: "world", ID: 2}], &land); err != nil {
			return nil, fmt.Errorf("land row: %w", err)
		}
		m, err := worldmap.FromBundle(land)
		if err != nil {
			return nil, err
		}
		w.Map, w.land, w.landKept = m, land, true
		// time went on while the server was away; a clock set back never turns the world back
		away := max(0, real.UnixMilli()-w.m.Real)
		if away > maxAway { // a clock that is wrong by months must not end the season
			slog.Warn("the clock says the server was away for very long; only seven days are played", "days", away/day)
			away = maxAway
		}
		w.now = w.m.Now
		w.anchorReal, w.anchorWorld = real, w.m.Now+int64(float64(away)*w.m.Speed)
		if cfg.Speed != w.m.Speed {
			w.m.Speed = cfg.Speed
		}
	} else {
		if w.Map = cfg.Map; w.Map == nil {
			w.Map = worldmap.Generate(cfg.Seed)
		}
		w.land = w.Map.Bundle()
		w.m = meta{Seed: cfg.Seed, Hash: w.Map.Hash, Speed: cfg.Speed, Season: 1, NextID: 1000, Now: real.UnixMilli(), Real: real.UnixMilli()}
		w.m.Begin = w.m.Now
		w.now = w.m.Now
		w.anchorReal, w.anchorWorld = real, w.now
	}
	if err := w.load(st); err != nil {
		return nil, err
	}
	w.findSpots()
	w.at(w.nextDay(), tDay, 0)
	return w, nil
}

func (w *World) load(st store.State) error {
	each := func(kind string, f func(k store.Key, raw json.RawMessage) error) error {
		for k, raw := range st[kind] {
			if err := f(k, raw); err != nil {
				return fmt.Errorf("%s %d %s: %w", kind, k.ID, k.Sub, err)
			}
		}
		return nil
	}
	err := errors.Join(
		each("accounts", func(k store.Key, raw json.RawMessage) error {
			a := &Account{}
			if err := json.Unmarshal(raw, a); err != nil {
				return err
			}
			w.accounts[a.ID], w.byKey[a.Key] = a, a.ID
			return nil
		}),
		each("players", func(k store.Key, raw json.RawMessage) error {
			p := &Player{}
			if err := json.Unmarshal(raw, p); err != nil {
				return err
			}
			w.adopt(p)
			return nil
		}),
		each("marches", func(k store.Key, raw json.RawMessage) error {
			m := &March{}
			if err := json.Unmarshal(raw, m); err != nil {
				return err
			}
			if w.players[m.Owner] == nil {
				return errors.New("march without an owner")
			}
			w.addMarch(m)
			return nil
		}),
		each("sites", func(k store.Key, raw json.RawMessage) error {
			s := &SiteState{}
			if err := json.Unmarshal(raw, s); err != nil {
				return err
			}
			if k.ID < 0 || int(k.ID) >= len(w.Map.Sites) {
				return errors.New("no such site")
			}
			w.sites[int(k.ID)] = s
			w.chunk(w.chunkOf(w.Map.Sites[k.ID].Pos)).worn[int(k.ID)] = true
			if s.Back > 0 {
				w.at(s.Back, tSite, k.ID)
			}
			return nil
		}),
		each("alliances", func(k store.Key, raw json.RawMessage) error {
			a := &Alliance{}
			if err := json.Unmarshal(raw, a); err != nil {
				return err
			}
			if a.Asks == nil {
				a.Asks = map[int64]int64{}
			}
			w.allies[a.ID] = a
			w.tags[names.Fold(a.Name)], w.tags["#"+names.Fold(a.Tag)] = a.ID, a.ID
			return nil
		}),
		each("records", func(k store.Key, raw json.RawMessage) error {
			r := &Record{}
			w.records[int(k.ID)] = r
			return json.Unmarshal(raw, r)
		}),
		each("purchases", func(k store.Key, raw json.RawMessage) error {
			u := &Purchase{}
			err := json.Unmarshal(raw, u)
			w.bought[k.ID], w.tokens[u.Hash] = u, u
			return err
		}),
		each("reports", func(k store.Key, raw json.RawMessage) error {
			r := &Report{}
			w.reports[k.ID] = r
			return json.Unmarshal(raw, r)
		}),
		each("chats", func(k store.Key, raw json.RawMessage) error {
			c := &ChatMsg{}
			if err := json.Unmarshal(raw, c); err != nil {
				return err
			}
			w.chats[c.Chan] = append(w.chats[c.Chan], c)
			return nil
		}),
		each("mails", func(k store.Key, raw json.RawMessage) error {
			m := &Mail{}
			if err := json.Unmarshal(raw, m); err != nil {
				return err
			}
			if p := w.players[m.Owner]; p != nil {
				p.mails = append(p.mails, m)
			}
			return nil
		}),
		each("idem", func(k store.Key, raw json.RawMessage) error {
			i := &Idem{}
			if err := json.Unmarshal(raw, i); err != nil {
				return err
			}
			if p := w.players[k.ID]; p != nil {
				p.idem[k.Sub] = i
				p.keys = append(p.keys, k.Sub)
			}
			return nil
		}))
	if err != nil {
		return err
	}
	for _, m := range w.marches { // whoever is in a rally
		if m.Rally != 0 {
			if r := w.rallies[m.Rally]; r != nil {
				r.crew[m.ID] = m
			} else {
				return fmt.Errorf("march %d belongs to rally %d, which is not there", m.ID, m.Rally)
			}
		}
	}
	for _, c := range w.chats {
		sort.Slice(c, func(i, j int) bool { return c[i].ID < c[j].ID })
	}
	for _, p := range w.players {
		sort.Slice(p.mails, func(i, j int) bool { return p.mails[i].ID < p.mails[j].ID })
		sort.Slice(p.keys, func(i, j int) bool {
			a, b := p.idem[p.keys[i]], p.idem[p.keys[j]]
			return a.At < b.At || a.At == b.At && p.keys[i] < p.keys[j]
		})
		w.reschedule(p)
		if p.Swarm > 0 {
			w.at(p.Swarm, tSwarm, p.ID)
		}
	}
	if rules.R.PhaseOf(w.day()) == "tide" { // the raids of the rest of the day
		for t := w.dayStart(w.day()) + hour; t < w.nextDay(); t += int64(rules.R.Season.TideEvery * 1000) {
			if t > w.now {
				w.at(t, tTide, 0)
			}
		}
	}
	return nil
}

// adopt puts a player into the indexes.
func (w *World) adopt(p *Player) {
	p.idem, p.guard = map[string]*Idem{}, map[int64]*March{}
	p.ready()
	w.players[p.ID] = p
	w.names[names.Fold(p.Name)] = p.ID
	w.cityAt[p.Pos] = p.ID
	w.sectorN[worldmap.Sector(p.Pos)]++
	w.byOwner[p.ID] = map[int64]*March{}
	p.shown = w.power(p)
	w.cityChanged(p)
}

// Land is the downloadable land bundle.
func (w *World) Land() ([]byte, string) {
	w.mu.Lock()
	defer w.mu.Unlock()
	return w.land, w.Map.Hash
}

// PathStats counts path searches of the season: answered from the cache, and searched.
func (w *World) PathStats() (cached, searched int64) {
	w.mu.Lock()
	defer w.mu.Unlock()
	return w.Map.PathStats()
}

// ------------------------------------------------------------------------------------------------ time

func (w *World) worldNow() int64 {
	real := w.cfg.Clock()
	t := w.anchorWorld + int64(float64(real.Sub(w.anchorReal))/1e6*w.m.Speed)
	return max(t, w.now)
}

// SetSpeed changes how fast the world runs (admin, tests).
func (w *World) SetSpeed(s float64) {
	w.lock()
	defer w.unlock()
	w.anchorReal, w.anchorWorld = w.cfg.Clock(), w.now
	w.m.Speed = s
	w.keepMeta()
	w.toAll("clock", map[string]any{"world": w.now, "speed": s})
}

// Clock is the world's time and speed now.
func (w *World) Clock() (now int64, speed float64) {
	w.mu.Lock()
	defer w.mu.Unlock()
	return w.worldNow(), w.m.Speed
}

// SeasonView is the season for somebody who has no city yet.
func (w *World) SeasonView() any {
	w.lock()
	defer w.unlock()
	return w.seasonView()
}

func (w *World) day() int { return int((w.now-w.m.Begin)/day) + 1 }

func (w *World) nextDay() int64 { return w.m.Begin + int64(w.day())*day }

func (w *World) age() rules.Age {
	o := rules.R.Season.AgeOrder
	return rules.R.Season.Ages[o[(w.m.Season-1)%len(o)]]
}

// SetDay moves the season to a day by moving its beginning (admin, tests). Cities and marches are not aged by it.
func (w *World) SetDay(d int) {
	w.lock()
	defer w.unlock()
	w.score()
	w.m.Begin = w.now - int64(d-1)*day - 1
	w.keepMeta()
	w.at(w.nextDay(), tDay, 0)
	if rules.R.PhaseOf(d) == "tide" {
		w.callSwarms()
	}
	w.toAll("season", w.seasonView())
}

// ------------------------------------------------------------------------------------------------ the lock

// lock takes the world and plays everything that is due. Every entry point goes through it, so a command always
// meets a world in which the past has already happened.
func (w *World) lock() {
	w.mu.Lock()
	w.play(w.worldNow())
}

func (w *World) unlock() {
	w.flushMe()
	w.mu.Unlock()
}

// play runs the timer queue up to `to`, each entry at its own time.
func (w *World) play(to int64) {
	for len(w.timers) > 0 && w.timers[0].at <= to {
		t := heap.Pop(&w.timers).(timer)
		w.now = max(w.now, t.at)
		w.Stats.Timers++
		switch t.kind {
		case tCity:
			if p := w.players[t.id]; p != nil && p.wake == t.at {
				p.wake = 0
				w.settle(p, w.now)
				w.touch(p)
			}
		case tMarch:
			if m := w.marches[t.id]; m != nil && m.End == t.at && m.timed() {
				w.marchDue(m)
			}
		case tSite:
			if s := w.sites[int(t.id)]; s != nil && s.Back == t.at {
				delete(w.sites, int(t.id))
				w.siteChanged(int(t.id))
			}
		case tWarn:
			if m := w.marches[t.id]; m != nil {
				w.meDue[m.Player] = true
			}
		case tDay:
			if t.at == w.nextDay()-day { // not one left over from before SetDay
				w.at(w.nextDay(), tDay, 0)
				w.dawn()
				w.toAll("season", w.seasonView())
			}
		case tSwarm:
			if p := w.players[t.id]; p != nil && p.Swarm == t.at {
				w.swarmAt(p)
			}
		case tTide:
			w.tideAt()
		}
	}
	w.now = max(w.now, to)
}

// tidy throws away once a day what is too old to be kept: chat lines, answers to commands, accounts that never founded
// a city.
func (w *World) tidy() {
	now := w.cfg.Clock().Unix()
	for c, l := range w.chats {
		for len(l) > 0 && l[0].At < now-int64(rules.O.ChatDays)*86400 {
			w.dropExtra("chats", l[0].ID)
			l = l[1:]
		}
		w.chats[c] = l
	}
	for _, p := range w.players {
		for len(p.keys) > 0 && now-p.idem[p.keys[0]].At > int64(rules.O.IdemHours)*3600 {
			w.drop("idem", p.ID, p.keys[0])
			delete(p.idem, p.keys[0])
			p.keys = p.keys[1:]
		}
	}
	for id, a := range w.accounts {
		if w.players[id] == nil && w.watch[id] == nil && now-a.Created > 3*86400 {
			delete(w.accounts, id)
			delete(w.byKey, a.Key)
			w.drop("accounts", id, "")
		}
	}
}

// Tick plays what is due. The gate calls it many times a second.
func (w *World) Tick() {
	w.lock()
	w.unlock()
}

func (w *World) playerIDs() []int64 {
	out := make([]int64, 0, len(w.players))
	for id := range w.players {
		out = append(out, id)
	}
	slices.Sort(out)
	return out
}

// ------------------------------------------------------------------------------------------------ keeping

func (w *World) keep(kind string, id int64, sub string) {
	k := store.Key{Kind: kind, ID: id, Sub: sub}
	delete(w.gone, k)
	w.dirty[k] = true
}

func (w *World) drop(kind string, id int64, sub string) {
	k := store.Key{Kind: kind, ID: id, Sub: sub}
	delete(w.dirty, k)
	w.gone[k] = true
}

func (w *World) keepMeta() { w.keep("world", 1, "") }

func (w *World) id() int64 {
	w.m.NextID++
	return w.m.NextID
}

// Batch collects everything that changed since the last one: a picture taken in one moment. nil = nothing changed.
func (w *World) Batch() *store.Batch {
	w.lock()
	defer w.unlock()
	if len(w.dirty) == 0 && len(w.gone) == 0 && w.landKept {
		return nil
	}
	w.m.Now, w.m.Real = w.now, w.cfg.Clock().UnixMilli()
	w.keepMeta()
	b := &store.Batch{}
	put := func(k store.Key, v any) {
		raw, err := json.Marshal(v)
		if err != nil {
			panic(fmt.Sprintf("cannot store %v: %v", k, err))
		}
		if string(raw) == "null" { // gone in the meantime
			return
		}
		b.Puts = append(b.Puts, store.Put{Key: k, Data: raw})
	}
	if !w.landKept {
		put(store.Key{Kind: "world", ID: 2}, w.land)
		w.landKept = true
	}
	for k := range w.gone {
		b.Dels = append(b.Dels, k)
	}
	for k := range w.dirty {
		var v any
		switch k.Kind {
		case "accounts":
			v = w.accounts[k.ID]
		case "players":
			v = w.players[k.ID]
		case "marches":
			v = w.marches[k.ID]
		case "sites":
			if s := w.sites[int(k.ID)]; s != nil {
				v = s
			} else {
				b.Dels = append(b.Dels, k)
				continue
			}
		case "alliances":
			v = w.allies[k.ID]
		case "reports":
			v = w.reports[k.ID]
		case "records":
			v = w.records[int(k.ID)]
		case "purchases":
			v = w.bought[k.ID]
		case "world":
			v = &w.m
		case "idem":
			if p := w.players[k.ID]; p == nil || p.idem[k.Sub] == nil {
				continue
			} else {
				v = p.idem[k.Sub]
			}
		case "mails", "chats":
			if v = w.extra[k]; v == nil {
				continue
			}
		}
		put(k, v)
	}
	clear(w.dirty)
	clear(w.gone)
	clear(w.extra)
	return b
}

// Broken stops every change while the journal cannot be written, because nothing new could be kept. nil goes on.
func (w *World) Broken(err error) {
	w.mu.Lock()
	w.broken = err
	w.mu.Unlock()
}

func msRound(f float64) int64 { return max(1, int64(math.Round(f))) }

// LockedNow is the time of what is happening right now. Only for functions the world calls under its own lock
// (a Watcher's Send).
func (w *World) LockedNow() int64 { return w.now }
