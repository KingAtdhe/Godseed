// Package play asks Google Play whether a purchase is real. The world only ever sees the answer; the service account
// that may ask comes from the environment (GODSEED_PLAY_ACCOUNT, a file outside the repository).
package play

import (
	"bytes"
	"context"
	"crypto"
	"crypto/rand"
	"crypto/rsa"
	"crypto/sha256"
	"crypto/x509"
	"encoding/base64"
	"encoding/json"
	"encoding/pem"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"strings"
	"sync"
	"time"
)

// State of a purchase, as Google numbers them.
const (
	Purchased = 0
	Cancelled = 1
	Pending   = 2
)

// Purchase is what Google knows about a token.
type Purchase struct {
	State     int
	Order     string // may be empty (promo codes)
	Account   string // the obfuscated account id the app passed on, may be empty
	Test      bool   // a licence tester: nothing was paid
	Delivered bool   // consumed or acknowledged already
	Used      bool   // consumed
}

// Void is a purchase that was paid back.
type Void struct {
	Token  string
	At     time.Time
	Reason int
}

var (
	// ErrUnknown: Google does not know this token for this product.
	ErrUnknown = errors.New("no such purchase")
)

// Validator is the shop's cash desk. Google is the real one, Fake is for tests.
type Validator interface {
	// Check looks a purchase up.
	Check(ctx context.Context, product, token string) (Purchase, error)
	// Done tells the shop it was delivered: used up (consume) or kept (acknowledge). Without it Google pays the money
	// back after three days.
	Done(ctx context.Context, product, token string, consume bool) error
	// Voided lists what was paid back since a moment.
	Voided(ctx context.Context, since time.Time) ([]Void, error)
}

// ------------------------------------------------------------------------------------------------ Google

// Google talks to the Google Play Developer API v3 with a service account.
type Google struct {
	Package string // of the app
	Base    string // https://androidpublisher.googleapis.com, another one in tests
	HTTP    *http.Client

	mail, tokenURL string
	key            *rsa.PrivateKey

	mu    sync.Mutex
	token string
	until time.Time
}

const scope = "https://www.googleapis.com/auth/androidpublisher"

// NewGoogle reads the JSON key of a service account.
func NewGoogle(pkg string, account []byte) (*Google, error) {
	var a struct {
		Type  string `json:"type"`
		Mail  string `json:"client_email"`
		Key   string `json:"private_key"`
		Token string `json:"token_uri"`
	}
	if err := json.Unmarshal(account, &a); err != nil {
		return nil, errors.New("the service account file is not JSON")
	}
	b, _ := pem.Decode([]byte(a.Key))
	if a.Type != "service_account" || a.Mail == "" || b == nil || !strings.HasPrefix(a.Token, "http") {
		return nil, errors.New("the file is not the key of a service account")
	}
	k, err := x509.ParsePKCS8PrivateKey(b.Bytes)
	if err != nil {
		return nil, errors.New("the service account's key cannot be read")
	}
	rk, ok := k.(*rsa.PrivateKey)
	if !ok || pkg == "" {
		return nil, errors.New("the service account's key is no RSA key, or the package name is missing")
	}
	return &Google{Package: pkg, Base: "https://androidpublisher.googleapis.com", HTTP: &http.Client{Timeout: 15 * time.Second}, mail: a.Mail, tokenURL: a.Token, key: rk}, nil
}

// access returns a bearer token, a new one when the old one runs out.
func (g *Google) access(ctx context.Context) (string, error) {
	g.mu.Lock()
	defer g.mu.Unlock()
	if time.Until(g.until) > time.Minute {
		return g.token, nil
	}
	now := time.Now()
	enc := base64.RawURLEncoding
	c, _ := json.Marshal(map[string]any{"iss": g.mail, "scope": scope, "aud": g.tokenURL, "iat": now.Unix(), "exp": now.Add(time.Hour).Unix()})
	body := enc.EncodeToString([]byte(`{"alg":"RS256","typ":"JWT"}`)) + "." + enc.EncodeToString(c)
	h := sha256.Sum256([]byte(body))
	sig, err := rsa.SignPKCS1v15(rand.Reader, g.key, crypto.SHA256, h[:])
	if err != nil {
		return "", err
	}
	form := url.Values{"grant_type": {"urn:ietf:params:oauth:grant-type:jwt-bearer"}, "assertion": {body + "." + enc.EncodeToString(sig)}}
	r, err := http.NewRequestWithContext(ctx, "POST", g.tokenURL, strings.NewReader(form.Encode()))
	if err != nil {
		return "", err
	}
	r.Header.Set("Content-Type", "application/x-www-form-urlencoded")
	var out struct {
		Token   string `json:"access_token"`
		Expires int    `json:"expires_in"`
	}
	if code, err := g.do(r, &out); err != nil || out.Token == "" {
		return "", fmt.Errorf("signing in at Google: status %d %v", code, err)
	}
	g.token, g.until = out.Token, now.Add(time.Duration(out.Expires)*time.Second)
	return g.token, nil
}

func (g *Google) do(r *http.Request, into any) (int, error) {
	res, err := g.HTTP.Do(r)
	if err != nil {
		var u *url.Error
		if errors.As(err, &u) { // the address holds the purchase token: it does not belong in a log
			err = u.Err
		}
		return 0, err
	}
	defer res.Body.Close()
	b, err := io.ReadAll(io.LimitReader(res.Body, 8<<20))
	if err != nil {
		return res.StatusCode, err
	}
	if res.StatusCode/100 != 2 {
		return res.StatusCode, fmt.Errorf("status %d", res.StatusCode)
	}
	if into != nil && len(bytes.TrimSpace(b)) > 0 {
		return res.StatusCode, json.Unmarshal(b, into)
	}
	return res.StatusCode, nil
}

func (g *Google) call(ctx context.Context, method, path string, into any) (int, error) {
	tok, err := g.access(ctx)
	if err != nil {
		return 0, err
	}
	r, err := http.NewRequestWithContext(ctx, method, g.Base+"/androidpublisher/v3/applications/"+url.PathEscape(g.Package)+path, nil)
	if err != nil {
		return 0, err
	}
	r.Header.Set("Authorization", "Bearer "+tok)
	return g.do(r, into)
}

func path(product, token string) string {
	return "/purchases/products/" + url.PathEscape(product) + "/tokens/" + url.PathEscape(token)
}

func (g *Google) Check(ctx context.Context, product, token string) (Purchase, error) {
	var x struct {
		State    int    `json:"purchaseState"`
		Consumed int    `json:"consumptionState"`
		Acked    int    `json:"acknowledgementState"`
		Type     *int   `json:"purchaseType"`
		Order    string `json:"orderId"`
		Account  string `json:"obfuscatedExternalAccountId"`
	}
	code, err := g.call(ctx, "GET", path(product, token), &x)
	if code == 400 || code == 404 || code == 410 {
		return Purchase{}, ErrUnknown
	}
	if err != nil {
		return Purchase{}, err
	}
	return Purchase{State: x.State, Order: x.Order, Account: x.Account, Test: x.Type != nil && *x.Type == 0, Delivered: x.Consumed == 1 || x.Acked == 1, Used: x.Consumed == 1}, nil
}

func (g *Google) Done(ctx context.Context, product, token string, consume bool) error {
	verb := ":acknowledge"
	if consume {
		verb = ":consume"
	}
	_, err := g.call(ctx, "POST", path(product, token)+verb, nil)
	return err
}

func (g *Google) Voided(ctx context.Context, since time.Time) ([]Void, error) {
	if oldest := time.Now().Add(-29 * 24 * time.Hour); since.Before(oldest) { // Google keeps thirty days
		since = oldest
	}
	var out []Void
	page := ""
	for range 100 {
		q := url.Values{"startTime": {fmt.Sprint(since.UnixMilli())}}
		if page != "" {
			q = url.Values{"pageSelection.token": {page}}
		}
		var x struct {
			List []struct {
				Token  string `json:"purchaseToken"`
				At     string `json:"voidedTimeMillis"`
				Reason int    `json:"voidedReason"`
			} `json:"voidedPurchases"`
			Pages struct {
				Next string `json:"nextPageToken"`
			} `json:"tokenPagination"`
		}
		if _, err := g.call(ctx, "GET", "/purchases/voidedpurchases?"+q.Encode(), &x); err != nil {
			return out, err
		}
		for _, v := range x.List {
			var ms int64
			fmt.Sscan(v.At, &ms)
			out = append(out, Void{v.Token, time.UnixMilli(ms), v.Reason})
		}
		if page = x.Pages.Next; page == "" {
			return out, nil
		}
	}
	return out, nil
}

// ------------------------------------------------------------------------------------------------ a fake for tests

// Fake is a shop in memory. Sell makes a purchase the way the app would. A test world may also run with Open: then every
// token "test-<product>-..." is a good one.
type Fake struct {
	Open bool
	mu   sync.Mutex
	sold map[string]*sale
	void []Void
	Down bool // Google does not answer
}

type sale struct {
	Purchase
	product string
}

func (f *Fake) Sell(product, token string, p Purchase) {
	f.mu.Lock()
	defer f.mu.Unlock()
	if f.sold == nil {
		f.sold = map[string]*sale{}
	}
	f.sold[token] = &sale{Purchase: p, product: product}
}

// Refund pays a purchase back.
func (f *Fake) Refund(token string) {
	f.mu.Lock()
	defer f.mu.Unlock()
	f.void = append(f.void, Void{Token: token, At: time.Now()})
	if s := f.sold[token]; s != nil {
		s.State = Cancelled
	}
}

// IsDown switches the shop off and on.
func (f *Fake) IsDown(d bool) { f.mu.Lock(); f.Down = d; f.mu.Unlock() }

// Told says whether the shop was told that a purchase was delivered.
func (f *Fake) Told(token string) bool {
	f.mu.Lock()
	defer f.mu.Unlock()
	return f.sold[token] != nil && f.sold[token].Delivered
}

// Used says whether it was consumed, so that it can be bought again.
func (f *Fake) Used(token string) bool {
	f.mu.Lock()
	defer f.mu.Unlock()
	return f.sold[token] != nil && f.sold[token].Used
}

var errDown = errors.New("the shop does not answer")

func (f *Fake) Check(_ context.Context, product, token string) (Purchase, error) {
	f.mu.Lock()
	defer f.mu.Unlock()
	if f.Down {
		return Purchase{}, errDown
	}
	if s := f.sold[token]; s != nil && s.product == product {
		return s.Purchase, nil
	}
	if f.Open && strings.HasPrefix(token, "test-"+product+"-") {
		return Purchase{Test: true}, nil
	}
	return Purchase{}, ErrUnknown
}

func (f *Fake) Done(_ context.Context, product, token string, consume bool) error {
	f.mu.Lock()
	defer f.mu.Unlock()
	if f.Down {
		return errDown
	}
	if s := f.sold[token]; s != nil {
		s.Delivered, s.Used = true, s.Used || consume
	}
	return nil
}

func (f *Fake) Voided(_ context.Context, since time.Time) (out []Void, _ error) {
	f.mu.Lock()
	defer f.mu.Unlock()
	if f.Down {
		return nil, errDown
	}
	for _, v := range f.void {
		if v.At.After(since) {
			out = append(out, v)
		}
	}
	return
}
