package play

import (
	"context"
	"errors"
	"log/slog"
	"strings"
	"sync"
	"time"

	"godseed/server/metrics"
	"godseed/server/rules"
	"godseed/server/sim"
)

// Desk is where a purchase goes through: ask Google, credit it in the world, write it to disk, and only then tell Google
// that it was delivered. Whatever is cut short in between is finished by Run, and never done twice.
type Desk struct {
	W     *sim.World
	V     Validator
	Flush func() error

	Every, Look time.Duration // how often errands are run (30 s) and refunds asked for (10 min)

	Sold, Refused, Failed, Refunded metrics.Counter

	mu    sync.Mutex // one round of errands at a time
	busy  chan struct{}
	once  sync.Once
	since time.Time // refunds are known up to here
}

func (d *Desk) slot(ctx context.Context) bool {
	d.once.Do(func() { d.busy = make(chan struct{}, 16) })
	select {
	case d.busy <- struct{}{}:
		return true
	case <-ctx.Done():
		return false
	}
}

func refuse(code, msg string) error { return &sim.Err{Code: code, Msg: msg} }

// Buy answers the command purchase.
func (d *Desk) Buy(ctx context.Context, account int64, product, token string) (any, error) {
	if rules.R.Shop.Products[product] == nil {
		return nil, refuse(sim.EBad, "no such product")
	}
	if len(token) < 8 || len(token) > 2000 || strings.ContainsFunc(token, func(r rune) bool { return r <= ' ' || r > '~' }) {
		return nil, refuse(sim.EBad, "this is no purchase token")
	}
	out, err := d.W.Bought(account, product, token)
	if out == nil && err == nil {
		out, err = d.fresh(ctx, account, product, token)
	}
	if err != nil {
		d.Refused.Add(1)
		return nil, err
	}
	if err := d.Flush(); err != nil { // never promise what a crash would take back
		return nil, refuse(sim.EUnavailable, "the world cannot save at the moment")
	}
	return out, nil
}

func (d *Desk) fresh(ctx context.Context, account int64, product, token string) (any, error) {
	if !d.slot(ctx) {
		return nil, refuse(sim.EUnavailable, "busy")
	}
	defer func() { <-d.busy }()
	p, err := d.V.Check(ctx, product, token)
	switch {
	case errors.Is(err, ErrUnknown):
		return nil, refuse(sim.ENotBought, "Google does not know this purchase")
	case err != nil:
		d.Failed.Add(1)
		slog.Warn("a purchase could not be checked", "err", err)
		return nil, refuse(sim.EUnavailable, "Google does not answer")
	case p.State == Pending:
		return nil, refuse(sim.EPending, "not paid yet")
	case p.State != Purchased:
		return nil, refuse(sim.ENotBought, "it was cancelled")
	}
	out, err := d.W.Credit(account, sim.Sale{Product: product, Token: token, Order: p.Order, Account: p.Account, Test: p.Test, Delivered: p.Delivered})
	if err == nil {
		d.Sold.Add(1)
	}
	return out, err
}

// Errands tells Google what was delivered.
func (d *Desk) Errands(ctx context.Context) {
	d.mu.Lock()
	defer d.mu.Unlock()
	l := d.W.Errands()
	if len(l) == 0 || d.Flush() != nil { // Google hears of nothing that is not on disk
		return
	}
	for _, e := range l {
		if err := d.V.Done(ctx, e.Product, e.Token, e.Use); err != nil {
			// told before and cut off, or paid back meanwhile: then there is nothing left to tell
			p, bad := d.V.Check(ctx, e.Product, e.Token)
			if !errors.Is(bad, ErrUnknown) && (bad != nil || p.State == Purchased && !(p.Delivered && !e.Use) && !p.Used) {
				d.Failed.Add(1)
				slog.Warn("Google could not be told that a purchase was delivered; will try again", "err", err)
				if ctx.Err() != nil {
					return
				}
				continue
			}
		}
		d.W.Told(e)
	}
}

// Refunds takes back what was paid back.
func (d *Desk) Refunds(ctx context.Context) {
	at := time.Now()
	l, err := d.V.Voided(ctx, d.since)
	if err != nil {
		d.Failed.Add(1)
		slog.Warn("the list of refunds could not be read", "err", err)
		return
	}
	for _, v := range l {
		if d.W.Voided(v.Token) {
			d.Refunded.Add(1)
		}
	}
	if err := d.Flush(); err == nil {
		d.since = at.Add(-24 * time.Hour) // some come late; those known are not taken back twice
	}
}

// Run does both until ctx ends.
func (d *Desk) Run(ctx context.Context) {
	if d.Every == 0 {
		d.Every, d.Look = 30*time.Second, 10*time.Minute
	}
	a, b := time.NewTicker(d.Every), time.NewTicker(d.Look)
	defer a.Stop()
	defer b.Stop()
	d.Refunds(ctx)
	for {
		select {
		case <-ctx.Done():
			return
		case <-a.C:
			d.Errands(ctx)
		case <-b.C:
			d.Refunds(ctx)
		}
	}
}
