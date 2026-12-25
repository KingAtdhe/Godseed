package auth

import (
	"strings"
	"testing"
	"time"
)

func TestDevice(t *testing.T) {
	a, b := NewSecret(), NewSecret()
	ia, err := Device{}.Verify(a)
	if err != nil || a == b || strings.Contains(ia.Key(), a) {
		t.Fatal("the identity must be a hash of the secret")
	}
	for _, bad := range []string{"", "short", a + "x", strings.Repeat("!", 43)} {
		if _, err := (Device{}).Verify(bad); err == nil {
			t.Errorf("accepted %q", bad)
		}
	}
}

func TestSessionTokens(t *testing.T) {
	now := time.Unix(1_800_000_000, 0)
	s := &Sessions{Key: []byte("0123456789abcdef0123456789abcdef"), TTL: time.Hour, Now: func() time.Time { return now }}
	tok, _ := s.Issue(42)
	if id, err := s.Check(tok); err != nil || id != 42 {
		t.Fatal(id, err)
	}
	p := strings.Split(tok, ".")
	forged := []string{
		"", "a.b.c", tok[:len(tok)-2] + "xx",
		p[0] + "." + enc.EncodeToString([]byte(`{"iss":"godseed-world","sub":"1","exp":9999999999}`)) + "." + p[2],
		enc.EncodeToString([]byte(`{"alg":"none"}`)) + "." + p[1] + ".",
		enc.EncodeToString([]byte(`{"alg":"none"}`)) + "." + p[1] + "." + p[2],
		jwt([]byte("another key"), claims{issuer, "42", 0, 9999999999}),
		jwt(s.Key, claims{"somebody", "42", 0, 9999999999}),
		jwt(s.Key, claims{issuer, "-3", 0, 9999999999}),
	}
	for _, f := range forged {
		if _, err := s.Check(f); err == nil {
			t.Errorf("accepted a forged token %q", f)
		}
	}
	now = now.Add(time.Hour)
	if _, err := s.Check(tok); err != ErrExpired {
		t.Error("an old token still works")
	}
	if _, err := (&Sessions{}).Check(tok); err == nil {
		t.Error("an empty key accepts tokens")
	}
}

func TestNakama(t *testing.T) {
	key := []byte("nakama key")
	n := Nakama{Key: key}
	uid := "9d2b1c6e-0a3f-4a55-8f61-2d7c5e0b9a11"
	type cl map[string]any
	good := jwt(key, cl{"tid": "x", "uid": uid, "usn": "saba", "exp": time.Now().Unix() + 60})
	if id, err := n.Verify(good); err != nil || id.Key() != "nakama:"+uid {
		t.Fatal(id, err)
	}
	for _, bad := range []string{
		jwt(key, cl{"uid": uid, "exp": time.Now().Unix() - 1}),
		jwt(key, cl{"uid": "x", "exp": time.Now().Unix() + 60}),
		jwt([]byte("k"), cl{"uid": uid, "exp": time.Now().Unix() + 60}),
	} {
		if _, err := n.Verify(bad); err == nil {
			t.Error("accepted a bad Nakama token")
		}
	}
	if _, err := (Nakama{}).Verify(good); err != ErrOff {
		t.Error("Nakama without a key must be off")
	}
}

func FuzzSessionCheck(f *testing.F) {
	s := &Sessions{Key: []byte("0123456789abcdef0123456789abcdef"), TTL: time.Hour}
	tok, _ := s.Issue(7)
	f.Add(tok)
	f.Add("a.b.c")
	f.Fuzz(func(t *testing.T, in string) {
		if id, err := s.Check(in); err == nil && in != tok {
			t.Fatalf("forged: %q is account %d", in, id)
		}
	})
}
