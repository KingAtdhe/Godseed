package store

import (
	"bytes"
	"compress/gzip"
	"encoding/binary"
	"encoding/json"
	"errors"
	"fmt"
	"hash/crc32"
	"io"
	"os"
	"path/filepath"
	"sort"
	"syscall"
	"time"
)

// The journal is a set of files of records: length, CRC-32C, gzip of a Batch. A record is written whole and synced
// before the next one, so after a crash only the very last one can be torn, and it is then ignored.

const (
	segMax    = 8 << 20
	segMaxAge = time.Minute
	recMax    = 256 << 20
)

var castagnoli = crc32.MakeTable(crc32.Castagnoli)

type journal struct {
	dir    string
	f      *os.File
	size   int64
	born   time.Time
	first  uint64 // of the open file
	segs   []seg  // closed files, oldest first
	lock   *os.File
	NoSync bool
}

type seg struct {
	path string
	last uint64
}

func openJournal(dir string) (*journal, error) {
	if err := os.MkdirAll(dir, 0o700); err != nil {
		return nil, err
	}
	l, err := os.OpenFile(filepath.Join(dir, "lock"), os.O_CREATE|os.O_RDWR, 0o600)
	if err != nil {
		return nil, err
	}
	if err := syscall.Flock(int(l.Fd()), syscall.LOCK_EX|syscall.LOCK_NB); err != nil {
		l.Close()
		return nil, fmt.Errorf("journal %s is in use by another process", dir)
	}
	return &journal{dir: dir, lock: l}, nil
}

// replay hands every batch after `from` to f, in order. It returns the last sequence number it saw.
func (j *journal) replay(from uint64, f func(*Batch) error) (last uint64, err error) {
	names, _ := filepath.Glob(filepath.Join(j.dir, "j-*.log"))
	sort.Strings(names)
	last = from
	for i, n := range names {
		b, err := os.ReadFile(n)
		if err != nil {
			return last, err
		}
		seen := uint64(0)
		for len(b) > 0 {
			bt, n2, err := readRecord(b)
			if err != nil {
				if i == len(names)-1 || allTorn(names[i+1:]) {
					break // the end of what was written when the process died
				}
				return last, fmt.Errorf("journal %s is damaged: %w", n, err)
			}
			b = b[n2:]
			seen = bt.Seq
			if bt.Seq <= from {
				continue
			}
			if bt.Seq != last+1 && last != 0 {
				return last, fmt.Errorf("journal %s: batch %d after %d", n, bt.Seq, last)
			}
			if err := f(bt); err != nil {
				return last, err
			}
			last = bt.Seq
		}
		j.segs = append(j.segs, seg{n, seen})
	}
	return last, nil
}

func allTorn(names []string) bool {
	for _, n := range names {
		b, err := os.ReadFile(n)
		if err != nil {
			return false
		}
		if _, _, err := readRecord(b); err == nil {
			return false
		}
	}
	return true
}

func readRecord(b []byte) (*Batch, int, error) {
	if len(b) < 8 {
		return nil, 0, io.ErrUnexpectedEOF
	}
	n := int(binary.LittleEndian.Uint32(b))
	if n <= 0 || n > recMax || len(b) < 8+n {
		return nil, 0, io.ErrUnexpectedEOF
	}
	p := b[8 : 8+n]
	if crc32.Checksum(p, castagnoli) != binary.LittleEndian.Uint32(b[4:]) {
		return nil, 0, errors.New("checksum")
	}
	z, err := gzip.NewReader(bytes.NewReader(p))
	if err != nil {
		return nil, 0, err
	}
	raw, err := io.ReadAll(z)
	if err != nil {
		return nil, 0, err
	}
	bt := &Batch{}
	return bt, 8 + n, json.Unmarshal(raw, bt)
}

func (j *journal) append(bt *Batch) (int, error) {
	if j.f != nil && (j.size > segMax || time.Since(j.born) > segMaxAge) {
		j.f.Close()
		j.segs = append(j.segs, seg{j.f.Name(), bt.Seq - 1})
		j.f = nil
	}
	if j.f == nil {
		f, err := os.OpenFile(filepath.Join(j.dir, fmt.Sprintf("j-%016d.log", bt.Seq)), os.O_CREATE|os.O_WRONLY|os.O_TRUNC, 0o600)
		if err != nil {
			return 0, err
		}
		j.f, j.size, j.born, j.first = f, 0, time.Now(), bt.Seq
		if d, err := os.Open(j.dir); err == nil {
			d.Sync()
			d.Close()
		}
	}
	var buf bytes.Buffer
	buf.Write(make([]byte, 8))
	z, _ := gzip.NewWriterLevel(&buf, gzip.BestSpeed)
	if err := json.NewEncoder(z).Encode(bt); err != nil {
		return 0, err
	}
	if err := z.Close(); err != nil {
		return 0, err
	}
	b := buf.Bytes()
	binary.LittleEndian.PutUint32(b, uint32(len(b)-8))
	binary.LittleEndian.PutUint32(b[4:], crc32.Checksum(b[8:], castagnoli))
	if _, err := j.f.Write(b); err != nil {
		// a half-written record must not be followed by good ones
		j.f.Truncate(j.size)
		j.f.Seek(j.size, io.SeekStart)
		return 0, err
	}
	j.size += int64(len(b))
	if j.NoSync {
		return len(b), nil
	}
	return len(b), j.f.Sync()
}

// trim removes files whose every batch is in the database.
func (j *journal) trim(applied uint64) {
	for len(j.segs) > 0 && j.segs[0].last <= applied {
		if os.Remove(j.segs[0].path) != nil {
			return
		}
		j.segs = j.segs[1:]
	}
}

func (j *journal) close() {
	if j.f != nil {
		j.f.Close()
	}
	j.lock.Close()
}
