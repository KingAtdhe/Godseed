// Package auth turns what a phone shows (a device secret or a Nakama session) into an identity, and hands out the
// short-lived session tokens the world service itself signs. It keeps no state: the world stores accounts.
package auth

import (
	"crypto/hmac"
	"crypto/rand"
	"crypto/sha256"
	"crypto/subtle"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"errors"
	"strconv"
	"strings"
	"time"
)

var (
	ErrBad     = errors.New("credential not valid")
	ErrExpired = errors.New("credential expired")
	ErrOff     = errors.New("this way of signing in is switched off")
)

// Identity names an account at its provider. Key() is what the database stores: never a secret.
type Identity struct{ Provider, Subject string }

func (i Identity) Key() string { return i.Provider + ":" + i.Subject }

// Auth checks one kind of credential. The world service does not care which one it was.
type Auth interface {
	Verify(credential string) (Identity, error)
}

// ------------------------------------------------------------------------------------------------ device accounts

// Device is the world's own account: a random secret the server makes, the phone keeps, and only its hash is stored.
type Device struct{}

const secretLen = 43 // 32 random bytes in base64url

// NewSecret makes a device secret.
func NewSecret() string {
	var b [32]byte
	rand.Read(b[:])
	return base64.RawURLEncoding.EncodeToString(b[:])
}

// Verify only computes the hash; whether an account has it is for the store to say. The secret has 256 random bits,
// so a plain SHA-256 is enough: there is nothing to guess.
func (Device) Verify(secret string) (Identity, error) {
	if len(secret) != secretLen {
		return Identity{}, ErrBad
	}
	if _, err := base64.RawURLEncoding.DecodeString(secret); err != nil {
		return Identity{}, ErrBad
	}
	h := sha256.Sum256([]byte(secret))
	return Identity{"device", hex.EncodeToString(h[:])}, nil
}

// ------------------------------------------------------------------------------------------------ signed tokens (JWT, HS256)

func sign(key []byte, body string) []byte {
	m := hmac.New(sha256.New, key)
	m.Write([]byte(body))
	return m.Sum(nil)
}

var enc = base64.RawURLEncoding.Strict()

func jwt(key []byte, claims any) string {
	c, _ := json.Marshal(claims)
	body := enc.EncodeToString([]byte(`{"alg":"HS256","typ":"JWT"}`)) + "." + enc.EncodeToString(c)
	return body + "." + enc.EncodeToString(sign(key, body))
}

// open checks a token's signature and reads its claims. Only HS256 is accepted, whatever the header asks for.
func open(key []byte, tok string, claims any) error {
	if len(key) == 0 {
		return ErrOff
	}
	if len(tok) > 4096 {
		return ErrBad
	}
	p := strings.Split(tok, ".")
	if len(p) != 3 {
		return ErrBad
	}
	hb, err := enc.DecodeString(p[0])
	if err != nil {
		return ErrBad
	}
	var h struct {
		Alg string `json:"alg"`
	}
	if json.Unmarshal(hb, &h) != nil || h.Alg != "HS256" {
		return ErrBad
	}
	mac, err := enc.DecodeString(p[2])
	if err != nil || subtle.ConstantTimeCompare(mac, sign(key, p[0]+"."+p[1])) != 1 {
		return ErrBad
	}
	cb, err := enc.DecodeString(p[1])
	if err != nil || json.Unmarshal(cb, claims) != nil {
		return ErrBad
	}
	return nil
}

// Sessions signs and checks the world's own session tokens.
type Sessions struct {
	Key []byte
	TTL time.Duration
	Now func() time.Time
}

type claims struct {
	Iss string `json:"iss"`
	Sub string `json:"sub"`
	Iat int64  `json:"iat"`
	Exp int64  `json:"exp"`
}

const issuer = "godseed-world"

func (s *Sessions) now() time.Time {
	if s.Now != nil {
		return s.Now()
	}
	return time.Now()
}

// Issue makes a token for an account.
func (s *Sessions) Issue(account int64) (token string, expires time.Time) {
	now := s.now()
	expires = now.Add(s.TTL)
	return jwt(s.Key, claims{issuer, strconv.FormatInt(account, 10), now.Unix(), expires.Unix()}), expires
}

// Check returns the account of a valid token.
func (s *Sessions) Check(token string) (int64, error) {
	var c claims
	if err := open(s.Key, token, &c); err != nil {
		return 0, err
	}
	id, err := strconv.ParseInt(c.Sub, 10, 64)
	if err != nil || c.Iss != issuer || id <= 0 {
		return 0, ErrBad
	}
	if s.now().Unix() >= c.Exp {
		return 0, ErrExpired
	}
	return id, nil
}

// ------------------------------------------------------------------------------------------------ Nakama

// Nakama accepts a Nakama session token. Key is Nakama's session.encryption_key.
type Nakama struct {
	Key []byte
	Now func() time.Time
}

func (n Nakama) Verify(token string) (Identity, error) {
	var c struct {
		UID string `json:"uid"`
		Exp int64  `json:"exp"`
	}
	if err := open(n.Key, token, &c); err != nil {
		return Identity{}, err
	}
	now := time.Now
	if n.Now != nil {
		now = n.Now
	}
	if now().Unix() >= c.Exp {
		return Identity{}, ErrExpired
	}
	if len(c.UID) != 36 || strings.Trim(c.UID, "0123456789abcdef-") != "" {
		return Identity{}, ErrBad
	}
	return Identity{"nakama", c.UID}, nil
}
