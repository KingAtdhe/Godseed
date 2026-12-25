package ops

import (
	"crypto/subtle"
	"encoding/json"
	"fmt"
	"log/slog"
	"net/http"
	"net/http/pprof"
	"os"
	"runtime"
	"strconv"
	"strings"
	"syscall"
	"time"

	"godseed/server/gate"
	"godseed/server/metrics"
	"godseed/server/play"
	"godseed/server/rules"
	"godseed/server/sim"
	"godseed/server/store"
)

// Metrics describes everything the service counts.
func Metrics(w *sim.World, g *gate.Gate, st *store.Store, desk *play.Desk) *metrics.Set {
	s := &metrics.Set{}
	c := func(name, help string, m *metrics.Counter) {
		s.Gauge(name, "counter", help, func() float64 { return float64(m.Load()) })
	}
	s.Histogram("godseed_command_seconds", "Time from a command's arrival to its answer.", &g.M.Latency)
	c("godseed_bytes_in_total", "Bytes received from phones.", &g.M.In)
	c("godseed_bytes_out_total", "Bytes sent to phones.", &g.M.Out)
	c("godseed_payload_bytes_total", "The same before compression, without envelopes.", &g.M.Raw)
	c("godseed_messages_in_total", "Messages received.", &g.M.MsgIn)
	c("godseed_messages_out_total", "Messages sent.", &g.M.MsgOut)
	c("godseed_bad_messages_total", "Messages that were not of this protocol.", &g.M.Bad)
	c("godseed_rate_limited_total", "Messages refused by a limit.", &g.M.Limited)
	c("godseed_slow_total", "Connections cut because the phone could not keep up.", &g.M.Slow)
	c("godseed_resumed_total", "Sessions that went on after a lost connection.", &g.M.Resumed)
	c("godseed_restarted_total", "Sessions that had to load everything again.", &g.M.Restarted)
	s.Gauge("godseed_online", "gauge", "Open connections.", func() float64 { return float64(g.M.Online.Load()) })
	s.Vec("godseed_sent_bytes_total", "counter", "Bytes sent by kind of message.", "kind", g.M.Kinds)
	s.Vec("godseed_commands_total", "counter", "Commands by name.", "command", g.M.Commands)
	s.Vec("godseed_world", "gauge", "What is in the world.", "thing", func() map[string]int64 {
		z := w.Sizes()
		return map[string]int64{"accounts": int64(z.Accounts), "players": int64(z.Players), "marches": int64(z.Marches), "alliances": int64(z.Alliances),
			"timers": int64(z.Timers), "mails": int64(z.Mails), "day": int64(z.Day), "battles": z.Stats.Battles, "rallies": z.Stats.Rallies, "sieges": z.Stats.Sieges, "marches_sent": z.Stats.Marches,
			"commands": z.Stats.Commands, "refused": z.Stats.Refused, "replayed": z.Stats.Replayed, "map_tick_max_us": z.Stats.MaxHold.Microseconds()}
	})
	s.Vec("godseed_stock", "gauge", "Goods in all cities together.", "goods", func() map[string]int64 {
		z, out := w.Sizes(), map[string]int64{}
		for i, v := range z.Stock {
			out[rules.ResName[i]] = v
		}
		return out
	})
	s.Vec("godseed_paths_total", "counter", "Path searches.", "result", func() map[string]int64 {
		h, m := w.PathStats()
		return map[string]int64{"cached": h, "searched": m}
	})
	if st != nil {
		s.Gauge("godseed_journal_bytes_total", "counter", "Bytes written to the journal.", func() float64 { return float64(st.JournalBytes.Load()) })
		s.Gauge("godseed_journal_writes_total", "counter", "Batches written to the journal.", func() float64 { return float64(st.JournalWrites.Load()) })
		s.Gauge("godseed_journal_last_seconds", "gauge", "How long the last journal write took, sync included.", func() float64 { return float64(st.Sync.Load()) / 1e6 })
		s.Gauge("godseed_db_rows_total", "counter", "Rows written to PostgreSQL.", func() float64 { return float64(st.DBRows.Load()) })
		s.Gauge("godseed_db_errors_total", "counter", "Failed writes to PostgreSQL.", func() float64 { return float64(st.DBErrors.Load()) })
		s.Gauge("godseed_db_lag_batches", "gauge", "Batches in the journal that PostgreSQL does not have yet.", func() float64 { return float64(st.Lag()) })
	}
	if desk != nil {
		c("godseed_purchases_total", "Purchases credited.", &desk.Sold)
		c("godseed_purchases_refused_total", "Purchases refused.", &desk.Refused)
		c("godseed_purchases_paid_back_total", "Purchases taken back because they were paid back.", &desk.Refunded)
		c("godseed_shop_errors_total", "Times Google did not answer as it should.", &desk.Failed)
		s.Gauge("godseed_shop_errands", "gauge", "Delivered purchases Google has not been told of yet (it pays back after three days).", func() float64 { return float64(len(w.Errands())) })
	}
	s.Gauge("process_cpu_seconds_total", "counter", "CPU time used.", CPU)
	s.Gauge("process_resident_memory_bytes", "gauge", "Memory in use.", RSS)
	s.Gauge("go_goroutines", "gauge", "Goroutines.", func() float64 { return float64(runtime.NumGoroutine()) })
	return s
}

// CPU is the processor time this process has used, in seconds.
func CPU() float64 {
	var u syscall.Rusage
	syscall.Getrusage(syscall.RUSAGE_SELF, &u)
	return float64(u.Utime.Sec+u.Stime.Sec) + float64(u.Utime.Usec+u.Stime.Usec)/1e6
}

// RSS is this process's memory in bytes.
func RSS() float64 {
	b, err := os.ReadFile("/proc/self/statm")
	if err != nil {
		return 0
	}
	f := strings.Fields(string(b))
	if len(f) < 2 {
		return 0
	}
	n, _ := strconv.ParseFloat(f[1], 64)
	return n * float64(os.Getpagesize())
}

// Admin is the operators' side. It must only listen where players cannot reach it; with a token it asks for it too.
func Admin(w *sim.World, g *gate.Gate, m *metrics.Set, sv *Saver, healthy func() error, token string) http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc("GET /metrics", func(rw http.ResponseWriter, r *http.Request) {
		rw.Header().Set("Content-Type", "text/plain; version=0.0.4")
		m.Write(rw)
	})
	mux.HandleFunc("GET /healthz", func(rw http.ResponseWriter, r *http.Request) {
		if err := healthy(); err != nil {
			http.Error(rw, err.Error(), http.StatusServiceUnavailable)
			return
		}
		fmt.Fprintln(rw, "ok")
	})
	answer := func(rw http.ResponseWriter, v any) {
		rw.Header().Set("Content-Type", "application/json")
		json.NewEncoder(rw).Encode(v)
	}
	do := func(path string, f func(r *http.Request) (any, error)) {
		mux.HandleFunc("POST "+path, func(rw http.ResponseWriter, r *http.Request) {
			v, err := f(r)
			slog.Info("admin", "do", path, "ok", err == nil)
			if err != nil {
				http.Error(rw, err.Error(), http.StatusBadRequest)
				return
			}
			if sv != nil {
				sv.Flush()
			}
			answer(rw, v)
		})
	}
	num := func(r *http.Request, k string) (float64, error) { return strconv.ParseFloat(r.FormValue(k), 64) }
	until := func(r *http.Request) (int64, error) {
		h, err := num(r, "hours")
		if err != nil || h <= 0 {
			return 0, err
		}
		return time.Now().Add(time.Duration(h * float64(time.Hour))).Unix(), nil
	}
	done := map[string]any{"ok": true}
	missing := fmt.Errorf("no such player")
	mux.HandleFunc("GET /admin/check", func(rw http.ResponseWriter, r *http.Request) {
		t, bad := w.Check()
		answer(rw, map[string]any{"totals": t, "faults": bad})
	})
	mux.HandleFunc("GET /admin/reports", func(rw http.ResponseWriter, r *http.Request) { answer(rw, w.Reports()) })
	do("/admin/report_close", func(r *http.Request) (any, error) {
		id, err := num(r, "id")
		if err != nil || !w.CloseReport(int64(id)) {
			return nil, fmt.Errorf("no such report")
		}
		return done, nil
	})
	do("/admin/speed", func(r *http.Request) (any, error) {
		s, err := num(r, "x")
		if err != nil || s <= 0 || s > 100000 {
			return nil, fmt.Errorf("x must be over 0")
		}
		w.SetSpeed(s)
		return done, nil
	})
	do("/admin/day", func(r *http.Request) (any, error) {
		d, err := num(r, "day")
		if err != nil || d < 1 || d > 1000 {
			return nil, fmt.Errorf("day must be 1 or more")
		}
		w.SetDay(int(d))
		return done, nil
	})
	do("/admin/notice", func(r *http.Request) (any, error) {
		if r.FormValue("text") == "" {
			return nil, fmt.Errorf("no text")
		}
		w.Notice(r.FormValue("text"))
		return done, nil
	})
	do("/admin/ban", func(r *http.Request) (any, error) {
		u, err := until(r)
		if err != nil {
			return nil, err
		}
		id, ok := w.Ban(r.FormValue("player"), u)
		if !ok {
			return nil, missing
		}
		if u > 0 {
			g.Kick(id)
		}
		return done, nil
	})
	do("/admin/age", func(r *http.Request) (any, error) {
		if !w.SetAge(r.FormValue("player"), r.FormValue("adult") == "1") {
			return nil, missing
		}
		return done, nil
	})
	mux.HandleFunc("GET /admin/purchases", func(rw http.ResponseWriter, r *http.Request) {
		l, ok := w.PurchasesOf(r.FormValue("player"))
		if !ok {
			http.Error(rw, missing.Error(), http.StatusNotFound)
			return
		}
		answer(rw, l)
	})
	do("/admin/mute", func(r *http.Request) (any, error) {
		u, err := until(r)
		if err != nil {
			return nil, err
		}
		if !w.Mute(r.FormValue("player"), u) {
			return nil, missing
		}
		return done, nil
	})
	do("/admin/grant", func(r *http.Request) (any, error) {
		var s rules.Stock
		var u rules.Units
		r.ParseForm()
		for k := range r.PostForm {
			if i, ok := rules.ResByName(k); ok {
				n, err := num(r, k)
				if err != nil {
					return nil, err
				}
				s[i] = int64(n)
			} else if i, ok := rules.R.TroopIndex[k]; ok {
				n, err := num(r, k)
				if err != nil || n < 0 {
					return nil, fmt.Errorf("bad number")
				}
				u[i] = int64(n)
			}
		}
		if !w.Grant(r.FormValue("player"), s, u) {
			return nil, missing
		}
		return done, nil
	})
	do("/admin/raise", func(r *http.Request) (any, error) {
		l := map[string]int{}
		for k := range rules.R.Buildings {
			if n, err := num(r, k); err == nil {
				l[k] = int(n)
			}
		}
		if !w.Raise(r.FormValue("player"), l) {
			return nil, missing
		}
		return done, nil
	})
	mux.HandleFunc("GET /debug/pprof/", pprof.Index)
	mux.HandleFunc("GET /debug/pprof/profile", pprof.Profile)
	mux.HandleFunc("GET /debug/pprof/trace", pprof.Trace)
	if token == "" {
		return mux
	}
	return http.HandlerFunc(func(rw http.ResponseWriter, r *http.Request) {
		if r.URL.Path != "/healthz" && subtle.ConstantTimeCompare([]byte(r.Header.Get("Authorization")), []byte("Bearer "+token)) != 1 {
			http.Error(rw, "token", http.StatusUnauthorized)
			return
		}
		mux.ServeHTTP(rw, r)
	})
}
