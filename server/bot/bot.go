// Package bot plays the game over the real protocol: it builds, trains, gathers, hunts, scouts, attacks, chats and
// joins alliances like a simple player would. Bots test the server, load it, and fill an empty world. They sign up as
// bots, and everybody's map shows them as such.
package bot

import (
	"context"
	"encoding/json"
	"fmt"
	"math/rand/v2"
	"slices"
	"sort"
	"sync"
	"time"

	"godseed/server/client"
	"godseed/server/rules"
	"godseed/server/sim"
	"godseed/server/worldmap"
)

type obj = client.Obj

// Options of a bot.
type Options struct {
	URL    string
	Land   *worldmap.Map
	Seed   uint64
	Think  time.Duration // average time between two actions
	Secret string        // device secret of an account it has; "" = a new one
	Name   string
	Domain string
	Drop   float64 // chance per action to lose the connection and resume
	Log    func(cmd string, took time.Duration, err error)
}

// Bot is one simulated player.
type Bot struct {
	Options
	C *client.Client
	r *rand.Rand

	BytesIn, BytesOut, MsgsIn int64 // of connections that have ended
	Resumes, Restarts         int
	near                      []int // sites by distance
	at                        [2]int
	looked                    time.Time
	center                    int
	busy                      map[string]time.Time
}

// New makes a bot; Run lets it play.
func New(o Options) *Bot {
	if o.Log == nil {
		o.Log = func(string, time.Duration, error) {}
	}
	return &Bot{Options: o, r: rand.New(rand.NewPCG(o.Seed, 4711)), busy: map[string]time.Time{}}
}

func (b *Bot) call(ctx context.Context, cmd string, spend bool, in any) (json.RawMessage, error) {
	key := ""
	if spend {
		key = client.Key()
	}
	ctx, cancel := context.WithTimeout(ctx, 30*time.Second)
	defer cancel()
	t := time.Now()
	a, err := b.C.Call(ctx, cmd, key, in)
	b.Log(cmd, time.Since(t), err)
	return a.D, err
}

// Start connects, signs in and founds a city when there is none.
func (b *Bot) Start(ctx context.Context) error {
	c, err := client.Dial(ctx, b.URL)
	if err != nil {
		return err
	}
	b.C = c
	in := obj{"register": true, "bot": true}
	if b.Secret != "" {
		in = obj{"device": b.Secret}
	}
	if err := c.Hello(ctx, in); err != nil {
		return err
	}
	if c.Welcome.Device != "" {
		b.Secret = c.Welcome.Device
	}
	if !c.Welcome.Player {
		for i := 0; ; i++ {
			n := b.Name
			if i > 0 {
				n = Name(b.r)
			}
			if _, err = b.call(ctx, "join", false, obj{"name": n, "domain": b.Domain}); err == nil {
				b.Name = n
				break
			}
			if c := client.Code(err); i > 20 || c != "name_taken" && c != "bad_name" {
				return err
			}
		}
	}
	return nil
}

func (b *Bot) count() {
	b.BytesIn += b.C.In.Load()
	b.BytesOut += b.C.Out.Load()
	b.MsgsIn += b.C.MsgIn.Load()
}

// Run plays until ctx ends. The bot comes back when its connection is lost.
func (b *Bot) Run(ctx context.Context) error {
	defer func() { b.count(); b.C.Close() }()
	for {
		wait := time.Duration((0.3 + b.r.ExpFloat64()*0.7) * float64(b.Think))
		select {
		case <-ctx.Done():
			return nil
		case <-b.C.Done():
			if err := b.again(ctx); err != nil {
				return err
			}
		case <-time.After(wait):
			if b.r.Float64() < b.Drop {
				b.C.Cut()
				<-b.C.Done()
				continue
			}
			if f := b.C.Faults(); len(f) > 0 {
				return fmt.Errorf("the server broke its protocol: %v", f)
			}
			b.act(ctx)
		}
	}
}

// again reconnects and resumes the session.
func (b *Bot) again(ctx context.Context) error {
	for try := 0; ; try++ {
		if ctx.Err() != nil {
			return nil
		}
		c, err := client.Dial(ctx, b.URL)
		if err == nil {
			if err = c.Resume(ctx, b.C); err != nil && client.Code(err) != "" { // the token ran out
				if c, err = client.Dial(ctx, b.URL); err == nil {
					err = c.Hello(ctx, obj{"device": b.Secret})
				}
			}
			if err == nil {
				b.count()
				b.C = c
				if c.Welcome.Resumed {
					b.Resumes++
				} else {
					b.Restarts++
					b.looked = time.Time{}
				}
				return nil
			}
		}
		if try > 60 {
			return err
		}
		time.Sleep(time.Duration(200+b.r.IntN(1500)) * time.Millisecond)
	}
}

func (b *Bot) sites(q, r int) []int {
	if b.near != nil && b.at == [2]int{q, r} {
		return b.near
	}
	b.at = [2]int{q, r}
	h := worldmap.H(q, r)
	type sd struct{ i, d int }
	var l []sd
	for i, s := range b.Land.Sites {
		if d := worldmap.Dist(s.Pos, h); d < 45 && (s.Kind == worldmap.Node || s.Kind == worldmap.SLair || s.Kind == worldmap.Behemoth) && b.Land.Ring(s.Pos) == worldmap.ROuter {
			l = append(l, sd{i, d})
		}
	}
	sort.Slice(l, func(i, j int) bool { return l[i].d < l[j].d })
	b.near = nil
	for _, x := range l {
		b.near = append(b.near, x.i)
	}
	return b.near
}

// once tells whether something was not done for `every` yet, and notes that it is now.
func (b *Bot) once(what string, every time.Duration) bool {
	if time.Since(b.busy[what]) < every {
		return false
	}
	b.busy[what] = time.Now()
	return true
}

var want = []string{"sanctum", "farm", "lumbercamp", "warcamp", "barracks", "academy", "hospital", "temple", "quarry", "storehouse", "archeryrange", "walls",
	"watchtower", "stables", "rallyhall", "embassy", "mine", "siegeworkshop"}

// act does one thing a player might do now.
func (b *Bot) act(ctx context.Context) {
	m := b.C.Me()
	if m.Who.ID == 0 {
		return // nothing arrived yet
	}
	if h := b.C.LandHash(); h != b.Land.Hash { // a new Age: new land
		m, err := lands(ctx, b.URL, h)
		if err != nil || m.Hash != h {
			return
		}
		b.Land, b.near, b.center = m, nil, 0
		return
	}
	// look at the map around the city, sometimes elsewhere
	if chunk := (m.Who.R+256)>>5*17 + (m.Who.Q+256)>>5; time.Since(b.looked) > 90*time.Second || b.center == 0 {
		q, r := m.Who.Q, m.Who.R
		if b.center != 0 && b.r.IntN(3) == 0 {
			q, r = q+b.r.IntN(160)-80, r+b.r.IntN(160)-80
		}
		if l := client.Around(q, r, 1); len(l) > 0 {
			b.call(ctx, "sub", false, obj{"chunks": l})
		}
		b.center, b.looked = chunk+1, time.Now()
		return
	}
	if b.Seed%5 == 0 && b.once("listen", 5*time.Minute) { // one in five has the world chat open
		b.call(ctx, "chat_world", false, obj{"on": true})
		return
	}
	switch k := b.r.IntN(100); {
	case k < 14:
		b.call(ctx, "collect", false, obj{})
	case k < 34:
		b.build(ctx, m)
	case k < 48:
		b.train(ctx, m)
	case k < 71:
		b.march(ctx, m)
	case k < 74:
		b.rally(ctx, m)
	case k < 77:
		b.study(ctx, m)
	case k < 80:
		b.divine(ctx, m)
	case k < 85:
		b.ally(ctx, m)
	case k < 88:
		b.rally(ctx, m)
	case k < 91:
		if b.once("chat", 40*time.Second) {
			to := "world"
			if m.Ally != nil && b.r.IntN(3) > 0 {
				to = "ally"
			}
			b.call(ctx, "chat", false, obj{"to": to, "text": lines[b.r.IntN(len(lines))]})
		}
	case k < 94:
		if b.once("shop", 4*time.Minute) {
			b.shop(ctx, m)
			return
		}
		if b.daily(ctx, m) {
			return
		}
		if m.Mail.Unread > 0 {
			b.call(ctx, "mail_list", false, obj{})
			b.call(ctx, "mail_read", false, obj{"all": true})
		}
	case k < 96:
		if b.once("overview", 60*time.Second) {
			var o struct {
				Places []int64 `json:"places"`
			}
			if d, err := b.call(ctx, "overview", false, obj{}); err == nil && json.Unmarshal(d, &o) == nil {
				b.C.Places(o.Places)
			}
		}
	case k < 98:
		if l := b.C.Cities(); len(l) > 0 {
			b.call(ctx, "find", false, obj{"name": l[b.r.IntN(len(l))].Name})
		}
	default:
		b.call(ctx, []string{"chat_history", "standings", "records", "season"}[b.r.IntN(4)], false, obj{"to": "world"})
	}
}

func has(s *rules.Stock, c rules.Stock) bool { return s.Covers(&c) }

func (b *Bot) build(ctx context.Context, m client.Me) {
	if len(m.Build) >= m.Limits.Builders {
		return
	}
	id := want[min(len(want)-1, int(b.r.ExpFloat64()*4))]
	d := rules.R.Buildings[id]
	to := m.Levels[id] + 1
	if to > rules.R.MaxLevel || d.Stage > m.God.Stage || id != "sanctum" && to > m.Levels["sanctum"] || id == "sanctum" && to > m.Limits.Sanctum || !has(&m.Stock.Have, d.Levels.Cost[to]) {
		id = "sanctum"
		if to = m.Levels[id] + 1; to > m.Limits.Sanctum || !has(&m.Stock.Have, rules.R.Buildings[id].Levels.Cost[to]) {
			return
		}
	}
	for _, j := range m.Build {
		if j.ID == id {
			if m.Ally != nil && !j.Asked {
				b.call(ctx, "help_ask", false, obj{"id": id})
			}
			return
		}
	}
	b.call(ctx, "build", true, obj{"id": id})
}

func (b *Bot) study(ctx context.Context, m client.Me) {
	if m.Study != nil || m.Levels["academy"] == 0 {
		return
	}
	id := []string{"harvest", "masonry", "husbandry", "drill", "plate", "logistics", "roads", "devotion"}[b.r.IntN(8)]
	to := m.Tech[id] + 1
	if to <= min(m.God.Stage+1, (m.Levels["academy"]+1)/2) && has(&m.Stock.Have, rules.R.Research[id].Cost[to]) {
		b.call(ctx, "research", true, obj{"id": id})
	}
}

// divine picks Aspects, casts what is ready and raises champions.
func (b *Bot) divine(ctx context.Context, m client.Me) {
	for _, st := range []int{1, 3, 4} {
		if _, ok := m.Aspects.Picks[fmt.Sprint(st)]; !ok && m.God.Stage >= st {
			b.call(ctx, "aspect", false, obj{"stage": st, "pick": b.r.IntN(2)})
			return
		}
	}
	if m.God.Stage >= 2 && !m.Aspects.Holds {
		b.call(ctx, "aspect", false, obj{"stage": 2, "pick": b.r.IntN(2)})
		return
	}
	for id, c := range m.Champions {
		if c.Points > 0 {
			b.call(ctx, "champion_talent", false, obj{"id": id, "talent": []string{"vanguard", "bulwark", "forager", "steward", "mender"}[b.r.IntN(5)]})
			return
		}
		if c.Stars < 5 && m.Stock.Have[rules.Sigils] >= rules.R.Champions.StarCost[c.Stars] {
			b.call(ctx, "champion_star", true, obj{"id": id})
			return
		}
	}
	for _, p := range m.Powers {
		if !p.Open || p.Ready > b.C.Now() || m.God.Wounded > b.C.Now() {
			continue
		}
		in := obj{"id": p.ID}
		switch rules.R.Gods.Powers[p.ID].Target {
		case "node", "hollow":
			kind := worldmap.SLair
			if rules.R.Gods.Powers[p.ID].Target == "node" {
				kind = worldmap.Node
			}
			for _, i := range b.sites(m.Who.Q, m.Who.R) {
				if b.Land.Sites[i].Kind == kind {
					in["site"] = i
					break
				}
			}
			if in["site"] == nil {
				return
			}
		}
		if p.ID != "gravecall" {
			b.call(ctx, "cast", true, in)
		}
		return
	}
}

// daily takes what a day gives: Rites, steps of the Pass, a speed-up for the longest timer.
func (b *Bot) daily(ctx context.Context, m client.Me) bool {
	left := false
	for _, r := range m.Rites.List {
		if r.N >= r.Goal && !r.Got {
			b.call(ctx, "rite_claim", true, obj{"id": r.ID})
			return true
		}
		left = left || !r.Got
	}
	if !left && !m.Rites.All && len(m.Rites.List) > 0 {
		b.call(ctx, "rite_all", true, obj{})
		return true
	}
	if len(m.Pass.Got) < m.Pass.Step {
		for s := 1; s <= m.Pass.Step; s++ {
			if !slices.Contains(m.Pass.Got, fmt.Sprint("f", s)) {
				b.call(ctx, "pass_claim", true, obj{"step": s})
				return true
			}
		}
	}
	for _, j := range m.Build {
		if to := j.End - b.C.Now(); to > 5*60*1000 {
			for _, x := range []struct {
				id  string
				res rules.Res
				ms  int64
			}{{"h8", rules.Speed480, 8 * 3600000}, {"h1", rules.Speed60, 3600000}, {"m5", rules.Speed5, 300000}} {
				if m.Stock.Have[x.res] > 0 && to >= x.ms {
					b.call(ctx, "speedup", true, obj{"target": "build:" + j.ID, "item": x.id})
					return true
				}
			}
		}
	}
	return false
}

// shop buys something in a test world, with a token that a test shop takes for a good one.
func (b *Bot) shop(ctx context.Context, m client.Me) {
	if m.Shop.Age == "" {
		b.call(ctx, "age", false, obj{"adult": b.Seed%4 > 0})
		return
	}
	for _, s := range m.Shop.Own {
		if !slices.Contains(m.Shop.Wear, s) && len(m.Shop.Wear) == 0 && s != "starter_pact" {
			b.call(ctx, "wear", false, obj{"id": s, "on": true})
			return
		}
	}
	if m.Stock.Have[rules.Ichor] > 400 && b.r.IntN(3) == 0 {
		b.call(ctx, "buy_look", true, obj{"id": []string{"banner:rose", "banner:ivory", "banner:obsidian", "trail:frost"}[b.r.IntN(4)]})
		return
	}
	var s struct {
		Open     bool `json:"open"`
		Products []struct {
			ID  string `json:"id"`
			Why string `json:"why"`
		} `json:"products"`
	}
	d, err := b.call(ctx, "shop", false, obj{})
	if err != nil || json.Unmarshal(d, &s) != nil || !s.Open || len(s.Products) == 0 {
		return
	}
	if p := s.Products[b.r.IntN(len(s.Products))]; p.Why == "" {
		in := obj{"product": p.ID, "token": "test-" + p.ID + "-" + client.Key()}
		b.call(ctx, "purchase", false, in)
		if b.r.IntN(3) == 0 {
			b.call(ctx, "purchase", false, in) // the answer was lost, or so the phone thinks
		}
	}
}

// leader is a champion who is at home, "" when none is.
func leader(m client.Me) string {
	if c, ok := m.Champions[m.Lead]; ok && !c.Out {
		return m.Lead
	}
	return ""
}

func (b *Bot) train(ctx context.Context, m client.Me) {
	if len(m.Train) > 2 || b.Seed%5 == 1 && m.Army.Total() > 12 { // every fifth one is a farmer with hardly any army
		return
	}
	var can []*rules.Troop
	for _, t := range rules.R.T {
		if t.Elite == "" && !t.Special && t.Tier <= m.God.Stage+1 && m.Levels[rules.R.ClassBuilding[t.Cls]] > 0 {
			can = append(can, t)
		}
	}
	t := can[b.r.IntN(len(can))]
	n := int64(5 + b.r.IntN(26))
	for r, c := range t.Cost {
		if c > 0 {
			n = min(n, m.Stock.Have[r]/2/c)
		}
	}
	if n > 0 && m.Army.Total() < 6*m.Limits.March {
		b.call(ctx, "train", true, obj{"type": t.ID, "n": n})
	}
}

// some picks up to n troops of those at home.
func some(m client.Me, n int64, siege bool) (u rules.Units, picked int64) {
	for i := len(rules.R.T) - 1; i >= 0; i-- {
		if rules.R.T[i].Cls == "siege" && !siege {
			continue
		}
		k := min(m.Army[i], n-picked)
		u[i] += k
		picked += k
	}
	return
}

func (b *Bot) march(ctx context.Context, m client.Me) {
	if len(m.Marches) >= m.Limits.Slots {
		if b.r.IntN(25) == 0 {
			b.call(ctx, "recall", false, obj{"march": m.Marches[b.r.IntN(len(m.Marches))].ID})
		}
		return
	}
	near := b.sites(m.Who.Q, m.Who.R)
	k := b.r.IntN(100)
	now := b.C.Now()
	switch {
	case k < 30 && len(near) > 0: // hunt what we can beat
		u, n := some(m, m.Limits.March, false)
		if n < 5 {
			return
		}
		s := 0.0
		for i, t := range rules.R.T {
			s += float64(u[i]) * t.Weight
		}
		for try := 0; try < 6; try++ {
			i := near[b.r.IntN(min(len(near), 12))]
			if x := b.Land.Sites[i]; x.Kind == worldmap.SLair && !b.C.Empty(i) && s > 1.3*rules.R.Lairs[x.Level].Strength {
				b.call(ctx, "march", true, obj{"kind": "hunt", "site": i, "units": u, "champion": leader(m)})
				return
			}
		}
	case k < 45: // somebody else's city
		l := b.C.Cities()
		if len(l) == 0 {
			return
		}
		t := l[b.r.IntN(len(l))]
		if t.ID == m.Who.ID {
			return
		}
		switch {
		case m.Ally != nil && t.Ally == m.Ally.ID:
			if u, n := some(m, 5, false); n > 0 {
				b.call(ctx, "march", true, obj{"kind": "reinforce", "city": t.ID, "units": u})
			}
		case t.Shield > now || m.Who.Shield > now || b.r.IntN(3) == 0:
			b.call(ctx, "march", true, obj{"kind": "scout", "city": t.ID})
		default:
			if u, n := some(m, m.Limits.March, true); n >= 10 && t.Power < 2*m.Power {
				b.call(ctx, "march", true, obj{"kind": "attack", "city": t.ID, "units": u, "champion": leader(m)})
			}
		}
	default:
		u, n := some(m, m.Limits.March/2+1, false)
		if n > 0 && len(near) > 0 {
			for try := 0; try < 6; try++ {
				i := near[b.r.IntN(min(len(near), 16))]
				if b.Land.Sites[i].Kind == worldmap.Node && !b.C.Empty(i) {
					b.call(ctx, "march", true, obj{"kind": "gather", "site": i, "units": u})
					return
				}
			}
		}
	}
}

// rally joins one of the alliance's rallies, or calls one on a neighbour or a strong lair.
func (b *Bot) rally(ctx context.Context, m client.Me) {
	if m.Ally == nil || len(m.Marches) >= m.Limits.Slots {
		return
	}
	for _, r := range m.Rallies {
		in := r.By == m.Who.ID
		for _, x := range r.Parts {
			in = in || x.By == m.Who.ID
		}
		if !in && r.Phase == "call" && r.Room > 0 {
			if u, n := some(m, min(r.Room, m.Limits.March), true); n > 0 {
				b.call(ctx, "rally_join", true, obj{"rally": r.ID, "units": u})
				return
			}
		}
	}
	u, n := some(m, m.Limits.March, true)
	if n < 10 {
		return
	}
	in := obj{"units": u, "champion": leader(m), "minutes": []int{15, 15, 30}[b.r.IntN(3)]}
	if float64(b.Think)*b.C.Welcome.Speed > float64(time.Minute) { // a fast world: give the others a chance to come
		in["minutes"] = 60
	}
	at, mine := b.place(m)
	for try := 0; at < 0 && try < 4; try++ {
		at, mine = b.place(m)
	}
	if at >= 0 && b.r.IntN(3) > 0 {
		if mine {
			u, _ := some(m, 20, false)
			b.call(ctx, "march", true, obj{"kind": "reinforce", "site": at, "units": u})
		} else if pl := rules.R.Places[worldmap.KindName[b.Land.Sites[at].Kind]]; b.C.Holder(at) != 0 && b.r.IntN(2) == 0 ||
			sim.Strength(&u) > 0.9*pl.Strength*rules.O.HollowHost[worldmap.KindName[b.Land.Sites[at].Kind]] {
			b.call(ctx, "march", true, obj{"kind": "attack", "site": at, "units": u}) // strong enough alone
		} else if m.Limits.Rally > 0 && len(m.Rallies) < 4 {
			in["site"] = at
			b.call(ctx, "rally", true, in)
		}
		return
	}
	if m.Limits.Rally == 0 || len(m.Rallies) > 3 {
		return
	}
	if l := b.C.Cities(); b.r.IntN(2) == 0 && len(l) > 0 {
		t := l[b.r.IntN(len(l))]
		if t.ID == m.Who.ID || t.Ally == m.Ally.ID || t.Shield > b.C.Now() || m.Who.Shield > b.C.Now() {
			return
		}
		in["city"] = t.ID
	} else {
		for _, i := range b.sites(m.Who.Q, m.Who.R) {
			if x := b.Land.Sites[i]; (x.Kind == worldmap.SLair && x.Level >= rules.O.RallyLair || x.Kind == worldmap.Behemoth && b.r.IntN(3) == 0) && !b.C.Empty(i) {
				in["site"] = i
				break
			}
		}
		if in["site"] == nil {
			return
		}
	}
	b.call(ctx, "rally", true, in)
}

// place picks a Pass, shrine, Gate or the Heart near the city: one to take, or one of the alliance to guard. -1 = none.
func (b *Bot) place(m client.Me) (site int, mine bool) {
	day, phase, open := b.C.Season()
	h := worldmap.H(m.Who.Q, m.Who.R)
	type cand struct {
		site, dist int
		mine       bool
	}
	var l []cand
	for i, s := range b.Land.Sites {
		if s.Kind < worldmap.Shrine {
			break
		}
		can := i >= 1 && i <= 18 && open>>(i-1)&1 == 1 || s.Kind == worldmap.Shrine && day >= rules.R.Season.InnerDay || i == 0 && phase == "ascension"
		if can {
			l = append(l, cand{i, worldmap.Dist(s.Pos, h), b.C.Holder(i) == m.Ally.ID})
		}
	}
	if len(l) == 0 {
		return -1, false
	}
	sort.Slice(l, func(i, j int) bool { return l[i].dist < l[j].dist })
	pick := l[:min(len(l), 8)]
	if b.r.IntN(2) == 0 {
		pick = l
	}
	c := pick[b.r.IntN(len(pick))]
	way := worldmap.Gaps(m.Way)
	if c.site >= 1 && c.site <= 18 {
		way |= 1 << (c.site - 1)
	}
	if b.Land.Path(h, b.Land.Sites[c.site].Pos, way) == nil {
		return -1, false
	}
	return c.site, c.mine
}

func (b *Bot) ally(ctx context.Context, m client.Me) {
	if m.Ally != nil {
		if m.Ally.Help > 0 {
			b.call(ctx, "help_all", false, obj{})
		} else if b.once("info", time.Minute) {
			b.call(ctx, "alliance_info", false, obj{})
		}
		return
	}
	if b.Seed%3 == 0 || !b.once("ally", 20*time.Second) { // every third one stays alone, so that there are enemies
		return
	}
	d, err := b.call(ctx, "alliance_list", false, obj{})
	if err != nil {
		return
	}
	var l struct {
		Alliances []struct {
			ID   int64 `json:"id"`
			Size int   `json:"size"`
			Open bool  `json:"open"`
		} `json:"alliances"`
	}
	json.Unmarshal(d, &l)
	for _, a := range l.Alliances {
		if a.Open && a.Size < 40 && b.r.IntN(3) == 0 {
			b.call(ctx, "alliance_join", false, obj{"alliance": a.ID})
			return
		}
	}
	if b.r.IntN(8) == 0 && has(&m.Stock.Have, rules.O.AllianceCost) {
		n := Name(b.r)
		b.call(ctx, "alliance_new", true, obj{"name": "House " + n, "tag": fmt.Sprintf("%c%c%c", n[0], 'a'+rune(b.r.IntN(26)), 'a'+rune(b.r.IntN(26))), "text": "Bots of the realm. Everybody is welcome."})
	}
}

var landMu sync.Mutex
var landNow *worldmap.Map

// lands downloads a season's land once for all bots of this process.
func lands(ctx context.Context, url, hash string) (*worldmap.Map, error) {
	landMu.Lock()
	defer landMu.Unlock()
	if landNow == nil || landNow.Hash != hash {
		m, err := client.Land(ctx, url)
		if err != nil {
			return nil, err
		}
		landNow = m
	}
	return landNow, nil
}

var lines = []string{"Good hunting, Keepers.", "The Hollow are strong tonight.", "Anyone near the river ford?", "My god is waking up.", "Trading grain for stories.",
	"Who holds the north?", "The Passes will open soon.", "A quiet day in the Wilds.", "Three lairs cleared!", "Watch the bridges."}

var first = []string{"Ar", "Bel", "Cor", "Dra", "El", "Fen", "Gar", "Hal", "Is", "Jor", "Kel", "Lor", "Mar", "Nor", "Or", "Pel", "Quin", "Ro", "Sel", "Tor", "Ul", "Var", "Wyn", "Yor", "Zel"}
var middle = []string{"a", "e", "i", "o", "u", "an", "en", "ir", "or", "ul", "ae", "ia"}
var last = []string{"dric", "gorn", "lith", "mir", "nar", "ran", "rin", "sha", "thas", "vek", "wen", "ya", "zar", "don", "bryn", "th", "ven", "mund"}

// Name makes up a name.
func Name(r *rand.Rand) string {
	n := first[r.IntN(len(first))] + middle[r.IntN(len(middle))] + last[r.IntN(len(last))]
	if r.IntN(2) == 0 {
		n += " " + first[r.IntN(len(first))] + last[r.IntN(len(last))]
	}
	if len(n) > 16 {
		n = n[:15]
	}
	return n
}
