// Package proto is the wire: the shapes of messages and the codec that turns them into bytes. PROTOCOL.md describes
// both for client engineers. Another codec can take JSON's place without the rest of the server knowing.
package proto

import (
	"bytes"
	"compress/gzip"
	"encoding/json"
	"errors"
	"io"
	"sync"
)

// Version of the protocol. A client that speaks another one is refused in hello.
const Version = 1

// Limits.
const (
	MaxIn    = 16 << 10 // bytes a client may send in one message
	GzipFrom = 700      // answers and pushes from this size on are compressed when that makes them smaller
)

// Request is a message from a client.
type Request struct {
	ID int64           `json:"id"`          // the client's own number, given back in the answer
	T  string          `json:"t"`           // the command
	K  string          `json:"k,omitempty"` // key of a command that spends something
	D  json.RawMessage `json:"d,omitempty"`
}

// Error of a refused request.
type Error struct {
	Code string `json:"code"`
	Msg  string `json:"msg,omitempty"`
}

// Response answers one Request.
type Response struct {
	ID     int64           `json:"id"`
	OK     bool            `json:"ok"`
	TS     int64           `json:"ts"`            // world time
	Rev    int64           `json:"rev,omitempty"` // version of the player after it
	Replay bool            `json:"replay,omitempty"`
	D      json.RawMessage `json:"d,omitempty"`
	Err    *Error          `json:"err,omitempty"`
}

// Push is a message nobody asked for. S counts them in a session, for resume.
type Push struct {
	T  string          `json:"t"`
	S  uint64          `json:"s"`
	TS int64           `json:"ts"`
	D  json.RawMessage `json:"d"`
}

// Codec turns messages into frames and back.
type Codec interface {
	Decode(frame []byte, binary bool) (Request, error)
	Encode(v any) (frame []byte, binary bool)
}

// JSON is the codec of version 1: a text frame holds JSON, a binary frame holds the same JSON compressed with gzip
// (Godot: PackedByteArray.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)). WebSocket's own compression is not
// used: Godot's client does not speak it. Clients always send text.
type JSON struct{}

var ErrFrame = errors.New("not a message of this protocol")

func (JSON) Decode(b []byte, binary bool) (r Request, err error) {
	if binary || len(b) > MaxIn {
		return r, ErrFrame
	}
	d := json.NewDecoder(bytes.NewReader(b))
	if d.Decode(&r) != nil || r.T == "" || len(r.T) > 32 || r.ID < 0 {
		return Request{ID: max(0, r.ID)}, ErrFrame
	}
	if _, err := d.Token(); !errors.Is(err, io.EOF) {
		return Request{ID: r.ID}, ErrFrame
	}
	return r, nil
}

var writers = sync.Pool{New: func() any { z, _ := gzip.NewWriterLevel(nil, 5); return z }}

func (JSON) Encode(v any) ([]byte, bool) {
	raw, err := json.Marshal(v)
	if err != nil {
		raw = []byte(`{"id":0,"ok":false,"err":{"code":"internal"}}`)
	}
	if len(raw) < GzipFrom {
		return raw, false
	}
	z := writers.Get().(*gzip.Writer)
	defer writers.Put(z)
	var b bytes.Buffer
	z.Reset(&b)
	z.Write(raw)
	z.Close()
	if b.Len() >= len(raw) {
		return raw, false
	}
	return b.Bytes(), true
}

// Open undoes Encode (clients in Go: the bots and tests). It refuses what grows beyond max bytes.
func Open(frame []byte, binary bool, max int64) ([]byte, error) {
	if !binary {
		return frame, nil
	}
	z, err := gzip.NewReader(bytes.NewReader(frame))
	if err != nil {
		return nil, err
	}
	b, err := io.ReadAll(io.LimitReader(z, max+1))
	if err == nil && int64(len(b)) > max {
		err = errors.New("message too large")
	}
	return b, err
}
