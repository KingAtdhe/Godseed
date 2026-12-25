package sim

import (
	"crypto/sha256"
	"encoding/hex"
	"fmt"
	"slices"
	"strings"
	"time"

	"godseed/server/rules"
)

// What is bought with money and with Ichor. Google (package play) says whether a purchase is real; here it is credited
// once, by the hash of its token, and taken back when it was paid back. Money never buys troops, goods, Faith, Sigils
// or powers.

// Purchase is one thing bought with money.
type Purchase struct {
	ID      int64    `json:"id"`
	Player  int64    `json:"p"` // 0 = the account was deleted
	Product string   `json:"what"`
	Hash    string   `json:"hash"`            // of the token
	Token   string   `json:"token,omitempty"` // only until Google has been told what is in Todo, or (a Season Pass) until its Age ends
	Order   string   `json:"order,omitempty"`
	At      int64    `json:"at"`  // unix seconds
	EUR     float64  `json:"eur"` // the list price; 0 for one brought along from another world or the one-player game
	Test    bool     `json:"test,omitempty"`
	Todo    string   `json:"todo,omitempty"` // "keep" (acknowledge) or "use" (consume)
	Season  int      `json:"season"`
	Steps   []string `json:"steps,omitempty"` // of the Pass's bought side taken in a season that is over
	Void    int64    `json:"void,omitempty"`  // unix seconds: paid back, and taken back here
}

// Tithe is the Temple Tithe: days bought in all since From, days paid out.
type Tithe struct {
	From int64 `json:"from"`
	Days int   `json:"days"`
	Paid int   `json:"paid"`
}

const (
	pact, tithe, pass = "starter_pact", "temple_tithe", "season_pass"
	founder           = "banner:founder"
)

// Hash names a token without telling it.
func Hash(token string) string {
	h := sha256.Sum256([]byte(token))
	return hex.EncodeToString(h[:])
}

// shopID is what the app hands Google with a purchase (obfuscated account id): it ties the purchase to this account.
func (w *World) shopID(p *Player) string { return Hash("godseed shop " + w.accounts[p.ID].Key)[:40] }

func (p *Player) titheOn(now int64) bool {
	return p.Tithe != nil && now < p.Tithe.From+int64(p.Tithe.Days)*day
}

// looksOf are the looks a product gives.
func looksOf(product string) (out []string) {
	x := rules.R.Shop.Products[product]
	switch {
	case x == nil:
	case product == pact:
		return []string{pact, founder}
	case x.Look == "all":
		for _, d := range rules.R.Domains {
			out = append(out, "look:"+d)
		}
	case x.Look != "":
		return []string{"look:" + x.Look}
	}
	return
}

func (w *World) purchasesOf(id int64) (out []*Purchase) {
	for _, u := range w.bought {
		if u.Player == id {
			out = append(out, u)
		}
	}
	slices.SortFunc(out, func(a, b *Purchase) int { return int(a.ID - b.ID) })
	return
}

// monthSpent is what an account has spent in this calendar month (UTC).
func (w *World) monthSpent(p *Player) (sum float64) {
	now := w.cfg.Clock().UTC()
	from := time.Date(now.Year(), now.Month(), 1, 0, 0, 0, 0, time.UTC).Unix()
	for _, u := range w.purchasesOf(p.ID) {
		if u.At >= from && u.Void == 0 {
			sum += u.EUR
		}
	}
	return
}

// closed is why a product cannot be bought now, nil when it can. Whoever has not told their age counts as under 18.
func (w *World) closed(p *Player, product string) error {
	x := rules.R.Shop.Products[product]
	if x == nil {
		return no(EBad, "no such product")
	}
	if l := looksOf(product); product == pass && p.PassFor == w.m.Season || len(l) > 0 && !slices.ContainsFunc(l, func(s string) bool { return !has(p.Own, s) }) {
		return no(EOwned, "they have it already")
	}
	if sum := w.monthSpent(p); p.Age != grownUp && sum+x.EUR > rules.R.Shop.TeenCap+0.001 {
		return no(ELimit, "under 18 the shop closes at %.0f euros a month; %.2f are spent", rules.R.Shop.TeenCap, sum)
	}
	return nil
}

const (
	under18 = 1
	grownUp = 2
)

// Bought tells whether a token is known here. When the account asking has it, the answer is what purchase answers again.
func (w *World) Bought(account int64, product, token string) (any, error) {
	w.lock()
	defer w.unlock()
	return w.known(account, product, token)
}

func (w *World) known(account int64, product, token string) (any, error) {
	u := w.tokens[Hash(token)]
	switch {
	case u == nil:
		return nil, nil
	case u.Product != product:
		return nil, no(ENotBought, "this purchase is of something else")
	case u.Void != 0:
		return nil, no(ENotBought, "it was paid back")
	case u.Player == account:
		return map[string]any{"product": product, "again": true}, nil
	case u.Player == 0 && len(looksOf(product)) > 0: // its account was deleted: the looks may be worn by the next one
		p := w.players[account]
		if p == nil {
			return nil, no(ENoPlayer, "join first")
		}
		u.Player, u.EUR = account, 0
		w.keep("purchases", u.ID, "")
		w.credit(p, u, false)
		w.touch(p)
		return map[string]any{"product": product, "again": true, "own": looksOf(product)}, nil
	}
	return nil, no(EOtherAccount, "another account has used this purchase")
}

// Sale is what Google said about a token.
type Sale struct {
	Product, Token, Order, Account string
	Test                           bool
	Delivered                      bool // used up or acknowledged before: brought along from elsewhere
}

// Credit hands out a purchase that Google confirmed, once for each token.
func (w *World) Credit(account int64, s Sale) (any, error) {
	w.lock()
	defer w.unlock()
	if w.broken != nil {
		return nil, no(EUnavailable, "the world cannot save at the moment")
	}
	p := w.players[account]
	if p == nil {
		return nil, no(ENoPlayer, "join first")
	}
	if again, err := w.known(account, s.Product, s.Token); again != nil || err != nil {
		return again, err
	}
	x := rules.R.Shop.Products[s.Product]
	if x == nil {
		return nil, no(EBad, "no such product")
	}
	if s.Account != "" && s.Account != w.shopID(p) {
		return nil, no(EOtherAccount, "this was bought for another account")
	}
	looks := looksOf(s.Product)
	if s.Delivered && len(looks) == 0 {
		return nil, no(ENotBought, "it was used elsewhere")
	}
	u := &Purchase{ID: w.id(), Player: account, Product: s.Product, Hash: Hash(s.Token), Order: s.Order, At: w.cfg.Clock().Unix(), Test: s.Test, Season: w.m.Season}
	if !s.Delivered {
		if err := w.closed(p, s.Product); err != nil { // not delivered: Google gives the money back after three days
			return nil, err
		}
		u.EUR, u.Token, u.Todo = x.EUR, s.Token, "use"
		if x.Keep {
			u.Todo = "keep"
		}
	}
	w.bought[u.ID], w.tokens[u.Hash] = u, u
	w.keep("purchases", u.ID, "")
	w.settle(p, w.now)
	got := w.credit(p, u, !s.Delivered)
	w.touch(p)
	out := map[string]any{"product": s.Product, "got": got}
	if len(looks) > 0 {
		out["own"] = looks
	}
	return out, nil
}

// credit gives a purchase's looks and, when it is new, what is used up.
func (w *World) credit(p *Player, u *Purchase, fresh bool) (got Stock) {
	for _, l := range looksOf(u.Product) {
		p.own(l)
	}
	for _, l := range looksOf(u.Product) {
		if u.Product != pact {
			w.wear(p, l, true)
		}
	}
	if !fresh {
		return
	}
	got = w.give(p, Stock{rules.Ichor: rules.R.Shop.Products[u.Product].Ichor})
	switch u.Product {
	case pact:
		p.Builder = max(w.now, p.Builder, p.Born+int64(rules.R.City.SecondDays)*day) + int64(rules.R.Shop.PactDays)*day
	case tithe:
		if !p.titheOn(w.now) {
			p.Tithe = &Tithe{From: w.now}
		}
		p.Tithe.Days += rules.R.Shop.TitheDays
		got[rules.Ichor] += w.payTithe(p)
	case pass:
		p.PassFor = w.m.Season
	}
	return
}

// payTithe pays the Tithe for every day begun and not paid yet, never more than was bought.
func (w *World) payTithe(p *Player) int64 {
	t := p.Tithe
	if t == nil {
		return 0
	}
	due := min(int((w.now-t.From)/day)+1, t.Days) - t.Paid
	if due <= 0 {
		return 0
	}
	t.Paid += due
	n := int64(due) * rules.R.Shop.Tithe
	w.give(p, Stock{rules.Ichor: n})
	w.push(p.ID, "tithe", map[string]any{"ichor": n})
	return n
}

// payTithes is for the morning.
func (w *World) payTithes() {
	for _, id := range w.playerIDs() {
		if p := w.players[id]; p.Tithe != nil && p.Tithe.Paid < p.Tithe.Days {
			w.settle(p, w.now)
			w.payTithe(p)
			w.touch(p)
		}
	}
}

// payDebt: Ichor that was paid back but had been spent is taken from what comes in later.
func (p *Player) payDebt() {
	if n := min(p.Owe, p.Stock[rules.Ichor]); n > 0 {
		p.Owe -= n
		p.Stock[rules.Ichor] -= n
		p.Out[rules.Ichor] += n
	}
}

// Voided takes a purchase back that was paid back. false = unknown here, or done before.
func (w *World) Voided(token string) bool {
	w.lock()
	defer w.unlock()
	u := w.tokens[Hash(token)]
	if u == nil || u.Void != 0 || w.broken != nil {
		return false
	}
	u.Void, u.Token, u.Todo = w.cfg.Clock().Unix(), "", ""
	w.keep("purchases", u.ID, "")
	p := w.players[u.Player]
	if p == nil {
		return true
	}
	w.settle(p, w.now)
	was := p.Owe
	if u.EUR > 0 { // else only its looks were given
		p.Owe += rules.R.Shop.Products[u.Product].Ichor
		switch u.Product {
		case pact:
			p.Builder -= int64(rules.R.Shop.PactDays) * day
		case tithe:
			if t := p.Tithe; t != nil {
				t.Days = max(0, t.Days-rules.R.Shop.TitheDays)
				if over := t.Paid - t.Days; over > 0 {
					p.Owe += int64(over) * rules.R.Shop.Tithe
					t.Paid = t.Days
				}
			}
		case pass:
			w.passBack(p, u)
		}
	}
	for _, l := range looksOf(u.Product) {
		if !slices.ContainsFunc(w.purchasesOf(p.ID), func(o *Purchase) bool { return o.Void == 0 && has(looksOf(o.Product), l) }) {
			w.disown(p, l)
		}
	}
	owed := p.Owe - was
	w.touch(p) // takes what is there
	w.push(p.ID, "refund", map[string]any{"product": u.Product, "ichor": owed, "owed": p.Owe})
	return true
}

func (w *World) disown(p *Player, what string) {
	p.Own = slices.DeleteFunc(p.Own, func(s string) bool { return s == what })
	w.wear(p, what, false)
}

// passBack takes back what the bought side of a Season Pass gave.
func (w *World) passBack(p *Player, u *Purchase) {
	steps := u.Steps
	if u.Season == w.m.Season {
		steps = paidSteps(p)
		p.PassGot = slices.DeleteFunc(p.PassGot, func(s string) bool { return s[0] == 'p' })
		p.PassFor = 0
	}
	for _, s := range steps {
		var n int
		fmt.Sscanf(s, "p%d", &n)
		g := rules.R.Shop.Pass.Steps[n].Paid
		p.Owe += g.Goods[rules.Ichor]
		for r, v := range g.Goods { // speed-ups that were used are let go
			if v = min(v, p.Stock[r]); v > 0 && rules.Res(r) != rules.Ichor {
				p.Stock[r] -= v
				p.Out[r] += v
			}
		}
		if g.Own != "" {
			w.disown(p, g.Own)
		}
		if g.Title != "" {
			p.Titles = slices.DeleteFunc(p.Titles, func(t Title) bool { return t.Season == u.Season && t.Title == g.Title })
		}
	}
}

func paidSteps(p *Player) (out []string) {
	for _, s := range p.PassGot {
		if s[0] == 'p' {
			out = append(out, s)
		}
	}
	return
}

// endPasses: the Age ends, its Season Passes are used up at Google, so that the next one can be bought.
func (w *World) endPasses() {
	for _, u := range w.bought {
		if u.Product == pass && u.Season == w.m.Season && u.Void == 0 && u.Steps == nil {
			u.Steps = []string{}
			if p := w.players[u.Player]; p != nil {
				u.Steps = append(u.Steps, paidSteps(p)...)
			}
			if u.Token != "" {
				u.Todo = "use"
			}
			w.keep("purchases", u.ID, "")
		}
	}
}

// forget cuts the tie between an account that is deleted and its purchases. What is left (a hash, the product, the day)
// stops a token from being used twice.
func (w *World) forget(id int64) {
	for _, u := range w.purchasesOf(id) {
		u.Player, u.Order = 0, ""
		if u.Product == pass && u.Token != "" {
			u.Todo = "use"
		}
		w.keep("purchases", u.ID, "")
	}
}

// Errand is something Google has still to be told.
type Errand struct {
	ID             int64
	Product, Token string
	Use            bool // consume, else acknowledge
}

// Errands lists what Google has still to be told, oldest first.
func (w *World) Errands() (out []Errand) {
	w.lock()
	defer w.unlock()
	for _, u := range w.bought {
		if u.Todo != "" && u.Token != "" {
			out = append(out, Errand{u.ID, u.Product, u.Token, u.Todo == "use"})
		}
	}
	slices.SortFunc(out, func(a, b Errand) int { return int(a.ID - b.ID) })
	return
}

// Told marks an errand as done.
func (w *World) Told(e Errand) {
	w.lock()
	defer w.unlock()
	u := w.bought[e.ID]
	if u == nil || e.Use != (u.Todo == "use") {
		return
	}
	u.Todo = ""
	if u.Product != pass || e.Use { // a Pass's token is needed once more when the Age ends
		u.Token = ""
	}
	w.keep("purchases", u.ID, "")
}

// ------------------------------------------------------------------------------------------------ commands

func cShop(w *World, p *Player, _ *nothing) (any, error) {
	l := []any{}
	ids := make([]string, 0, len(rules.R.Shop.Products))
	for id := range rules.R.Shop.Products {
		ids = append(ids, id)
	}
	slices.Sort(ids)
	for _, id := range ids {
		v := map[string]any{"id": id, "eur": rules.R.Shop.Products[id].EUR}
		if err := w.closed(p, id); err != nil {
			v["why"] = err.(*Err).Code
		}
		l = append(l, v)
	}
	return map[string]any{"open": w.cfg.Shop, "account": w.shopID(p), "products": l, "looks": rules.R.Shop.Looks, "spent": w.monthSpent(p), "cap": rules.R.Shop.TeenCap}, nil
}

// cAge: told once. Nobody grows up by tapping again; operators can correct a mistake.
func cAge(w *World, p *Player, in *struct {
	Adult *bool `json:"adult"`
}) (any, error) {
	if in.Adult == nil {
		return nil, no(EBad, "adult: true or false")
	}
	switch {
	case !*in.Adult:
		p.Age = under18
	case p.Age == under18:
		return nil, no(EState, "told already")
	default:
		p.Age = grownUp
	}
	return nil, nil
}

func cBuyLook(w *World, p *Player, in *inID) (any, error) {
	cost, ok := rules.R.Shop.Looks[in.ID]
	if !ok {
		return nil, no(ENotFound, "no such look")
	}
	if has(p.Own, in.ID) {
		return nil, no(EOwned, "they have it already")
	}
	if !w.take(p, Stock{rules.Ichor: cost}) {
		return nil, no(EPoor, "needs %d Ichor", cost)
	}
	p.own(in.ID)
	return map[string]any{"cost": cost}, nil
}

func cWear(w *World, p *Player, in *struct {
	ID string `json:"id"`
	On bool   `json:"on"`
}) (any, error) {
	if !has(p.Own, in.ID) || !strings.Contains(in.ID, ":") {
		return nil, no(ENotFound, "not theirs")
	}
	w.wear(p, in.ID, in.On)
	return nil, nil
}

// wear puts something on or off: one look a domain, one banner, one trail.
func (w *World) wear(p *Player, what string, on bool) {
	kind, _, _ := strings.Cut(what, ":")
	p.Wear = slices.DeleteFunc(p.Wear, func(s string) bool { return s == what || kind != "look" && strings.HasPrefix(s, kind+":") && on })
	if on {
		p.Wear = append(p.Wear, what)
	}
	w.cityChanged(p)
}

// worn is what others see: on the city the look of the god's own domain and the banner, on a march the banner and the trail.
func (p *Player) worn(march bool) (out []string) {
	for _, s := range p.Wear {
		if s == "look:"+p.Domain && !march || strings.HasPrefix(s, "banner:") || strings.HasPrefix(s, "trail:") && march {
			out = append(out, s)
		}
	}
	return
}

func (w *World) shopView(p *Player) map[string]any {
	v := map[string]any{"own": append([]string{}, p.Own...), "wear": append([]string{}, p.Wear...), "owed": p.Owe, "age": []string{"", "under18", "adult"}[p.Age], "builder": int64(0)}
	if p.Builder > w.now {
		v["builder"] = p.Builder
	}
	if p.titheOn(w.now) {
		v["tithe"] = p.Tithe.From + int64(p.Tithe.Days)*day
	}
	return v
}

// SetAge corrects an age (support).
func (w *World) SetAge(name string, adult bool) bool {
	w.lock()
	defer w.unlock()
	p := w.find(name)
	if p == nil {
		return false
	}
	p.Age = under18
	if adult {
		p.Age = grownUp
	}
	w.touch(p)
	return true
}

// PurchasesOf lists what a player bought (support).
func (w *World) PurchasesOf(name string) ([]map[string]any, bool) {
	w.lock()
	defer w.unlock()
	p := w.find(name)
	if p == nil {
		return nil, false
	}
	return w.purchaseViews(p.ID), true
}

func (w *World) purchaseViews(id int64) []map[string]any {
	out := []map[string]any{}
	for _, u := range w.purchasesOf(id) {
		out = append(out, map[string]any{"product": u.Product, "at": u.At, "eur": u.EUR, "order": u.Order, "test": u.Test, "paid_back": u.Void})
	}
	return out
}
