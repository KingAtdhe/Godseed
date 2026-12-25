// Package sim is the world: every city, march, battle, alliance and message, held in memory and changed by one
// command or timer at a time under one lock. It knows nothing of sockets or SQL: commands come in through Exec, what
// players may see goes out through their Watcher, what must be kept goes to a Keeper in whole batches.
//
// Time in here is world time in milliseconds. It only moves forward, and no client can say what time it is.
package sim

import (
	"encoding/json"
	"fmt"

	"godseed/server/rules"
	"godseed/server/worldmap"
)

type (
	Stock = rules.Stock
	Units = rules.Units
	Hex   = worldmap.Hex
)

// Err is a refusal a client can act on. Code is part of the protocol, Msg is for people reading logs.
type Err struct {
	Code string `json:"code"`
	Msg  string `json:"msg,omitempty"`
}

func (e *Err) Error() string { return e.Code + ": " + e.Msg }

func no(code, format string, a ...any) error { return &Err{code, fmt.Sprintf(format, a...)} }

// Error codes. PROTOCOL.md explains each one.
const (
	EBad          = "bad_request"
	EUnknown      = "unknown_command"
	ENeedKey      = "need_key"
	EKeyReused    = "key_reused"
	ENoPlayer     = "no_player"
	EHavePlayer   = "have_player"
	ENotFound     = "not_found"
	EName         = "bad_name"
	ENameTaken    = "name_taken"
	EPoor         = "not_enough"
	ELocked       = "locked"
	EMax          = "max_level"
	EBusy         = "busy"
	EFull         = "full"
	ENoTroops     = "no_troops"
	ETooMany      = "too_many"
	ESlots        = "no_slot"
	ENoPath       = "no_path"
	EShield       = "shielded"
	EStageGap     = "stage_gap"
	EAlly         = "is_ally"
	ENotAlly      = "not_ally"
	ESelf         = "own_city"
	EEmpty        = "empty"
	EState        = "wrong_state"
	ESpot         = "bad_spot"
	ERank         = "no_right"
	EWait         = "wait"
	EMuted        = "muted"
	EBanned       = "banned"
	EWorldFull    = "world_full"
	EUnavailable  = "unavailable"
	ELate         = "too_late"
	EWeek         = "weekly_limit"
	EOwned        = "owned"
	ELimit        = "spend_limit"
	EPending      = "pending"
	ENotBought    = "not_bought"
	EOtherAccount = "other_account"
)

// Account is who signs in. A player has the same id.
type Account struct {
	ID      int64  `json:"id"`
	Key     string `json:"key"` // auth.Identity.Key(): a hash or a Nakama user id, never a secret
	Created int64  `json:"at"`  // unix seconds
	Bot     bool   `json:"bot,omitempty"`
	Banned  int64  `json:"ban,omitempty"`  // unix seconds until which it may not sign in
	Muted   int64  `json:"mute,omitempty"` // unix seconds until which it may not chat
}

// Job is something being built or researched.
type Job struct {
	ID    string  `json:"id"`
	To    int     `json:"to"`
	Start int64   `json:"s"`
	End   int64   `json:"e"`
	Total int64   `json:"t"`           // ms when it started, for the size of an ally's help
	Ask   bool    `json:"a,omitempty"` // help was asked for
	By    []int64 `json:"by,omitempty"`
}

// Batch is troops of one type waiting to be trained.
type Batch struct {
	T    int   `json:"t"` // troop index
	N    int64 `json:"n"`
	Unit int64 `json:"u"` // ms for one, before the training speed
}

// Prod is what waits in a production building: Amt at At, growing by Rate a ms up to Cap.
type Prod struct {
	Amt  float64 `json:"a"`
	At   int64   `json:"at"`
	Rate float64 `json:"r"`
	Cap  float64 `json:"c"`
}

func (p *Prod) now(t int64) float64 {
	return min(max(p.Cap, p.Amt), p.Amt+p.Rate*float64(max(0, t-p.At)))
}

// Player is a Keeper and the one city they have.
type Player struct {
	ID       int64             `json:"id"`
	Name     string            `json:"name"`
	Domain   string            `json:"dom"`
	Bot      bool              `json:"bot,omitempty"`
	Pos      Hex               `json:"pos"`
	Born     int64             `json:"born"`
	Seen     int64             `json:"seen"`
	At       int64             `json:"at"` // everything below is true as of this moment
	Stock    Stock             `json:"stock"`
	Debt     int64             `json:"debt"` // grain eaten but not yet taken, in grain * ms / hour
	Army     Units             `json:"army"`
	Hurt     Units             `json:"hurt"`
	B        map[string]int    `json:"b"`
	Prod     map[string]*Prod  `json:"prod"`
	Build    []*Job            `json:"build,omitempty"`
	Tech     map[string]int    `json:"tech,omitempty"`
	Study    *Job              `json:"study,omitempty"`
	Train    []*Batch          `json:"train,omitempty"`
	TrainAt  int64             `json:"tat,omitempty"` // when the next troop is ready
	HealAt   int64             `json:"hat,omitempty"`
	Starve   int64             `json:"starve,omitempty"` // since when there is no Grain (training and healing stand still)
	Faith    int64             `json:"faith"`            // everything ever earned: it sets the god's stage
	Wound    int64             `json:"wound,omitempty"`  // the god is Wounded until
	Shield   int64             `json:"shield,omitempty"` // newcomer shield until
	GodOut   int64             `json:"god,omitempty"`    // the march the god leads
	GodRest  int64             `json:"rest,omitempty"`   // the god rests until
	Ally     int64             `json:"ally,omitempty"`
	Block    []int64           `json:"block,omitempty"`
	TeleAt   int64             `json:"tele,omitempty"`
	Raids    []Raid            `json:"raids,omitempty"`  // cities plundered lately
	Sacked   bool              `json:"sacked,omitempty"` // the shield is the one after a sack, not the newcomer's
	Swarm    int64             `json:"swarm,omitempty"`  // when the Tide's next swarm is here
	Titles   []Title           `json:"titles,omitempty"`
	Pantheon []God             `json:"pantheon,omitempty"`
	Keeper   int64             `json:"keeper,omitempty"` // all Faith earned in all Ages
	Champs   map[string]*Champ `json:"champs,omitempty"`
	Lead     string            `json:"lead,omitempty"`    // the champion whose talents work for the city, and who defends it
	Aspects  map[int]int       `json:"aspects,omitempty"` // stage (1, 3, 4) -> 0 or 1
	Body     int               `json:"body,omitempty"`    // the pick of stage 2
	BodySet  bool              `json:"bodyset,omitempty"`
	Reborn   int               `json:"reborn,omitempty"`
	Ranks    map[string]int    `json:"ranks,omitempty"`
	Ready    map[string]int64  `json:"ready,omitempty"` // power -> when it can be cast again
	Effects  []Effect          `json:"effects,omitempty"`
	Last     *LastFight        `json:"last,omitempty"`
	Veil     int               `json:"veil,omitempty"` // marches that may still slip through Hollow-held Passes

	Rites     *Rites   `json:"rites,omitempty"`
	Pass      int      `json:"pass,omitempty"`    // points on the Season Pass
	PassGot   []string `json:"passgot,omitempty"` // steps taken: f3, p3
	PassFor   int      `json:"passfor,omitempty"` // the season the bought side is open for
	Own       []string `json:"own,omitempty"`     // looks: look:ember, banner:rose, trail:petals
	IchorWeek int      `json:"iweek,omitempty"`
	IchorMins int64    `json:"imins,omitempty"`
	Late      bool     `json:"late,omitempty"`  // joined when the season was on its way
	Beast     int      `json:"beast,omitempty"` // the last day with a Behemoth's prize

	Age     int      `json:"age,omitempty"`     // for the shop: 1 under 18, 2 adult
	Wear    []string `json:"wear,omitempty"`    // of Own
	Builder int64    `json:"builder,omitempty"` // the Starter Pact's second builder leaves
	Tithe   *Tithe   `json:"tithe,omitempty"`
	Owe     int64    `json:"owe,omitempty"` // Ichor that was paid back but is spent

	Rev int64 `json:"rev"` // rises with every change

	// The books: Stock = In - Out, always. Troops: Made = Army + Hurt + on marches + Dead.
	In      Stock `json:"in"`
	Out     Stock `json:"out"`
	Made    Units `json:"made"`
	Dead    Units `json:"dead"`
	LootIn  Stock `json:"li"` // plunder brought home
	LootOut Stock `json:"lo"` // plunder lost

	wake  int64 // when the timer queue looks at this city again
	shown int64 // power as the map last showed it
	idem  map[string]*Idem
	keys  []string // oldest first
	mails []*Mail
	guard map[int64]*March // marches of allies stationed here
}

// Idem is the answer already given to a command with a key.
type Idem struct {
	T  string          `json:"t"`
	At int64           `json:"at"` // unix seconds
	R  json.RawMessage `json:"r"`
}

// March kinds and phases.
const (
	Gather    = "gather"
	Hunt      = "hunt"
	Scout     = "scout"
	Attack    = "attack"
	Reinforce = "reinforce"
	Rally     = "rally" // several players' troops as one march; its owner called it
	Join      = "join"  // a march to somebody else's rally, and in it

	Outward = "out"
	Working = "work" // gathering
	Camped  = "camp" // stationed in an ally's city
	Homward = "back"
	Calling = "call" // a rally that gathers in its owner's city; End = when it leaves
	Waiting = "wait" // a Join that has reached that city
	Riding  = "ride" // a Join on its way as part of the rally
)

// March is an army on the map.
type March struct {
	ID     int64         `json:"id"`
	Owner  int64         `json:"o"`
	Kind   string        `json:"k"`
	Phase  string        `json:"ph"`
	Units  Units         `json:"u"`
	God    bool          `json:"g,omitempty"`
	Champ  string        `json:"ch,omitempty"` // the champion who leads
	Player int64         `json:"tp,omitempty"` // the city it goes to
	Site   int           `json:"ts,omitempty"` // or the site
	From   Hex           `json:"from"`
	To     Hex           `json:"to"`
	Path   []worldmap.Pt `json:"path"`
	Start  int64         `json:"s"`
	End    int64         `json:"e"`
	Pace   float64       `json:"pace"` // ms a unit of path cost
	Take   Stock         `json:"take"` // set aside in a field, not yet carried
	Loot   Stock         `json:"loot"` // carried: gathered or hunted
	Spoil  Stock         `json:"spoil"`
	Ver    uint32        `json:"v"`

	Rally int64 `json:"rl,omitempty"`  // of a Join: the rally it belongs to
	Foot  int32 `json:"ft,omitempty"`  // of a Riding one: cost of its way to the rally's city, the start of its Path
	Eta   int64 `json:"eta,omitempty"` // of a Calling one: when it will be there, more or less

	crew map[int64]*March // of a Rally: the marches in it
}

// Raid is one time somebody plundered a city.
type Raid struct {
	City int64 `json:"c"`
	At   int64 `json:"at"`
}

// Mail is a report in a player's mailbox. It names others by id only.
type Mail struct {
	ID    int64           `json:"id"`
	Owner int64           `json:"o"`
	At    int64           `json:"at"` // unix seconds
	Kind  string          `json:"k"`
	Who   []int64         `json:"w,omitempty"`
	Data  json.RawMessage `json:"d"`
	Read  bool            `json:"r,omitempty"`
}

// SiteState is a field or lair that is not as the season began. Back 0 = it stands (with Left in the field).
type SiteState struct {
	Left  int64 `json:"l"`
	Back  int64 `json:"b"`
	Ally  int64 `json:"a,omitempty"` // of a place: who holds it, and since when
	Since int64 `json:"s,omitempty"`
}

// Member of an alliance. Rank 1 (Initiate) to 5 (High Keeper).
type Member struct {
	Rank  int   `json:"r"`
	At    int64 `json:"at"` // unix seconds
	World int64 `json:"w"`  // the same in world time
}

type Alliance struct {
	ID       int64             `json:"id"`
	Name     string            `json:"name"`
	Tag      string            `json:"tag"`
	Text     string            `json:"text"`
	Open     bool              `json:"open"`
	Created  int64             `json:"at"`
	Members  map[int64]*Member `json:"m"`
	Asks     map[int64]int64   `json:"asks,omitempty"` // who wants to join, since when
	Dominion int64             `json:"dom,omitempty"`  // points x ms
}

// ChatMsg is one line of a channel: "world" or "ally:<id>".
type ChatMsg struct {
	ID   int64  `json:"i"`
	Chan string `json:"c"`
	From int64  `json:"f"`
	At   int64  `json:"at"` // unix seconds
	Text string `json:"t"`
}

// Report is a complaint about a player or a message, for a person to read.
type Report struct {
	ID    int64  `json:"id"`
	By    int64  `json:"by"`
	About int64  `json:"about"`
	Text  string `json:"text"`
	Why   string `json:"why"`
	At    int64  `json:"at"`
}

// meta is the world's own row.
type meta struct {
	Seed    uint64  `json:"seed"`
	Hash    string  `json:"hash"`
	Now     int64   `json:"now"`  // world time when last saved
	Real    int64   `json:"real"` // unix ms at that moment
	Speed   float64 `json:"speed"`
	Season  int     `json:"season"`
	Begin   int64   `json:"begin"` // world time the season began
	NextID  int64   `json:"next"`
	Scored  int64   `json:"scored,omitempty"`  // Dominion is counted up to here
	Crowned int     `json:"crowned,omitempty"` // the last season that was decided
	Land    uint64  `json:"land,omitempty"`    // seed of this season's land
	Median  int     `json:"median,omitempty"`  // the world's median god stage
	Void    Stock   `json:"void"`              // plunder whose other side left with a deleted account
}
