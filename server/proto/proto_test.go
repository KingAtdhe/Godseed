package proto

import (
	"bytes"
	"encoding/json"
	"strings"
	"testing"
)

func TestCodec(t *testing.T) {
	r, err := JSON{}.Decode([]byte(`{"id":3,"t":"build","k":"abcdefgh","d":{"id":"farm"},"later":1}`), false)
	if err != nil || r.ID != 3 || r.T != "build" || string(r.D) != `{"id":"farm"}` {
		t.Fatal(r, err)
	}
	for _, bad := range []string{``, `{}`, `[]`, `{"id":1}`, `{"id":-1,"t":"x"}`, `{"id":1,"t":"x"} {}`, `{"id":1.5,"t":"x"}`, strings.Repeat(" ", MaxIn) + `{"id":1,"t":"x"}`} {
		if _, err := (JSON{}).Decode([]byte(bad), false); err == nil {
			t.Errorf("accepted %.40q", bad)
		}
	}
	long := Push{T: "map", S: 9, D: json.RawMessage(`"` + strings.Repeat("hex ", 2000) + `"`)}
	b, bin := JSON{}.Encode(long)
	raw, err := Open(b, bin, 1<<20)
	if want, _ := json.Marshal(long); !bin || err != nil || !bytes.Equal(raw, want) || len(b) > 200 {
		t.Fatal("compression", bin, err, len(b))
	}
	if _, err := Open(b, bin, 100); err == nil {
		t.Fatal("a bomb was opened")
	}
}

func FuzzDecode(f *testing.F) {
	f.Add([]byte(`{"id":3,"t":"build","k":"abcdefgh","d":{"id":"farm"}}`), false)
	f.Add([]byte{0x1f, 0x8b}, true)
	f.Fuzz(func(t *testing.T, b []byte, bin bool) {
		r, err := JSON{}.Decode(b, bin)
		if err == nil && (r.T == "" || r.ID < 0 || bin || len(b) > MaxIn) {
			t.Fatalf("%q gave %+v", b, r)
		}
		JSON{}.Encode(r)
		Open(b, bin, 1<<16)
	})
}
