# GODSEED world protocol, version 1

This file is all a client engineer needs. Everything in it is checked by the tests in `server/e2e`, and
`server/client/client.go` is a small working client to compare with. `TestProtocolDocument` fails when a command or an
error code is missing here.

## 1. The rules of the house

- **The server decides.** The phone sends wishes and draws what it is told. It never works out a result that matters.
- **World time** is in milliseconds since 1970 and called `ts`, `start`, `end`, `at` ... in here unless a field says "unix
  seconds". In a test world it can run faster than real time (`speed`). Never use the phone's clock: keep
  `offset = ts - Time.get_ticks_msec() * speed` from the newest message and work out "now" from it.
- **Numbers.** Godot's JSON parser returns every number as a float. All numbers here stay below 2^53, so
  `int(x)` is exact.
- **Names of things** (buildings, troops, research, resources, domains) are the ids of the game's own tables.
- Unknown fields and unknown push types must be ignored: later servers add some.

## 2. Connecting

| What | Where |
|---|---|
| Socket | `ws://host:7400/v1/ws` (`wss://` in production), subprotocol `godseed.v1` |
| Land | `GET /v1/land` |
| Rules | `GET /v1/rules` (the server's `rules.json`, to compare with the game's own tables) |
| State of the server | `GET /v1/info` |
| My data, delete me | `GET /v1/account/export`, `DELETE /v1/account`, header `Authorization: Bearer <token>` |

**Frames.** The client sends text frames with JSON, at most 16,384 bytes. The server sends either a text frame with JSON
or a **binary frame: the same JSON, compressed with gzip**. It does so from 700 bytes on, when that is smaller.
WebSocket's own compression is off (Godot does not speak it).

```gdscript
var ws := WebSocketPeer.new()
ws.inbound_buffer_size = 1 << 20        # the default of 64 KB is too small for the first map of a full region
ws.max_queued_packets = 4096
ws.supported_protocols = ["godseed.v1"]
ws.connect_to_url(url)
# every frame: ws.poll(), then while ws.get_available_packet_count() > 0:
var b := ws.get_packet()
if not ws.was_string_packet():
	b = b.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
var msg: Dictionary = JSON.parse_string(b.get_string_from_utf8())
```

The server pings every 25 s and Godot answers by itself. A connection that is silent for 70 s is closed, so `poll()` must
keep running.

**Three kinds of message**

```
request   {"id": 7, "t": "build", "k": "8Hs0...", "d": {"id": "farm"}}
answer    {"id": 7, "ok": true, "ts": 1798216688044, "rev": 12, "d": {"end": 1798216703445}}
          {"id": 7, "ok": false, "ts": ..., "rev": 11, "err": {"code": "not_enough", "msg": "..."}}
push      {"t": "me", "s": 41, "ts": ..., "d": {...}}
```

- `id`: any number the client counts up. Answers can be told from pushes by having no `t`.
- `rev`: version of the player after the command; it only rises.
- `s`: number of the push in this session, without gaps. Remember the last one for resume.
- `err.code` is for the program (section 9), `err.msg` is English and for logs only. Show your own text.
- The `me` push with the effect of a command arrives **before** its answer.

**Keys.** A command marked *key* spends something and needs `k`: 8 to 64 characters of `A-Z a-z 0-9 - _`, new for every
wish of the player. When no answer came (timeout, lost connection), send the same command **with the same key** again: if
it was already done you get the first answer again with `"replay": true`, and nothing is spent twice. A refused command does
not use up its key. The server remembers the last 256 keys of a player for 24 hours. Every other command may have a key too.

## 3. Signing in: `hello`

The first message, within 10 seconds. Exactly one of the four credentials:

| Field | Meaning |
|---|---|
| `v` | 1 |
| `register: true` | a new account. The answer has `device`, a secret of 43 characters. **Store it: it is the account.** Only its hash is on the server, so it cannot be shown again. |
| `device: "..."` | sign in with that secret |
| `token: "..."` | sign in with a session token (valid for 1 hour) |
| `nakama: "..."` | sign in with a Nakama session token; the account is made the first time |
| `resume` | optional: `{"session": id, "seq": last push number}`, see section 8 |
| `bot: true` | with `register`: a simulated player. Phones never send it. |

```json
{"account": 1001, "player": false, "token": "eyJ...", "expires": 1798220287, "session": "37OV...", "resumed": false,
 "device": "krf5...", "world": 1798216687841, "real": 1798216687841, "speed": 1, "land": "1ecf84be3940ef2f",
 "season": {"season": 1, "day": 1, "phase": "awakening", "age": "plenty", "begin": 1798216687735, "next": 1798303087735, "open": 0}}
```

`expires` is unix seconds; ask for a new token with `token` before that. `player: false` means there is no city yet: ask
for name and domain and send `join`. Then the whole `me` state is pushed by itself.

`season.open` is a bit set of the Passes and Gates whose day has come, so that alliances can take them: bit 0-5 = sites 1-6
(outer Passes, day 5), 6-11 = sites 7-12 (inner Passes, day 15), 12-17 = sites 13-18 (Gates, Ascension). Which of them *you* may march
through is `me.way`.

One account plays on one phone: a second sign-in closes the first connection with code 4002.

## 4. The land

The land never changes during a season; every season has new land (push `new_season`). `hello` gives its hash; when the phone has no file of that name yet, get
`/v1/land` (about 38 KB) and keep it. The body is a **gzip file** (sent as plain bytes, do not let the HTTP client unpack
it: `HTTPRequest.accept_gzip` may stay on, there is no `Content-Encoding`). Unpacked: one line of JSON, a newline (byte
10), then the tiles.

```json
{"v": 1, "seed": "7", "radius": 256, "w": 514, "hash": "1ecf84be3940ef2f",
 "kinds": ["node","lair","shrine","pass1","pass2","gate","heart","behemoth"], "sectors": ["grass","marsh","snow","steppe","forest","grass"],
 "res": ["grain","timber","stone","ore","faith","sigils","relics","ichor"], "sites": [[6,18,0,0,0], [3,6,0,...], ...]}
```

**Hexes** have axial coordinates `(q, r)`, the Heart is `(0, 0)`, the world is all tiles with
`max(|q|, |r|, |q + r|) <= 256`. That maximum of the differences is also the distance between two tiles. On the ground, with
one unit = one tile (6 m in the game's scale): `x = q + r / 2`, `z = r * 0.8660254`, +z is south as on the island.

**Tiles:** `tiles[(r + 256) * w + q + 257]`. Low 4 bits: 0 outside, 1 open ground, 2 forest (20% slower), 3 mountain
(blocked), 4 river (blocked), 5 bridge, 6 ford, 7 gap of a Pass, 8 gap of a Gate. High 4 bits: the sector 0-5, an index into
`sectors`.

**Sites:** `[kind, level, res, q, r]`; the **site id is the index** in the list. Site 0 is the Heart, 1-18 Passes and Gates.
`kind` and `res` are indexes into `kinds` and `res`; skip a kind you do not know. `res` only counts for a node (index into `res`). A full field holds `500 + 350 * level`.

**Rings** by distance from the centre: 0-24 Godwell, 24-80 Shrine ring, 80-160 Heartlands, 160-256 Outer Wilds.

**Chunks** of 32 x 32 tiles: `chunk = ((r + 256) >> 5) * 17 + ((q + 256) >> 5)`, 0 to 288.

## 5. Your own city: push `me`

`me` holds sections. After signing in all of them come, later only those that changed. **A section always replaces the
old one whole.**

| Section | Content |
|---|---|
| `who` | `id, name, domain, q, r, born, shield` (time until which nobody can attack, 0 = none), `bot` |
| `god` | `stage` 0-4, `faith` (earned in all), `next` (Faith for the next stage, 0 = highest; it also needs the Sanctum at level 5 x stage), `wounded` (until), `out` (id of the march it leads), `rest` (rests until), `double` (true: a late joiner, all Faith counts twice) |
| `power` | number |
| `aspects` | `picks` (stage 1, 3, 4 -> 0 or 1), `body` (the god's body from Awakened on), `holds` (the body was picked), `rebirths` left |
| `powers` | your god's three: `{id, rank, open, ready}`: `ready` = when it can be cast again |
| `effects` | powers at work: `{id, until}`, a targeted one also `q r area` (tiles) |
| `champions` | id -> `{lv, xp, need, stars, gear {weapon, armor, charm}, talents, points, out}` |
| `lead` | the champion who defends the city and whose garrison and gathering talents work for it |
| `stock` | `at`, `have` (goods, without zeros; also `sigils relics ichor` and the speed-ups `m5 h1 h8`), `upkeep` (Grain an hour), `starving`. Grain now = `have.grain - upkeep * (now - at) / 3600000`, not below 0. While starving, training and healing stand still. |
| `prod` | building -> `[amount, at, per minute, cap]`. Waiting now = `min(cap, amount + per_minute * (now - at) / 60000)`; `collect` takes the whole part. |
| `levels` | building -> level (absent = not built) |
| `build` | list of `{id, to, start, end, total, asked, helps}`; `asked` and `helps` only after `help_ask` |
| `tech` | research -> level |
| `study` | the running research, like a `build` entry, or null |
| `army` | troops at home, type -> number |
| `wounded` | `units`, `next` (when the next one is healed) |
| `train` | list of `{type, n, next, unit, end}`: one troop at `next`, then one every `unit` ms, the last at `end`. The army is not pushed for every troop: count them yourself, the server corrects it every 15 s and at the end of each batch. |
| `marches` | your marches, section 6, with `units, carry, god, champion, to {q, r, site, city}` as well |
| `guests` | allies' troops in your city: `{march, by, name, units}` |
| `rites` | the day's Rites: `list: [{id, n, goal, got}]`, `all` (the Rite of the Day was taken), `ends` |
| `pass` | the Season Pass: `points`, `step` (0-30), `got` (steps taken: `f3` free, `p3` bought side), `bought` |
| `shop` | `own` (what was bought or won: `look:ember`, `banner:rose`, `trail:frost`, `starter_pact`), `wear` (what of it is on), `age` (`""` not asked yet, `under18`, `adult`), `builder` (the Starter Pact's second builder leaves then, 0 = none), `tithe` (the Temple Tithe runs until then; absent = none), `owed` (Ichor of a refunded purchase that was spent already: it is taken from what comes in) |
| `fame` | `keeper` (level over all Ages), `earned`, `titles: [{season, age, title}]`, `pantheon: [{season, age, domain, body, stage, faith, rank, dominion, title}]` |
| `incoming` | attacks the Watchtower sees: `{march, by, name, end, size}`; a rally also has `rally: true` and, while it still gathers, `leaves`. With `site` it is aimed at a place your alliance holds. `hollow: true` (march and by 0) is a swarm of the Hollow Tide. |
| `limits` | `slots` (marches), `march` (troops in one), `beds`, `builders`, `protected` (of each resource), `guests` (room for allies' troops), `rally` (troops your own rally holds, 0 = no Rally Hall), `sanctum` (highest level now), `ichor_minutes` (what can still be finished with Ichor this week) |
| `rallies` | the alliance's rallies: `{id, by, name, ph (call, out), leaves, end, room, target, to, parts: [{march, by, name, n, ph, end}]}`. `room` = troops that still fit. |
| `way` | bit set like `season.open`: the Passes and Gates your alliance holds, so your marches go through |
| `ally` | `{id, name, tag, rank, size, help, asks}` or null. `help` = timers you can help with now, `asks` = people waiting (rank 4 and 5) |
| `mail` | `unread`, `last` (id of the newest) |

## 6. The map: `sub` and push `map`

`sub {"chunks": [241, 242, ...], "have": {"241": 17}}` sets the list of chunks the phone wants to follow, at most 36. It
replaces the old list, so send it when the camera has moved to other chunks. `have` (optional) names versions of chunks the
phone still holds from before; what is still right is not sent again.

`map` comes at once, then at most once a second and only when something changed. All three parts are optional:

```json
{"chunks": [{"c": 242, "v": 12, "full": true, "cities": [...], "sites": [...]},
            {"c": 241, "v": 9, "cities": [...], "gone": [1005], "sites": [...]}],
 "marches": [...], "lost": [1003]}
```

- `full: true`: forget the chunk's cities and site states and take these. Without it: change what is named. `gone` are cities
  that left the chunk. `v` rises by one with every change.
- **City:** `i` id, `n` name, `d` domain (index in ember, tide, verdant, umbra, aurum), `q r`, `s` god stage 0-4, `p` power,
  `w` shield until (absent = none), `y` body of the god (0 or 1, from Awakened on), `a t` alliance id and tag (absent = none), `b` 1 = a bot, `l` what it wears (the look of its domain, a banner; absent = nothing). Show a shield only while `w > now`:
  nothing is sent when it runs out. The power others see is refreshed when it changed by 3%.
- **Site state** `[id, left, back]`: only for fields and lairs that are not whole. `back > 0`: empty or cleared until then.
  `[id, full amount, 0]` (a lair: `[id, 0, 0]`) = whole again. In a `full` chunk every site that is not named is whole.
- **Places** (Passes, shrines, Gates, the Heart) come in a list of their own, `places`: `{i site, a alliance id (0 = the Hollow), t tag, s held since}`.
  In a `full` chunk a place that is not named belongs to the Hollow.
- **March:** `i` id, `o n d a t` owner's id, name, domain, alliance, tag, `k` kind (`gather hunt scout attack reinforce rally join`), `ph` phase
  (`out`, `work` = gathering at the end of the path, `back`; in your own list also `camp` = stationed with an ally, `call` = your rally gathers,
  `wait` = arrived at a rally, `ride` = on its way as part of the rally), `s e` start and
  end of this phase, `z` size (0 under 25 troops, 1 under 100, 2 under 250, 3 more), `g` 1 = a god leads it, `l` banner and trail (absent = none), `p` path.
- **Path:** `[q, r, c, q, r, c, ...]`: corners and the cost up to each. The march is at cost `C * (now - s) / (e - s)` where `C`
  is the last `c`; find the leg with that cost and go straight between its two corners. That is exactly where the server has it.
- **Fog of war:** foreign marches come only while they are within sight: 14 tiles + 1 a Watchtower level around your city and
  your allies' cities, 12 around places your alliance holds, 6 around your marches, 10 around your scouts. `lost` = out of sight, home, or over. A march that turns
  around comes again with a new path. Your own marches are only in `me`.

**Zoomed out:** `overview` gives every city of the world as five numbers, `[id, q, r, domain + 8 * stage, alliance id or 0, ...]`,
`tags` (alliance id -> tag) and `places`, `[site, alliance id, ...]` for those that alliances hold. It is made anew every 10 seconds; do not ask more often.

**To a player:** `find {"name": "sab"}` gives up to 10 cities, the exact name first, then names that begin so. Go to `q r` and
subscribe there.

## 7. Commands

`{}` in the answer column means an empty object. *key* = section 2. Every command can also fail with `bad_request`,
`rate_limited`, `no_player`, `unavailable`, `internal`.

| Command | `d` | Answer | Can fail with |
|---|---|---|---|
| `join` | `name` (3-16 letters), `domain` | `{player, q, r}` | `bad_name name_taken have_player world_full` |
| `me` | | all sections at once | |
| `time` | | `{world, speed, real}` | |
| `token` | | `{token, expires}` | |
| `season` | | as in `hello` | |
| `standings` | | `{standings: [{id, name, tag, dominion, gates, heart}], ends}`, the ten best | |
| `records` | | `{records: [{season, age, standings, gods: [{name, domain, body, stage}]}]}`, newest first | |
| `build` *key* | `id` | `{end}` | `locked max_level busy not_enough` |
| `research` *key* | `id` | `{end}` | `locked max_level busy not_enough` |
| `train` *key* | `type`, `n` (1-500; 10 batches wait at most) | {} | `locked full not_enough` |
| `collect` | `id` (a building) or nothing for all | `{got}` | |
| `domain` | `id` | {} | `locked` (from Sapling on) |
| `march` *key* | `kind`, `site` or `city`, `units`, `god`, `champion` | `{march, end}` | see below |
| `recall` | `march` | `{end}` | `not_found wrong_state` |
| `rally` *key* | `site` or `city`, `units`, `god`, `champion`, `minutes` (15, 30, 60) | `{rally, leaves, room}` | see below |
| `rally_join` *key* | `rally`, `units` | `{march, end}` | `not_found own_city not_ally wrong_state full too_late`, and as `march` |
| `rally_cancel` | `rally` | {} | `not_found wrong_state` (it has left: `recall` it) |
| `send_home` | `march` (a guest's) | {} | `not_found` |
| `teleport` *key* | `q`, `r` | `{q, r}` | `locked wait wrong_state bad_spot` |
| `rite_claim` *key* | `id` | `{got}` | `locked wrong_state not_found` |
| `rite_all` *key* | | `{got}`: the Rite of the Day, when all five are taken | `locked wrong_state` |
| `pass_claim` *key* | `step`, `paid` | `{got, own, title}` | `locked wrong_state` |
| `speedup` *key* | `target` (`build:<id>`, `research`, `train`), `item` (`m5 h1 h8`), `n` | `{used}` | `not_found not_enough wrong_state` |
| `finish` *key* | `target` | `{cost}`: 1 Ichor a minute left | `not_found not_enough weekly_limit wrong_state` |
| `shop` | | `{open, account, products: [{id, eur, why}], looks: {id: Ichor}, spent, cap}`, see below | |
| `purchase` | `product`, `token` | `{product, got, own}`, or `{product, again: true}` when it was credited before | see below |
| `age` | `adult` | {} | `wrong_state` (somebody under 18 cannot say otherwise later) |
| `buy_look` *key* | `id` (`banner:rose` ...) | `{cost}` in Ichor | `not_found owned not_enough` |
| `wear` | `id`, `on` | {}: one banner and one trail at a time, a look for every domain | `not_found` |
| `aspect` | `stage` 1-4, `pick` 0 or 1 (stage 2 is the body) | {} | `locked wrong_state` (picks hold) |
| `rebirth` | `stage` | {} | `max_level` (one a season) `wrong_state` |
| `cast` *key* | `id`, and `site` or `city` when it has a target | `{until, ready}`, Grave Call also `raised` | `locked wait wrong_state empty shielded is_ally stage_gap` |
| `power_rank` *key* | `id` | `{rank}` | `locked max_level not_enough` (Faith) |
| `champion_recruit` *key*, `champion_star` *key* | `id` | {}, `{stars}` | `locked max_level not_enough` (Sigils) |
| `champion_gear` *key* | `id`, `slot` (weapon, armor, charm) | `{tier}` | `locked` (Forge) `max_level not_enough` |
| `champion_talent` | `id`, `talent` | {} | `not_enough` (points) `max_level locked` |
| `champion_reset` *key* | `id` | {} | `not_enough` (50 Ichor) `wrong_state` |
| `champion_lead` | `id` | {} | `locked` |
| `sub` | `chunks`, `have` | {} | `too_many` |
| `overview` | | `{cities, tags, places}` | |
| `find` | `name` | `{cities}` | |
| `place` | `site` | `{i, a, t, s, name, place, level, open}`; held by the Hollow: `foes, strength`; held by your alliance: `guards [{march, by, name, units}], room` | `not_found` |
| `city` | `city` | a city, plus `alliance, rank, dist` | `not_found` |
| `mail_list` | `before` (id, optional) | `{mail, more}`, newest first, 10 at a time | |
| `mail_read` | `ids` or `all: true` | {} | |
| `mail_delete` | `ids` or `all: true` (all that were read) | {} | |
| `chat` | `to` (`world`, `ally`), `text` (1-200) | `{i}` | `not_ally muted` |
| `chat_history` | `to` | `{chat}`, the last 50, oldest first | `not_ally` |
| `chat_world` | `on` | {}. Lines of the world channel are pushed only to phones that have it on: switch it on while the chat is shown (after `chat_history`) and off again. It starts off. Alliance lines always come. | |
| `block`, `unblock` | `player` | {} | `not_found full` |
| `blocked` | | `{blocked}`: id -> name | |
| `report` | `player`, `msg` (id of a chat line, optional), `why` | {} | `full` |
| `alliance_new` *key* | `name` (3-24), `tag` (3-4), `text`, `open` | `{alliance}` | `bad_name name_taken wrong_state not_enough` (500 Grain, 500 Timber) |
| `alliance_list` | `name` (begins so; optional) | `{alliances}`, the 20 strongest | |
| `alliance_info` | `alliance` (nothing = yours) | with `members`, and `asks` for rank 4 and 5 | `not_found` |
| `alliance_join` | `alliance` | `{joined}`: false = you are waiting for an answer | `wrong_state full not_found` |
| `alliance_answer` | `player`, `yes` | {} | `no_right not_found full` |
| `alliance_leave` | | {} | `not_ally` |
| `alliance_kick` | `player` | {} | `no_right not_found` |
| `alliance_rank` | `player`, `rank` 1-5 (5 hands over the lead) | {} | `no_right not_found` |
| `alliance_edit` | `text`, `open` | {} | `no_right` |
| `help_ask` | `id` of what is being built or researched | {} | `not_ally not_found wrong_state` |
| `help_all` | | `{helped}` | `not_ally` |
| `account_delete` | `confirm: "DELETE"` | {} and the connection closes (4006) | |

**`march`.** `gather` goes to a node, `hunt` to a lair, `scout` to any site or city (no units, 50 Grain), `attack` and
`reinforce` to a city or to a place (Pass, shrine, Gate, Heart). `units` is type -> number. `god: true` lets your god lead a hunt or attack (from Awakened on).

- It fails with `no_slot`, `no_troops` (not at home), `too_many` (more than `limits.march`), `no_path` (a Pass is closed),
  `empty` (nothing there until it comes back), `not_enough`, `locked`, `wrong_state` (the god is away), `own_city`, `not_found`; an attack also
  with `shielded`, `is_ally`, `stage_gap` (two or more stages below yours); a reinforcement with `not_ally`, `full`.
- `champion`: one of yours who is at home leads the march (hunt, attack, rally, gather) and learns from the battle. In a rally only
  the caller sends one. Without the field nobody leads.
- **An attack ends your own shield** the moment it leaves (a rally: when the rally leaves, for everybody in it). Warn the player.
- Everything is checked again on arrival. When it is no longer allowed, the march turns around and push `march` says why.
- A gathering march that is called home brings what it loaded so far.
- **Places that alliances hold.** They can be attacked by a march or a rally from their day on (`locked` before), only by somebody with an
  alliance (`not_ally`), and the Heart only by an alliance with 2 Gates (`locked`). The Hollow guard them first; a single march is
  hardly ever enough. The winners stay there as the garrison, more can come with `reinforce`; the room is 500 troops for an outer Pass or
  a shrine, 800 for an inner Pass, 1500 for a Gate, 2500 for the Heart. A place without a garrison falls to whoever comes. **Only members
  of the alliance that holds a Pass or Gate march through it**; everybody else gets `no_path` until they take one. Taking a place
  from another alliance ends your shield, taking it from the Hollow does not. A held shrine pays every member 48 Faith an hour, once a
  day (push `shrines`). A place goes back to the Hollow when its alliance ends, and the Heart also when its holder has fewer than 2 Gates.
- **Rallies.** `rally` calls one on a city, on a place, on a lair of level 4 or more or on a Behemoth. It needs a Rally Hall (`locked`) and an alliance; the troops are
  set aside at once. Allies send theirs with `rally_join` to the caller's city; they must arrive before it leaves (`too_late`). When the time
  is up whoever is there leaves as one march at the pace of the slowest troops, under the caller's god. One battle is fought; losses hit
  everybody alike, plunder and loot are divided by the troops sent, and everybody walks home on their own. Capacity: 100 + 60 a Rally Hall
  level, the caller's troops included. Before it leaves a member can `recall` their march and the caller can cancel; on the way only the
  caller can `recall` it, for all.
- **Behemoths** (two in every sector) can only be beaten by a rally, once a day each. Ask `place {site}` for `{behemoth, foes, strength, loot, back}`. The
  prize is the game's, once for every player in the rally who has had none that day (at most 8 times), divided by the troops sent; half
  as much again on Saturday and Sunday. The report is a `hunt` with `behemoth`.
- **Powers** last and recharge as long as the design says (Meteor Brand 15 minutes and 8 hours ...), not the short times of the one-player
  game. Those aimed at the Hollow there work here on lairs, places and other players' cities (then the rules of an attack count, and
  your shield ends); the area powers reach everything within `area` tiles. The city's owner gets push `cast`. Veilstep lets the next march
  through Passes the Hollow still hold; Stormroad also speeds up the marches on their way.
- **After a sack** the city is protected for 8 hours. Plundering the same city again within 24 hours pays 100, 50, 25 % and then nothing.
- **Buying with money.** The server asks Google whether a purchase is real, credits it once and tells Google that it was delivered.
  1. Ask for the age once (`age`). Whoever has not told it counts as under 18: then at most 50 euros a calendar month (UTC).
  2. `shop` before the shop is shown. `open: false` = this world cannot check purchases: sell nothing. A product with `why` (`owned`, `spend_limit`)
     must not be offered. Prices shown are Google's own; `eur` is the list price the cap counts with.
  3. Start Google's payment with **`setObfuscatedAccountId(shop.account)`**. A purchase made for another account is refused.
  4. Send `purchase` with the product's id and Google's purchase token for every purchase Google reports as paid, also those found at the
     start of the game. **Never consume or acknowledge online: the server does it** (a Season Pass is used up when its Age ends).
  5. No answer, `unavailable` or `pending` (not paid yet): keep the token and send it again later, at the latest at the next start. The same
     token is never credited twice, so sending it once too often does no harm. It needs no key.
  - `owned` and `spend_limit` for a purchase that was paid all the same: nothing is delivered and Google pays the money back by itself after three
    days. `not_bought`: Google does not know it, or it was cancelled, paid back or used up elsewhere. `other_account`: it belongs to another account.
  - Looks bought in the one-player game are found by Google again and can be sent here: they are given without being sold again. Ichor is not.
  - When a purchase is paid back, push `refund` comes, and what it gave is taken back.
- Alliance ranks: 1 Initiate, 2 Acolyte, 3 Templar, 4 Hierophant, 5 High Keeper.

**Limits:** 12 messages a second over time, 40 at once; `march` 1 a second (8 at once), `chat` one in 2 s (5), `find`, `city`, `chat_world` and
`chat_history` together 1 a second (5), `overview` one in 5 s (3), `alliance_*` and `help_*` 1 a second (8), `join` one in 5 s (5), `sub` 5 a second (15), `report` one in 20 s (3), `purchase` one in 5 s (10), `shop` counts with `find`. A refused
message costs nothing but patience: a client that does not stop is disconnected (4005).

## 8. Other pushes, and coming back

| Push | `d` |
|---|---|
| `done` | `{build, to}`, `{research, to}` or `{train}`: something is finished |
| `stage` | `{stage}`: your god has grown |
| `home` | `{march, got}`: a march is home, with these goods |
| `march` | `{march, why}`: it turned around: `empty gone shielded is_ally not_ally stage_gap own_city full cancelled too_late no_path` |
| `rally` | `{rally, by, name, leaves}`: an ally calls a rally |
| `place` | `{site, alliance, was, by, name, tag}`: a place changed hands; sent to both alliances |
| `standings` | as the command, in Ascension once a minute and when a Gate or the Heart changes hands |
| `age_over` | `{season, age, standings, gods}`: day 55, the Age is decided. `gods` are the winners' (statues for the next Age). |
| `new_season` | `{season, land}`: a new Age begins. **Throw the map away, download the land again** (`land` is its new hash; site ids mean other places now) and `sub` again. `me` comes with the new city. |
| `champion` | `{id, level}`: a champion has reached a level |
| `cast` | `{power, by, name, until}`: somebody cast a power on your city |
| `shrines` | `{faith}`: the day's Faith from your alliance's shrines |
| `tithe` | `{ichor}`: the Temple Tithe has paid. While it runs the server also collects from the buildings of whoever is online. |
| `refund` | `{product, ichor, owed}`: a purchase was paid back; `ichor` is taken, `owed` of it from what comes in later |
| `relief` | `{march, by}`: an ally's troops have arrived in your city |
| `mail` | a new report, as in `mail_list` |
| `chat` | `{i, c, f, n, tag, at, t}`: id, channel, from id, name, alliance tag, unix seconds, text. Blocked players' lines do not come. |
| `alliance` | `{joined, name}` or `{left, name}`: somebody let you in or sent you away |
| `season` | as in `hello`, on every new day |
| `clock` | `{world, speed}`: the speed of a test world was changed |
| `notice` | `{text}`: a line from the operators |

**Mail** `{i, at (unix seconds), k, r (read), names (id -> name), d}`. A name that is missing belongs to a deleted account. `d` by kind:

- `hunt`: `won site level foes sent wounded loot ours theirs`
- `attack` (you attacked), `defence` (you were attacked): `won foe at sent wounded dead foe_sent foe_lost helpers [{id, sent, lost}] loot odds {ours, theirs}`, and
  `faith` (lost when sacked) in a defence. `won` is always from the reader's side.
- A report of a rally also has `rally: {by, with [ids], troops}`; `sent wounded dead loot` are then your own part.
- `siege` (a battle for a place): `side (attack, defence) won site place from (alliance, 0 = Hollow) sent wounded dead foes foe_lost loot odds`, in a defence also `foe`
- `swarm` (the Tide's attack on your city): `won sent wounded dead loot (won: the prize, lost: what they took) faith odds`
- `age` (day 55): `season age rank of dominion title ichor winner`. `rank` 0 = your alliance earned no Dominion.
- `relief`: your troops fought in an ally's city: `won host foe sent wounded dead`
- `scout`: a lair `site kind level foes strength back`, a field `site kind level left back`, a place `site place from foes strength`, a city `city at exact stage stock hidden walls army guests strength`.
  `exact: false` = rounded guesses, because their Watchtower is higher than yours. `veiled: true` = an Ossuary hides the army.
- `scouted`: somebody looked at you: `by at`

`ours` and `theirs` are strengths x 10; equal strengths are an even fight. 40 mails are kept; hunts make room first.

**Resume.** Phones lose their connection all the time. When the socket closes: connect again (wait 0.5 s, 1 s, 2 s ... up to
15 s), say `hello` with `token` and `resume: {"session", "seq"}` where `seq` is the last push number handled.

- `resumed: true`: you get every push you missed, in order, and everything goes on. Keep all state and subscriptions.
- `resumed: false` (more than 3 minutes away, too much missed, or the server was restarted): start afresh. Pushes count from
  `s` = 1 again, `me` comes whole by itself; drop the map and send `sub` again.
- `token_expired`: say `hello` with `device`.

Then send again, with their old keys, the commands that never got an answer.

**After a crash of the server** at most the last second is missing (see README). Trust the new `me`.

## 9. Codes

| Error code | Meaning |
|---|---|
| `bad_request` | the message or a value in it makes no sense |
| `unknown_command` | no such command |
| `need_key`, `key_reused` | the key is missing, or belongs to another command |
| `rate_limited` | too fast; wait a little |
| `unavailable` | the server cannot save at the moment; try again |
| `internal` | a fault in the server |
| `sign_in`, `token_expired`, `version`, `banned` | only in `hello`; `msg` of `banned` is the date it ends |
| `no_player`, `have_player` | there is no city yet, or there is one already |
| `not_found` | no such player, march, site ... |
| `bad_name`, `name_taken` | length, characters, mixed alphabets, a rude word; or one that looks the same exists |
| `not_enough` | resources |
| `locked` | not open yet: stage, Sanctum, Academy, domain |
| `max_level` | highest level |
| `busy` | builders or Academy are at work |
| `full` | a queue, alliance or city has no room |
| `no_troops`, `too_many`, `no_slot`, `no_path` | see `march` |
| `shielded`, `stage_gap`, `is_ally`, `not_ally`, `own_city` | who may be marched on |
| `empty` | the field or lair is not there now |
| `wrong_state` | not possible at the moment |
| `bad_spot` | a city cannot stand there |
| `no_right` | your rank in the alliance is too low |
| `wait` | a cooldown |
| `weekly_limit` | 48 hours have been finished with Ichor this week |
| `owned` | they have it already |
| `spend_limit` | under 18: more than 50 euros this month |
| `pending` | the purchase is not paid yet |
| `not_bought`, `other_account` | see "Buying with money" |
| `too_late` | the rally leaves before your troops could be there |
| `muted` | you may not write |
| `world_full` | no ground left for a city |

| Close code | Meaning |
|---|---|
| 1009 | a message was larger than 16 KB |
| 1012 | the server restarts: come back in a few seconds |
| 4001 | signing in failed; the answer before it says why |
| 4002 | the account signed in on another phone: do not reconnect by yourself |
| 4003 | banned |
| 4004 | the phone did not read fast enough: resume |
| 4005 | too many messages |
| 4006 | the account was deleted |
| 4007 | another protocol version is needed: ask for an update of the app |

## The season

56 days: Awakening 1-14, Shrine Wars 15-35, the Hollow Tide 36-42, Ascension 43-54, Interregnum 55-56, then day 1 of the next Age.

- **Tide:** lairs are 2 levels stronger and come back sooner. Once a day a swarm attacks every city that has no shield, with 80% of the strength
  of the player's whole army on the first day and 150% on the last; it is seen by the Watchtower. A win pays the game's horde reward, a loss
  is a sack. Every 8 hours the Hollow attack about a third of the held Passes and shrines.
- **Ascension:** each Gate earns its holder 1 Dominion a minute, the Heart 6. Most Dominion at the end of day 54 wins.
- **Rewards:** first 1000 Ichor and *Ascended*, second 500, third 400, both *Exalted*, all others with Dominion 200 and *Steadfast*, everybody else 100.
- **The next Age** keeps names, alliances, mail, chat, Ichor, speed-ups, champions, looks, Keeper level, titles and the Pantheon. Everything else begins again.

## 10. Rules a client should show

Costs, times and limits are the game's own and in the same tables (`Buildings`, `UnitDefs` ...). What only exists online is in
`server/rules/online.json`. In short:

- A newcomer has a shield for 72 hours, and can move the city for free (`teleport`, every 10 minutes) while a Seed or during
  the first 5 days, with no march out and no attack on its way. Cities keep 7 tiles apart.
- Marches walk 0.25 tiles a second x the slowest troop's class speed x bonuses (scouts 2.5 times as fast). Forest is 20% slower.
- Battles are the game's automatic ones. The attacker's siege opens the walls (a tenth of the army is enough for all of them).
- Passes can be taken from day 5 (outer) and 15 (inner) on, shrines from day 15, Gates and the Heart in Ascension (day 43 to 54).
