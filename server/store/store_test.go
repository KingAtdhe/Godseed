package store

import (
	"context"
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
	"testing"
	"time"

	"godseed/server/internal/testdb"
)

func put(kind string, id int64, sub, js string) Put {
	return Put{Key{kind, id, sub}, json.RawMessage(js)}
}

func open(t *testing.T, dsn, dir string, every ...time.Duration) (*Store, State) {
	s, st, err := Open(context.Background(), dsn, dir, append(every, 2*time.Second)[0], func(error) {})
	if err != nil {
		t.Fatal(err)
	}
	return s, st
}

func TestCrashKeepsWholeBatches(t *testing.T) {
	dsn, dir := testdb.New(t), t.TempDir()
	s, _ := open(t, dsn, dir, time.Hour)
	for i := 1; i <= 50; i++ { // a sum that moves between two rows: each batch keeps it at 100
		if err := s.Append(&Batch{Puts: []Put{
			put("players", 1, "", fmt.Sprintf(`{"name":"a","n":%d}`, 100-i)), put("players", 2, "", fmt.Sprintf(`{"name":"b","n":%d}`, i)),
			put("idem", 1, fmt.Sprint("k", i), `{}`)}}); err != nil {
			t.Fatal(err)
		}
		if i == 20 {
			if err := s.flushDB(context.Background()); err != nil {
				t.Fatal(err)
			}
		}
	}
	s.Append(&Batch{Dels: []Key{{"idem", 1, ""}, {"players", 9, ""}}, Puts: []Put{put("idem", 1, "last", `{}`)}})
	s.Crash()
	// the last record is torn half way
	files, _ := filepath.Glob(filepath.Join(dir, "j-*.log"))
	f, _ := os.OpenFile(files[len(files)-1], os.O_APPEND|os.O_WRONLY, 0)
	f.Write([]byte{200, 0, 0, 0, 1, 2, 3})
	f.Close()

	s, st := open(t, dsn, dir)
	var a, b struct{ N int }
	json.Unmarshal(st["players"][Key{"players", 1, ""}], &a)
	json.Unmarshal(st["players"][Key{"players", 2, ""}], &b)
	if a.N != 50 || b.N != 50 {
		t.Fatalf("after the crash: %d and %d", a.N, b.N)
	}
	if len(st["idem"]) != 1 {
		t.Fatalf("%d keys left, want 1", len(st["idem"]))
	}
	if err := s.Append(&Batch{Puts: []Put{put("players", 3, "", `{"name":"c"}`)}}); err != nil {
		t.Fatal(err)
	}
	if err := s.Close(); err != nil {
		t.Fatal(err)
	}
	// everything is in the database now: the journal is not needed any more
	s, st = open(t, dsn, t.TempDir())
	if len(st["players"]) != 3 || len(st["idem"]) != 1 {
		t.Fatalf("database has %d players, %d keys", len(st["players"]), len(st["idem"]))
	}
	s.Close()
}

func TestDamagedJournalIsNotSkipped(t *testing.T) {
	dir := t.TempDir()
	j, err := openJournal(dir)
	if err != nil {
		t.Fatal(err)
	}
	for i := 1; i <= 6; i++ {
		if i == 4 { // a second file
			j.born = time.Time{}
		}
		if _, err := j.append(&Batch{Seq: uint64(i)}); err != nil {
			t.Fatal(err)
		}
	}
	j.close()
	files, _ := filepath.Glob(filepath.Join(dir, "j-*.log"))
	if len(files) != 2 {
		t.Fatalf("%d files", len(files))
	}
	b, _ := os.ReadFile(files[0])
	b[len(b)-3] ^= 0xff
	os.WriteFile(files[0], b, 0o600)
	j, _ = openJournal(dir)
	if _, err := j.replay(0, func(*Batch) error { return nil }); err == nil {
		t.Fatal("a hole in the middle of the journal went unnoticed")
	}
	if _, err := openJournal(dir); err == nil {
		t.Fatal("two processes opened one journal")
	}
	j.close()
}

func TestSecondProcessIsFenced(t *testing.T) {
	dsn := testdb.New(t)
	s, _ := open(t, dsn, t.TempDir())
	s.Append(&Batch{Puts: []Put{put("players", 1, "", `{"name":"a"}`)}})
	if _, err := s.db.Exec("UPDATE journal_state SET instance='other'"); err != nil {
		t.Fatal(err)
	}
	if err := s.flushDB(context.Background()); err != ErrTaken {
		t.Fatalf("wrote into a world that was taken over: %v", err)
	}
	s.Crash()
}

func TestDatabaseOutage(t *testing.T) {
	dsn := testdb.New(t)
	s, _ := open(t, dsn, t.TempDir(), time.Hour)
	s.db.Exec("ALTER TABLE players RENAME TO away")
	s.Append(&Batch{Puts: []Put{put("players", 1, "", `{"name":"a","n":1}`), put("players", 2, "", `{"name":"b"}`)}})
	if s.flushDB(context.Background()) == nil {
		t.Fatal("no error")
	}
	s.Append(&Batch{Puts: []Put{put("players", 1, "", `{"name":"a","n":2}`)}, Dels: []Key{{"players", 2, ""}}})
	s.db.Exec("ALTER TABLE away RENAME TO players")
	if err := s.Close(); err != nil {
		t.Fatal(err)
	}
	s, st := open(t, dsn, t.TempDir())
	if len(st["players"]) != 1 || string(st["players"][Key{"players", 1, ""}]) != `{"n": 2, "name": "a"}` {
		t.Fatalf("%v", st["players"])
	}
	s.Close()
}
