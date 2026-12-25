// Package rules holds the numbers of the game. rules.json is written by the game itself (tools/export_rules.gd) and
// online.json has the few rules that only exist with other players. Nothing in the server invents a cost or a time.
package rules

import (
	_ "embed"
	"encoding/json"
	"fmt"
	"strings"
)

//go:embed rules.json
var rawRules []byte

//go:embed online.json
var rawOnline []byte

// Raw returns the exported file as it is (served to clients that want to compare it with their own).
func Raw() []byte { return rawRules }

// Res is a kind of goods. The first five are the game's resources, then what the Hollow drop, Ichor, and speed-ups.
type Res int

const (
	Grain Res = iota
	Timber
	Stone
	Ore
	Faith
	Sigils
	Relics
	Ichor
	Speed5 // speed-ups: 5 minutes, 1 hour, 8 hours
	Speed60
	Speed480
	NRes
)

var ResName = [NRes]string{"grain", "timber", "stone", "ore", "faith", "sigils", "relics", "ichor", "m5", "h1", "h8"}

// ResByName finds a kind of goods; ok is false for an unknown name.
func ResByName(s string) (Res, bool) {
	for i, n := range ResName {
		if n == s {
			return Res(i), true
		}
	}
	return 0, false
}

// Stock is an amount of each kind of goods. In JSON it is an object without the zeros.
type Stock [NRes]int64

func (s Stock) MarshalJSON() ([]byte, error) {
	var b strings.Builder
	b.WriteByte('{')
	for i, v := range s {
		if v != 0 {
			if b.Len() > 1 {
				b.WriteByte(',')
			}
			fmt.Fprintf(&b, `"%s":%d`, ResName[i], v)
		}
	}
	b.WriteByte('}')
	return []byte(b.String()), nil
}

func (s *Stock) UnmarshalJSON(b []byte) error {
	var m map[string]int64
	if err := json.Unmarshal(b, &m); err != nil {
		return err
	}
	*s = Stock{}
	for k, v := range m {
		r, ok := ResByName(k)
		if !ok {
			return fmt.Errorf("unknown resource %q", k)
		}
		s[r] = v
	}
	return nil
}

// Covers tells whether s has at least c of everything.
func (s *Stock) Covers(c *Stock) bool {
	for i := range s {
		if s[i] < c[i] {
			return false
		}
	}
	return true
}

func (s *Stock) Add(c *Stock) {
	for i := range s {
		s[i] += c[i]
	}
}

func (s *Stock) Sub(c *Stock) {
	for i := range s {
		s[i] -= c[i]
	}
}

func (s Stock) Times(n int64) Stock {
	for i := range s {
		s[i] *= n
	}
	return s
}

func (s *Stock) Sum() (n int64) {
	for _, v := range s {
		n += v
	}
	return
}

// MaxTroops is the room for troop types; the index of a type is its place in the game's TROOP_ORDER.
const MaxTroops = 32

// Units is a number of each troop type. In JSON it is an object by type name without the zeros.
type Units [MaxTroops]int64

func (u Units) MarshalJSON() ([]byte, error) {
	var b strings.Builder
	b.WriteByte('{')
	for i, v := range u {
		if v != 0 {
			if b.Len() > 1 {
				b.WriteByte(',')
			}
			fmt.Fprintf(&b, `"%s":%d`, R.Order[i], v)
		}
	}
	b.WriteByte('}')
	return []byte(b.String()), nil
}

func (u *Units) UnmarshalJSON(b []byte) error {
	var m map[string]int64
	if err := json.Unmarshal(b, &m); err != nil {
		return err
	}
	*u = Units{}
	for k, v := range m {
		i, ok := R.TroopIndex[k]
		if !ok {
			return fmt.Errorf("unknown troop %q", k)
		}
		u[i] = v
	}
	return nil
}

func (u *Units) Total() (n int64) {
	for _, v := range u {
		n += v
	}
	return
}

func (u *Units) Add(o *Units) {
	for i := range u {
		u[i] += o[i]
	}
}

func (u *Units) Sub(o *Units) {
	for i := range u {
		u[i] -= o[i]
	}
}

func (u *Units) Covers(o *Units) bool {
	for i := range u {
		if u[i] < o[i] {
			return false
		}
	}
	return true
}

// Troop is one troop type.
type Troop struct {
	ID      string  `json:"-"`
	Name    string  `json:"name"`
	Cls     string  `json:"cls"`
	Tier    int     `json:"tier"`
	Cost    Stock   `json:"cost"`
	Time    float64 `json:"time"`
	Carry   int64   `json:"carry"`
	Upkeep  int64   `json:"upkeep"`
	Weight  float64 `json:"weight"`
	Speed   float64 `json:"speed"`
	Def     float64 `json:"def"`
	Elite   string  `json:"elite"`
	Special bool    `json:"special"`
}

// Building is one building with its tables by level (index = level).
type Building struct {
	Name   string `json:"name"`
	Group  string `json:"group"`
	Stage  int    `json:"stage"`
	Domain string `json:"domain"`
	Cls    string `json:"cls"`
	Out    string `json:"out"`
	Levels struct {
		Cost  []Stock   `json:"cost"`
		Time  []float64 `json:"time"`
		Rate  []float64 `json:"rate"`
		Store []float64 `json:"store"`
	} `json:"levels"`
	OutRes Res   `json:"-"`
	Worth  []int `json:"-"` // power of a level, from everything paid for it
}

// Research is one research of the Academy with its tables by level.
type Research struct {
	Name   string    `json:"name"`
	Tree   string    `json:"tree"`
	Domain string    `json:"domain"`
	Per    float64   `json:"per"`
	Cost   []Stock   `json:"cost"`
	Time   []float64 `json:"time"`
	Worth  []int     `json:"-"`
}

type Lair struct {
	Garrison map[string]int64 `json:"garrison"`
	Loot     Stock            `json:"loot"`
	Strength float64          `json:"strength"`
}

type Phase struct {
	ID   string `json:"id"`
	From int    `json:"from"`
	To   int    `json:"to"`
}

type Age struct {
	Name     string  `json:"name"`
	Gather   float64 `json:"gather"`
	Faith    float64 `json:"faith"`
	Defence  float64 `json:"defence"`
	Respawn  float64 `json:"respawn"`
	Recharge float64 `json:"recharge"`
}

// Champ is a champion a player has, as the game's own Champions.new_entry.
type Champ struct {
	Lv      int            `json:"lv"`
	XP      int            `json:"xp"`
	Stars   int            `json:"stars"`
	Gear    map[string]int `json:"gear"`
	Talents map[string]int `json:"talents"`
}

// Place is something an alliance can hold.
type Place struct {
	Level     int              `json:"level"`
	Garrison  map[string]int64 `json:"garrison"`
	Strength  float64          `json:"strength"`
	Walls     float64          `json:"walls"`
	Loot      Stock            `json:"loot"`
	FaithHour int64            `json:"faith_hour"`
}

type Champion struct {
	Name   string `json:"name"`
	Domain string `json:"domain"`
	Rarity string `json:"rarity"`
}

type Talent struct {
	Path string  `json:"path"`
	Key  string  `json:"key"`
	Per  float64 `json:"per"`
}

type Aspect struct {
	ID  string    `json:"id"`
	Amt []float64 `json:"amt"`
}

type Power struct {
	Domain string    `json:"domain"`
	Stage  int       `json:"stage"`
	Hours  float64   `json:"hours"`
	Mins   float64   `json:"mins"`
	Target string    `json:"target"`
	Area   float64   `json:"area"`
	Amt    []float64 `json:"amt"`
}

type Rite struct {
	Event string  `json:"event"`
	Goal  float64 `json:"goal"`
	Grow  float64 `json:"grow"`
	Stage int     `json:"stage"`
	Needs string  `json:"needs"`
}

// Gift is a step of the Season Pass: goods, something to own, a title.
type Gift struct {
	Goods Stock
	Own   string
	Title string
}

func (g *Gift) UnmarshalJSON(b []byte) error {
	var m map[string]any
	if err := json.Unmarshal(b, &m); err != nil {
		return err
	}
	for k, v := range m {
		switch k {
		case "own":
			g.Own, _ = v.(string)
		case "title":
			g.Title, _ = v.(string)
		default:
			r, ok := ResByName(k)
			n, num := v.(float64)
			if !ok || !num {
				return fmt.Errorf("a gift of %q", k)
			}
			g.Goods[r] = int64(n)
		}
	}
	return nil
}

type Product struct {
	EUR   float64 `json:"eur"`
	Ichor int64   `json:"ichor"`
	Keep  bool    `json:"keep"`
	Look  string  `json:"look"`
}

// Golden is a defence the game fought by itself; the server's battle must give the same result.
type Golden struct {
	Home         Units          `json:"home"`
	Foes         Units          `json:"foes"`
	Levels       map[string]int `json:"levels"`
	GodHome      bool           `json:"god_home"`
	Research     map[string]int `json:"research"`
	ChampionHome bool           `json:"champion_home"`
	Champion     *Champ         `json:"champion"`
	Aspects      map[int]int    `json:"aspects"`
	Resources    Stock          `json:"resources"`
	Faith        int64          `json:"faith"`
	Ours         float64        `json:"ours"`
	Theirs       float64        `json:"theirs"`
	Won          bool           `json:"won"`
	Lost         Units          `json:"lost"`
	Wounded      Units          `json:"wounded"`
	Plunder      Stock          `json:"plunder"`
	FaithLost    int64          `json:"faith_lost"`
}

// Rules is rules.json.
type Rules struct {
	Order          []string             `json:"troop_order"`
	Troops         map[string]*Troop    `json:"troops"`
	Buildings      map[string]*Building `json:"buildings"`
	ClassBuilding  map[string]string    `json:"class_building"`
	StartBuildings map[string]int       `json:"start_buildings"`
	MaxLevel       int                  `json:"max_level"`
	ResearchOrder  []string             `json:"research_order"`
	Research       map[string]*Research `json:"research"`
	Domains        []string             `json:"domains"`
	Stages         []string             `json:"stages"`
	StageFaith     []int64              `json:"stage_faith"`
	Start          struct {
		Resources Stock `json:"resources"`
		Army      Units `json:"army"`
	} `json:"start"`
	City struct {
		MarchSlots  []int        `json:"march_slots"`
		MarchCap    []int64      `json:"march_cap"`
		Hospital    []int64      `json:"hospital"`
		WallGuard   []float64    `json:"wall_guard"`
		Protected   []int64      `json:"protected"`
		Warning     []float64    `json:"warning"`
		TrainSpeed  []float64    `json:"train_speed"`
		HealSpeed   []float64    `json:"heal_speed"`
		HealTime    float64      `json:"heal_time"`
		HealCost    float64      `json:"heal_cost"`
		GroveHeal   float64      `json:"grove_heal_speed"`
		ForgeBreach float64      `json:"greatforge_breach"`
		HarborMarch float64      `json:"harbor_march"`
		NoviceSecs  float64      `json:"novice_secs"`
		NoviceBuild int          `json:"novice_builders"`
		SecondDays  int          `json:"second_builder_days"`
		TimerCaps   [][2]float64 `json:"timer_caps"`
	} `json:"city"`
	Hollow map[string]struct {
		Weight float64 `json:"weight"`
		Boss   bool    `json:"boss"`
	} `json:"hollow"`
	Lairs  []Lair `json:"lairs"`
	Season struct {
		Length    int            `json:"length"`
		OuterPass int            `json:"outer_pass_day"`
		InnerDay  int            `json:"inner_day"`
		Ages      map[string]Age `json:"ages"`
		AgeOrder  []string       `json:"age_order"`
		Phases    []Phase        `json:"phases"`
		TideUp    int            `json:"tide_level_up"`
		TideBack  float64        `json:"tide_respawn"`
		TideEvery float64        `json:"tide_raid_every"`
		HordeLv   int            `json:"horde_level"`
		Horde     [2]float64     `json:"horde_share"`
		HordePay  []Stock        `json:"horde_reward"`
		Rewards   []struct {
			Ichor int64  `json:"ichor"`
			Title string `json:"title"`
		} `json:"rewards"`
	} `json:"season"`
	Places    map[string]*Place `json:"places"`
	Champions struct {
		Order      []string             `json:"order"`
		List       map[string]*Champion `json:"list"`
		First      map[string]string    `json:"first"`
		MaxLevel   int                  `json:"max_level"`
		MaxStars   int                  `json:"max_stars"`
		Recruit    map[string]int64     `json:"recruit"`
		StarCost   []int64              `json:"star_cost"`
		XPNeed     []int                `json:"xp_need"`
		XPWon      int                  `json:"xp_won"`
		XPLost     int                  `json:"xp_lost"`
		GearCost   []Stock              `json:"gear_cost"`
		Forge      []int                `json:"forge_needed"`
		Slots      []string             `json:"slots"`
		Talents    map[string]*Talent   `json:"talents"`
		TalentFrom int                  `json:"talent_from"`
		TalentMax  int                  `json:"talent_max"`
		Passives   map[int]struct {
			Attack  float64 `json:"attack"`
			Defence float64 `json:"defence"`
		} `json:"passives"`
		Kinship     float64 `json:"kinship"`
		SetPower    float64 `json:"set_power"`
		CharmAttack float64 `json:"charm_attack"`
		LevelPower  float64 `json:"level_power"`
		StarPower   float64 `json:"star_power"`
		ArmorPower  float64 `json:"armor_power"`
		WeaponPower float64 `json:"weapon_power"`
		ResetIchor  int64   `json:"reset_ichor"`
	} `json:"champions"`
	Gods struct {
		Aspects        map[string]map[int][]Aspect `json:"aspects"`
		Powers         map[string]*Power           `json:"powers"`
		Order          map[string][]string         `json:"power_order"`
		Bodies         map[string][]string         `json:"bodies"`
		GraveMins      float64                     `json:"grave_mins"`
		WorldsmithMins float64                     `json:"worldsmith_mins"`
		RankCost       []int64                     `json:"rank_cost"`
		Rebirths       int                         `json:"rebirths"`
	} `json:"gods"`
	Rites struct {
		Pool   map[string]*Rite `json:"pool"`
		Order  []string         `json:"order"`
		PerDay int              `json:"per_day"`
		Reward [][]Stock        `json:"reward"`
		Bonus  [][]Stock        `json:"bonus"`
	} `json:"rites"`
	Behemoth struct {
		Level   int      `json:"level"`
		Names   []string `json:"names"`
		Weekend float64  `json:"weekend"`
		ByStage []struct {
			Host     map[string]int64 `json:"host"`
			Strength float64          `json:"strength"`
			Loot     Stock            `json:"loot"`
		} `json:"by_stage"`
	} `json:"behemoth"`
	Shop struct {
		Products  map[string]*Product `json:"products"`
		Looks     map[string]int64    `json:"ichor_looks"`
		TeenCap   float64             `json:"teen_cap"`
		TitheDays int                 `json:"tithe_days"`
		Tithe     int64               `json:"tithe_ichor"`
		PactDays  int                 `json:"pact_builder_days"`
		Speedups  map[string]float64  `json:"speedups"`
		WeekMins  int64               `json:"ichor_week_mins"`
		Pass      struct {
			Steps []struct {
				Free Gift `json:"free"`
				Paid Gift `json:"paid"`
			} `json:"steps"`
			Step  int `json:"step"`
			Rite  int `json:"rite"`
			Rites int `json:"rites"`
		} `json:"pass"`
	} `json:"shop"`
	Battle struct {
		GodWorth      []float64 `json:"god_worth"`
		ChampionWorth float64   `json:"champion_worth"`
		LevelWorth    []float64 `json:"level_worth"`
		WinShare      float64   `json:"win_share"`
		LoseShare     float64   `json:"lose_share"`
		MaxShare      float64   `json:"max_share"`
		FieldWounded  float64   `json:"field_wounded"`
		Plunder       float64   `json:"plunder"`
		FaithLost     float64   `json:"faith_lost"`
	} `json:"battle"`
	World struct {
		MarchSpeed  float64          `json:"march_speed"`
		Tile        float64          `json:"tile"`
		ScoutSpeed  float64          `json:"scout_speed"`
		ScoutTower  float64          `json:"scout_tower"`
		NodeRespawn float64          `json:"node_respawn"`
		LairRespawn float64          `json:"lair_respawn"`
		NodeLevels  map[string][]int `json:"node_levels"`
		LairLevels  map[string][]int `json:"lair_levels"`
		NodeSize    []int64          `json:"node_size"`
		GatherBase  float64          `json:"gather_base_secs"`
		GatherRate  float64          `json:"gather_per_sec"`
		Sectors     []string         `json:"sectors"`
		ScoutCost   Stock            `json:"scout_cost"`
		HeroRest    float64          `json:"hero_recovery"`
		WoundSecs   float64          `json:"wound_secs"`
		ShieldSecs  float64          `json:"shield_secs"`
		DayLength   float64          `json:"day_length"`
		MailKeep    int              `json:"mail_keep"`
	} `json:"world"`
	Golden []Golden `json:"golden"`

	TroopIndex map[string]int `json:"-"`
	T          []*Troop       `json:"-"` // by index
}

// Online is online.json.
type Online struct {
	MarchSpeed    float64            `json:"march_tiles_per_sec"`
	SackShield    float64            `json:"sack_shield_hours"`
	PlunderAgain  []float64          `json:"plunder_again"`
	PlunderHours  int                `json:"plunder_again_hours"`
	RallyMins     []int              `json:"rally_minutes"`
	RallyBase     int64              `json:"rally_base"`
	RallyLevel    int64              `json:"rally_per_level"`
	RallyLair     int                `json:"rally_lair_level"`
	HollowHost    map[string]float64 `json:"hollow_host"`
	GarrisonMax   map[string]int64   `json:"garrison_max"`
	HeartGates    int                `json:"heart_needs_gates"`
	Dominion      map[string]int64   `json:"dominion_per_minute"`
	TideShare     float64            `json:"tide_place_share"`
	RestIchor     int64              `json:"season_rest_ichor"`
	FightSecs     float64            `json:"fight_secs"`
	ChampGrowth   float64            `json:"champion_growth"`
	PowerDuration float64            `json:"power_duration_scale"`
	PowerRecharge float64            `json:"power_recharge_scale"`
	BehemothHost  float64            `json:"behemoth_host"`
	BehemothMax   int                `json:"behemoth_prizes_max"`
	LateDay       int                `json:"late_join_day"`
	LateFaith     float64            `json:"late_join_faith"`
	ForestSpeed   float64            `json:"forest_speed"`
	MinCityDist   int                `json:"min_city_distance"`
	SiteCityDist  int                `json:"site_city_distance"`
	CitySight     int                `json:"city_sight"`
	CitySightLv   int                `json:"city_sight_per_tower"`
	MarchSight    int                `json:"march_sight"`
	ScoutSight    int                `json:"scout_sight"`
	PlaceSight    int                `json:"place_sight"`
	StageGap      int                `json:"stage_gap"`
	EmbassyBase   int64              `json:"embassy_base"`
	EmbassyLv     int64              `json:"embassy_per_level"`
	TeleportDays  int                `json:"teleport_days"`
	TeleportWait  float64            `json:"teleport_wait_secs"`
	ScoutBlur     float64            `json:"scout_blur"`
	PowerTroop    float64            `json:"power_troop"`
	PowerCost     float64            `json:"power_cost"`
	AllianceCost  Stock              `json:"alliance_cost"`
	AllianceMax   int                `json:"alliance_max"`
	AllianceRanks []string           `json:"alliance_ranks"`
	HelpShare     float64            `json:"help_share"`
	HelpMin       float64            `json:"help_min_secs"`
	HelpMax       int                `json:"help_max"`
	TrainBatch    int64              `json:"train_batch_max"`
	TrainQueue    int                `json:"train_queue_max"`
	ChatText      int                `json:"chat_text_max"`
	ChatKeep      int                `json:"chat_keep"`
	ChatDays      int                `json:"chat_keep_days"`
	IdemHours     int                `json:"idem_keep_hours"`
	Map           struct {
		Radius    int            `json:"radius"`
		Wall1     int            `json:"wall1"`
		Wall2     int            `json:"wall2"`
		Wall3     int            `json:"wall3"`
		Nodes     map[string]int `json:"nodes"`
		Lairs     map[string]int `json:"lairs"`
		Shrines   int            `json:"shrines_per_sector"`
		Behemoths map[string]int `json:"behemoths_per_sector"`
	} `json:"map"`
}

// R and O are the loaded rules. They never change while the server runs.
var (
	R = new(Rules)
	O = new(Online)
)

func init() {
	// the troop names must be known before anything that holds Units is read
	var names struct {
		Order []string `json:"troop_order"`
	}
	must(json.Unmarshal(rawRules, &names))
	if len(names.Order) > MaxTroops {
		panic("rules: more troop types than MaxTroops")
	}
	R.Order = names.Order
	R.TroopIndex = map[string]int{}
	for i, t := range names.Order {
		R.TroopIndex[t] = i
	}
	must(json.Unmarshal(rawRules, R))
	must(json.Unmarshal(rawOnline, O))
	for i, t := range R.Order {
		R.Troops[t].ID = t
		R.T = append(R.T, R.Troops[t])
		_ = i
	}
	for _, b := range R.Buildings {
		if b.Out != "" {
			b.OutRes, _ = ResByName(b.Out)
		}
		b.Worth = worth(b.Levels.Cost)
	}
	for _, r := range R.Research {
		r.Worth = worth(r.Cost)
	}
	for k, a := range R.Season.Ages {
		for _, f := range []*float64{&a.Gather, &a.Faith, &a.Defence, &a.Respawn, &a.Recharge} {
			if *f == 0 {
				*f = 1
			}
		}
		R.Season.Ages[k] = a
	}
}

func worth(cost []Stock) []int {
	out := make([]int, len(cost))
	sum := 0.0
	for l := 1; l < len(cost); l++ {
		sum += float64(cost[l].Sum()) * O.PowerCost
		out[l] = int(sum)
	}
	return out
}

func must(err error) {
	if err != nil {
		panic("rules: " + err.Error())
	}
}

// PhaseOf is the season's phase on a day.
func (r *Rules) PhaseOf(day int) string {
	for _, p := range r.Season.Phases {
		if day >= p.From && day <= p.To {
			return p.ID
		}
	}
	return r.Season.Phases[len(r.Season.Phases)-1].ID
}
