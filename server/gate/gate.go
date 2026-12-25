// Package gate is the door of the world service: HTTP and WebSocket, signing in, sessions, limits. It decides who
// may talk and how much; what a command does is the world's business (package sim).
package gate

import (
	"context"
	"crypto/rand"
	"encoding/json"
	"errors"
	"log/slog"
	"net/http"
	"sync"
	"sync/atomic"
	"time"

	"github.com/gorilla/websocket"

	"godseed/server/auth"
	"godseed/server/metrics"
	"godseed/server/proto"
	"godseed/server/rules"
	"godseed/server/sim"
)

// WebSocket close codes of our own.
const (
	closeBanned   = 4003
	closeAuth     = 4001
	closeReplaced = 4002
	closeSlow     = 4004
	closeFlood    = 4005
	closeDeleted  = 4006
	closeVersion  = 4007
	closeDown     = 1012 // service restart
)

// Config of the gate.
type Config struct {
	Sessions *auth.Sessions
	Device   auth.Auth
	Nakama   auth.Auth    // nil or without a key: off
	Shop     Shop         // nil: nothing can be bought
	Flush    func() error // makes everything done so far durable
	Healthy  func() error
	Proxy    bool    // trust X-Forwarded-For
	NoLimits bool    // load tests only
	MaxConns int     // 0 = 5000
	PerIP    int     // open connections an address may have; 0 = 200 (mobile networks share addresses)
	RegsHour float64 // new accounts an address may make in an hour; 0 = 30
}

// Shop checks a purchase and credits it (play.Desk).
type Shop interface {
	Buy(ctx context.Context, account int64, product, token string) (any, error)
}

// Gate serves players.
type Gate struct {
	cfg   Config
	w     *sim.World
	lim   *limits
	up    websocket.Upgrader
	mu    sync.Mutex
	sess  map[string]*session
	byAcc map[int64]*session
	conns map[*conn]bool
	down  bool

	M Metrics
}

// Metrics of the gate.
type Metrics struct {
	Latency                                         metrics.Histogram // from the last byte of a command to its answer in the queue
	In, Out, MsgIn, MsgOut                          metrics.Counter
	Raw                                             metrics.Counter // bytes out before compression
	Bad, Limited, Slow, Resumed, Restarted, Refused metrics.Counter
	Online                                          atomic.Int64
	kinds                                           sync.Map // push kind -> *metrics.Counter, bytes
	cmds                                            sync.Map // command -> *metrics.Counter
}

func (m *Metrics) count(where *sync.Map, k string, n int64) {
	c, ok := where.Load(k)
	if !ok {
		c, _ = where.LoadOrStore(k, &metrics.Counter{})
	}
	c.(*metrics.Counter).Add(n)
}

func dump(m *sync.Map) map[string]int64 {
	out := map[string]int64{}
	m.Range(func(k, v any) bool { out[k.(string)] = v.(*metrics.Counter).Load(); return true })
	return out
}

// Kinds is bytes sent by kind of message, Commands how many of each were asked for.
func (m *Metrics) Kinds() map[string]int64    { return dump(&m.kinds) }
func (m *Metrics) Commands() map[string]int64 { return dump(&m.cmds) }

// New makes a gate for a world.
func New(w *sim.World, cfg Config) *Gate {
	if cfg.MaxConns == 0 {
		cfg.MaxConns = 5000
	}
	if cfg.PerIP == 0 {
		cfg.PerIP = 200
	}
	if cfg.RegsHour == 0 {
		cfg.RegsHour = 30
	}
	if cfg.Flush == nil {
		cfg.Flush = func() error { return nil }
	}
	return &Gate{cfg: cfg, w: w, lim: newLimits(cfg.NoLimits), sess: map[string]*session{}, byAcc: map[int64]*session{}, conns: map[*conn]bool{},
		// no cookies are used, so any page may open a socket: what counts is the token
		up: websocket.Upgrader{ReadBufferSize: 2048, WriteBufferSize: 4096, WriteBufferPool: &sync.Pool{}, HandshakeTimeout: 10 * time.Second,
			Subprotocols: []string{"godseed.v1"}, CheckOrigin: func(*http.Request) bool { return true }}}
}

// Handler is the public side.
func (g *Gate) Handler() http.Handler {
	m := http.NewServeMux()
	m.HandleFunc("GET /v1/ws", g.ws)
	m.HandleFunc("GET /v1/land", g.land)
	m.HandleFunc("GET /v1/rules", func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.Write(rules.Raw())
	})
	m.HandleFunc("GET /v1/info", g.info)
	m.HandleFunc("GET /v1/account/export", g.export)
	m.HandleFunc("DELETE /v1/account", g.erase)
	m.HandleFunc("GET /healthz", g.health)
	return m
}

func (g *Gate) health(w http.ResponseWriter, r *http.Request) {
	if g.cfg.Healthy != nil {
		if err := g.cfg.Healthy(); err != nil {
			http.Error(w, "not well: "+err.Error(), http.StatusServiceUnavailable)
			return
		}
	}
	w.Write([]byte("ok\n"))
}

func (g *Gate) info(w http.ResponseWriter, r *http.Request) {
	_, hash := g.w.Land()
	now, speed := g.w.Clock()
	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(map[string]any{"protocol": proto.Version, "land": hash, "world": now, "speed": speed,
		"online": g.M.Online.Load(), "season": g.w.SeasonView()})
}

func (g *Gate) land(w http.ResponseWriter, r *http.Request) {
	b, hash := g.w.Land()
	w.Header().Set("ETag", `"`+hash+`"`)
	w.Header().Set("Cache-Control", "public, max-age=86400")
	if r.Header.Get("If-None-Match") == `"`+hash+`"` {
		w.WriteHeader(http.StatusNotModified)
		return
	}
	w.Header().Set("Content-Type", "application/octet-stream") // a gzip file, to be kept as it is
	w.Write(b)
}

func bearer(r *http.Request) string {
	const p = "Bearer "
	if h := r.Header.Get("Authorization"); len(h) > len(p) && h[:len(p)] == p {
		return h[len(p):]
	}
	return ""
}

func (g *Gate) export(w http.ResponseWriter, r *http.Request) {
	id, err := g.cfg.Sessions.Check(bearer(r))
	if err != nil {
		http.Error(w, "sign in first", http.StatusUnauthorized)
		return
	}
	if !g.lim.account(id, "export") {
		http.Error(w, "too often", http.StatusTooManyRequests)
		return
	}
	b, ok := g.w.Export(id)
	if !ok {
		http.Error(w, "no such account", http.StatusNotFound)
		return
	}
	w.Header().Set("Content-Type", "application/json")
	w.Header().Set("Content-Disposition", `attachment; filename="godseed-my-data.json"`)
	w.Write(b)
}

func (g *Gate) erase(w http.ResponseWriter, r *http.Request) {
	id, err := g.cfg.Sessions.Check(bearer(r))
	if err != nil {
		http.Error(w, "sign in first", http.StatusUnauthorized)
		return
	}
	if err := g.deleteAccount(id); err != nil {
		http.Error(w, "not possible now", http.StatusServiceUnavailable)
		return
	}
	w.WriteHeader(http.StatusNoContent)
}

func (g *Gate) deleteAccount(id int64) error {
	g.w.DeleteAccount(id)
	g.mu.Lock()
	s := g.byAcc[id]
	if s != nil {
		delete(g.byAcc, id)
		delete(g.sess, s.id)
	}
	g.mu.Unlock()
	if s != nil {
		s.mu.Lock()
		if s.conn != nil {
			s.conn.closeSoon(closeDeleted, "account deleted")
		}
		s.mu.Unlock()
	}
	slog.Info("account deleted")
	return g.cfg.Flush()
}

// Kick ends an account's connection (a ban).
func (g *Gate) Kick(id int64) {
	g.mu.Lock()
	s := g.byAcc[id]
	g.mu.Unlock()
	if s != nil {
		s.mu.Lock()
		if s.conn != nil {
			s.conn.closeSoon(closeBanned, "banned")
		}
		s.mu.Unlock()
	}
}

// Run keeps the map moving and clears away what is old, until ctx ends.
func (g *Gate) Run(ctx context.Context) {
	t := time.NewTicker(100 * time.Millisecond)
	defer t.Stop()
	for i := 0; ; i++ {
		select {
		case <-ctx.Done():
			return
		case now := <-t.C:
			g.w.Look(i%10, now)
		}
		if i%100 == 99 {
			g.sweep()
		}
	}
}

func (g *Gate) sweep() {
	g.lim.sweep()
	g.mu.Lock()
	var gone []*session
	for id, s := range g.sess {
		s.mu.Lock()
		if s.conn == nil && time.Since(s.left) > stay {
			gone = append(gone, s)
			delete(g.sess, id)
			if g.byAcc[s.account] == s {
				delete(g.byAcc, s.account)
			}
		}
		s.mu.Unlock()
	}
	g.mu.Unlock()
	for _, s := range gone {
		if s.w != nil {
			g.w.Unwatch(s.w)
		}
	}
}

// Shutdown tells everybody to come back in a moment and closes the connections.
func (g *Gate) Shutdown() {
	g.mu.Lock()
	g.down = true
	l := make([]*conn, 0, len(g.conns))
	for c := range g.conns {
		l = append(l, c)
	}
	g.mu.Unlock()
	for _, c := range l {
		c.closeSoon(closeDown, "restart")
	}
	for i := 0; i < 50; i++ {
		g.mu.Lock()
		n := len(g.conns)
		g.mu.Unlock()
		if n == 0 {
			return
		}
		time.Sleep(50 * time.Millisecond)
	}
}

// ------------------------------------------------------------------------------------------------ connections

type conn struct {
	g     *Gate
	ws    *websocket.Conn
	ip    string
	out   chan any
	quit  chan struct{}
	once  sync.Once
	s     *session
	acc   int64
	rate  bucket
	odd   bucket // patience with messages that are refused by a limit or make no sense
	codec proto.Codec
}

type farewell struct {
	code int
	text string
}

const outMax = 600

// send queues a message. A phone that cannot keep up is cut off; it can resume.
func (c *conn) send(v any) {
	select {
	case c.out <- v:
	default:
		c.g.M.Slow.Add(1)
		c.close(closeSlow, "too slow")
	}
}

func (c *conn) close(code int, text string) {
	c.once.Do(func() {
		close(c.quit)
		go func() {
			c.ws.WriteControl(websocket.CloseMessage, websocket.FormatCloseMessage(code, text), time.Now().Add(2*time.Second))
			c.ws.Close()
		}()
	})
}

// closeSoon lets what is queued go out first.
func (c *conn) closeSoon(code int, text string) {
	select {
	case c.out <- farewell{code, text}:
	default:
		c.close(code, text)
	}
}

const (
	pingEvery = 25 * time.Second
	patience  = 70 * time.Second
	writeTime = 10 * time.Second
	helloTime = 10 * time.Second
)

func (g *Gate) ws(w http.ResponseWriter, r *http.Request) {
	ip := addr(r, g.cfg.Proxy)
	g.mu.Lock()
	full := g.down || len(g.conns) >= g.cfg.MaxConns
	g.mu.Unlock()
	if full {
		http.Error(w, "full or restarting", http.StatusServiceUnavailable)
		return
	}
	if !g.lim.connect(ip, 120, g.cfg.PerIP) {
		http.Error(w, "too many connections", http.StatusTooManyRequests)
		return
	}
	defer g.lim.disconnect(ip)
	ws, err := g.up.Upgrade(w, r, nil)
	if err != nil {
		return
	}
	c := &conn{g: g, ws: ws, ip: ip, out: make(chan any, outMax), quit: make(chan struct{}), codec: proto.JSON{}}
	g.mu.Lock()
	g.conns[c] = true
	g.mu.Unlock()
	g.M.Online.Add(1)
	go c.write()
	if c.read() { // an answer and a farewell are still on their way out
		select {
		case <-c.quit:
		case <-time.After(3 * time.Second):
		}
	}
	c.close(websocket.CloseNormalClosure, "")
	g.M.Online.Add(-1)
	g.mu.Lock()
	delete(g.conns, c)
	g.mu.Unlock()
	if c.s != nil && c.s.detach(c) && c.s.w != nil {
		g.w.Quiet(c.s.w)
	}
}

func (c *conn) write() {
	ping := time.NewTicker(pingEvery)
	defer ping.Stop()
	for {
		select {
		case <-c.quit:
			return
		case <-ping.C:
			if c.ws.WriteControl(websocket.PingMessage, nil, time.Now().Add(writeTime)) != nil {
				c.close(websocket.CloseGoingAway, "")
				return
			}
		case v := <-c.out:
			kind := "answer"
			switch x := v.(type) {
			case farewell:
				c.close(x.code, x.text)
				return
			case proto.Push:
				kind = x.T
				c.g.M.Raw.Add(int64(len(x.D)))
			case proto.Response:
				c.g.M.Raw.Add(int64(len(x.D)))
			}
			b, bin := c.codec.Encode(v)
			t := websocket.TextMessage
			if bin {
				t = websocket.BinaryMessage
			}
			c.ws.SetWriteDeadline(time.Now().Add(writeTime))
			if c.ws.WriteMessage(t, b) != nil {
				c.close(websocket.CloseGoingAway, "")
				return
			}
			c.g.M.Out.Add(int64(len(b)))
			c.g.M.MsgOut.Add(1)
			c.g.M.count(&c.g.M.kinds, kind, int64(len(b)))
		}
	}
}

// read takes messages until the connection ends. true = we ended it and have said why.
func (c *conn) read() (farewell bool) {
	c.ws.SetReadLimit(proto.MaxIn)
	c.ws.SetReadDeadline(time.Now().Add(helloTime))
	c.ws.SetPongHandler(func(string) error {
		if c.acc != 0 {
			c.ws.SetReadDeadline(time.Now().Add(patience))
		}
		return nil
	})
	for {
		t, b, err := c.ws.ReadMessage()
		if err != nil {
			return false
		}
		at := time.Now()
		c.g.M.In.Add(int64(len(b)))
		c.g.M.MsgIn.Add(1)
		r, err := c.codec.Decode(b, t == websocket.BinaryMessage)
		if err != nil {
			c.g.M.Bad.Add(1)
			c.refuse(r.ID, sim.EBad, err.Error())
			if !c.odd.take(at, 0.1, 5) {
				c.closeSoon(closeFlood, "too many bad messages")
				return true
			}
			continue
		}
		if c.acc == 0 {
			if !c.hello(r) {
				return true
			}
			continue
		}
		c.ws.SetReadDeadline(time.Now().Add(patience))
		if !c.g.cfg.NoLimits && !c.rate.take(at, connLimit.rate, connLimit.burst) || !c.g.lim.account(c.acc, r.T) {
			c.g.M.Limited.Add(1)
			c.refuse(r.ID, "rate_limited", "slow down")
			if !c.odd.take(at, 1, 60) {
				c.closeSoon(closeFlood, "too many messages")
				return true
			}
			continue
		}
		c.g.M.count(&c.g.M.cmds, r.T, 1)
		c.handle(r)
		c.g.M.Latency.Observe(time.Since(at))
	}
}

func (c *conn) refuse(id int64, code, msg string) {
	now, _ := c.g.w.Clock()
	c.send(proto.Response{ID: id, TS: now, Err: &proto.Error{Code: code, Msg: msg}})
}

func (c *conn) handle(r proto.Request) {
	g := c.g
	switch r.T {
	case "hello":
		c.refuse(r.ID, sim.EState, "hello was said")
		return
	case "time": // to set the phone's clock by
		now, speed := g.w.Clock()
		d, _ := json.Marshal(map[string]any{"world": now, "speed": speed, "real": time.Now().UnixMilli()})
		c.send(proto.Response{ID: r.ID, OK: true, TS: now, D: d})
		return
	case "token": // a new one before the old one runs out
		tok, exp := g.cfg.Sessions.Issue(c.acc)
		now, _ := g.w.Clock()
		d, _ := json.Marshal(map[string]any{"token": tok, "expires": exp.Unix()})
		c.send(proto.Response{ID: r.ID, OK: true, TS: now, D: d})
		return
	case "account_delete":
		var in struct {
			Confirm string `json:"confirm"`
		}
		if json.Unmarshal(r.D, &in) != nil || in.Confirm != "DELETE" {
			c.refuse(r.ID, sim.EBad, `confirm with "DELETE"`)
			return
		}
		now, _ := g.w.Clock()
		c.send(proto.Response{ID: r.ID, OK: true, TS: now})
		if err := g.deleteAccount(c.acc); err != nil {
			slog.Error("deletion not durable yet", "err", err)
		}
		return
	}
	if r.T == "purchase" { // Google may take seconds: the phone plays on meanwhile
		go c.purchase(r)
		return
	}
	out, rev, replay, err := g.w.Exec(c.acc, r.T, r.K, r.D)
	now, _ := g.w.Clock()
	if err != nil {
		e := &sim.Err{Code: "internal"}
		errors.As(err, &e)
		g.M.Refused.Add(1)
		c.send(proto.Response{ID: r.ID, TS: now, Rev: rev, Err: &proto.Error{Code: e.Code, Msg: e.Msg}})
		return
	}
	if r.T == "join" { // a new city must not be forgotten: wait until it is on disk
		if err := g.cfg.Flush(); err != nil {
			slog.Error("journal", "err", err)
		}
	}
	c.send(proto.Response{ID: r.ID, OK: true, TS: now, Rev: rev, Replay: replay, D: out})
}

func (c *conn) purchase(r proto.Request) {
	var in struct {
		Product string `json:"product"`
		Token   string `json:"token"`
	}
	if json.Unmarshal(r.D, &in) != nil {
		c.refuse(r.ID, sim.EBad, "product and token")
		return
	}
	if c.g.cfg.Shop == nil {
		c.refuse(r.ID, sim.EUnavailable, "this world has no shop")
		return
	}
	ctx, stop := context.WithTimeout(context.Background(), 40*time.Second)
	defer stop()
	out, err := c.g.cfg.Shop.Buy(ctx, c.acc, in.Product, in.Token)
	if err != nil {
		e := &sim.Err{Code: "internal"}
		errors.As(err, &e)
		c.g.M.Refused.Add(1)
		c.refuse(r.ID, e.Code, e.Msg)
		return
	}
	d, _ := json.Marshal(out)
	now, _ := c.g.w.Clock()
	c.send(proto.Response{ID: r.ID, OK: true, TS: now, D: d})
}

type helloIn struct {
	V        int    `json:"v"`
	App      string `json:"app"`
	Register bool   `json:"register"`
	Bot      bool   `json:"bot"`
	Device   string `json:"device"`
	Nakama   string `json:"nakama"`
	Token    string `json:"token"`
	Resume   *struct {
		Session string `json:"session"`
		Seq     uint64 `json:"seq"`
	} `json:"resume"`
}

// hello signs a connection in. It returns false when the connection is over.
func (c *conn) hello(r proto.Request) bool {
	g := c.g
	fail := func(code, msg string, cl int) bool {
		c.refuse(r.ID, code, msg)
		c.closeSoon(cl, code)
		return false
	}
	var in helloIn
	if r.T != "hello" || json.Unmarshal(r.D, &in) != nil {
		return fail("sign_in", "say hello first", closeAuth)
	}
	if in.V != proto.Version {
		return fail("version", "this server speaks version 1", closeVersion)
	}
	var acc sim.Account
	var secret string
	n := 0
	for _, have := range []bool{in.Register, in.Device != "", in.Nakama != "", in.Token != ""} {
		if have {
			n++
		}
	}
	if n != 1 {
		return fail("sign_in", "one of register, device, nakama, token", closeAuth)
	}
	signIn := func(a auth.Auth, cred string, make bool) bool {
		id, err := a.Verify(cred)
		if err != nil {
			return false
		}
		var ok bool
		if acc, ok = g.w.Login(id.Key()); ok || !make {
			return ok
		}
		if acc, err = g.w.Register(id.Key(), in.Bot); err != nil {
			return false
		}
		return g.cfg.Flush() == nil // the phone must not hold a secret the world forgets
	}
	switch {
	case in.Token != "":
		id, err := g.cfg.Sessions.Check(in.Token)
		if errors.Is(err, auth.ErrExpired) {
			return fail("token_expired", "sign in with the device again", closeAuth)
		}
		var ok bool
		if acc, ok = g.w.AccountByID(id); err != nil || !ok {
			return fail("sign_in", "the token is not valid", closeAuth)
		}
	case in.Device != "":
		if !signIn(g.cfg.Device, in.Device, false) {
			return fail("sign_in", "unknown device", closeAuth)
		}
	case in.Nakama != "":
		if g.cfg.Nakama == nil || !signIn(g.cfg.Nakama, in.Nakama, true) {
			return fail("sign_in", "the Nakama session is not valid", closeAuth)
		}
	default:
		if !g.lim.register(c.ip, g.cfg.RegsHour) {
			return fail("rate_limited", "too many new accounts from here", closeFlood)
		}
		secret = auth.NewSecret()
		if !signIn(g.cfg.Device, secret, true) {
			return fail(sim.EUnavailable, "try again later", closeDown)
		}
	}
	if acc.Banned > time.Now().Unix() {
		return fail(sim.EBanned, "until "+time.Unix(acc.Banned, 0).UTC().Format(time.RFC3339), closeBanned)
	}
	c.acc = acc.ID
	c.ws.SetReadDeadline(time.Now().Add(patience))

	// back within a few minutes: go on where the line broke
	var s *session
	resumed := false
	g.mu.Lock()
	if in.Resume != nil {
		if x := g.sess[in.Resume.Session]; x != nil && x.account == acc.ID {
			s = x
		}
	}
	old := g.byAcc[acc.ID]
	if s == nil {
		s = &session{id: rand.Text(), account: acc.ID, conn: c}
		g.sess[s.id], g.byAcc[acc.ID] = s, s
		if old != nil {
			delete(g.sess, old.id)
		}
	} else {
		old = nil
	}
	g.mu.Unlock()
	if old != nil {
		old.mu.Lock()
		if old.conn != nil {
			old.conn.close(closeReplaced, "signed in somewhere else")
			old.conn = nil
		}
		old.mu.Unlock()
	}
	c.s = s
	tok, exp := g.cfg.Sessions.Issue(acc.ID)
	now, speed := g.w.Clock()
	_, hash := g.w.Land()
	answer := map[string]any{"account": acc.ID, "player": g.w.HasPlayer(acc.ID), "token": tok, "expires": exp.Unix(), "session": s.id,
		"world": now, "speed": speed, "real": time.Now().UnixMilli(), "land": hash, "season": g.w.SeasonView()}
	if secret != "" {
		answer["device"] = secret
	}
	say := func() {
		answer["resumed"] = resumed
		d, _ := json.Marshal(answer)
		c.send(proto.Response{ID: r.ID, OK: true, TS: now, D: d})
	}
	if s.w != nil {
		// the answer must come before the pushes that were missed
		s.mu.Lock()
		can := in.Resume.Seq <= s.seq && (in.Resume.Seq == s.seq || len(s.ring) > 0 && s.ring[0].S <= in.Resume.Seq+1)
		s.mu.Unlock()
		if can {
			resumed = true
			say()
			if s.attach(c, in.Resume.Seq) {
				g.M.Resumed.Add(1)
				g.w.Rewatch(s.w, false)
				return true
			}
			c.close(closeSlow, "resume failed") // pushed out between the two looks: come again
			return false
		}
		say()
		s.mu.Lock()
		if s.conn != nil && s.conn != c {
			s.conn.close(closeReplaced, "signed in again")
		}
		s.conn, s.ring, s.bytes, s.seq = c, nil, 0, 0
		s.mu.Unlock()
		g.M.Restarted.Add(1)
		g.w.Rewatch(s.w, true)
		return true
	}
	say()
	s.w = g.w.Watch(acc.ID, s.push(func() int64 { return g.w.LockedNow() }))
	g.w.Rewatch(s.w, true)
	return true
}
