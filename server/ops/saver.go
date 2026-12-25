// Package ops is what keeps a world service running: saving, metrics, the operators' port.
package ops

import (
	"context"
	"log/slog"
	"sync"
	"time"

	"godseed/server/sim"
	"godseed/server/store"
)

// Saver carries changes from the world to the store, a few times a second.
type Saver struct {
	W *sim.World
	S *store.Store

	mu   sync.Mutex
	left *store.Batch // could not be written yet
	err  error
	n    int
}

// Flush makes everything done so far durable before it returns.
func (s *Saver) Flush() error {
	s.mu.Lock()
	defer s.mu.Unlock()
	for {
		b := s.left
		if b == nil {
			if b = s.W.Batch(); b == nil {
				return nil
			}
		}
		if err := s.S.Append(b); err != nil {
			s.left = b
			if s.err == nil {
				slog.Error("the journal cannot be written: the world stands still", "err", err)
				s.W.Broken(err)
			}
			s.err = err
			return err
		}
		retried := s.left != nil
		s.left = nil
		if s.err != nil {
			s.err = nil
			s.W.Broken(nil)
			slog.Info("the journal can be written again")
		}
		if s.n++; s.n%8 == 0 {
			s.S.Trim()
		}
		if !retried {
			return nil
		}
	}
}

// Err is why nothing can be saved at the moment, or nil.
func (s *Saver) Err() error {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.err
}

// Run flushes every `every` until ctx ends, then once more.
func (s *Saver) Run(ctx context.Context, every time.Duration) {
	t := time.NewTicker(every)
	defer t.Stop()
	for {
		select {
		case <-ctx.Done():
			return
		case <-t.C:
			s.Flush()
		}
	}
}
