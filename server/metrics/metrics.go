// Package metrics counts things and writes them the way Prometheus reads them.
package metrics

import (
	"fmt"
	"io"
	"math"
	"sort"
	"sync"
	"sync/atomic"
	"time"
)

// Counter only goes up.
type Counter struct{ atomic.Int64 }

// Histogram counts durations in buckets that grow by a quarter each, from 20 microseconds to about a minute.
type Histogram struct {
	n   [68]atomic.Int64
	sum atomic.Int64 // microseconds
}

func edge(i int) float64 { return 20e-6 * math.Pow(1.25, float64(i)) }

func (h *Histogram) Observe(d time.Duration) {
	i := 0
	if s := d.Seconds(); s > edge(0) {
		i = min(len(h.n)-1, int(math.Ceil(math.Log(s/20e-6)/math.Log(1.25))))
	}
	h.n[i].Add(1)
	h.sum.Add(d.Microseconds())
}

// Quantile is the upper edge of the bucket the q-th observation falls in.
func (h *Histogram) Quantile(q float64) time.Duration {
	total := h.Count()
	if total == 0 {
		return 0
	}
	want, sum := int64(math.Ceil(q*float64(total))), int64(0)
	for i := range h.n {
		if sum += h.n[i].Load(); sum >= want {
			return time.Duration(edge(i) * 1e9)
		}
	}
	return time.Duration(edge(len(h.n)-1) * 1e9)
}

func (h *Histogram) Count() (n int64) {
	for i := range h.n {
		n += h.n[i].Load()
	}
	return
}

// Set is everything a service exposes.
type Set struct {
	mu    sync.Mutex
	funcs []func(w io.Writer)
}

func (s *Set) add(f func(io.Writer)) {
	s.mu.Lock()
	s.funcs = append(s.funcs, f)
	s.mu.Unlock()
}

// Gauge writes the value f returns; kind is "gauge" or "counter".
func (s *Set) Gauge(name, kind, help string, f func() float64) {
	s.add(func(w io.Writer) {
		fmt.Fprintf(w, "# HELP %s %s\n# TYPE %s %s\n%s %g\n", name, help, name, kind, name, f())
	})
}

// Vec writes one line a label value.
func (s *Set) Vec(name, kind, help, label string, f func() map[string]int64) {
	s.add(func(w io.Writer) {
		fmt.Fprintf(w, "# HELP %s %s\n# TYPE %s %s\n", name, help, name, kind)
		m := f()
		keys := make([]string, 0, len(m))
		for k := range m {
			keys = append(keys, k)
		}
		sort.Strings(keys)
		for _, k := range keys {
			fmt.Fprintf(w, "%s{%s=%q} %d\n", name, label, k, m[k])
		}
	})
}

// Histogram writes h, every third bucket.
func (s *Set) Histogram(name, help string, h *Histogram) {
	s.add(func(w io.Writer) {
		fmt.Fprintf(w, "# HELP %s %s\n# TYPE %s histogram\n", name, help, name)
		sum := int64(0)
		for i := range h.n {
			sum += h.n[i].Load()
			if i%3 == 0 {
				fmt.Fprintf(w, "%s_bucket{le=\"%.6g\"} %d\n", name, edge(i), sum)
			}
		}
		fmt.Fprintf(w, "%s_bucket{le=\"+Inf\"} %d\n%s_sum %g\n%s_count %d\n", name, sum, name, float64(h.sum.Load())/1e6, name, sum)
	})
}

func (s *Set) Write(w io.Writer) {
	s.mu.Lock()
	defer s.mu.Unlock()
	for _, f := range s.funcs {
		f(w)
	}
}
