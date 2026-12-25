#!/bin/bash
# A whole online world on this machine, for tests and for trying the game: its own PostgreSQL cluster in a folder under
# /tmp (run by an unprivileged user), the world service, and bots if wanted. Nothing outside that folder is touched.
#
#   server/tools/local_world.sh start [-seed 7] [-speed 1] [-bots 0] [-think 2s] [-no-limits]
#   server/tools/local_world.sh restart        the world alone, as after an update: the database stays (-kill: as after a crash)
#   server/tools/local_world.sh admin 'speed?x=100'      a word to the operators' port (day?day=5, notice?text=..)
#   server/tools/local_world.sh admin 'grant?player=Name' 'grain=5000&Militia=20'      goods and troops for a player
#   server/tools/local_world.sh status | log | stop      stop also deletes the folder
#
# GODSEED_PORT (7400) is the players' port, the operators' is one higher, PostgreSQL's two higher. Players then connect to
# ws://127.0.0.1:7400/v1/ws. PG_BIN and GO point to PostgreSQL's programs and to Go when they are not where they usually are.
set -eu
PORT="${GODSEED_PORT:-7400}"
DIR="${GODSEED_LOCAL:-/tmp/godseed-world-$PORT}"
HERE="$(cd "$(dirname "$0")/.." && pwd)"
GO="${GO:-$(command -v go || echo /usr/local/go/bin/go)}"
PG_BIN="${PG_BIN:-$(ls -d /usr/lib/postgresql/*/bin 2>/dev/null | sort -V | tail -1)}"
SEED=7 SPEED=1 BOTS=0 THINK=2s LIMITS=""

as() {   # PostgreSQL refuses to run as root
	if [ "$(id -u)" = 0 ]; then setpriv --reuid=65534 --regid=65534 --clear-groups env HOME="$DIR" "$@"; else "$@"; fi
}
alive() { [ -f "$DIR/$1.pid" ] && kill -0 "$(cat "$DIR/$1.pid")" 2>/dev/null; }
end() {   # name, signal: ends only what this script started
	alive "$1" || return 0
	local p; p="$(cat "$DIR/$1.pid")"
	kill "-$2" "$p" 2>/dev/null || true
	for _ in $(seq 100); do kill -0 "$p" 2>/dev/null || break; sleep 0.1; done
	rm -f "$DIR/$1.pid"
}
world() {
	. "$DIR/run.env"
	export GODSEED_DB="postgres://postgres@127.0.0.1:$((PORT + 2))/godseed?sslmode=disable"
	GODSEED_SESSION_KEY="$(cat "$DIR/key")"; export GODSEED_SESSION_KEY   # the same after a restart, or no phone could resume with its token
	nohup "$DIR/world" -listen "127.0.0.1:$PORT" -admin "127.0.0.1:$((PORT + 1))" -journal "$DIR/journal" -seed "$SEED" -speed "$SPEED" $LIMITS \
		>> "$DIR/world.log" 2>&1 < /dev/null &
	echo $! > "$DIR/world.pid"
	for _ in $(seq 200); do
		curl -fsS --noproxy '*' "http://127.0.0.1:$PORT/healthz" > /dev/null 2>&1 && return 0
		alive world || break
		sleep 0.1
	done
	echo "the world did not start:"; tail -5 "$DIR/world.log"; return 1
}

what="${1:-status}"; shift || true
case "$what" in
start)
	while [ $# -gt 0 ]; do
		case "$1" in
		-seed) SEED="$2"; shift ;; -speed) SPEED="$2"; shift ;; -bots) BOTS="$2"; shift ;; -think) THINK="$2"; shift ;;
		-no-limits) LIMITS="-no-limits" ;; *) echo "unknown: $1"; exit 2 ;;
		esac; shift
	done
	if alive world; then echo "already running in $DIR"; exit 0; fi
	rm -rf "$DIR"; mkdir -p "$DIR/pg" "$DIR/journal"
	chmod 711 "$DIR"; [ "$(id -u)" = 0 ] && chown 65534:65534 "$DIR/pg"
	(umask 077; head -c 32 /dev/urandom | od -An -tx1 | tr -d ' \n' > "$DIR/key")
	(cd "$HERE" && "$GO" build -o "$DIR/world" ./cmd/world && "$GO" build -o "$DIR/bots" ./cmd/bots)
	(cd "$DIR/pg" && as "$PG_BIN/initdb" -D "$DIR/pg/data" -U postgres -A trust --no-sync > "$DIR/pg.log" 2>&1)
	(cd "$DIR/pg" && as "$PG_BIN/pg_ctl" -D "$DIR/pg/data" -w -l "$DIR/pg/log" -o "-p $((PORT + 2)) -h 127.0.0.1 -k $DIR/pg -c fsync=off" start >> "$DIR/pg.log")
	as "$PG_BIN/createdb" -h 127.0.0.1 -p $((PORT + 2)) -U postgres godseed
	printf 'SEED=%q SPEED=%q LIMITS=%q\n' "$SEED" "$SPEED" "$LIMITS" > "$DIR/run.env"
	world
	if [ "$BOTS" -gt 0 ]; then
		nohup "$DIR/bots" -url "ws://127.0.0.1:$PORT/v1/ws" -n "$BOTS" -think "$THINK" -ramp 5s -quiet > "$DIR/bots.log" 2>&1 < /dev/null &
		echo $! > "$DIR/bots.pid"
	fi
	echo "world open: ws://127.0.0.1:$PORT/v1/ws (seed $SEED, speed $SPEED, $BOTS bots) in $DIR"
	;;
restart)
	if [ "${1:-}" = "-kill" ]; then end world KILL; else end world TERM; fi
	world && echo "world open again"
	;;
admin) curl -fsS --noproxy '*' -XPOST -d "${2:-}" "http://127.0.0.1:$((PORT + 1))/admin/$1"; echo ;;
status) for p in world bots; do if alive $p; then echo "$p runs"; else echo "$p is off"; fi; done ;;
log) tail -n "${1:-20}" "$DIR/world.log" ;;
stop)
	end bots TERM; end world TERM
	if [ -d "$DIR/pg/data" ]; then (cd "$DIR/pg" && as "$PG_BIN/pg_ctl" -D "$DIR/pg/data" -m immediate stop > /dev/null 2>&1) || true; fi
	case "$DIR" in /tmp/*) rm -rf "$DIR" ;; *) echo "left $DIR where it is" ;; esac
	echo "stopped"
	;;
*) sed -n 2,15p "$0"; exit 2 ;;
esac
