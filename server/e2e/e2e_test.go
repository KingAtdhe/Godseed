// Package e2e tests the service from outside, over real sockets.
package e2e

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net"
	"net/http"
	"net/http/httptest"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"sync"
	"syscall"
	"testing"
	"time"

	"crypto/hmac"
	"crypto/sha256"
	"encoding/base64"

	"godseed/server/auth"
	"godseed/server/bot"
	"godseed/server/client"
	"godseed/server/gate"
	"godseed/server/internal/testdb"
	"godseed/server/rules"
	"godseed/server/sim"
	"godseed/server/store"
	"godseed/server/worldmap"
)

type obj = client.Obj

var land = worldmap.Generate(7)
var nakamaKey = []byte("a key of a test Nakama")

type server struct {
	t    *testing.T
	w    *sim.World
	g    *gate.Gate
	url  string // ws
	http string
	ses  *auth.Sessions
}

// serve runs a world without a database behind a real HTTP server.
func serve(t *testing.T, cfg gate.Config) *server {
	w, err := sim.New(sim.Config{Seed: 7, Map: land}, store.State{})
	if err != nil {
		t.Fatal(err)
	}
	s := &server{t: t, w: w, ses: &auth.Sessions{Key: []byte("0123456789abcdef0123456789abcdef"), TTL: time.Hour}}
	cfg.Sessions, cfg.Device, cfg.Nakama = s.ses, auth.Device{}, auth.Nakama{Key: nakamaKey}
	s.g = gate.New(w, cfg)
	h := httptest.NewServer(s.g.Handler())
	ctx, stop := context.WithCancel(context.Background())
	go s.g.Run(ctx)
	t.Cleanup(func() { s.g.Shutdown(); stop(); h.Close() })
	s.http, s.url = h.URL, strings.Replace(h.URL, "http", "ws", 1)+"/v1/ws"
	return s
}

func ctx(t *testing.T) context.Context {
	c, cancel := context.WithTimeout(context.Background(), 60*time.Second)
	t.Cleanup(cancel)
	return c
}

func (s *server) dial() *client.Client {
	s.t.Helper()
	c, err := client.Dial(ctx(s.t), s.url)
	if err != nil {
		s.t.Fatal(err)
	}
	s.t.Cleanup(func() { c.Close() })
	return c
}

func (s *server) hello(in obj) *client.Client {
	s.t.Helper()
	c := s.dial()
	if err := c.Hello(ctx(s.t), in); err != nil {
		s.t.Fatal(err)
	}
	return c
}

func (s *server) player(name string) *client.Client {
	s.t.Helper()
	c := s.hello(obj{"register": true})
	s.must(c, "join", obj{"name": name, "domain": "ember"})
	wait(s.t, "own city", func() bool { return c.Me().Who.ID != 0 })
	return c
}

func (s *server) must(c *client.Client, cmd string, in obj) json.RawMessage {
	s.t.Helper()
	a, err := c.Call(ctx(s.t), cmd, client.Key(), in)
	if err != nil {
		s.t.Fatalf("%s %v: %v", cmd, in, err)
	}
	return a.D
}

func (s *server) no(c *client.Client, code, cmd string, in obj) {
	s.t.Helper()
	if _, err := c.Call(ctx(s.t), cmd, client.Key(), in); client.Code(err) != code {
		s.t.Fatalf("%s %v: got %v, want %s", cmd, in, err, code)
	}
}

func wait(t *testing.T, what string, f func() bool) {
	t.Helper()
	for i := 0; i < 500; i++ {
		if f() {
			return
		}
		time.Sleep(20 * time.Millisecond)
	}
	t.Fatalf("waited in vain for: %s", what)
}

func (s *server) sound() {
	s.t.Helper()
	if _, bad := s.w.Check(); len(bad) > 0 {
		s.t.Fatalf("the books are wrong: %v", bad)
	}
}

// ------------------------------------------------------------------------------------------------

func TestFromSignInToSeeingAnotherCity(t *testing.T) {
	s := serve(t, gate.Config{})
	a, b := s.player("Alba"), s.player("Bruno")
	wb := b.Me().Who
	// find by name, look there, see the city with name, domain, stage, power and shield
	var f struct{ Cities []client.City }
	json.Unmarshal(s.must(a, "find", obj{"name": "bru"}), &f)
	if len(f.Cities) != 1 || f.Cities[0].Name != "Bruno" || f.Cities[0].Q != wb.Q {
		t.Fatalf("found %+v", f)
	}
	s.must(a, "sub", obj{"chunks": client.Around(wb.Q, wb.R, 1)})
	see := func() (x client.City) {
		for _, c := range a.Cities() {
			if c.Name == "Bruno" {
				x = c
			}
		}
		return
	}
	wait(t, "Bruno on Alba's map", func() bool { return see().ID == wb.ID })
	if see().Shield == 0 || see().Domain != 0 {
		t.Fatalf("%+v", see())
	}
	// a change comes as a delta
	s.must(b, "alliance_new", obj{"name": "The Dawn", "tag": "DWN"})
	wait(t, "the new tag", func() bool { return see().Tag == "DWN" })
	var o struct {
		Cities []int64
		Tags   map[string]string
	}
	json.Unmarshal(s.must(a, "overview", nil), &o)
	if len(o.Cities) != 10 {
		t.Fatalf("overview: %+v", o)
	}
	if bad := append(a.Faults(), b.Faults()...); len(bad) > 0 {
		t.Fatal(bad)
	}
}

func TestFogOfWar(t *testing.T) {
	s := serve(t, gate.Config{NoLimits: true})
	a := s.player("Alba")
	me := a.Me().Who
	var others []*client.Client
	for i := 0; i < 7; i++ { // the 7th newcomer lands in Alba's sector again
		others = append(others, s.player(fmt.Sprint("Other ", i)))
	}
	near, far := others[5], others[0]
	if worldmap.Dist(worldmap.H(near.Me().Who.Q, near.Me().Who.R), worldmap.H(me.Q, me.R)) > 30 {
		t.Fatal("test set-up: the seventh city is not near the first")
	}
	send := func(c *client.Client) int64 {
		w := c.Me().Who
		best, bd := 0, 999
		for i, x := range land.Sites {
			if d := worldmap.Dist(x.Pos, worldmap.H(w.Q, w.R)); x.Kind == worldmap.Node && d < bd && d > 3 {
				best, bd = i, d
			}
		}
		var out struct{ March int64 }
		json.Unmarshal(s.must(c, "march", obj{"kind": "gather", "site": best, "units": obj{"Militia": 1}}), &out)
		return out.March
	}
	w := far.Me().Who
	s.must(a, "sub", obj{"chunks": append(client.Around(me.Q, me.R, 1), client.Around(w.Q, w.R, 1)...)})
	hidden, shown := send(far), send(near)
	sees := func(id int64) bool {
		for _, m := range a.Marches() {
			if m.ID == id {
				return true
			}
		}
		return false
	}
	if worldmap.Dist(worldmap.H(near.Me().Who.Q, near.Me().Who.R), worldmap.H(me.Q, me.R)) <= rules.O.CitySight {
		wait(t, "the neighbour's march", func() bool { return sees(shown) })
	}
	time.Sleep(1500 * time.Millisecond)
	if sees(hidden) {
		t.Fatal("a march on the other side of the world shines through the fog")
	}
}

func TestAbuse(t *testing.T) {
	s := serve(t, gate.Config{NoLimits: true})
	a, b := s.player("Alba"), s.player("Bruno")
	shielded := b.Me().Who.ID

	// a repeated command: one order, two answers
	key := client.Key()
	one, err := a.Call(ctx(t), "train", key, obj{"type": "Militia", "n": 3})
	two, err2 := a.Call(ctx(t), "train", key, obj{"type": "Militia", "n": 3})
	if err != nil || err2 != nil || one.Replay || !two.Replay || one.Rev != two.Rev {
		t.Fatal("replay", err, err2, one, two)
	}
	if a.Me().Stock.Have[rules.Grain] != 1500-3*40 {
		t.Fatalf("paid %d", 1500-a.Me().Stock.Have[rules.Grain])
	}
	// troops that are not there, a shielded city, a site that is no field, numbers out of this world
	s.no(a, "no_troops", "march", obj{"kind": "gather", "site": firstNode, "units": obj{"Militia": 7}})
	s.no(a, "shielded", "march", obj{"kind": "attack", "city": shielded, "units": obj{"Militia": 3}})
	s.no(a, "bad_request", "march", obj{"kind": "gather", "site": firstNode, "units": obj{"Militia": -3}})
	s.no(a, "bad_request", "march", obj{"kind": "gather", "site": firstNode, "units": obj{"Dragon": 3}})
	s.no(a, "bad_request", "march", obj{"kind": "gather", "site": 0, "units": obj{"Militia": 3}})
	s.no(a, "not_found", "march", obj{"kind": "gather", "site": 1 << 40, "units": obj{"Militia": 3}})
	s.no(a, "bad_request", "train", obj{"type": "Militia", "n": 1e18})
	s.no(a, "bad_request", "train", obj{"type": "Militia", "n": "many"})
	s.no(a, "not_found", "recall", obj{"march": 1})
	s.no(a, "unknown_command", "grant", obj{"grain": 1000})

	// twenty marches at once with the same six Militia: exactly one leaves
	var wg sync.WaitGroup
	var mu sync.Mutex
	won := 0
	for range 20 {
		wg.Go(func() {
			if _, err := a.Call(ctx(t), "march", client.Key(), obj{"kind": "gather", "site": firstNode, "units": obj{"Militia": 6}}); err == nil {
				mu.Lock()
				won++
				mu.Unlock()
			}
		})
	}
	wg.Wait()
	if won != 1 {
		t.Fatalf("the same troops left %d times", won)
	}
	// somebody else's march
	m := a.Me().Marches[0].ID
	s.no(b, "not_found", "recall", obj{"march": m})
	s.sound()
}

var firstNode = func() int {
	for i, x := range land.Sites {
		if x.Kind == worldmap.Node && land.Ring(x.Pos) == worldmap.ROuter {
			return i
		}
	}
	return -1
}()

func TestBadSignIns(t *testing.T) {
	s := serve(t, gate.Config{NoLimits: true})
	good := s.player("Alba").Welcome
	other := &auth.Sessions{Key: []byte("ffffffffffffffffffffffffffffffff"), TTL: time.Hour}
	forged, _ := other.Issue(good.Account)
	old := &auth.Sessions{Key: s.ses.Key, TTL: -time.Minute}
	expired, _ := old.Issue(good.Account)
	nobody, _ := s.ses.Issue(999999)
	for _, c := range []struct {
		in   obj
		code string
	}{
		{obj{"token": forged}, "sign_in"}, {obj{"token": expired}, "token_expired"}, {obj{"token": nobody}, "sign_in"}, {obj{"token": good.Token + "x"}, "sign_in"},
		{obj{"device": auth.NewSecret()}, "sign_in"}, {obj{"device": "short"}, "sign_in"}, {obj{}, "sign_in"},
		{obj{"token": good.Token, "register": true}, "sign_in"}, {obj{"nakama": "a.b.c"}, "sign_in"},
	} {
		x := s.dial()
		if err := x.Hello(ctx(t), c.in); client.Code(err) != c.code {
			t.Errorf("%v: %v, want %s", c.in, err, c.code)
		}
		<-x.Done() // and the door closes
	}
	// a command before hello, the wrong version
	x := s.dial()
	if _, err := x.Call(ctx(t), "build", client.Key(), obj{"id": "sanctum"}); client.Code(err) != "sign_in" {
		t.Error(err)
	}
	x = s.dial()
	if _, err := x.Call(ctx(t), "hello", "", obj{"v": 99, "register": true}); client.Code(err) != "version" {
		t.Error(err)
	}
	// the right ones
	if c := s.hello(obj{"device": good.Device}); c.Welcome.Account != good.Account {
		t.Error("another account")
	}
	body := base64.RawURLEncoding.EncodeToString([]byte(`{"alg":"HS256","typ":"JWT"}`)) + "." + base64.RawURLEncoding.EncodeToString(
		fmt.Appendf(nil, `{"tid":"t","uid":"9d2b1c6e-0a3f-4a55-8f61-2d7c5e0b9a11","usn":"x","exp":%d}`, time.Now().Unix()+60))
	h := hmac.New(sha256.New, nakamaKey)
	h.Write([]byte(body))
	tok := body + "." + base64.RawURLEncoding.EncodeToString(h.Sum(nil))
	n1, n2 := s.hello(obj{"nakama": tok}), s.hello(obj{"nakama": tok})
	if n1.Welcome.Account != n2.Welcome.Account || n1.Welcome.Account == good.Account {
		t.Error("a Nakama user must have one account of their own")
	}
	s.sound()
}

func TestLimits(t *testing.T) {
	s := serve(t, gate.Config{RegsHour: 3})
	a := s.player("Alba")
	// a message that is too large ends the connection
	big := s.player("Bigmouth")
	big.Raw([]byte(`{"id":1,"t":"chat","d":{"to":"world","text":"` + strings.Repeat("a", 20000) + `"}}`))
	select {
	case <-big.Done():
	case <-time.After(5 * time.Second):
		t.Fatal("an oversized message was swallowed")
	}
	// chat
	n := 0
	for range 12 {
		if _, err := a.Call(ctx(t), "chat", "", obj{"to": "world", "text": "hello"}); client.Code(err) == "rate_limited" {
			n++
		}
	}
	if n < 6 {
		t.Fatalf("only %d of 12 messages in a row were stopped", n)
	}
	// new accounts from one address
	s.hello(obj{"register": true})
	x := s.dial()
	if err := x.Hello(ctx(t), obj{"register": true}); client.Code(err) != "rate_limited" {
		t.Fatal(err)
	}
	// nonsense ends the connection after a while
	for range 20 {
		a.Raw([]byte("nonsense"))
	}
	select {
	case <-a.Done():
	case <-time.After(5 * time.Second):
		t.Fatal("nonsense is tolerated for ever")
	}
}

func TestResume(t *testing.T) {
	s := serve(t, gate.Config{NoLimits: true})
	a, b := s.player("Alba"), s.player("Bruno")
	w := a.Me().Who
	s.must(a, "sub", obj{"chunks": client.Around(w.Q, w.R, 1)})
	s.must(a, "chat_world", obj{"on": true})
	s.must(a, "train", obj{"type": "Militia", "n": 2})
	a.Cut()
	<-a.Done()
	s.must(b, "chat", obj{"to": "world", "text": "did you get this?"})
	c := s.dial()
	var mu sync.Mutex
	got := ""
	c.OnPush = func(k string, d json.RawMessage) {
		if k == "chat" {
			mu.Lock()
			got += string(d)
			mu.Unlock()
		}
	}
	if err := c.Resume(ctx(t), a); err != nil || !c.Welcome.Resumed {
		t.Fatal(err, c.Welcome)
	}
	wait(t, "the message from the time away", func() bool { mu.Lock(); defer mu.Unlock(); return strings.Contains(got, "did you get this?") })
	s.must(c, "collect", obj{})
	if len(c.Me().Train) != 1 {
		t.Fatal("the picture of the city is gone")
	}
	if f := c.Faults(); len(f) > 0 {
		t.Fatal(f)
	}
	// a session that is not mine, or not there any more
	d := s.dial()
	if err := d.Hello(ctx(t), obj{"token": b.Welcome.Token, "resume": obj{"session": c.Welcome.Session, "seq": 3}}); err != nil || d.Welcome.Resumed || d.Welcome.Account != b.Welcome.Account {
		t.Fatal("took over somebody's session", err)
	}
	// a second phone takes the first one's place
	s.hello(obj{"device": a.Welcome.Device})
	select {
	case <-c.Done():
	case <-time.After(5 * time.Second):
		t.Fatal("two phones play one city")
	}
}

func TestExportAndDelete(t *testing.T) {
	s := serve(t, gate.Config{NoLimits: true})
	a, b := s.player("Alba"), s.player("Bruno")
	s.must(a, "chat", obj{"to": "world", "text": "remember me"})
	req := func(m, path, tok string) (int, string) {
		r, _ := http.NewRequest(m, s.http+path, nil)
		r.Header.Set("Authorization", "Bearer "+tok)
		res, err := http.DefaultClient.Do(r)
		if err != nil {
			t.Fatal(err)
		}
		defer res.Body.Close()
		x, _ := io.ReadAll(res.Body)
		return res.StatusCode, string(x)
	}
	if c, _ := req("GET", "/v1/account/export", "nonsense"); c != 401 {
		t.Fatal(c)
	}
	if c, x := req("GET", "/v1/account/export", a.Welcome.Token); c != 200 || !strings.Contains(x, "remember me") || !strings.Contains(x, "Alba") || strings.Contains(x, a.Welcome.Device) {
		t.Fatal(c, x)
	}
	s.no(a, "bad_request", "account_delete", obj{})
	if _, err := a.Call(ctx(t), "account_delete", "", obj{"confirm": "DELETE"}); err != nil {
		t.Fatal(err)
	}
	<-a.Done()
	if c, _ := req("GET", "/v1/account/export", a.Welcome.Token); c != 404 {
		t.Fatal("the token of a deleted account still opens something:", c)
	}
	x := s.dial()
	if err := x.Hello(ctx(t), obj{"device": a.Welcome.Device}); client.Code(err) != "sign_in" {
		t.Fatal(err)
	}
	if h := s.must(b, "chat_history", obj{"to": "world"}); strings.Contains(string(h), "remember me") {
		t.Fatal("the chat still remembers")
	}
	if c, _ := req("DELETE", "/v1/account", b.Welcome.Token); c != 204 {
		t.Fatal(c)
	}
	s.sound()
}

// TestBotsPlay runs a small crowd in one process: under the race detector it covers every lock.
func TestBotsPlay(t *testing.T) {
	s := serve(t, gate.Config{NoLimits: true})
	s.w.SetSpeed(3000) // 72 hours of shield pass in a minute and a half
	run, stop := context.WithTimeout(context.Background(), 25*time.Second)
	defer stop()
	var wg sync.WaitGroup
	for i := range 40 {
		b := bot.New(bot.Options{URL: s.url, Land: land, Seed: uint64(i), Think: 60 * time.Millisecond, Name: fmt.Sprint("Bot ", i), Domain: rules.R.Domains[i%5], Drop: 0.01})
		if err := b.Start(run); err != nil {
			t.Fatal(err)
		}
		wg.Go(func() {
			if err := b.Run(run); err != nil {
				t.Error(err)
			}
		})
	}
	wg.Wait()
	s.sound()
	z := s.w.Sizes()
	t.Logf("%+v", z.Stats)
	if z.Stats.Marches == 0 || z.Stats.Battles == 0 {
		t.Error("nothing happened")
	}
}

// ------------------------------------------------------------------------------------------------ kill -9

func freePort(t *testing.T) string {
	l, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	defer l.Close()
	return l.Addr().String()
}

type process struct {
	cmd *exec.Cmd
	log *bytes.Buffer
	pub string
	adm string
}

func (p *process) url() string { return "ws://" + p.pub + "/v1/ws" }

func start(t *testing.T, bin, dsn, dir, speed string) *process {
	t.Helper()
	p := &process{pub: freePort(t), adm: freePort(t), log: &bytes.Buffer{}}
	p.cmd = exec.Command(bin, "-listen", p.pub, "-admin", p.adm, "-journal", dir, "-seed", "7", "-speed", speed, "-no-limits")
	p.cmd.Env = append(os.Environ(), "GODSEED_DB="+dsn, "GODSEED_SESSION_KEY=0123456789abcdef0123456789abcdef", "GODSEED_PLAY_TEST=1")
	p.cmd.Stderr = p.log
	if err := p.cmd.Start(); err != nil {
		t.Fatal(err)
	}
	for range 200 {
		if r, err := http.Get("http://" + p.adm + "/healthz"); err == nil {
			r.Body.Close()
			if r.StatusCode == 200 {
				return p
			}
		}
		time.Sleep(50 * time.Millisecond)
	}
	p.cmd.Process.Kill()
	t.Fatalf("the world did not open:\n%s", p.log)
	return nil
}

func (p *process) check(t *testing.T) (tot sim.Totals) {
	t.Helper()
	r, err := http.Get("http://" + p.adm + "/admin/check")
	if err != nil {
		t.Fatal(err)
	}
	defer r.Body.Close()
	var x struct {
		Totals sim.Totals
		Faults []string
	}
	if err := json.NewDecoder(r.Body).Decode(&x); err != nil {
		t.Fatal(err)
	}
	if len(x.Faults) > 0 {
		t.Fatalf("the books are wrong: %v", x.Faults)
	}
	return x.Totals
}

// TestKill9 kills the real process with SIGKILL while bots play, starts it again on the same database and journal and
// compares: every sum must fit (no goods or troops made, lost or half traded), and nothing that was answered more
// than a second before the kill may be missing.
func TestKill9(t *testing.T) {
	dsn := testdb.New(t)
	dir := t.TempDir()
	bin := filepath.Join(t.TempDir(), "world")
	if out, err := exec.Command("go", "build", "-o", bin, "../cmd/world").CombinedOutput(); err != nil {
		t.Fatalf("%v %s", err, out)
	}
	rounds := 4
	if testing.Short() {
		rounds = 2
	}
	var secrets [30]string
	type ack struct {
		at       time.Time
		cmd, key string
	}
	var dev string
	p := start(t, bin, dsn, dir, "20000") // the newcomers' shields are over in 13 seconds
	for round := range rounds {
		run, stop := context.WithCancel(context.Background())
		var wg sync.WaitGroup
		var bots []*bot.Bot
		for i := range secrets {
			b := bot.New(bot.Options{URL: p.url(), Land: land, Seed: uint64(round*100 + i), Think: 40 * time.Millisecond, Name: fmt.Sprint("Bot ", i), Domain: "ember", Secret: secrets[i]})
			if err := b.Start(run); err != nil {
				t.Fatal(err)
			}
			secrets[i] = b.Secret
			bots = append(bots, b)
			wg.Go(func() { b.Run(run) })
		}
		if round < 2 { // rich cities, so that there is something to plunder
			for i := range secrets {
				r, err := http.PostForm("http://"+p.adm+"/admin/grant", map[string][]string{"player": {bots[i].Name}, "grain": {"900000"}, "timber": {"900000"}, "stone": {"900000"}, "Outrider": {fmt.Sprint(max(0, i%5-1) * 25)}})
				if err != nil {
					t.Fatal(err)
				}
				r.Body.Close()
			}
		}
		// one more player who writes down every answer
		c, err := client.Dial(run, p.url())
		if err != nil {
			t.Fatal(err)
		}
		if dev == "" {
			if err := c.Hello(run, obj{"register": true}); err != nil {
				t.Fatal(err)
			}
			dev = c.Welcome.Device
			if _, err := c.Call(run, "join", "", obj{"name": "The Clerk", "domain": "tide"}); err != nil {
				t.Fatal(err)
			}
		} else if err := c.Hello(run, obj{"device": dev}); err != nil {
			t.Fatal(err)
		}
		r, err := http.PostForm("http://"+p.adm+"/admin/grant", map[string][]string{"player": {"The Clerk"}, "grain": {"10000000"}, "timber": {"10000000"}, "Militia": {"50"}})
		if err != nil || r.StatusCode != 200 {
			t.Fatal(err, r)
		}
		r.Body.Close()
		var acks []ack
		var mu sync.Mutex
		wg.Go(func() {
			for i := 0; ; i++ {
				k := client.Key()
				cmd := []string{"train", "collect"}[i%2]
				_, err := c.Call(run, cmd, k, obj{"type": "Militia", "n": 1})
				if client.Code(err) == "full" { // the queue holds ten batches
					continue
				}
				if err != nil {
					return
				}
				mu.Lock()
				acks = append(acks, ack{time.Now(), cmd, k})
				mu.Unlock()
				time.Sleep(3 * time.Millisecond)
			}
		})
		if round == 0 {
			time.Sleep(12 * time.Second)
		}
		time.Sleep(time.Duration(4+round) * time.Second)
		before := p.check(t)
		killed := time.Now()
		p.cmd.Process.Signal(syscall.SIGKILL)
		p.cmd.Wait()
		stop()
		wg.Wait()

		p = start(t, bin, dsn, dir, "200") // slower: more marches and plunder are on the road when it dies
		after := p.check(t)
		if after.Accounts != 31 || after.Players != 31 {
			t.Fatalf("%d accounts and %d players came back", after.Accounts, after.Players)
		}
		c, err = client.Dial(ctx(t), p.url())
		if err != nil {
			t.Fatal(err)
		}
		if err := c.Hello(ctx(t), obj{"device": dev}); err != nil {
			t.Fatal(err)
		}
		// Ask again for the last things that were answered. What the world still knows is answered again without being
		// done again; what it does not know was lost, and that may only be things from the last second.
		mu.Lock()
		kept, lost := 0, 0
		var oldest time.Duration
		for _, x := range acks[max(0, len(acks)-200):] {
			a, err := c.Call(ctx(t), x.cmd, x.key, obj{"type": "Militia", "n": 1})
			if err == nil && a.Replay {
				kept++
				continue
			}
			if client.Code(err) == "" && err != nil {
				t.Fatal(err)
			}
			lost++
			oldest = max(oldest, killed.Sub(x.at))
		}
		if oldest > time.Second {
			t.Errorf("round %d: an answer given %v before the kill is gone", round, oldest)
		}
		mu.Unlock()
		c.Close()
		p.check(t)
		t.Logf("round %d: of the last %d answers %d were kept, the oldest lost one was %v old; %d marches, plunder %d -> %d, troops %d -> %d", round, kept+lost, kept, oldest.Round(time.Millisecond), after.Marches, before.Plunder.Sum(), after.Plunder.Sum(), before.Troops, after.Troops)
	}
	if tot := p.check(t); tot.Plunder.Sum() == 0 {
		t.Error("no city was plundered: the test did not test much")
	}
	// a proper end loses nothing
	last := p.check(t)
	p.cmd.Process.Signal(syscall.SIGTERM)
	if err := p.cmd.Wait(); err != nil {
		t.Fatalf("shutdown: %v\n%s", err, p.log)
	}
	if left, _ := filepath.Glob(filepath.Join(dir, "j-*.log")); len(left) > 1 {
		t.Errorf("%d journal files left after a proper end", len(left))
	}
	p = start(t, bin, dsn, t.TempDir(), "1") // from the database alone
	if now := p.check(t); now.Players != last.Players || now.In.Sum() < last.In.Sum() || now.Dead != last.Dead {
		t.Errorf("after a proper end: %+v, was %+v", now, last)
	}
	p.cmd.Process.Kill()
	p.cmd.Wait()
}
