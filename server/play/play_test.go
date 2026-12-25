package play

import (
	"context"
	"crypto"
	"crypto/rand"
	"crypto/rsa"
	"crypto/sha256"
	"crypto/x509"
	"encoding/base64"
	"encoding/json"
	"encoding/pem"
	"fmt"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"
)

// TestGoogle runs the client against a stand-in for Google that checks the signature, the addresses and the verbs.
func TestGoogle(t *testing.T) {
	key, err := rsa.GenerateKey(rand.Reader, 2048)
	if err != nil {
		t.Fatal(err)
	}
	der, _ := x509.MarshalPKCS8PrivateKey(key)
	var srv *httptest.Server
	signs, done := 0, []string{}
	srv = httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path == "/token" {
			r.ParseForm()
			p := strings.Split(r.Form.Get("assertion"), ".")
			sig, _ := base64.RawURLEncoding.DecodeString(p[2])
			h := sha256.Sum256([]byte(p[0] + "." + p[1]))
			if rsa.VerifyPKCS1v15(&key.PublicKey, crypto.SHA256, h[:], sig) != nil {
				t.Error("bad signature")
			}
			c, _ := base64.RawURLEncoding.DecodeString(p[1])
			if !strings.Contains(string(c), scope) || !strings.Contains(string(c), "world@test") {
				t.Errorf("claims %s", c)
			}
			signs++
			fmt.Fprint(w, `{"access_token":"secret","expires_in":3600}`)
			return
		}
		if r.Header.Get("Authorization") != "Bearer secret" {
			w.WriteHeader(401)
			return
		}
		const base = "/androidpublisher/v3/applications/com.example.game/purchases/"
		switch p := strings.TrimPrefix(r.URL.Path, base); {
		case r.Method == "GET" && p == "products/ichor_80/tokens/good":
			fmt.Fprint(w, `{"purchaseState":0,"consumptionState":0,"acknowledgementState":0,"orderId":"GPA.1","obfuscatedExternalAccountId":"abc","purchaseTimeMillis":"1"}`)
		case r.Method == "GET" && p == "products/ichor_80/tokens/waiting":
			fmt.Fprint(w, `{"purchaseState":2,"purchaseType":0}`)
		case r.Method == "POST":
			done = append(done, p)
		case r.Method == "GET" && p == "voidedpurchases" && r.URL.Query().Get("pageSelection.token") == "":
			if r.URL.Query().Get("startTime") == "" {
				t.Error("no startTime")
			}
			fmt.Fprint(w, `{"voidedPurchases":[{"purchaseToken":"a","voidedTimeMillis":"1700000000000","voidedReason":1}],"tokenPagination":{"nextPageToken":"p2"}}`)
		case r.Method == "GET" && p == "voidedpurchases":
			fmt.Fprint(w, `{"voidedPurchases":[{"purchaseToken":"b","voidedTimeMillis":"1700000000001"}]}`)
		default:
			w.WriteHeader(404)
		}
	}))
	defer srv.Close()
	acc, _ := json.Marshal(map[string]string{"type": "service_account", "client_email": "world@test", "token_uri": srv.URL + "/token",
		"private_key": string(pem.EncodeToMemory(&pem.Block{Type: "PRIVATE KEY", Bytes: der}))})
	g, err := NewGoogle("com.example.game", acc)
	if err != nil {
		t.Fatal(err)
	}
	g.Base = srv.URL
	c := context.Background()
	if p, err := g.Check(c, "ichor_80", "good"); err != nil || p != (Purchase{Order: "GPA.1", Account: "abc"}) {
		t.Fatal(p, err)
	}
	if p, err := g.Check(c, "ichor_80", "waiting"); err != nil || p.State != Pending || !p.Test {
		t.Fatal(p, err)
	}
	if _, err := g.Check(c, "ichor_80", "../../../evil"); err != ErrUnknown {
		t.Fatal(err)
	}
	if g.Done(c, "ichor_80", "good", true) != nil || g.Done(c, "look_ember", "x", false) != nil || strings.Join(done, " ") != "products/ichor_80/tokens/good:consume products/look_ember/tokens/x:acknowledge" {
		t.Fatal(done)
	}
	v, err := g.Voided(c, time.Now().Add(-time.Hour))
	if err != nil || len(v) != 2 || v[0].Token != "a" || v[1].Token != "b" {
		t.Fatal(v, err)
	}
	if signs != 1 {
		t.Fatalf("signed in %d times", signs)
	}
	srv.Close()
	if _, err := g.Check(c, "ichor_80", "good"); err == nil || err == ErrUnknown || strings.Contains(err.Error(), "good") {
		t.Fatalf("an outage must look like one, and must not show the token: %v", err)
	}
	if _, err := NewGoogle("x", []byte(`{"type":"service_account"}`)); err == nil {
		t.Fatal("half a key was accepted")
	}
}
