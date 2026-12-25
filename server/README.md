# GODSEED world service

The online world: one Go process and one PostgreSQL database hold one season for about a thousand players. The server
decides everything; phones send wishes over a WebSocket and draw what they are told.

- `PROTOCOL.md`: everything a client needs.
- `DEPLOY.md`: how to run it, on what machine, with the measured load.

## Try it

```sh
# a PostgreSQL 14 or newer with an empty database
export GODSEED_DB='postgres://user:password@127.0.0.1:5432/godseed?sslmode=disable'
go run ./cmd/world -seed 7                       # players on :7400, operators on 127.0.0.1:7401
go run ./cmd/bots -n 50 -think 2s                # fifty simulated players
go run ./cmd/mapview -seed 7 -o map.png          # a picture of the land
curl -XPOST '127.0.0.1:7401/admin/speed?x=100'   # a world a hundred times as fast, for tests
```

Go 1.27, nothing else: all modules are in `vendor/`, the build needs no network.

## Where things are

| Folder | What |
|---|---|
| `rules/` | `rules.json` is written **by the game itself** (`tools/export_rules.gd`, run by `server/tools/export_rules.sh`): costs, times, limits, loot, battle numbers, and 60 battles fought by the game to compare with. `online.json` has the few rules that only exist online. |
| `worldmap/` | the hex world from a seed, and paths over it |
| `sim/` | the world: cities, marches, battles, alliances, chat. No sockets, no SQL. `Check()` proves the books. |
| `play/` | asks Google Play whether a purchase is real (service account from the environment); a shop in memory for tests |
| `store/` | journal and PostgreSQL |
| `gate/` | HTTP, WebSocket, signing in, sessions, limits |
| `auth/`, `names/`, `proto/`, `metrics/`, `ops/` | tokens; names and the word filter; the codec; counters; saving and the operators' port |
| `client/`, `bot/` | a client in Go, and players without sense |
| `e2e/` | tests over real sockets, with the real process, and with Godot |

**After changing a number in the game** run `server/tools/export_rules.sh` and commit `rules.json`. `TestRulesMatchGame` fails
until you do.

## How it works

- **One lock, real order.** Every command and every timer runs alone under the world's lock, takes microseconds, and first
  plays everything that was due before it. So two marches can never spend the same troops.
- **Time.** Cities are worked out when somebody looks (`settle`): the result does not depend on how often. Finished builds,
  arrivals and fields that grow back are in one timer queue, which is made anew from the stored state after a restart; what
  was missed is then played in order. World time never goes backwards, whatever the machine's clock does.
- **Saving.** Four times a second everything that changed is taken in one moment as one batch, written to the journal and
  synced. Every two seconds the batches go to PostgreSQL in one transaction. After a crash the database plus the journal give
  the last synced moment: whole batches or nothing, so a trade is never half there. New accounts, new cities and deletions
  wait for the disk before they are confirmed. When the journal cannot be written the world refuses every change.
- **Battle.** The game's own automatic formula (`Game._auto_defend`), for both sides. Added for online: the attacker's siege
  opens the walls as in the game's fought battles, and plunder is limited by what the victors can carry.
- **Paths.** A* with landmarks: 0.02 ms to a target within 40 tiles, 0.5 ms anywhere, the same way again from a cache.
- **Seeing.** Chunks of 32 x 32 tiles are encoded once a second for everybody who follows them; marches are sent once, as path,
  start and end, when they come into sight.

## Tests

```sh
export GODSEED_TEST_DB='postgres://postgres@127.0.0.1:5432/postgres?sslmode=disable'   # may create databases
export GODOT=/path/to/Godot_v4.3-stable_linux.x86_64
go vet ./... && go test ./...
go test -race -short ./...
go test ./sim -run xxx -fuzz FuzzCommand -fuzztime 1m       # also: names FuzzClean, auth FuzzSessionCheck, proto FuzzDecode
```

Without the two variables the tests that need PostgreSQL or Godot are skipped, and say so.

## Personal data (GDPR)

- **Stored:** a hash of the device secret or a Nakama user id, the name the player chose, the state of their city, battle
  reports, chat lines (the last 200 of a channel, at most 7 days), who they blocked, reports about players. Accounts that never
  found a city are deleted after three days. No e-mail, no phone
  data, no location.
- **Purchases:** product, day, list price, Google's order number, and whether somebody said to be under 18 (for the monthly cap). The purchase token
  itself is kept only until Google has been told of the delivery (a Season Pass's until its Age ends), afterwards a hash of it. When an account is
  deleted its purchases lose the account and the order number; hash, product and day stay, so that no token counts twice. Whether the seller must keep
  more for the tax office is a question for an accountant.
- **Addresses** are never written to a log or the database. They are kept in memory for rate limits and forgotten one hour after
  the last connection.
- **Export:** `GET /v1/account/export` gives everything as JSON.
- **Delete:** `account_delete` or `DELETE /v1/account` removes the account and all of the above at once and waits until that is on disk.
  Reports that others wrote about the player lose the name and the quoted text. Other players' battle reports only ever held
  the player's number, which then leads nowhere. The journal still holds older batches for a few minutes; **backups hold them until they
  are deleted**, so keep backups no longer than you state in the privacy policy (DEPLOY.md suggests 14 days).

This describes what the software does. The privacy policy itself needs somebody who knows the law.

## Not done yet

Missing: ruins and wandering events, a march's second champion, weekly events and missions,
the Market, alliance territory, tech, gifts, marks and pacts, private messages, translated chat, fights between marches or over
a field, all teleports but the newcomer's, push notifications, Play Integrity, a page for moderators
(there are commands on the operators' port).

## Decisions worth a second look

They are in `rules/online.json` or follow from the game's own numbers:

- **March speed** is a quarter of the prototype's (producer, 25 Dec 2026): 0.25 tiles a second. A neighbour is half a minute to some
  minutes away. Fields, sight and scouts keep their numbers: a trip to a field now takes about twice as long as before, scouts are 2.5
  times as fast as infantry, and a march is seen about a minute before it reaches a city without a Watchtower.
- **Home armies against marches.** A march holds 40 to 285 troops, a city any number. An attacker with a full march loses against any
  city that keeps an army at home. That protects small players; rallies (100 + 60 troops a Rally Hall level) are the answer to big ones.
- **The Hollow in Passes and shrines** are the game's garrisons times 10 (outer Pass), 20 (inner), 15 (shrine), 3 (Gate, Heart): the game's
  numbers are made for one player, here an alliance comes (`hollow_host`).
- **The Tide** (`tide_place_share`, `sack_shield_hours`): one swarm a day for every city without a shield, a third of the held places every eight hours.
  Swarms do not come to newcomers under their shield.
- **Champions in the automatic battle.** The game gives a champion at the head of an army a flat 15% whatever their level; here half of their own
  growth (level, stars, weapon, armour, Kinship) is added to that (`champion_growth` 0.5), or gear would be worth nothing.
- **Powers and Aspects** use the game's numbers, but the design's real durations and recharges (`power_duration_scale`, `power_recharge_scale` 1): the
  game's are a tenth and a fifth of them, made for its short battles. What happens over seconds of a battle (healing, enemies standing
  unaware) counts as its share of 40 seconds (`fight_secs`).
- **Behemoths** have four times the game's strength at the world's median god stage (`behemoth_host`) and pay each player once a day.
- **Late joiners** (from day 3 on) earn double Faith until their god is at the world's median stage, counted once a day.
- **A new Age** makes new land from the seed and the season's number, and gives every player who has an account a new city. Alliances stay
  together. Sigils and Relics do not carry over, as in the game. Everybody without Dominion gets 100 Ichor.
- **The shop** follows the game's own list (`store.gd`). Credited, written to disk, then told to Google, in this order; what is cut short is finished
  later. What the rules forbid (somebody under 18 above 50 euros a month, something owned already) is not delivered even when it was paid: Google then pays
  the money back after three days by itself. Whoever has not told their age counts as under 18. A refund takes back the Ichor, also from what comes in later, the
  looks, days of the Tithe and the Pact, and everything the Season Pass's bought side gave except speed-ups already used.
- **After a sack**: 8 hours of protection, ended by the player's own attack; the same attacker gets 100, 50, 25 % and then nothing from
  the same city within 24 hours (producer, 25 Dec 2026).
- **Newcomers' shields** of 72 hours are the design's; so are "no attack two or more stages down" and the free teleport.

## Libraries

| Module | For | Licence |
|---|---|---|
| github.com/gorilla/websocket 1.5.3 | WebSocket | BSD-2-Clause |
| github.com/lib/pq 1.12.3 | PostgreSQL driver | MIT |
| golang.org/x/text 0.45.0 (from the Go project's mirror github.com/golang/text) | Unicode normal forms for names | BSD-3-Clause |

The licence texts are in `vendor/`. The checksums in `go.sum` were taken from GitHub directly because Go's checksum server could not
be reached where this was built. To confirm them on another machine: delete `go.sum`, run `go mod tidy` and see that git shows no difference.
