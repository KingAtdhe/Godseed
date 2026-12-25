// world is one GODSEED world: one process, one season, about a thousand players.
package main

import (
	"context"
	"crypto/rand"
	"errors"
	"flag"
	"fmt"
	"log/slog"
	"net"
	"net/http"
	"os"
	"os/signal"
	"strconv"
	"syscall"
	"time"

	"godseed/server/auth"
	"godseed/server/gate"
	"godseed/server/names"
	"godseed/server/ops"
	"godseed/server/play"
	"godseed/server/sim"
	"godseed/server/store"
)

func env(k, def string) string {
	if v := os.Getenv(k); v != "" {
		return v
	}
	return def
}

func main() {
	listen := flag.String("listen", env("GODSEED_LISTEN", ":7400"), "address for players")
	admin := flag.String("admin", env("GODSEED_ADMIN", "127.0.0.1:7401"), "address for operators: metrics and admin commands")
	journal := flag.String("journal", env("GODSEED_JOURNAL", "./journal"), "folder of the journal")
	seed := flag.Uint64("seed", 0, "seed of a new world (0 = random); a world that exists keeps its own")
	speed := flag.Float64("speed", 0, "world seconds a second, for tests (default GODSEED_SPEED or 1)")
	flush := flag.Duration("flush", 250*time.Millisecond, "how often changes go to the journal")
	noLimits := flag.Bool("no-limits", false, "switch the rate limits off, for load tests")
	check := flag.Bool("check", false, "only ask the world running here whether it is well (for the container's health check)")
	flag.Parse()
	if *check {
		_, port, _ := net.SplitHostPort(*listen)
		r, err := (&http.Client{Timeout: 5 * time.Second}).Get("http://127.0.0.1:" + port + "/healthz")
		if err != nil || r.StatusCode != http.StatusOK {
			os.Exit(1)
		}
		return
	}
	slog.SetDefault(slog.New(slog.NewJSONHandler(os.Stderr, nil)))
	if err := run(*listen, *admin, *journal, *seed, *speed, *flush, *noLimits); err != nil {
		slog.Error("stopped", "err", err)
		os.Exit(1)
	}
}

func run(listen, admin, journal string, seed uint64, speed float64, flush time.Duration, noLimits bool) error {
	// secrets only come from the environment, never from a flag or a file in the repository
	dsn := os.Getenv("GODSEED_DB")
	if dsn == "" {
		return errors.New("GODSEED_DB is not set (postgres://...)")
	}
	key := []byte(os.Getenv("GODSEED_SESSION_KEY"))
	switch {
	case len(key) == 0:
		slog.Warn("GODSEED_SESSION_KEY is not set: session tokens end with this process")
		key = make([]byte, 32)
		rand.Read(key)
	case len(key) < 32:
		return errors.New("GODSEED_SESSION_KEY must have at least 32 characters")
	}
	if speed == 0 {
		speed, _ = strconv.ParseFloat(env("GODSEED_SPEED", "1"), 64)
	}
	if seed == 0 {
		var b [8]byte
		rand.Read(b[:])
		for _, x := range b[1:] {
			seed = seed<<8 | uint64(x)
		}
	}
	token := os.Getenv("GODSEED_ADMIN_TOKEN")
	if h, _, err := net.SplitHostPort(admin); err != nil {
		return err
	} else if ip := net.ParseIP(h); token == "" && (ip == nil || !ip.IsLoopback()) {
		return errors.New("the admin port listens beyond this machine: set GODSEED_ADMIN_TOKEN")
	}
	words := ""
	if f := os.Getenv("GODSEED_WORDS"); f != "" {
		b, err := os.ReadFile(f)
		if err != nil {
			return err
		}
		words = string(b)
	}

	cash, err := shop()
	if err != nil {
		return err
	}

	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	fatal := make(chan error, 3)
	st, state, err := store.Open(ctx, dsn, journal, 2*time.Second, func(err error) { fatal <- err })
	if err != nil {
		return err
	}
	w, err := sim.New(sim.Config{Seed: seed, Speed: speed, Filter: names.NewWords(words), Shop: cash != nil}, state)
	if err != nil {
		return err
	}
	state = nil
	sv := &ops.Saver{W: w, S: st}
	if err := sv.Flush(); err != nil {
		return err
	}
	healthy := func() error {
		if err := sv.Err(); err != nil {
			return fmt.Errorf("journal: %w", err)
		}
		if late := time.Since(time.UnixMilli(st.LastDB.Load())); late > time.Minute {
			return fmt.Errorf("database: last write %s ago", late.Round(time.Second))
		}
		return nil
	}
	var till gate.Shop
	var desk *play.Desk
	if cash != nil {
		desk = &play.Desk{W: w, V: cash, Flush: sv.Flush}
		till = desk
	}
	g := gate.New(w, gate.Config{Shop: till, Sessions: &auth.Sessions{Key: key, TTL: time.Hour}, Device: auth.Device{}, Nakama: auth.Nakama{Key: []byte(os.Getenv("GODSEED_NAKAMA_KEY"))},
		Flush: sv.Flush, Healthy: healthy, Proxy: os.Getenv("GODSEED_BEHIND_PROXY") == "1", NoLimits: noLimits})

	work, endWork := context.WithCancel(context.Background())
	defer endWork()
	go sv.Run(work, flush)
	go g.Run(work)
	if desk != nil {
		go desk.Run(work)
	}
	pub := &http.Server{Addr: listen, Handler: g.Handler(), ReadHeaderTimeout: 10 * time.Second, IdleTimeout: 60 * time.Second, MaxHeaderBytes: 16 << 10,
		ErrorLog: slog.NewLogLogger(discardAddr{slog.Default().Handler()}, slog.LevelDebug)}
	adm := &http.Server{Addr: admin, Handler: ops.Admin(w, g, ops.Metrics(w, g, st, desk), sv, healthy, token), ReadHeaderTimeout: 10 * time.Second}
	for _, s := range []*http.Server{pub, adm} {
		go func() {
			if err := s.ListenAndServe(); !errors.Is(err, http.ErrServerClosed) {
				fatal <- err
			}
		}()
	}
	_, hash := w.Land()
	z := w.Sizes()
	slog.Info("world is open", "listen", listen, "admin", admin, "land", hash, "players", z.Players, "marches", z.Marches, "day", z.Day, "speed", speed)

	select {
	case <-ctx.Done():
	case err = <-fatal:
	}
	slog.Info("closing", "why", fmt.Sprint(err))
	g.Shutdown()
	endWork()
	sv.Flush()
	quick, cancel := context.WithTimeout(context.Background(), 3*time.Second)
	defer cancel()
	pub.Shutdown(quick)
	adm.Shutdown(quick)
	sv.Flush()
	if e := st.Close(); err == nil {
		err = e
	}
	if err == nil {
		slog.Info("saved and closed")
	}
	return err
}

// shop opens the till: nil without its variables. The service account's key is a file outside the repository.
func shop() (play.Validator, error) {
	pkg, file := os.Getenv("GODSEED_PLAY_PACKAGE"), os.Getenv("GODSEED_PLAY_ACCOUNT")
	switch {
	case os.Getenv("GODSEED_PLAY_TEST") == "1":
		if pkg != "" || file != "" {
			return nil, errors.New("GODSEED_PLAY_TEST gives everything away: it cannot be set together with a real shop")
		}
		slog.Warn("the shop is a test shop: every purchase is good and nothing is paid")
		return &play.Fake{Open: true}, nil
	case pkg == "" && file == "":
		return nil, nil
	}
	b, err := os.ReadFile(file)
	if err != nil {
		return nil, fmt.Errorf("GODSEED_PLAY_ACCOUNT: %w", err)
	}
	return play.NewGoogle(pkg, b)
}

// discardAddr drops net/http's own complaints: they carry players' addresses, which are not to be logged.
type discardAddr struct{ slog.Handler }

func (discardAddr) Enabled(context.Context, slog.Level) bool { return false }
