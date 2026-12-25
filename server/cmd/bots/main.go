// bots plays with many simulated players at once: to test and load a world, or (with -keep) to fill an empty one.
package main

import (
	"bufio"
	"context"
	"flag"
	"fmt"
	"math/rand/v2"
	"os"
	"os/signal"
	"sort"
	"strings"
	"sync"
	"sync/atomic"
	"syscall"
	"time"

	"godseed/server/bot"
	"godseed/server/client"
	"godseed/server/metrics"
	"godseed/server/rules"
)

func main() {
	url := flag.String("url", "ws://127.0.0.1:7400/v1/ws", "the world's socket")
	n := flag.Int("n", 50, "how many")
	think := flag.Duration("think", 5*time.Second, "average time between two actions of a bot")
	length := flag.Duration("for", 0, "how long to play (0 = until stopped)")
	ramp := flag.Duration("ramp", 20*time.Second, "time over which they arrive")
	drop := flag.Float64("drop", 0.002, "chance per action to lose the connection")
	keep := flag.String("keep", "", "file with the bots' accounts: made when missing, used again later (keep it private)")
	seed := flag.Uint64("seed", 1, "seed of their choices")
	quiet := flag.Bool("quiet", false, "no line every 10 seconds")
	flag.Parse()

	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	land, err := client.Land(ctx, *url)
	if err != nil {
		fmt.Fprintln(os.Stderr, "no world there:", err)
		os.Exit(1)
	}
	var secrets []string
	if *keep != "" {
		if f, err := os.Open(*keep); err == nil {
			for s := bufio.NewScanner(f); s.Scan(); {
				secrets = append(secrets, strings.TrimSpace(s.Text()))
			}
			f.Close()
		}
	}
	var lat metrics.Histogram
	var mu sync.Mutex
	done, refused := map[string]int{}, map[string]int{}
	var calls, broken atomic.Int64
	var over func() bool
	log := func(cmd string, took time.Duration, err error) {
		if over() && client.Code(err) == "" && err != nil {
			return // cut off by the end of the test itself
		}
		calls.Add(1)
		lat.Observe(took)
		mu.Lock()
		defer mu.Unlock()
		if err == nil {
			done[cmd]++
		} else if c := client.Code(err); c != "" {
			refused[cmd+" "+c]++
		} else {
			broken.Add(1)
		}
	}
	bots := make([]*bot.Bot, *n)
	var wg sync.WaitGroup
	var in atomic.Int64
	play := ctx
	begin := time.Now()
	if *length > 0 {
		var cancel context.CancelFunc
		play, cancel = context.WithTimeout(ctx, *length+*ramp)
		defer cancel()
	}
	over = func() bool { return play.Err() != nil }
	for i := range bots {
		r := rand.New(rand.NewPCG(*seed, uint64(i)))
		o := bot.Options{URL: *url, Land: land, Seed: *seed<<20 + uint64(i), Think: *think, Name: bot.Name(r), Domain: rules.R.Domains[r.IntN(len(rules.R.Domains))], Drop: *drop, Log: log}
		if i < len(secrets) {
			o.Secret = secrets[i]
		}
		b := bot.New(o)
		bots[i] = b
		wg.Go(func() {
			select {
			case <-time.After(time.Duration(float64(*ramp) * float64(i) / float64(*n))):
			case <-play.Done():
				return
			}
			for try := 0; ; try++ {
				err := b.Start(play)
				if err == nil {
					break
				}
				if try > 5 || play.Err() != nil {
					if play.Err() == nil {
						fmt.Fprintln(os.Stderr, "a bot could not start:", err)
						broken.Add(1)
					}
					return
				}
				time.Sleep(time.Second)
			}
			in.Add(1)
			if err := b.Run(play); err != nil {
				fmt.Fprintln(os.Stderr, "bot", b.Name, "stopped:", err)
				broken.Add(1)
			}
			in.Add(-1)
		})
	}
	go func() {
		for last := int64(0); !*quiet; {
			select {
			case <-play.Done():
				return
			case <-time.After(10 * time.Second):
				c := calls.Load()
				fmt.Printf("%4.0f s  %d playing  %.0f commands/s  p50 %v  p99 %v  %d broken\n", time.Since(begin).Seconds(), in.Load(), float64(c-last)/10,
					lat.Quantile(0.5).Round(time.Microsecond*10), lat.Quantile(0.99).Round(time.Microsecond*10), broken.Load())
				last = c
			}
		}
	}()
	wg.Wait()
	if *keep != "" {
		f, err := os.OpenFile(*keep, os.O_CREATE|os.O_WRONLY|os.O_TRUNC, 0o600)
		if err == nil {
			for _, b := range bots {
				if b.Secret != "" {
					fmt.Fprintln(f, b.Secret)
				}
			}
			f.Close()
		}
	}
	mins := time.Since(begin).Minutes() - ramp.Minutes()/2
	var bin, bout, msgs int64
	var resumes, restarts int
	for _, b := range bots {
		bin, bout, msgs = bin+b.BytesIn, bout+b.BytesOut, msgs+b.MsgsIn
		resumes, restarts = resumes+b.Resumes, restarts+b.Restarts
	}
	per := func(v int64) float64 { return float64(v) / float64(*n) / mins }
	fmt.Printf("\n%d bots, %.1f minutes, %d commands, %d connection errors\n", *n, mins, calls.Load(), broken.Load())
	fmt.Printf("latency  p50 %v  p90 %v  p99 %v  p99.9 %v\n", lat.Quantile(0.5), lat.Quantile(0.9), lat.Quantile(0.99), lat.Quantile(0.999))
	fmt.Printf("a phone a minute: %.1f KB down, %.2f KB up, %.0f messages down\n", per(bin)/1024, per(bout)/1024, per(msgs))
	fmt.Printf("%d resumed, %d loaded everything again\n", resumes, restarts)
	show := func(name string, m map[string]int) {
		ks := make([]string, 0, len(m))
		for k := range m {
			ks = append(ks, k)
		}
		sort.Slice(ks, func(i, j int) bool { return m[ks[i]] > m[ks[j]] })
		fmt.Printf("%s:", name)
		for _, k := range ks {
			fmt.Printf(" %s %d,", k, m[k])
		}
		fmt.Println()
	}
	show("done", done)
	show("refused", refused)
	if broken.Load() > 0 {
		os.Exit(1)
	}
}
