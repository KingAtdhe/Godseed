# Running a world

One world = one process of `world`, one PostgreSQL database, one folder for the journal. Never run two processes on one world: the
second one refuses to start, and if it ever took over, the first one stops. More players than a world holds means more worlds.

## What was measured

25 December 2026, second version (rallies, held places, slower marches, shop), on a shared virtual machine with **2 cores (Xeon 2.1 GHz) and
8 GB**, the world, PostgreSQL 16 and the simulated phones all on it. The world had first been played by the same 1,000 bots for twenty world days
at high speed, with armies lent to them: 335,000 troops, 18 alliances holding 29 places.

**1,000 phones connected and playing at normal speed, measured over 10 minutes** (`bots -n 1000 -think 4s`), 117 commands a second:

| | |
|---|---|
| World service, processor | 31% of one core |
| PostgreSQL, processor | 2% of one core |
| World service, memory | 488 MB |
| PostgreSQL, memory | 143 MB |
| Answer to a command, seen by the client | half within 1.4 ms, 99% within 25 ms, 99.9% within 62 ms (no network in between) |
| Data to one phone | **36 KB a minute** in 119 messages; from the phone 0.5 KB a minute |
| Data to all phones | 615 KB/s (4.9 Mbit/s); 786 KB/s before compression |
| Journal, database | 85 KB/s and 255 rows/s; the database is 71 MB, the journal was 4 MB at the end |
| In these 10 minutes | 10,296 marches (2,344 on the map at the end), 2,030 battles, 14 rallies fought, 15 battles for places, 1,250 test purchases |
| Lost connections | 277, all resumed without loading anything again |
| Books after the test | no fault |

Of the 36 KB, 58% are map changes, 17% world chat (one bot in five had it open), 16% the player's own city, 8% answers. Marches
last four times as long as in the first version, so more of them are on the map at once; each is still sent only once.
Rallies were few: with the slower marches most allies could not reach a rally that waits five minutes (2,210 refusals `too_late`).

**2,500 phones** (first version, not repeated) for 3 minutes (1,754 with a city, the others kept asking for one): 56% of a core, 624 MB, 99% of the answers within 40 ms.
The land has room for about 1,750 cities at the present distance of 7 tiles.

Bots are not people: they never pause, but they also never open a panel. A first test with real phones should be measured again
(`/metrics` has everything above).

## The machine to look for

For one world with 1,000 players:

- 2 virtual processors, **4 GB of memory**, 40 GB of SSD (not a network disk with slow syncs: the journal syncs four times a second; watch
  `godseed_journal_last_seconds`, it should stay under 0.05).
- 10 Mbit/s that it may really use all the time. All 1,000 online day and night would be about 1.8 TB a month; with 200 online on average
  about 0.4 TB. Compare that with the traffic the offer includes.
- In the EU, from a provider that signs a data processing agreement (GDPR Art. 28), with a firewall and snapshots.
- An IPv4 address and a domain name for TLS.

Nakama is not in these numbers. It needs its own database and has not been measured here.
**No prices are given here because none have been looked up.** Nothing has been ordered.

## First start

```sh
cp .env.example .env          # fill in: openssl rand -base64 36 for each secret
docker compose up -d --build
curl -H "Authorization: Bearer $GODSEED_ADMIN_TOKEN" http://127.0.0.1:7401/metrics
docker compose --profile bots run --rm bots        # looks alive?
```

The compose file and the Dockerfile were checked for their syntax, and the static binary was run as an unprivileged user in an empty
root folder as the image does; **the images themselves have not been built yet** (no Docker daemon on the build machine), and Nakama has not
been started. Without Docker: `CGO_ENABLED=0 go build -mod=vendor ./cmd/world`, a systemd unit with the variables below, `Restart=always`.

**TLS.** Phones must connect with `wss://`. Put a reverse proxy in front (Caddy: `play.example.eu { reverse_proxy 127.0.0.1:7400 }`), publish 7400
only on 127.0.0.1 then, and set `GODSEED_BEHIND_PROXY=1` so that limits count the phones and not the proxy. Switch the proxy's
access log off or keep it for a few days only: it holds addresses.

| Variable | |
|---|---|
| `GODSEED_DB` | address of the database (needed) |
| `GODSEED_SESSION_KEY` | signs session tokens, at least 32 characters. Without it a new one is made at every start. |
| `GODSEED_NAKAMA_KEY` | Nakama's `session.encryption_key`; empty = Nakama sessions are refused |
| `GODSEED_ADMIN_TOKEN` | needed when the operators' port listens beyond this machine |
| `GODSEED_LISTEN`, `GODSEED_ADMIN`, `GODSEED_JOURNAL` | `:7400`, `127.0.0.1:7401`, `./journal` |
| `GODSEED_BEHIND_PROXY` | 1 = believe `X-Forwarded-For`. Only with a proxy of your own in front. |
| `GODSEED_PLAY_PACKAGE`, `GODSEED_PLAY_ACCOUNT` | the app's package name, and the path of the JSON key of a Google service account that may see orders. **The file never goes into the repository.** Both empty = this world sells nothing. |
| `GODSEED_PLAY_TEST` | 1 = a test shop that gives everything away. Test worlds only; refused together with the two above. |
| `GODSEED_WORDS` | a file with more words for the filter |
| `GODSEED_SPEED` | for test worlds |

## The shop

Not tried against Google yet: there is no developer account. The client was tested against a stand-in that checks signature, addresses and answers
(`play/play_test.go`). To switch it on: a Google Cloud project with the Google Play Developer API enabled, a service account with a JSON key,
invited in the Play Console with the rights to see financial data and manage orders; put the key on the server as a file only the service can read and
set the two variables. With Docker: `GODSEED_PLAY_KEY_FILE` in `.env` is the file on the host. Then buy something as a licence tester, refund it in
the Play Console and watch it being taken back (refunds are asked for every ten minutes, deliveries told every 30 seconds).

Worth an alarm: `godseed_shop_errands` over 0 for an hour (after three days Google pays the money back), `godseed_shop_errors_total` rising.

## Every day

- **Health:** `/healthz` (both ports) fails when the journal cannot be written or the database has been away for a minute. The world plays
  on without the database, on the journal alone, and catches up by itself (tried: PostgreSQL gone for 70 seconds with bots playing, nothing
  lost).
- **Stop and update:** SIGTERM closes the connections with code 1012, saves and ends within seconds; phones come back by themselves. New
  migrations run at the start.
- **Backup:** `pg_dump` once a day, kept 14 days, stored encrypted and somewhere else. To restore: an empty journal folder and the dump.
  **Never start a restored database with an old journal folder.**
- **Worth an alarm:** `/healthz`, `godseed_db_lag_batches` over 100, 99% of commands over 0.25 s, `godseed_slow_total` rising fast.
- **Logs** are JSON lines without addresses, names or tokens.

Operators' port (`curl -XPOST '127.0.0.1:7401/admin/...'`, with the token when one is set):

| | |
|---|---|
| `GET /admin/check` | proves the books of the whole world; takes the lock for some milliseconds |
| `GET /admin/reports`, `POST /admin/report_close?id=` | complaints about players |
| `POST /admin/mute?player=&hours=`, `/admin/ban?player=&hours=` | 0 hours lifts it |
| `GET /admin/purchases?player=`, `POST /admin/age?player=&adult=1` | what somebody bought; correct a mistyped age |
| `POST /admin/notice?text=` | a line to everybody |
| `POST /admin/grant?player=&grain=&Militia=` | goods and troops, for support |
| `POST /admin/speed?x=`, `/admin/day?day=` | test worlds only |
| `GET /debug/pprof/` | Go's profiler |

## If it crashes

It starts again from the database and the journal. Measured with `kill -9` under load, twelve times (`TestKill9`): the oldest answer that was lost was
0.24 s old, no sum was off. What can go wrong for real: a lost disk loses what is not in the database yet (about two seconds) if the database lives
elsewhere, else everything since the last backup.
