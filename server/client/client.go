// Package client speaks the protocol from the phone's side: for the bots, the tests, and as an example of what the
// Godot client has to do.
package client

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"strings"
	"sync"
	"sync/atomic"
	"time"

	"crypto/rand"

	"github.com/gorilla/websocket"

	"godseed/server/proto"
	"godseed/server/rules"
	"godseed/server/worldmap"
)

// Obj is a JSON object.
type Obj = map[string]any

// Job as the me push shows it.
type Job struct {
	ID    string `json:"id"`
	To    int    `json:"to"`
	End   int64  `json:"end"`
	Asked bool   `json:"asked"`
}

// March as pushes show it.
type March struct {
	ID    int64       `json:"i"`
	Owner int64       `json:"o"`
	Kind  string      `json:"k"`
	Phase string      `json:"ph"`
	Path  []int32     `json:"p"`
	Start int64       `json:"s"`
	End   int64       `json:"e"`
	Units rules.Units `json:"units"`
}

// Me is the player's own state: every field is a section the server sends when it changed.
type Me struct {
	Who struct {
		ID     int64  `json:"id"`
		Name   string `json:"name"`
		Domain string `json:"domain"`
		Q      int    `json:"q"`
		R      int    `json:"r"`
		Shield int64  `json:"shield"`
	} `json:"who"`
	God struct {
		Stage   int   `json:"stage"`
		Faith   int64 `json:"faith"`
		Wounded int64 `json:"wounded"`
	} `json:"god"`
	Power int64 `json:"power"`
	Stock struct {
		Have   rules.Stock `json:"have"`
		Upkeep int64       `json:"upkeep"`
	} `json:"stock"`
	Prod    map[string][4]float64 `json:"prod"`
	Levels  map[string]int        `json:"levels"`
	Build   []Job                 `json:"build"`
	Tech    map[string]int        `json:"tech"`
	Study   *Job                  `json:"study"`
	Army    rules.Units           `json:"army"`
	Train   []json.RawMessage     `json:"train"`
	Marches []March               `json:"marches"`
	Limits  struct {
		Slots    int   `json:"slots"`
		March    int64 `json:"march"`
		Builders int   `json:"builders"`
		Sanctum  int   `json:"sanctum"`
		Rally    int64 `json:"rally"`
	} `json:"limits"`
	Rallies []struct {
		ID     int64  `json:"id"`
		By     int64  `json:"by"`
		Phase  string `json:"ph"`
		Leaves int64  `json:"leaves"`
		Room   int64  `json:"room"`
		Parts  []struct {
			By int64 `json:"by"`
		} `json:"parts"`
	} `json:"rallies"`
	Way     uint32 `json:"way"`
	Aspects struct {
		Picks map[string]int `json:"picks"`
		Holds bool           `json:"holds"`
	} `json:"aspects"`
	Powers []struct {
		ID    string `json:"id"`
		Open  bool   `json:"open"`
		Ready int64  `json:"ready"`
	} `json:"powers"`
	Champions map[string]struct {
		Lv     int  `json:"lv"`
		Stars  int  `json:"stars"`
		Points int  `json:"points"`
		Out    bool `json:"out"`
	} `json:"champions"`
	Lead  string `json:"lead"`
	Rites struct {
		List []struct {
			ID   string `json:"id"`
			N    int64  `json:"n"`
			Goal int64  `json:"goal"`
			Got  bool   `json:"got"`
		} `json:"list"`
		All bool `json:"all"`
	} `json:"rites"`
	Pass struct {
		Step   int      `json:"step"`
		Got    []string `json:"got"`
		Bought bool     `json:"bought"`
	} `json:"pass"`
	Shop struct {
		Own  []string `json:"own"`
		Wear []string `json:"wear"`
		Owed int64    `json:"owed"`
		Age  string   `json:"age"`
	} `json:"shop"`
	Ally *struct {
		ID   int64  `json:"id"`
		Tag  string `json:"tag"`
		Rank int    `json:"rank"`
		Help int    `json:"help"`
	} `json:"ally"`
	Mail struct {
		Unread int   `json:"unread"`
		Last   int64 `json:"last"`
	} `json:"mail"`
}

// City as the map shows it.
type City struct {
	ID     int64    `json:"i"`
	Name   string   `json:"n"`
	Domain int      `json:"d"`
	Q      int      `json:"q"`
	R      int      `json:"r"`
	Stage  int      `json:"s"`
	Power  int64    `json:"p"`
	Shield int64    `json:"w"`
	Ally   int64    `json:"a"`
	Tag    string   `json:"t"`
	Bot    int      `json:"b"`
	Looks  []string `json:"l"`
	Chunk  int      `json:"-"`
}

// Welcome is the answer to hello.
type Welcome struct {
	Account int64   `json:"account"`
	Player  bool    `json:"player"`
	Token   string  `json:"token"`
	Expires int64   `json:"expires"`
	Session string  `json:"session"`
	Resumed bool    `json:"resumed"`
	Device  string  `json:"device"`
	World   int64   `json:"world"`
	Speed   float64 `json:"speed"`
	Land    string  `json:"land"`
	Season  struct {
		Day   int    `json:"day"`
		Phase string `json:"phase"`
		Open  uint32 `json:"open"`
	} `json:"season"`
}

// Error from the server.
type Error struct{ E proto.Error }

func (e *Error) Error() string { return e.E.Code + ": " + e.E.Msg }

// Code of an error the server sent, "" for any other.
func Code(err error) string {
	var e *Error
	if errors.As(err, &e) {
		return e.E.Code
	}
	return ""
}

// Answer to a command.
type Answer struct {
	D      json.RawMessage
	Rev    int64
	TS     int64
	Replay bool
}

// Client is one connection and the picture of the world it was sent.
type Client struct {
	Welcome Welcome
	OnPush  func(kind string, d json.RawMessage) // optional; called from the reading goroutine

	In, Out, MsgIn atomic.Int64 // bytes on the wire (payload of frames), messages

	ws    *websocket.Conn
	wmu   sync.Mutex
	mu    sync.Mutex
	id    int64
	hello int64
	wait  map[int64]chan proto.Response
	done  chan struct{}
	err   error
	seq   uint64
	last  int64 // world time of the newest message
	at    time.Time

	me     Me
	cities map[int64]City
	ver    map[int]int64
	seen   map[int64]March
	empty  map[int]int64 // sites that are gone until
	places map[int]int64 // who holds what
	open   uint32        // Passes and Gates whose day has come
	phase  string
	land   string // hash of the season's land
	day    int
	bad    []string // broken promises of the server
}

type frame struct {
	proto.Response
	T string `json:"t"`
	S uint64 `json:"s"`
}

// Dial connects; hello has still to be said.
func Dial(ctx context.Context, url string) (*Client, error) {
	d := websocket.Dialer{Subprotocols: []string{"godseed.v1"}, HandshakeTimeout: 15 * time.Second, ReadBufferSize: 2048, WriteBufferSize: 1024}
	ws, _, err := d.DialContext(ctx, url, nil)
	if err != nil {
		return nil, err
	}
	c := &Client{ws: ws, wait: map[int64]chan proto.Response{}, done: make(chan struct{}), cities: map[int64]City{}, ver: map[int]int64{}, seen: map[int64]March{}, empty: map[int]int64{}, places: map[int]int64{}}
	go c.read()
	return c, nil
}

func (c *Client) read() {
	defer close(c.done)
	for {
		t, b, err := c.ws.ReadMessage()
		if err != nil {
			c.mu.Lock()
			c.err = err
			c.mu.Unlock()
			return
		}
		c.In.Add(int64(len(b)))
		c.MsgIn.Add(1)
		raw, err := proto.Open(b, t == websocket.BinaryMessage, 8<<20)
		if err != nil {
			c.fault("cannot open a frame: %v", err)
			continue
		}
		var f frame
		if err := json.Unmarshal(raw, &f); err != nil {
			c.fault("not JSON: %v", err)
			continue
		}
		c.mu.Lock()
		if f.TS > 0 {
			c.last, c.at = f.TS, time.Now()
		}
		if f.T == "" {
			if f.ID == c.hello && f.OK { // a session that starts afresh counts from one again
				var x struct {
					Resumed bool `json:"resumed"`
				}
				var w Welcome
				json.Unmarshal(f.D, &w)
				c.land = w.Land
				c.open, c.phase, c.day = w.Season.Open, w.Season.Phase, w.Season.Day
				if json.Unmarshal(f.D, &x); !x.Resumed {
					c.seq, c.me, c.cities, c.ver, c.seen = 0, Me{}, map[int64]City{}, map[int]int64{}, map[int64]March{}
				}
			}
			ch := c.wait[f.ID]
			delete(c.wait, f.ID)
			c.mu.Unlock()
			if ch != nil {
				ch <- f.Response
			}
			continue
		}
		if f.S != c.seq+1 {
			c.mu.Unlock()
			c.fault("push %d after %d", f.S, c.seq)
			c.mu.Lock()
		}
		c.seq = f.S
		c.apply(f.T, f.D)
		c.mu.Unlock()
		if c.OnPush != nil {
			c.OnPush(f.T, f.D)
		}
	}
}

func (c *Client) fault(f string, a ...any) {
	c.mu.Lock()
	if len(c.bad) < 20 {
		c.bad = append(c.bad, fmt.Sprintf(f, a...))
	}
	c.mu.Unlock()
}

// Faults are promises of the protocol the server did not keep.
func (c *Client) Faults() []string {
	c.mu.Lock()
	defer c.mu.Unlock()
	return append([]string(nil), c.bad...)
}

func (c *Client) apply(kind string, d json.RawMessage) {
	switch kind {
	case "me":
		// a section replaces the old one whole: empty what is about to be filled
		var s map[string]json.RawMessage
		json.Unmarshal(d, &s)
		for k := range s {
			switch k {
			case "prod":
				c.me.Prod = nil
			case "levels":
				c.me.Levels = nil
			case "tech":
				c.me.Tech = nil
			case "marches":
				c.me.Marches = nil
			case "build":
				c.me.Build = nil
			case "train":
				c.me.Train = nil
			case "powers":
				c.me.Powers = nil
			case "champions":
				c.me.Champions = nil
			case "aspects":
				c.me.Aspects.Picks = nil
			case "rites":
				c.me.Rites.List, c.me.Rites.All = nil, false
			case "pass":
				c.me.Pass.Got = nil
			case "shop":
				c.me.Shop.Own, c.me.Shop.Wear = nil, nil
			case "rallies":
				c.me.Rallies = nil
			case "ally":
				c.me.Ally = nil
			case "study":
				c.me.Study = nil
			}
		}
		if err := json.Unmarshal(d, &c.me); err != nil {
			c.bad = append(c.bad, "me: "+err.Error())
		}
	case "season":
		var x struct {
			Open  uint32 `json:"open"`
			Phase string `json:"phase"`
			Day   int    `json:"day"`
		}
		json.Unmarshal(d, &x)
		c.open, c.phase, c.day = x.Open, x.Phase, x.Day
	case "new_season":
		var x struct {
			Land string `json:"land"`
		}
		json.Unmarshal(d, &x)
		c.land = x.Land
		c.cities, c.seen, c.empty, c.places = map[int64]City{}, map[int64]March{}, map[int]int64{}, map[int]int64{}
	case "place":
		var x struct {
			Site     int   `json:"site"`
			Alliance int64 `json:"alliance"`
		}
		json.Unmarshal(d, &x)
		c.places[x.Site] = x.Alliance
	case "map":
		var m struct {
			Chunks []struct {
				C      int        `json:"c"`
				V      int64      `json:"v"`
				Full   bool       `json:"full"`
				Cities []City     `json:"cities"`
				Gone   []int64    `json:"gone"`
				Sites  [][3]int64 `json:"sites"`
				Places []struct {
					I int   `json:"i"`
					A int64 `json:"a"`
				} `json:"places"`
			} `json:"chunks"`
			Marches []March `json:"marches"`
			Lost    []int64 `json:"lost"`
		}
		if err := json.Unmarshal(d, &m); err != nil {
			c.bad = append(c.bad, "map: "+err.Error())
			return
		}
		for _, k := range m.Chunks {
			if k.Full {
				for id, x := range c.cities {
					if x.Chunk == k.C {
						delete(c.cities, id)
					}
				}
			} else if c.ver[k.C] != k.V-1 {
				c.bad = append(c.bad, fmt.Sprintf("chunk %d: change %d on top of %d", k.C, k.V, c.ver[k.C]))
			}
			c.ver[k.C] = k.V
			for _, x := range k.Places {
				c.places[x.I] = x.A
			}
			for _, x := range k.Sites {
				if x[2] > 0 {
					c.empty[int(x[0])] = x[2]
				} else {
					delete(c.empty, int(x[0]))
				}
			}
			for _, id := range k.Gone {
				if c.cities[id].Chunk == k.C {
					delete(c.cities, id)
				}
			}
			for _, x := range k.Cities {
				x.Chunk = k.C
				c.cities[x.ID] = x
			}
		}
		for _, x := range m.Marches {
			c.seen[x.ID] = x
		}
		for _, id := range m.Lost {
			delete(c.seen, id)
		}
	}
}

// Call sends a command and waits for its answer. key may be "".
func (c *Client) Call(ctx context.Context, cmd, key string, d any) (Answer, error) {
	raw, err := json.Marshal(d)
	if err != nil {
		return Answer{}, err
	}
	ch := make(chan proto.Response, 1)
	c.mu.Lock()
	c.id++
	id := c.id
	c.wait[id] = ch
	if cmd == "hello" {
		c.hello = id
	}
	c.mu.Unlock()
	b, _ := json.Marshal(proto.Request{ID: id, T: cmd, K: key, D: raw})
	if err := c.Raw(b); err != nil {
		return Answer{}, err
	}
	got := func(r proto.Response) (Answer, error) {
		if !r.OK {
			if r.Err == nil {
				return Answer{}, errors.New("a refusal without a reason")
			}
			return Answer{TS: r.TS, Rev: r.Rev}, &Error{*r.Err}
		}
		return Answer{r.D, r.Rev, r.TS, r.Replay}, nil
	}
	select {
	case r := <-ch:
		return got(r)
	case <-c.done:
		select {
		case r := <-ch:
			return got(r)
		default:
		}
		return Answer{}, fmt.Errorf("connection lost: %w", c.Err())
	case <-ctx.Done():
		return Answer{}, ctx.Err()
	}
}

// Raw sends a text frame as it is.
func (c *Client) Raw(b []byte) error {
	c.wmu.Lock()
	defer c.wmu.Unlock()
	c.Out.Add(int64(len(b)))
	c.ws.SetWriteDeadline(time.Now().Add(10 * time.Second))
	return c.ws.WriteMessage(websocket.TextMessage, b)
}

// Hello signs in. in is {"register":true}, {"device":...}, {"token":...} or {"nakama":...}.
func (c *Client) Hello(ctx context.Context, in Obj) error {
	in["v"] = proto.Version
	a, err := c.Call(ctx, "hello", "", in)
	if err != nil {
		return err
	}
	return json.Unmarshal(a.D, &c.Welcome)
}

// Resume takes over an older connection's picture of the world and goes on where it stopped.
func (c *Client) Resume(ctx context.Context, old *Client) error {
	old.mu.Lock()
	in := Obj{"token": old.Welcome.Token, "resume": Obj{"session": old.Welcome.Session, "seq": old.seq}}
	c.mu.Lock()
	c.seq, c.me, c.cities, c.ver, c.seen = old.seq, old.me, old.cities, old.ver, old.seen
	c.mu.Unlock()
	old.mu.Unlock()
	return c.Hello(ctx, in)
}

// Key makes a fresh key for a command that spends.
func Key() string { return rand.Text() }

// Me returns the latest state of the player.
func (c *Client) Me() Me {
	c.mu.Lock()
	defer c.mu.Unlock()
	return c.me
}

// Cities returns the cities in the chunks subscribed to.
func (c *Client) Cities() []City {
	c.mu.Lock()
	defer c.mu.Unlock()
	out := make([]City, 0, len(c.cities))
	for _, x := range c.cities {
		out = append(out, x)
	}
	return out
}

// Holder is the alliance that was last seen to hold a place.
func (c *Client) Holder(site int) int64 {
	c.mu.Lock()
	defer c.mu.Unlock()
	return c.places[site]
}

// Places takes what overview says about them.
func (c *Client) Places(flat []int64) {
	c.mu.Lock()
	defer c.mu.Unlock()
	c.places = map[int]int64{}
	for i := 0; i+1 < len(flat); i += 2 {
		c.places[int(flat[i])] = flat[i+1]
	}
}

// LandHash names the land of the running season.
func (c *Client) LandHash() string {
	c.mu.Lock()
	defer c.mu.Unlock()
	return c.land
}

// Season is the day, the phase and which Passes and Gates can be taken.
func (c *Client) Season() (day int, phase string, open uint32) {
	c.mu.Lock()
	defer c.mu.Unlock()
	return c.day, c.phase, c.open
}

// Empty tells whether a site was last seen empty or cleared, and is not back yet.
func (c *Client) Empty(site int) bool {
	now := c.Now()
	c.mu.Lock()
	defer c.mu.Unlock()
	return c.empty[site] > now
}

// Marches returns foreign marches in sight.
func (c *Client) Marches() []March {
	c.mu.Lock()
	defer c.mu.Unlock()
	out := make([]March, 0, len(c.seen))
	for _, x := range c.seen {
		out = append(out, x)
	}
	return out
}

// Now is the world's time as far as this client knows.
func (c *Client) Now() int64 {
	c.mu.Lock()
	defer c.mu.Unlock()
	if c.at.IsZero() {
		return 0
	}
	return c.last + int64(time.Since(c.at).Seconds()*1000*max(1, c.Welcome.Speed))
}

// Err is why the connection ended.
func (c *Client) Err() error {
	c.mu.Lock()
	defer c.mu.Unlock()
	return c.err
}

// Done is closed when the connection has ended.
func (c *Client) Done() <-chan struct{} { return c.done }

// Close ends the connection properly, Cut as a lost network would.
func (c *Client) Close() {
	c.ws.WriteControl(websocket.CloseMessage, websocket.FormatCloseMessage(1000, ""), time.Now().Add(time.Second))
	c.ws.Close()
}
func (c *Client) Cut() { c.ws.NetConn().Close() }

// Land downloads the world's land.
func Land(ctx context.Context, wsURL string) (*worldmap.Map, error) {
	u := strings.Replace(strings.TrimSuffix(wsURL, "/v1/ws"), "ws", "http", 1) + "/v1/land"
	r, err := http.NewRequestWithContext(ctx, "GET", u, nil)
	if err != nil {
		return nil, err
	}
	res, err := http.DefaultClient.Do(r)
	if err != nil {
		return nil, err
	}
	defer res.Body.Close()
	b, err := io.ReadAll(io.LimitReader(res.Body, 4<<20))
	if err != nil || res.StatusCode != 200 {
		return nil, fmt.Errorf("land: %s %v", res.Status, err)
	}
	return worldmap.FromBundle(b)
}

// Around lists the chunks within `n` chunks of a tile, as a phone's screen would show them.
func Around(q, r, n int) []int {
	var out []int
	cx, cy := (q+256)>>5, (r+256)>>5
	for y := max(0, cy-n); y <= min(16, cy+n); y++ {
		for x := max(0, cx-n); x <= min(16, cx+n); x++ {
			out = append(out, y*17+x)
		}
	}
	return out
}
