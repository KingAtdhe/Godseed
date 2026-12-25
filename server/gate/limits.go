package gate

import (
	"net"
	"net/http"
	"strings"
	"sync"
	"time"
)

// bucket is a token bucket.
type bucket struct {
	left float64
	at   time.Time
}

func (b *bucket) take(now time.Time, rate, burst float64) bool {
	if b.at.IsZero() {
		b.left = burst
	} else {
		b.left = min(burst, b.left+now.Sub(b.at).Seconds()*rate)
	}
	b.at = now
	if b.left < 1 {
		return false
	}
	b.left--
	return true
}

type limit struct{ rate, burst float64 } // a second, at once

// what a connection may send in all, and what an account may do of some things
var (
	connLimit   = limit{12, 40}
	groupLimits = map[string]limit{
		"march": {1, 8}, "chat": {0.5, 5}, "find": {1, 5}, "overview": {0.2, 3}, "report": {0.05, 3}, "join": {0.2, 5},
		"sub": {5, 15}, "alliance": {1, 8}, "export": {1.0 / 60, 2}, "account": {0.05, 3}, "purchase": {0.2, 10},
	}
)

func group(cmd string) string {
	if strings.HasPrefix(cmd, "alliance_") || strings.HasPrefix(cmd, "help_") {
		return "alliance"
	}
	if cmd == "chat_history" || cmd == "chat_world" || cmd == "city" || cmd == "shop" {
		return "find"
	}
	return cmd
}

// limits remembers buckets by account and by address. Addresses are only here, in memory, and are forgotten after an
// hour without a new connection: they are never logged or stored.
type limits struct {
	mu   sync.Mutex
	accs map[int64]map[string]*bucket
	ips  map[string]*ipState
	off  bool
}

type ipState struct {
	conns, regs bucket
	seen        time.Time
	open        int
}

const ipKeep = time.Hour

func newLimits(off bool) *limits {
	return &limits{accs: map[int64]map[string]*bucket{}, ips: map[string]*ipState{}, off: off}
}

func (l *limits) account(id int64, cmd string) bool {
	g := group(cmd)
	lim, ok := groupLimits[g]
	if !ok || l.off {
		return true
	}
	l.mu.Lock()
	defer l.mu.Unlock()
	m := l.accs[id]
	if m == nil {
		m = map[string]*bucket{}
		l.accs[id] = m
	}
	if m[g] == nil {
		m[g] = &bucket{}
	}
	return m[g].take(time.Now(), lim.rate, lim.burst)
}

// ipFor finds or makes an address's state. Call with mu held.
func (l *limits) ip(a string) *ipState {
	s := l.ips[a]
	if s == nil {
		s = &ipState{}
		l.ips[a] = s
	}
	s.seen = time.Now()
	return s
}

func (l *limits) connect(ip string, perMin float64, most int) bool {
	l.mu.Lock()
	defer l.mu.Unlock()
	s := l.ip(ip)
	if !l.off && (!s.conns.take(time.Now(), perMin/60, perMin) || s.open >= most) {
		return false
	}
	s.open++
	return true
}

func (l *limits) disconnect(ip string) {
	l.mu.Lock()
	defer l.mu.Unlock()
	if s := l.ips[ip]; s != nil {
		s.open--
	}
}

func (l *limits) register(ip string, perHour float64) bool {
	l.mu.Lock()
	defer l.mu.Unlock()
	return l.ip(ip).regs.take(time.Now(), perHour/3600, perHour) || l.off
}

// sweep forgets what is old.
func (l *limits) sweep() {
	l.mu.Lock()
	defer l.mu.Unlock()
	for a, s := range l.ips {
		if s.open <= 0 && time.Since(s.seen) > ipKeep {
			delete(l.ips, a)
		}
	}
	for id, m := range l.accs {
		old := true
		for _, b := range m {
			old = old && time.Since(b.at) > 10*time.Minute
		}
		if old {
			delete(l.accs, id)
		}
	}
}

// addr is the client's address: the socket's, or the last one a trusted proxy in front of the server added.
func addr(r *http.Request, proxy bool) string {
	if proxy {
		if f := r.Header.Get("X-Forwarded-For"); f != "" {
			p := strings.Split(f, ",")
			if ip := net.ParseIP(strings.TrimSpace(p[len(p)-1])); ip != nil {
				return ip.String()
			}
		}
	}
	h, _, err := net.SplitHostPort(r.RemoteAddr)
	if err != nil {
		return r.RemoteAddr
	}
	return h
}
