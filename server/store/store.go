// Package store keeps a world safe. The world lives in memory; what changed is handed over in batches, each one a
// consistent picture of everything that changed since the last. A batch is first written to a journal on disk (and
// synced), then, some seconds later and together with others, to PostgreSQL in one transaction. After a crash the
// database plus the journal give back the state as of the last synced batch: whole batches or nothing, so no trade is
// ever half there.
package store

import (
	"context"
	"database/sql"
	"embed"
	"encoding/json"
	"errors"
	"fmt"
	"log/slog"
	"sort"
	"sync"
	"sync/atomic"
	"time"

	"crypto/rand"

	"github.com/lib/pq"
)

//go:embed migrations/*.sql
var migrations embed.FS

// Key names a row: the kind is the table.
type Key struct {
	Kind string `json:"k"`
	ID   int64  `json:"i"`
	Sub  string `json:"s,omitempty"`
}

type Put struct {
	Key
	Data json.RawMessage `json:"v"`
}

// Batch is everything that changed since the batch before it. Dels are done first. A Del without a Sub removes every
// Sub of that id.
type Batch struct {
	Seq  uint64 `json:"q"`
	Puts []Put  `json:"p,omitempty"`
	Dels []Key  `json:"d,omitempty"`
}

// State is a loaded world: the rows by table.
type State map[string]map[Key]json.RawMessage

func (s State) apply(b *Batch) {
	for _, k := range b.Dels {
		if k.Sub != "" {
			delete(s[k.Kind], k)
			continue
		}
		if k.Kind != "idem" {
			delete(s[k.Kind], k)
			continue
		}
		for x := range s[k.Kind] {
			if x.ID == k.ID {
				delete(s[k.Kind], x)
			}
		}
	}
	for _, p := range b.Puts {
		if s[p.Kind] == nil {
			s[p.Kind] = map[Key]json.RawMessage{}
		}
		s[p.Kind][p.Key] = p.Data
	}
}

// Apply brings a state up to date with a batch.
func Apply(s State, b *Batch) { s.apply(b) }

var tables = []string{"accounts", "players", "marches", "sites", "alliances", "mails", "chats", "reports", "idem", "world", "records", "purchases"}

// ErrTaken means another process has taken over this world's database.
var ErrTaken = errors.New("another process writes this world now")

// Store is one world's storage.
type Store struct {
	db       *sql.DB
	lock     *sql.Conn
	j        *journal
	instance string

	mu      sync.Mutex
	seq     uint64 // last journalled
	pending map[Key]json.RawMessage
	gone    map[Key]bool
	applied uint64
	kick    chan struct{}
	done    chan struct{}
	stop    context.CancelFunc
	fatal   func(error)

	every time.Duration

	JournalBytes, JournalWrites, DBRows, DBErrors atomic.Int64
	LastDB                                        atomic.Int64 // unix ms of the last good write
	Sync                                          atomic.Int64 // microseconds the last journal write took
}

// Open connects, brings the tables up to date, takes the world for this process and loads its state.
// every is how often PostgreSQL is written.
func Open(ctx context.Context, dsn, journalDir string, every time.Duration, fatal func(error)) (*Store, State, error) {
	db, err := sql.Open("postgres", dsn)
	if err != nil {
		return nil, nil, err
	}
	db.SetMaxOpenConns(4)
	s := &Store{db: db, pending: map[Key]json.RawMessage{}, gone: map[Key]bool{}, kick: make(chan struct{}, 1),
		done: make(chan struct{}), every: every, fatal: fatal}
	for i := 0; ; i++ {
		if err = db.PingContext(ctx); err == nil {
			break
		}
		if i == 30 || ctx.Err() != nil {
			return nil, nil, fmt.Errorf("database: %w", err)
		}
		time.Sleep(time.Second)
	}
	// one process a world: the lock lives as long as this connection, the instance name guards every later write
	if s.lock, err = db.Conn(ctx); err != nil {
		return nil, nil, err
	}
	for i := 0; ; i++ {
		var ok bool
		if err := s.lock.QueryRowContext(ctx, "SELECT pg_try_advisory_lock(6071993)").Scan(&ok); err != nil {
			return nil, nil, err
		}
		if ok {
			break
		}
		if i == 40 {
			return nil, nil, errors.New("another process holds this world")
		}
		time.Sleep(250 * time.Millisecond)
	}
	if err := s.migrate(ctx); err != nil {
		return nil, nil, fmt.Errorf("migrations: %w", err)
	}
	s.instance = rand.Text()
	var at uint64
	if err := s.lock.QueryRowContext(ctx, "UPDATE journal_state SET instance=$1 RETURNING seq", s.instance).Scan(&at); err != nil {
		return nil, nil, err
	}
	st := State{}
	for _, t := range tables {
		st[t] = map[Key]json.RawMessage{}
		rows, err := db.QueryContext(ctx, "SELECT id, sub, data FROM "+t)
		if err != nil {
			return nil, nil, err
		}
		for rows.Next() {
			k := Key{Kind: t}
			var d []byte
			if err := rows.Scan(&k.ID, &k.Sub, &d); err != nil {
				return nil, nil, err
			}
			st[t][k] = d
		}
		if err := rows.Err(); err != nil {
			return nil, nil, err
		}
		rows.Close()
	}
	if s.j, err = openJournal(journalDir); err != nil {
		return nil, nil, err
	}
	n := 0
	last, err := s.j.replay(at, func(b *Batch) error {
		st.apply(b)
		s.queue(b)
		n++
		return nil
	})
	if err != nil {
		return nil, nil, err
	}
	if n > 0 {
		slog.Info("journal replayed", "batches", n, "from", at, "to", last)
	}
	s.mu.Lock()
	s.seq, s.applied = max(last, at), at
	s.mu.Unlock()
	s.LastDB.Store(time.Now().UnixMilli())
	run, stop := context.WithCancel(context.Background())
	s.stop = stop
	go s.writer(run)
	if n > 0 {
		s.wake()
	}
	return s, st, nil
}

func (s *Store) migrate(ctx context.Context) error {
	if _, err := s.lock.ExecContext(ctx, "CREATE TABLE IF NOT EXISTS schema_migrations (name text PRIMARY KEY, at timestamptz NOT NULL DEFAULT now())"); err != nil {
		return err
	}
	files, _ := migrations.ReadDir("migrations")
	sort.Slice(files, func(i, j int) bool { return files[i].Name() < files[j].Name() })
	for _, f := range files {
		var have bool
		if err := s.lock.QueryRowContext(ctx, "SELECT EXISTS (SELECT 1 FROM schema_migrations WHERE name=$1)", f.Name()).Scan(&have); err != nil {
			return err
		}
		if have {
			continue
		}
		q, _ := migrations.ReadFile("migrations/" + f.Name())
		tx, err := s.lock.BeginTx(ctx, nil)
		if err != nil {
			return err
		}
		if _, err := tx.ExecContext(ctx, string(q)); err != nil {
			tx.Rollback()
			return fmt.Errorf("%s: %w", f.Name(), err)
		}
		if _, err := tx.ExecContext(ctx, "INSERT INTO schema_migrations (name) VALUES ($1)", f.Name()); err != nil {
			tx.Rollback()
			return err
		}
		if err := tx.Commit(); err != nil {
			return err
		}
		slog.Info("migration done", "name", f.Name())
	}
	return nil
}

// Append makes a batch durable: when it returns nil, a crash no longer loses it.
func (s *Store) Append(b *Batch) error {
	t := time.Now()
	b.Seq = s.next()
	n, err := s.j.append(b)
	if err != nil {
		return err
	}
	s.Sync.Store(time.Since(t).Microseconds())
	s.JournalBytes.Add(int64(n))
	s.JournalWrites.Add(1)
	s.queue(b)
	return nil
}

// queue marks a batch for the database; the sequence number moves with it, under one lock.
func (s *Store) queue(b *Batch) {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.seq = b.Seq
	for _, k := range b.Dels {
		if k.Kind == "idem" && k.Sub == "" {
			for x := range s.pending {
				if x.Kind == k.Kind && x.ID == k.ID {
					delete(s.pending, x)
				}
			}
		}
		delete(s.pending, k)
		s.gone[k] = true
	}
	for _, p := range b.Puts {
		s.pending[p.Key] = p.Data // a delete before it still runs first
	}
}

func (s *Store) next() uint64 {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.seq + 1
}

func (s *Store) wake() {
	select {
	case s.kick <- struct{}{}:
	default:
	}
}

func (s *Store) writer(ctx context.Context) {
	defer close(s.done)
	t := time.NewTicker(s.every)
	defer t.Stop()
	for {
		select {
		case <-ctx.Done():
			return
		case <-t.C:
		case <-s.kick:
		}
		if err := s.flushDB(ctx); err != nil && ctx.Err() == nil {
			if errors.Is(err, ErrTaken) {
				s.fatal(err)
				return
			}
			s.DBErrors.Add(1)
			slog.Error("database write failed, will try again", "err", err)
		}
	}
}

// flushDB writes everything pending in one transaction.
func (s *Store) flushDB(ctx context.Context) error {
	s.mu.Lock()
	seq, puts, dels := s.seq, s.pending, s.gone
	if seq == s.applied && len(puts) == 0 && len(dels) == 0 {
		s.mu.Unlock()
		s.LastDB.Store(time.Now().UnixMilli())
		return nil
	}
	s.pending, s.gone = map[Key]json.RawMessage{}, map[Key]bool{}
	s.mu.Unlock()
	err := s.writeDB(ctx, seq, puts, dels)
	s.mu.Lock()
	defer s.mu.Unlock()
	if err != nil { // give it back, below what came since
		for k, v := range puts {
			_, newer := s.pending[k]
			if !newer && !s.gone[k] && !s.gone[Key{k.Kind, k.ID, ""}] {
				s.pending[k] = v
			}
		}
		for k := range dels {
			s.gone[k] = true
		}
		return err
	}
	s.applied = seq
	s.LastDB.Store(time.Now().UnixMilli())
	s.DBRows.Add(int64(len(puts) + len(dels)))
	return nil
}

func (s *Store) writeDB(ctx context.Context, seq uint64, puts map[Key]json.RawMessage, dels map[Key]bool) error {
	ctx, cancel := context.WithTimeout(ctx, 60*time.Second)
	defer cancel()
	tx, err := s.db.BeginTx(ctx, nil)
	if err != nil {
		return err
	}
	defer tx.Rollback()
	res, err := tx.ExecContext(ctx, "UPDATE journal_state SET seq=$1 WHERE instance=$2", int64(seq), s.instance)
	if err != nil {
		return err
	}
	if n, _ := res.RowsAffected(); n != 1 {
		return ErrTaken
	}
	for _, t := range tables {
		var ids, all []int64
		var subs []string
		for k := range dels {
			if k.Kind != t {
				continue
			}
			if k.Sub == "" {
				all = append(all, k.ID)
			} else {
				ids, subs = append(ids, k.ID), append(subs, k.Sub)
			}
		}
		if len(all) > 0 {
			if _, err := tx.ExecContext(ctx, "DELETE FROM "+t+" WHERE id = ANY($1)", pq.Array(all)); err != nil {
				return err
			}
		}
		if len(ids) > 0 {
			if _, err := tx.ExecContext(ctx, "DELETE FROM "+t+" x USING unnest($1::bigint[], $2::text[]) AS d(id, sub) WHERE x.id=d.id AND x.sub=d.sub",
				pq.Array(ids), pq.Array(subs)); err != nil {
				return err
			}
		}
		ids, subs = nil, nil
		var data []string
		put := func() error {
			if len(ids) == 0 {
				return nil
			}
			_, err := tx.ExecContext(ctx, "INSERT INTO "+t+" (id, sub, data) SELECT * FROM unnest($1::bigint[], $2::text[], $3::jsonb[]) "+
				"ON CONFLICT (id, sub) DO UPDATE SET data = EXCLUDED.data", pq.Array(ids), pq.Array(subs), pq.Array(data))
			ids, subs, data = ids[:0], subs[:0], data[:0]
			return err
		}
		for k, v := range puts {
			if k.Kind != t {
				continue
			}
			ids, subs, data = append(ids, k.ID), append(subs, k.Sub), append(data, string(v))
			if len(ids) == 1000 {
				if err := put(); err != nil {
					return err
				}
			}
		}
		if err := put(); err != nil {
			return err
		}
	}
	return tx.Commit()
}

// Trim removes journal files the database has caught up with. Call it from the goroutine that calls Append.
func (s *Store) Trim() {
	s.mu.Lock()
	at := s.applied
	s.mu.Unlock()
	s.j.trim(at)
}

// Lag is how many batches the database is behind the journal.
func (s *Store) Lag() uint64 {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.seq - s.applied
}

// Close writes what is left and lets go of the world.
func (s *Store) Close() error {
	s.stop()
	<-s.done
	err := s.flushDB(context.Background())
	if err == nil {
		s.j.trim(s.applied)
	}
	s.j.close()
	s.lock.Close()
	s.db.Close()
	return err
}

// Crash drops everything without writing: for tests that stand in for kill -9.
func (s *Store) Crash() {
	s.stop()
	<-s.done
	s.j.close()
	s.lock.Close()
	s.db.Close()
}
