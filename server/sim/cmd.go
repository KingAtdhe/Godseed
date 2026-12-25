package sim

import (
	"bytes"
	"encoding/json"
	"errors"
	"io"
	"math"
	"slices"
	"sort"
	"strings"
	"unicode/utf8"

	"godseed/server/names"
	"godseed/server/rules"
	"godseed/server/worldmap"
)

// A command is a name, a payload and a function that runs under the world's lock. The function checks everything
// before it changes anything: when it returns an error, nothing has happened.

type handler struct {
	run    func(w *World, p *Player, raw json.RawMessage) (any, error)
	key    bool // it spends something: the client must send a key, so that a retry is not a second order
	change bool // it changes the player (settled before, saved after)
}

func cmd[T any](h handler, f func(w *World, p *Player, in *T) (any, error)) handler {
	h.run = func(w *World, p *Player, raw json.RawMessage) (any, error) {
		in := new(T)
		if err := decode(raw, in); err != nil {
			return nil, err
		}
		return f(w, p, in)
	}
	return h
}

func decode(raw json.RawMessage, into any) error {
	if len(raw) == 0 || string(raw) == "null" {
		raw = json.RawMessage("{}")
	}
	d := json.NewDecoder(bytes.NewReader(raw))
	if err := d.Decode(into); err != nil {
		return no(EBad, "payload: %v", err)
	}
	if _, err := d.Token(); !errors.Is(err, io.EOF) {
		return no(EBad, "payload: more than one value")
	}
	return nil
}

var spends = handler{key: true, change: true}
var changes = handler{change: true}
var reads = handler{}

type nothing struct{}

var handlers map[string]handler

func init() {
	handlers = map[string]handler{
		"me":               cmd(reads, cMe),
		"build":            cmd(spends, cBuild),
		"research":         cmd(spends, cResearch),
		"train":            cmd(spends, cTrain),
		"collect":          cmd(changes, cCollect),
		"domain":           cmd(changes, cDomain),
		"march":            cmd(spends, cMarch),
		"rally":            cmd(spends, cRally),
		"rally_join":       cmd(spends, cRallyJoin),
		"rally_cancel":     cmd(changes, cRallyCancel),
		"recall":           cmd(changes, cRecall),
		"rite_claim":       cmd(spends, cRiteClaim),
		"rite_all":         cmd(spends, cRiteAll),
		"pass_claim":       cmd(spends, cPassClaim),
		"shop":             cmd(reads, cShop),
		"age":              cmd(changes, cAge),
		"buy_look":         cmd(spends, cBuyLook),
		"wear":             cmd(changes, cWear),
		"speedup":          cmd(spends, cSpeedup),
		"finish":           cmd(spends, cFinish),
		"aspect":           cmd(changes, cAspect),
		"rebirth":          cmd(changes, cRebirth),
		"cast":             cmd(spends, cCast),
		"power_rank":       cmd(spends, cPowerRank),
		"champion_recruit": cmd(spends, cChampRecruit),
		"champion_star":    cmd(spends, cChampStar),
		"champion_gear":    cmd(spends, cChampGear),
		"champion_talent":  cmd(changes, cChampTalent),
		"champion_reset":   cmd(spends, cChampReset),
		"champion_lead":    cmd(changes, cChampLead),
		"send_home":        cmd(changes, cSendHome),
		"teleport":         cmd(spends, cTeleport),
		"sub":              cmd(reads, cSub),
		"overview":         cmd(reads, cOverview),
		"place":            cmd(reads, cPlace),
		"standings":        cmd(reads, cStandings),
		"records":          cmd(reads, cRecords),
		"find":             cmd(reads, cFind),
		"city":             cmd(reads, cCity),
		"season":           cmd(reads, func(w *World, p *Player, _ *nothing) (any, error) { return w.seasonView(), nil }),
		"mail_list":        cmd(reads, cMailList),
		"mail_read":        cmd(changes, cMailRead),
		"mail_delete":      cmd(changes, cMailDelete),
		"chat":             cmd(changes, cChat),
		"chat_history":     cmd(reads, cChatHistory),
		"chat_world":       cmd(reads, cChatWorld),
		"block":            cmd(changes, cBlock),
		"unblock":          cmd(changes, cUnblock),
		"blocked":          cmd(reads, cBlocked),
		"report":           cmd(changes, cReport),
		"alliance_new":     cmd(spends, cAllyNew),
		"alliance_list":    cmd(reads, cAllyList),
		"alliance_info":    cmd(reads, cAllyInfo),
		"alliance_join":    cmd(changes, cAllyJoin),
		"alliance_answer":  cmd(changes, cAllyAnswer),
		"alliance_leave":   cmd(changes, cAllyLeave),
		"alliance_kick":    cmd(changes, cAllyKick),
		"alliance_rank":    cmd(changes, cAllyRank),
		"alliance_edit":    cmd(changes, cAllyEdit),
		"help_ask":         cmd(changes, cHelpAsk),
		"help_all":         cmd(changes, cHelpAll),
	}
}

// Commands lists the names a player may send (for the fuzzer and PROTOCOL.md's test).
func Commands() []string {
	out := []string{"join"}
	for k := range handlers {
		out = append(out, k)
	}
	sort.Strings(out)
	return out
}

const idemMax = 256

// ValidKey: 8 to 64 letters, digits, dashes or underscores.
func ValidKey(k string) bool {
	if len(k) < 8 || len(k) > 64 {
		return false
	}
	for _, c := range []byte(k) {
		if !(c >= 'a' && c <= 'z' || c >= 'A' && c <= 'Z' || c >= '0' && c <= '9' || c == '-' || c == '_') {
			return false
		}
	}
	return true
}

// Exec runs a command of an account. The answer is JSON; replay tells that it was given before.
func (w *World) Exec(account int64, name, key string, raw json.RawMessage) (out json.RawMessage, rev int64, replay bool, err error) {
	w.lock()
	defer w.unlock()
	w.Stats.Commands++
	defer func() {
		if err != nil {
			w.Stats.Refused++
		}
	}()
	if w.broken != nil {
		return nil, 0, false, no(EUnavailable, "the world cannot save at the moment")
	}
	a := w.accounts[account]
	if a == nil {
		return nil, 0, false, no(ENotFound, "no such account")
	}
	if name == "join" {
		out, err = w.join(a, raw)
		if p := w.players[account]; p != nil {
			rev = p.Rev
		}
		return
	}
	h, ok := handlers[name]
	if !ok {
		return nil, 0, false, no(EUnknown, "there is no command %.32q", name)
	}
	p := w.players[account]
	if p == nil {
		return nil, 0, false, no(ENoPlayer, "join first")
	}
	if key != "" || h.key {
		if key == "" {
			return nil, p.Rev, false, no(ENeedKey, "%s needs a key", name)
		}
		if !ValidKey(key) {
			return nil, p.Rev, false, no(EBad, "a key has 8 to 64 letters, digits, - or _")
		}
		if i := p.idem[key]; i != nil {
			if i.T != name {
				return nil, p.Rev, false, no(EKeyReused, "this key belongs to a %s", i.T)
			}
			w.Stats.Replayed++
			return i.R, p.Rev, true, nil
		}
	}
	var was speeds
	if h.change {
		w.settle(p, w.now)
		p.prune(w.now)
		was = w.speeds(p)
	}
	res, err := h.run(w, p, raw)
	if err != nil {
		return nil, p.Rev, false, err
	}
	if h.change && w.players[p.ID] == p && w.speeds(p) != was { // a new domain, champion, Aspect or power
		w.rebase(p, was)
	}
	if res == nil {
		res = struct{}{}
	}
	out, err = json.Marshal(res)
	if err != nil {
		return nil, p.Rev, false, no(EBad, "%v", err)
	}
	if h.change && w.players[p.ID] == p {
		w.touch(p)
		if key != "" {
			w.remember(p, key, name, out)
		}
	}
	return out, p.Rev, false, nil
}

func (w *World) remember(p *Player, key, name string, out json.RawMessage) {
	now := w.cfg.Clock().Unix()
	p.idem[key] = &Idem{name, now, out}
	p.keys = append(p.keys, key)
	w.keep("idem", p.ID, key)
	for len(p.keys) > idemMax || now-p.idem[p.keys[0]].At > int64(rules.O.IdemHours)*3600 {
		w.drop("idem", p.ID, p.keys[0])
		delete(p.idem, p.keys[0])
		p.keys = p.keys[1:]
	}
}

// ------------------------------------------------------------------------------------------------ accounts

// Login finds the account of an identity.
func (w *World) Login(key string) (Account, bool) {
	w.mu.Lock()
	defer w.mu.Unlock()
	a := w.accounts[w.byKey[key]]
	if a == nil {
		return Account{}, false
	}
	return *a, true
}

// AccountByID returns an account that still exists.
func (w *World) AccountByID(id int64) (Account, bool) {
	w.mu.Lock()
	defer w.mu.Unlock()
	a := w.accounts[id]
	if a == nil {
		return Account{}, false
	}
	return *a, true
}

// Register makes an account for an identity that has none, or returns the one it has.
func (w *World) Register(key string, bot bool) (Account, error) {
	w.lock()
	defer w.unlock()
	if w.broken != nil {
		return Account{}, no(EUnavailable, "the world cannot save at the moment")
	}
	if a := w.accounts[w.byKey[key]]; a != nil {
		return *a, nil
	}
	a := &Account{ID: w.id(), Key: key, Created: w.cfg.Clock().Unix(), Bot: bot}
	w.accounts[a.ID], w.byKey[key] = a, a.ID
	w.keep("accounts", a.ID, "")
	return *a, nil
}

// HasPlayer tells whether an account has founded its city.
func (w *World) HasPlayer(id int64) bool {
	w.mu.Lock()
	defer w.mu.Unlock()
	return w.players[id] != nil
}

// DeleteAccount removes an account and every personal row for good.
func (w *World) DeleteAccount(id int64) bool {
	w.lock()
	defer w.unlock()
	a := w.accounts[id]
	if a == nil {
		return false
	}
	if p := w.players[id]; p != nil {
		w.removePlayer(p)
	}
	delete(w.accounts, id)
	delete(w.byKey, a.Key)
	delete(w.watch, id)
	w.drop("accounts", id, "")
	return true
}

// Export is everything the world holds about an account.
func (w *World) Export(id int64) (json.RawMessage, bool) {
	w.lock()
	defer w.unlock()
	a := w.accounts[id]
	if a == nil {
		return nil, false
	}
	out := map[string]any{"account": map[string]any{"id": a.ID, "created": a.Created, "bot": a.Bot, "signs_in_with": strings.SplitN(a.Key, ":", 2)[0]}}
	if p := w.players[id]; p != nil {
		w.settle(p, w.now)
		out["purchases"] = w.purchaseViews(id)
		mails := []any{}
		for _, m := range p.mails {
			mails = append(mails, w.mailView(m))
		}
		said := []any{}
		for _, l := range w.chats {
			for _, c := range l {
				if c.From == id {
					said = append(said, w.chatView(c))
				}
			}
		}
		marches := w.owned(p)
		reports := []any{}
		for _, r := range w.reports {
			if r.By == id {
				reports = append(reports, map[string]any{"at": r.At, "why": r.Why})
			}
		}
		out["player"], out["marches"], out["mail"], out["chat"], out["reports_made"] = p, marches, mails, said, reports
	}
	raw, err := json.Marshal(out)
	return raw, err == nil
}

type inJoin struct {
	Name   string `json:"name"`
	Domain string `json:"domain"`
}

func (w *World) join(a *Account, raw json.RawMessage) (json.RawMessage, error) {
	in := &inJoin{}
	if err := decode(raw, in); err != nil {
		return nil, err
	}
	if w.players[a.ID] != nil {
		return nil, no(EHavePlayer, "this account has a city already")
	}
	if !slices.Contains(rules.R.Domains, in.Domain) {
		return nil, no(EBad, "no such domain")
	}
	name, fold, err := w.nameFree(in.Name, 3, 16)
	if err != nil {
		return nil, err
	}
	if w.names[fold] != 0 {
		return nil, no(ENameTaken, "somebody has this name or one that looks like it")
	}
	p, err := w.newPlayer(a, name, fold, in.Domain)
	if err != nil {
		return nil, err
	}
	return json.Marshal(map[string]any{"player": p.ID, "q": p.Pos.Q, "r": p.Pos.R})
}

// ------------------------------------------------------------------------------------------------ the city

func cMe(w *World, p *Player, _ *nothing) (any, error) {
	w.settle(p, w.now)
	out := map[string]any{}
	for _, s := range w.me(p) {
		out[s.k] = s.v
	}
	return out, nil
}

type inID struct {
	ID string `json:"id"`
}

func cBuild(w *World, p *Player, in *inID) (any, error) {
	b := rules.R.Buildings[in.ID]
	if b == nil {
		return nil, no(EBad, "no such building")
	}
	if b.Domain != "" && b.Domain != p.Domain {
		return nil, no(ELocked, "%s only", b.Domain)
	}
	st := stage(p)
	if st < b.Stage {
		return nil, no(ELocked, "opens at %s", rules.R.Stages[b.Stage])
	}
	to := p.B[in.ID] + 1
	if to > rules.R.MaxLevel {
		return nil, no(EMax, "highest level")
	}
	if in.ID == "sanctum" && to > 5*(st+1) {
		return nil, no(ELocked, "the god must grow first")
	}
	if in.ID != "sanctum" && to > p.B["sanctum"] {
		return nil, no(ELocked, "raise the Sanctum first")
	}
	for _, j := range p.Build {
		if j.ID == in.ID {
			return nil, no(EBusy, "already being built")
		}
	}
	if len(p.Build) >= w.builders(p) {
		return nil, no(EBusy, "all builders are busy")
	}
	if !w.take(p, b.Levels.Cost[to]) {
		return nil, no(EPoor, "not enough resources")
	}
	t := msRound(float64(w.capped(p, b.Levels.Time[to])) / w.speeds(p).build)
	j := &Job{ID: in.ID, To: to, Start: w.now, End: w.now + t, Total: t}
	p.Build = append(p.Build, j)
	w.note(p, "build", 1, w.now)
	return map[string]any{"end": j.End}, nil
}

func cResearch(w *World, p *Player, in *inID) (any, error) {
	r := rules.R.Research[in.ID]
	if r == nil {
		return nil, no(EBad, "no such research")
	}
	if r.Domain != "" && r.Domain != p.Domain {
		return nil, no(ELocked, "%s only", r.Domain)
	}
	if p.B["academy"] == 0 {
		return nil, no(ELocked, "build the Academy")
	}
	to := p.Tech[in.ID] + 1
	if to >= len(r.Cost) {
		return nil, no(EMax, "highest level")
	}
	if to > min(stage(p)+1, (p.B["academy"]+1)/2) {
		return nil, no(ELocked, "needs Academy %d and %s", to*2-1, rules.R.Stages[min(4, to-1)])
	}
	if p.Study != nil {
		return nil, no(EBusy, "already researching")
	}
	if !w.take(p, r.Cost[to]) {
		return nil, no(EPoor, "not enough resources")
	}
	t := msRound(float64(w.capped(p, r.Time[to])) / w.speeds(p).build)
	p.Study = &Job{ID: in.ID, To: to, Start: w.now, End: w.now + t, Total: t}
	w.note(p, "research", 1, w.now)
	return map[string]any{"end": p.Study.End}, nil
}

func unlocked(p *Player, t *rules.Troop) bool {
	if t.Elite != "" {
		return t.Elite == p.Domain && stage(p) >= 4
	}
	if t.Special {
		return p.Domain == "ember"
	}
	return t.Tier <= stage(p)+1 && p.B[rules.R.ClassBuilding[t.Cls]] > 0
}

func cTrain(w *World, p *Player, in *struct {
	Type string `json:"type"`
	N    int64  `json:"n"`
}) (any, error) {
	i, ok := rules.R.TroopIndex[in.Type]
	if !ok {
		return nil, no(EBad, "no such troop")
	}
	if in.N < 1 || in.N > rules.O.TrainBatch {
		return nil, no(EBad, "train 1 to %d at a time", rules.O.TrainBatch)
	}
	t := rules.R.T[i]
	if !unlocked(p, t) {
		return nil, no(ELocked, "not open yet")
	}
	if len(p.Train) >= rules.O.TrainQueue {
		return nil, no(EFull, "the queue holds %d batches", rules.O.TrainQueue)
	}
	cost := t.Cost
	cost[rules.Ore] = int64(math.Round(float64(cost[rules.Ore]) * (1 - p.av("forgeheart", 1))))
	if !w.take(p, cost.Times(in.N)) {
		return nil, no(EPoor, "not enough resources")
	}
	b := &Batch{T: i, N: in.N, Unit: w.capped(p, t.Time)}
	p.Train = append(p.Train, b)
	w.note(p, "train", in.N, w.now)
	if len(p.Train) == 1 {
		p.TrainAt = p.runs() + w.unitTime(p, b)
	}
	return nil, nil
}

func cCollect(w *World, p *Player, in *inID) (any, error) {
	var got Stock
	for id, pr := range p.Prod {
		if in.ID != "" && id != in.ID {
			continue
		}
		have := pr.now(w.now)
		n := int64(have)
		if n <= 0 {
			continue
		}
		got[rules.R.Buildings[id].OutRes] += n
		pr.Amt, pr.At = have-float64(n), w.now
	}
	if in.ID != "" && p.Prod[in.ID] == nil {
		return nil, no(EBad, "this building produces nothing")
	}
	if got.Sum() > 0 {
		w.note(p, "collect", 1, w.now)
	}
	before := stage(p)
	got = w.give(p, got)
	w.staged(p, before)
	return map[string]any{"got": got}, nil
}

func cDomain(w *World, p *Player, in *inID) (any, error) {
	if !slices.Contains(rules.R.Domains, in.ID) {
		return nil, no(EBad, "no such domain")
	}
	if stage(p) > 0 {
		return nil, no(ELocked, "the domain is fixed from Sapling on")
	}
	p.Domain = in.ID
	p.Aspects, p.Body, p.BodySet, p.Ranks, p.Ready, p.Effects = map[int]int{}, 0, false, map[string]int{}, map[string]int64{}, nil
	w.cityChanged(p)
	return nil, nil
}

// ------------------------------------------------------------------------------------------------ marches

func cMarch(w *World, p *Player, in *struct {
	Kind  string `json:"kind"`
	Site  *int   `json:"site"`
	City  int64  `json:"city"`
	Units Units  `json:"units"`
	God   bool   `json:"god"`
	Champ string `json:"champion"`
}) (any, error) {
	if in.Kind == Rally || in.Kind == Join {
		return nil, no(EBad, "rallies have commands of their own")
	}
	to, site, err := w.aim(p, in.Kind, in.Site, in.City, in.Units.Total())
	if err != nil {
		return nil, err
	}
	m, err := w.send(p, in.Kind, in.Units, in.God, in.Champ, in.City, site, to)
	if err != nil {
		return nil, err
	}
	if in.Kind == Attack && (in.City != 0 || w.heldBy(site) != 0) {
		w.dropShield(p)
	}
	return map[string]any{"march": m.ID, "end": m.End}, nil
}

// aim checks where a march wants to go: a site or a city, and whether this kind of march may go there now.
func (w *World) aim(p *Player, kind string, siteID *int, city, troops int64) (to Hex, site int, err error) {
	if (siteID != nil) == (city != 0) {
		return to, 0, no(EBad, "a march goes to a site or to a city")
	}
	if siteID != nil {
		if site = *siteID; site < 0 || site >= len(w.Map.Sites) {
			return to, 0, no(ENotFound, "no such site")
		}
		s := w.Map.Sites[site]
		st := w.siteState(site)
		switch {
		case kind == Gather && s.Kind == worldmap.Node, kind == Hunt && s.Kind == worldmap.SLair, kind == Rally && s.Kind == worldmap.SLair:
			if kind == Rally && s.Level < rules.O.RallyLair {
				return to, 0, no(EBad, "rallies go to lairs from level %d on", rules.O.RallyLair)
			}
			if st.Back > 0 {
				return to, 0, no(EEmpty, "nothing is there until it comes back")
			}
		case w.placeName(site) != "" && (kind == Attack || kind == Rally):
			if err := w.mayTake(p, site); err != nil {
				return to, 0, err
			}
		case s.Kind == worldmap.Behemoth && (kind == Attack || kind == Hunt || kind == Rally):
			if kind != Rally {
				return to, 0, no(EBad, "only a rally can beat a Behemoth")
			}
			if st.Back > 0 {
				return to, 0, no(EEmpty, "it was beaten today")
			}
		case w.placeName(site) != "" && kind == Reinforce:
			if a := w.heldBy(site); a == 0 || a != p.Ally {
				return to, 0, no(ENotAlly, "your alliance does not hold it")
			}
			if w.postRoom(site) < troops {
				return to, 0, no(EFull, "there is room for %d", w.postRoom(site))
			}
		case kind == Scout:
		default:
			return to, 0, no(EBad, "this march cannot go to that site")
		}
		return s.Pos, site, nil
	}
	t := w.players[city]
	if t == nil {
		return to, 0, no(ENotFound, "no such city")
	}
	w.settle(t, w.now)
	switch kind {
	case Attack, Rally:
		if err := w.mayAttack(p, t); err != nil {
			return to, 0, err
		}
	case Scout:
		if t.ID == p.ID {
			return to, 0, no(ESelf, "that is your own city")
		}
	case Reinforce:
		if t.ID == p.ID {
			return to, 0, no(ESelf, "that is your own city")
		}
		if p.Ally == 0 || p.Ally != t.Ally {
			return to, 0, no(ENotAlly, "only allies can be reinforced")
		}
		if w.guestRoom(t) < troops {
			return to, 0, no(EFull, "there is room for %d", max(0, w.guestRoom(t)))
		}
	default:
		return to, 0, no(EBad, "this march cannot go to a city")
	}
	return t.Pos, 0, nil
}

type inMarch struct {
	March int64 `json:"march"`
}

func cRecall(w *World, p *Player, in *inMarch) (any, error) {
	m := w.marches[in.March]
	if m == nil || m.Owner != p.ID {
		return nil, no(ENotFound, "no such march")
	}
	switch m.Phase {
	case Homward:
		return nil, no(EState, "it is on its way home")
	case Riding:
		return nil, no(EState, "it marches with a rally")
	case Working:
		w.stopGather(m)
	}
	if m.Kind == Rally {
		w.turnBack(m, "cancelled")
	} else {
		w.sendHome(m, 0)
		if a := w.allies[p.Ally]; a != nil && m.Kind == Join {
			w.toAllyMe(a)
		}
	}
	return map[string]any{"end": m.End}, nil
}

// cSendHome: the host of a city sends an ally's troops back.
func cSendHome(w *World, p *Player, in *inMarch) (any, error) {
	m := p.guard[in.March]
	if m == nil {
		return nil, no(ENotFound, "no such guests")
	}
	w.sendHome(m, 0)
	return nil, nil
}

func cTeleport(w *World, p *Player, in *struct {
	Q int `json:"q"`
	R int `json:"r"`
}) (any, error) {
	if stage(p) > 0 && w.now-p.Born >= int64(rules.O.TeleportDays)*day {
		return nil, no(ELocked, "the free teleport is for newcomers")
	}
	if len(w.byOwner[p.ID]) > 0 || len(p.guard) > 0 {
		return nil, no(EState, "marches are out or guests are in")
	}
	if wait := p.TeleAt + int64(rules.O.TeleportWait*1000) - w.now; p.TeleAt > 0 && wait > 0 {
		return nil, no(EWait, "again in %d s", wait/1000+1)
	}
	if len(w.incoming(p)) > 0 {
		return nil, no(EState, "an attack is on its way")
	}
	if in.Q < -w.Map.Rad || in.Q > w.Map.Rad || in.R < -w.Map.Rad || in.R > w.Map.Rad {
		return nil, no(ESpot, "outside the world")
	}
	h := worldmap.H(in.Q, in.R)
	if !w.goodSpot(h) || w.cityNear(h, rules.O.MinCityDist-1, p.ID) {
		return nil, no(ESpot, "a city cannot stand there")
	}
	w.placeCity(p, h)
	p.TeleAt = w.now
	return map[string]any{"q": in.Q, "r": in.R}, nil
}

func (w *World) goodSpot(h Hex) bool {
	if !w.Map.Inside(h) || h.Radius() > w.Map.Rad-3 || h.Radius() < rules.O.Map.Wall1+8 {
		return false
	}
	for _, s := range w.Map.Sites {
		if worldmap.Dist(s.Pos, h) <= rules.O.SiteCityDist {
			return false
		}
	}
	return w.solidGround(h)
}

// ------------------------------------------------------------------------------------------------ looking around

func cSub(w *World, p *Player, in *struct {
	Chunks []int            `json:"chunks"`
	Have   map[string]int64 `json:"have"`
}) (any, error) {
	if len(in.Chunks) > MaxSubs {
		return nil, no(ETooMany, "at most %d chunks", MaxSubs)
	}
	x := w.watch[p.ID]
	if x == nil {
		return nil, no(EState, "nobody is watching")
	}
	subs := map[int]uint32{}
	for _, c := range in.Chunks {
		if c < 0 || c >= NChunks {
			return nil, no(EBad, "no such chunk")
		}
		subs[c] = x.subs[c]
		if v := in.Have[itoa(int64(c))]; v > 0 && v <= math.MaxUint32 && subs[c] == 0 {
			subs[c] = uint32(v) // still on the phone from before
			if uint32(v) > w.chunk(c).Ver {
				subs[c] = 0
			}
		}
	}
	x.subs = subs
	w.look(x)
	return nil, nil
}

func cOverview(w *World, p *Player, _ *nothing) (any, error) { return w.overviewView(), nil }

// cFind looks a player up by name: the exact one first, then names that begin like it.
func cFind(w *World, p *Player, in *struct {
	Name string `json:"name"`
}) (any, error) {
	f := names.Fold(in.Name)
	if len(in.Name) > 64 || f == "" {
		return nil, no(EBad, "no name")
	}
	var hits []*Player
	for k, id := range w.names {
		if k == f || len(f) >= 2 && strings.HasPrefix(k, f) {
			hits = append(hits, w.players[id])
		}
	}
	sort.Slice(hits, func(i, j int) bool {
		a, b := names.Fold(hits[i].Name), names.Fold(hits[j].Name)
		if (a == f) != (b == f) {
			return a == f
		}
		return a < b
	})
	if len(hits) > 10 {
		hits = hits[:10]
	}
	out := []any{}
	for _, h := range hits {
		out = append(out, w.cityView(h))
	}
	return map[string]any{"cities": out}, nil
}

func cCity(w *World, p *Player, in *struct {
	City int64 `json:"city"`
}) (any, error) {
	t := w.players[in.City]
	if t == nil {
		return nil, no(ENotFound, "no such city")
	}
	v := w.cityView(t)
	if a := w.allies[t.Ally]; a != nil {
		v["alliance"], v["rank"] = a.Name, a.Members[t.ID].Rank
	}
	v["dist"] = worldmap.Dist(p.Pos, t.Pos)
	return v, nil
}

// ------------------------------------------------------------------------------------------------ mail

func cMailList(w *World, p *Player, in *struct {
	Before int64 `json:"before"`
}) (any, error) {
	out := []any{}
	more := false
	for i := len(p.mails) - 1; i >= 0; i-- {
		m := p.mails[i]
		if in.Before > 0 && m.ID >= in.Before {
			continue
		}
		if len(out) == 10 {
			more = true
			break
		}
		out = append(out, w.mailView(m))
	}
	return map[string]any{"mail": out, "more": more}, nil
}

type inMails struct {
	IDs []int64 `json:"ids"`
	All bool    `json:"all"`
}

func (in *inMails) has(id int64) bool { return in.All || slices.Contains(in.IDs, id) }

func cMailRead(w *World, p *Player, in *inMails) (any, error) {
	if len(in.IDs) > 100 {
		return nil, no(ETooMany, "at most 100 at a time")
	}
	for _, m := range p.mails {
		if in.has(m.ID) && !m.Read {
			m.Read = true
			w.keepExtra("mails", m.ID, m)
		}
	}
	return nil, nil
}

func cMailDelete(w *World, p *Player, in *inMails) (any, error) {
	if len(in.IDs) > 100 {
		return nil, no(ETooMany, "at most 100 at a time")
	}
	p.mails = slices.DeleteFunc(p.mails, func(m *Mail) bool {
		if in.has(m.ID) && (!in.All || m.Read) { // "all" leaves what was not read
			w.dropExtra("mails", m.ID)
			return true
		}
		return false
	})
	return nil, nil
}

// ------------------------------------------------------------------------------------------------ chat

func cChat(w *World, p *Player, in *struct {
	To   string `json:"to"`
	Text string `json:"text"`
}) (any, error) {
	if w.accounts[p.ID].Muted > w.cfg.Clock().Unix() {
		return nil, no(EMuted, "you may not write for now")
	}
	text, ok := names.Text(in.Text, rules.O.ChatText)
	if !ok {
		return nil, no(EBad, "a message has 1 to %d characters", rules.O.ChatText)
	}
	c := "world"
	switch in.To {
	case "world":
	case "ally":
		if p.Ally == 0 {
			return nil, no(ENotAlly, "you are in no alliance")
		}
		c = allyChan(p.Ally)
	default:
		return nil, no(EBad, "no such channel")
	}
	return map[string]any{"i": w.say(p, c, text).ID}, nil
}

func cChatHistory(w *World, p *Player, in *struct {
	To string `json:"to"`
}) (any, error) {
	c := "world"
	if in.To == "ally" {
		if p.Ally == 0 {
			return nil, no(ENotAlly, "you are in no alliance")
		}
		c = allyChan(p.Ally)
	} else if in.To != "world" {
		return nil, no(EBad, "no such channel")
	}
	out := []any{}
	l := w.chats[c]
	for _, m := range l[max(0, len(l)-50):] {
		if !slices.Contains(p.Block, m.From) {
			out = append(out, w.chatView(m))
		}
	}
	return map[string]any{"chat": out}, nil
}

// cChatWorld switches the world channel on or off for this phone. A line there goes to everybody who has it on, so with
// a thousand players it is the dearest thing there is to send: phones ask for it only while they show it.
func cChatWorld(w *World, p *Player, in *struct {
	On bool `json:"on"`
}) (any, error) {
	if x := w.watch[p.ID]; x != nil {
		x.world = in.On
	}
	return nil, nil
}

type inPlayer struct {
	Player int64 `json:"player"`
}

func cBlock(w *World, p *Player, in *inPlayer) (any, error) {
	if in.Player == p.ID || w.players[in.Player] == nil {
		return nil, no(ENotFound, "no such player")
	}
	if len(p.Block) >= 200 {
		return nil, no(EFull, "at most 200 blocked players")
	}
	if !slices.Contains(p.Block, in.Player) {
		p.Block = append(p.Block, in.Player)
	}
	return nil, nil
}

func cUnblock(w *World, p *Player, in *inPlayer) (any, error) {
	p.Block = slices.DeleteFunc(p.Block, func(id int64) bool { return id == in.Player })
	return nil, nil
}

// cBlocked is a command of its own because kept answers must not hold anybody's name.
func cBlocked(w *World, p *Player, _ *nothing) (any, error) {
	return map[string]any{"blocked": w.nameList(p.Block)}, nil
}

func cReport(w *World, p *Player, in *struct {
	Player int64  `json:"player"`
	Msg    int64  `json:"msg"`
	Why    string `json:"why"`
}) (any, error) {
	why, _ := names.Text(in.Why, 200)
	if utf8.RuneCountInString(why) > 200 || w.players[in.Player] == nil || in.Player == p.ID {
		return nil, no(EBad, "report a player, with at most 200 characters")
	}
	r := &Report{ID: w.id(), By: p.ID, About: in.Player, Why: why, At: w.cfg.Clock().Unix()}
	if in.Msg != 0 {
		for c, l := range w.chats {
			if c != "world" && c != allyChan(p.Ally) {
				continue
			}
			for _, m := range l {
				if m.ID == in.Msg && m.From == in.Player {
					r.Text = m.Text
				}
			}
		}
	}
	mine := 0
	for _, o := range w.reports {
		if o.By == r.By {
			mine++
		}
		if o.By == r.By && o.About == r.About && r.At-o.At < 3600 && o.Text == r.Text {
			return nil, nil // said already
		}
	}
	if mine >= 30 {
		return nil, no(EFull, "30 of your reports are still waiting to be read")
	}
	w.reports[r.ID] = r
	w.keep("reports", r.ID, "")
	return nil, nil
}

// ------------------------------------------------------------------------------------------------ alliances

func (w *World) tagOK(tag string) (string, string, error) {
	t, f, err := names.Clean(tag, 3, 4)
	if err != nil || strings.ContainsAny(t, " .-_'") || w.cfg.Filter.Rude(t) {
		return "", "", no(EName, "a tag has 3 or 4 letters or digits")
	}
	return t, f, nil
}

func cAllyNew(w *World, p *Player, in *struct {
	Name string `json:"name"`
	Tag  string `json:"tag"`
	Text string `json:"text"`
	Open *bool  `json:"open"`
}) (any, error) {
	if p.Ally != 0 {
		return nil, no(EState, "leave your alliance first")
	}
	name, fold, err := w.nameFree(in.Name, 3, 24)
	if err != nil {
		return nil, err
	}
	tag, tf, err := w.tagOK(in.Tag)
	if err != nil {
		return nil, err
	}
	if w.tags[fold] != 0 || w.tags["#"+tf] != 0 {
		return nil, no(ENameTaken, "the name or tag is taken")
	}
	if in.Text != "" {
		t, ok := names.Text(in.Text, 200)
		if !ok {
			return nil, no(EBad, "the text has at most 200 characters")
		}
		in.Text, _ = w.cfg.Filter.Clean(t)
	}
	if !w.take(p, rules.O.AllianceCost) {
		return nil, no(EPoor, "not enough resources")
	}
	a := &Alliance{ID: w.id(), Name: name, Tag: tag, Text: in.Text, Open: in.Open == nil || *in.Open, Created: w.cfg.Clock().Unix(),
		Members: map[int64]*Member{}, Asks: map[int64]int64{}}
	w.allies[a.ID] = a
	w.tags[fold], w.tags["#"+tf] = a.ID, a.ID
	w.enter(a, p, rankLead)
	return map[string]any{"alliance": a.ID}, nil
}

func (w *World) allyBrief(a *Alliance) map[string]any {
	var pw int64
	for id := range a.Members {
		pw += w.players[id].shown
	}
	return map[string]any{"id": a.ID, "name": a.Name, "tag": a.Tag, "text": a.Text, "open": a.Open, "size": len(a.Members), "power": pw}
}

func cAllyList(w *World, p *Player, in *struct {
	Name string `json:"name"`
}) (any, error) {
	f := names.Fold(in.Name)
	type row struct {
		v map[string]any
		p int64
		i int64
	}
	var l []row
	for _, a := range w.allies {
		if f != "" && !strings.HasPrefix(names.Fold(a.Name), f) && names.Fold(a.Tag) != f {
			continue
		}
		v := w.allyBrief(a)
		l = append(l, row{v, v["power"].(int64), a.ID})
	}
	sort.Slice(l, func(i, j int) bool { return l[i].p > l[j].p || l[i].p == l[j].p && l[i].i < l[j].i })
	out := []any{}
	for _, r := range l[:min(len(l), 20)] {
		out = append(out, r.v)
	}
	return map[string]any{"alliances": out}, nil
}

type inAlly struct {
	Alliance int64 `json:"alliance"`
}

func cAllyInfo(w *World, p *Player, in *inAlly) (any, error) {
	if in.Alliance == 0 {
		in.Alliance = p.Ally
	}
	a := w.allies[in.Alliance]
	if a == nil {
		return nil, no(ENotFound, "no such alliance")
	}
	v := w.allyBrief(a)
	members := []any{}
	for _, id := range w.memberIDs(a) {
		m, o := a.Members[id], w.players[id]
		x := map[string]any{"id": id, "name": o.Name, "rank": m.Rank, "power": o.shown, "stage": stage(o), "q": o.Pos.Q, "r": o.Pos.R}
		if a.ID == p.Ally { // only for friends
			x["online"], x["seen"] = w.watch[id] != nil, o.Seen
		}
		members = append(members, x)
	}
	v["members"] = members
	if m := a.Members[p.ID]; m != nil && m.Rank >= rankOffice {
		asks := []any{}
		ids := make([]int64, 0, len(a.Asks))
		for id := range a.Asks {
			ids = append(ids, id)
		}
		slices.Sort(ids)
		for _, id := range ids {
			if o := w.players[id]; o != nil {
				asks = append(asks, map[string]any{"id": id, "name": o.Name, "power": o.shown, "stage": stage(o)})
			}
		}
		v["asks"] = asks
	}
	return v, nil
}

func cAllyJoin(w *World, p *Player, in *inAlly) (any, error) {
	if p.Ally != 0 {
		return nil, no(EState, "leave your alliance first")
	}
	a := w.allies[in.Alliance]
	if a == nil {
		return nil, no(ENotFound, "no such alliance")
	}
	if len(a.Members) >= rules.O.AllianceMax {
		return nil, no(EFull, "the alliance is full")
	}
	if a.Open {
		w.enter(a, p, rankNew)
		return map[string]any{"joined": true}, nil
	}
	if len(a.Asks) >= 100 {
		return nil, no(EFull, "too many are waiting there")
	}
	a.Asks[p.ID] = w.cfg.Clock().Unix()
	w.keep("alliances", a.ID, "")
	w.toAllyMe(a)
	return map[string]any{"joined": false}, nil
}

// office returns the player's alliance when their rank is high enough.
func (w *World) office(p *Player, rank int) (*Alliance, error) {
	a := w.allies[p.Ally]
	if a == nil {
		return nil, no(ENotAlly, "you are in no alliance")
	}
	if a.Members[p.ID].Rank < rank {
		return nil, no(ERank, "only from %s up", rules.O.AllianceRanks[rank-1])
	}
	return a, nil
}

func cAllyAnswer(w *World, p *Player, in *struct {
	Player int64 `json:"player"`
	Yes    bool  `json:"yes"`
}) (any, error) {
	a, err := w.office(p, rankOffice)
	if err != nil {
		return nil, err
	}
	if _, ok := a.Asks[in.Player]; !ok {
		return nil, no(ENotFound, "nobody of that name is waiting")
	}
	o := w.players[in.Player]
	if in.Yes && o != nil {
		if len(a.Members) >= rules.O.AllianceMax {
			return nil, no(EFull, "the alliance is full")
		}
		w.settle(o, w.now)
		w.enter(a, o, rankNew)
		w.push(o.ID, "alliance", map[string]any{"joined": a.ID, "name": a.Name})
		return nil, nil
	}
	delete(a.Asks, in.Player)
	w.keep("alliances", a.ID, "")
	w.toAllyMe(a)
	return nil, nil
}

func cAllyLeave(w *World, p *Player, _ *nothing) (any, error) {
	a := w.allies[p.Ally]
	if a == nil {
		return nil, no(ENotAlly, "you are in no alliance")
	}
	w.leave(a, p)
	return nil, nil
}

func cAllyKick(w *World, p *Player, in *inPlayer) (any, error) {
	a, err := w.office(p, rankOffice)
	if err != nil {
		return nil, err
	}
	m := a.Members[in.Player]
	if m == nil || in.Player == p.ID {
		return nil, no(ENotFound, "no such member")
	}
	if m.Rank >= a.Members[p.ID].Rank {
		return nil, no(ERank, "only members below your rank")
	}
	o := w.players[in.Player]
	w.settle(o, w.now)
	w.leave(a, o)
	w.push(o.ID, "alliance", map[string]any{"left": a.ID, "name": a.Name})
	return nil, nil
}

func cAllyRank(w *World, p *Player, in *struct {
	Player int64 `json:"player"`
	Rank   int   `json:"rank"`
}) (any, error) {
	a, err := w.office(p, rankLead)
	if err != nil {
		return nil, err
	}
	m := a.Members[in.Player]
	if m == nil || in.Player == p.ID {
		return nil, no(ENotFound, "no such member")
	}
	if in.Rank < 1 || in.Rank > rankLead {
		return nil, no(EBad, "ranks go from 1 to 5")
	}
	if in.Rank == rankLead { // there is one High Keeper: they step down for the new one
		a.Members[p.ID].Rank = rankOffice
	}
	m.Rank = in.Rank
	w.keep("alliances", a.ID, "")
	w.toAllyMe(a)
	return nil, nil
}

func cAllyEdit(w *World, p *Player, in *struct {
	Text *string `json:"text"`
	Open *bool   `json:"open"`
}) (any, error) {
	a, err := w.office(p, rankOffice)
	if err != nil {
		return nil, err
	}
	if in.Text != nil && *in.Text != "" {
		t, ok := names.Text(*in.Text, 200)
		if !ok {
			return nil, no(EBad, "the text has at most 200 characters")
		}
		a.Text, _ = w.cfg.Filter.Clean(t)
	} else if in.Text != nil {
		a.Text = ""
	}
	if in.Open != nil {
		a.Open = *in.Open
	}
	w.keep("alliances", a.ID, "")
	return nil, nil
}

func cHelpAsk(w *World, p *Player, in *inID) (any, error) {
	a := w.allies[p.Ally]
	if a == nil {
		return nil, no(ENotAlly, "you are in no alliance")
	}
	for _, j := range append(slices.Clone(p.Build), p.Study) {
		if j != nil && j.ID == in.ID {
			if j.Ask {
				return nil, no(EState, "already asked")
			}
			j.Ask = true
			w.toAllyMe(a)
			return nil, nil
		}
	}
	return nil, no(ENotFound, "nothing of that name is being built or researched")
}

// cHelpAll gives one help to every timer of the alliance that this player has not helped yet: 1% of it, at least a
// minute, ten helps a timer.
func cHelpAll(w *World, p *Player, _ *nothing) (any, error) {
	owners, jobs := w.openHelp(p)
	if p.Ally == 0 {
		return nil, no(ENotAlly, "you are in no alliance")
	}
	done := map[*Player]bool{}
	for i, j := range jobs {
		j.By = append(j.By, p.ID)
		j.End -= max(int64(rules.O.HelpMin*1000), int64(float64(j.Total)*rules.O.HelpShare))
		j.End = max(j.End, w.now)
		done[owners[i]] = true
	}
	for o := range done {
		w.settle(o, w.now)
		w.touch(o)
	}
	if len(done) > 0 {
		w.toAllyMe(w.allies[p.Ally])
	}
	return map[string]any{"helped": len(jobs)}, nil
}
