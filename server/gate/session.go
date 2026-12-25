package gate

import (
	"encoding/json"
	"sync"
	"time"

	"godseed/server/proto"
	"godseed/server/sim"
)

// session is one phone's stay. It outlives a lost connection for a few minutes: what is pushed meanwhile is kept, and
// a phone that comes back with the session's id and the number of the last push it saw gets the rest and goes on.
type session struct {
	id      string
	account int64
	w       *sim.Watcher

	mu    sync.Mutex
	conn  *conn // nil while the phone is away
	seq   uint64
	ring  []proto.Push
	bytes int
	left  time.Time // when the connection was lost
}

const (
	ringMax   = 400
	ringBytes = 512 << 10
	stay      = 3 * time.Minute
)

// push is the watcher's Send. It runs under the world's lock and only queues.
func (s *session) push(now func() int64) func(string, json.RawMessage) {
	return func(kind string, data json.RawMessage) {
		s.mu.Lock()
		defer s.mu.Unlock()
		s.seq++
		p := proto.Push{T: kind, S: s.seq, TS: now(), D: data}
		s.ring = append(s.ring, p)
		s.bytes += len(data)
		for len(s.ring) > ringMax || s.bytes > ringBytes {
			s.bytes -= len(s.ring[0].D)
			s.ring[0] = proto.Push{}
			s.ring = s.ring[1:]
		}
		if s.conn != nil {
			s.conn.send(p)
		}
	}
}

// attach gives the session a connection and sends what was missed after push number `after`. ok is false when that
// is no longer all there.
func (s *session) attach(c *conn, after uint64) bool {
	s.mu.Lock()
	defer s.mu.Unlock()
	if after > s.seq || after < s.seq && (len(s.ring) == 0 || s.ring[0].S > after+1) {
		return false
	}
	old := s.conn
	s.conn = c
	if old != nil && old != c {
		old.close(closeReplaced, "signed in again")
	}
	for _, p := range s.ring {
		if p.S > after {
			c.send(p)
		}
	}
	return true
}

func (s *session) detach(c *conn) bool {
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.conn != c {
		return false
	}
	s.conn, s.left = nil, time.Now()
	return true
}
