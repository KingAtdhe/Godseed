extends Node
## The online world as the phone knows it (autoload "Online"): the connection to the world server (server/PROTOCOL.md), the player's own
## state, and what is seen of the others. The server decides everything; this only sends wishes and keeps what it was told.
## CONTRACT between the two halves of the client (producer, 25 Dec 2026). `scripts/net/` and the screens fill it, the map view
## (`scripts/world/online_map.gd`) reads it. Add to it freely; do not rename what stands here.
##
## Everything stands still (no polling, no socket) until a screen calls start() or found(). Numbers inside `me`, `chunks` and `others`
## are as Godot's JSON gives them, that is floats: int(x) before they are a key or a text. Ids used as keys here are ints.

signal status_changed                      # status
signal me_changed(sections: PackedStringArray)   # which parts of `me` are new
signal chunk_changed(c: int)               # chunks[c] is new or different
signal marches_changed                     # others[] or me.marches
signal march_lost(id: int)
signal pushed(kind: String, d: Dictionary) # done, stage, home, march, relief, mail, chat, alliance, season ... as they come
signal refused(code: String, command: String)    # a command the server did not take, after its text was shown
signal land_ready                          # `land` is there (or a new season's)
signal chat_changed(channel: String)       # lines["world"] or lines["ally"]

enum {OFF, CONNECTING, SIGNED_IN, RECONNECTING, REPLACED, UPDATE_NEEDED}

const PROTOCOL := 1
const SUB := "godseed.v1"
const HANDSHAKE := 8.0        # s to reach the server
const PATIENCE := 10.0        # s for an answer: then the same wish again, then the line counts as dead
const WISH_LIFE := 20.0       # s a wish made while the line is down may wait for it
const KEEP_LIFE := 600.0      # s a wish that was sent and never answered is asked about again
const WAITS := [0.5, 1.0, 2.0, 4.0, 8.0, 15.0]
const MAX_CHUNKS := 36
const SHELF := 140            # chunks kept after they left the screen
const LINES := 200
## Commands that only look: no key, and nothing is lost when they are not asked again.
const READS := ["hello", "join", "me", "time", "token", "season", "sub", "overview", "find", "city", "mail_list", "chat_history", "chat_world",
		"blocked", "alliance_list", "alliance_info", "account_delete"]
## The server's limits [a second, at once] by group, a little under them: what comes too fast waits here instead of being refused.
const PACE := {"": [11.0, 34.0], "march": [0.95, 7.0], "chat": [0.48, 4.0], "find": [0.95, 4.0], "overview": [0.19, 2.0], "join": [0.19, 4.0],
		"sub": [4.5, 12.0], "alliance": [0.95, 7.0], "report": [0.048, 2.0]}

var status := OFF
var account := 0
var has_city := false
var me := {}                 # sections of the push `me`, each replaced whole
var land: OnlineLand         # the unchanging land: tiles, sites (null until it is there)
var chunks := {}             # chunk number -> {"v": int, "cities": {id: city}, "sites": {site id: [left, back]}}
var others := {}             # march id -> march of somebody else, as sent
var season := {}
var speed := 1.0             # world seconds a second (a test world may run faster)
var lines := {"world": [], "ally": []}      # chat, oldest first
var blocked := {}            # player id -> name, once asked for (ask_blocked)
var names := {}              # player id -> name, as met
var url := ""                # the world this phone is talking to
var problem := ""            # why there is no connection, as an error code or "no_answer", "deleted", "restart"; "" = none
var retry_at := 0            # ticks: when the next try starts
var lost_at := 0             # ticks: since when the line is down (0 = it is up)
var stats := {"in": 0, "out": 0, "packed": 0, "resumed": 0, "fresh": 0, "replayed": 0, "resent": 0, "faults": 0}      # for the probes

var _ws: WebSocketPeer
var _open := false           # the socket is up
var _said := false           # hello was sent on it
var _dial_at := 0
var _next_id := 0
var _hello_id := 0
var _wait: Array = []        # wishes not yet sent, or sent on a line that broke: {t, k, d, cb, quiet, born, sent, tries}
var _asked := {}             # request id -> wish
var _buckets := {}
var _token := ""
var _token_until := 0        # ticks
var _session := ""
var _seq := 0
var _fails := 0
var _offset := 0.0           # world ms = ticks * speed + offset
var _clocked := false
var _register := false
var _join := {}              # {name, domain, cb} while a city is being founded
var _shelf := {}             # chunks that left the screen, by number
var _watching := PackedInt32Array()
var _sub_dirty := false
var _chat := ""              # the channel on the screen
var _paused_at := 0
var _land_busy := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)


# ------------------------------------------------------------------------------------------------------ starting and stopping

## Is there a world to go to at all?
func available() -> bool:
	return OnlineAccount.url() != ""


## Has this phone an account there?
func known() -> bool:
	return OnlineAccount.secret(OnlineAccount.url()) != ""


## Signs in with this phone's account. False when it has none (then the first visit asks for a name: found()).
func start() -> bool:
	_new_world(OnlineAccount.url())
	if url == "" or OnlineAccount.secret(url) == "":
		return false
	_register = false
	_begin()
	return true


## Founds a city: makes an account when this phone has none, then asks for the place. `answer`: (ok, d, code).
func found(player_name: String, domain: String, answer: Callable) -> void:
	_new_world(OnlineAccount.url())      # (a new address forgets everything, so the wish comes after it)
	_join = {"name": player_name, "domain": domain, "cb": answer}
	if status == SIGNED_IN:
		_send_join()
		return
	if url == "":
		_end_join(false, {}, "offline")
		return
	_register = OnlineAccount.secret(url) == ""
	_begin()


## Away from the online world (back to the title). The account stays on the phone.
func stop() -> void:
	_shut(1000)
	_forget_all()
	problem = ""
	_set_status(OFF)
	set_process(false)


## After another phone took over (REPLACED), or a problem: here again.
func again() -> void:
	problem = ""
	_fails = 0
	_register = _register and OnlineAccount.secret(url) == ""
	_begin()


func _new_world(u: String) -> void:
	if u != url:
		stop()
		land = null
	url = u


func _begin() -> void:
	set_process(true)
	if status in [SIGNED_IN, CONNECTING] and _ws != null:
		return
	_set_status(CONNECTING if me.is_empty() else RECONNECTING)
	_dial()


func _forget_all() -> void:
	me = {}
	chunks = {}
	others = {}
	season = {}
	lines = {"world": [], "ally": []}
	blocked = {}
	names = {}
	account = 0
	has_city = false
	_shelf = {}
	_watching = PackedInt32Array()
	_wait = []
	_asked = {}
	_buckets = {}
	_token = ""
	_session = ""
	_seq = 0
	_fails = 0
	_clocked = false
	_join = {}
	_register = false
	_chat = ""
	lost_at = 0
	retry_at = 0


func _set_status(s: int) -> void:
	if s == status:
		return
	status = s
	if s in [RECONNECTING, CONNECTING]:
		if lost_at == 0:
			lost_at = Time.get_ticks_msec()
	else:
		lost_at = 0
	status_changed.emit()


# ------------------------------------------------------------------------------------------------------ world time

## World time now, in ms, from the server's clock only.
func now() -> int:
	return int(Time.get_ticks_msec() * speed + _offset) if _clocked else 0


## Seconds of real life until a moment of the world (never below 0): what a timer shows. In a test world that runs faster the clock runs
## faster too, so this is in the world's own seconds.
func left(at: Variant) -> float:
	return maxf(0.0, (float(at) - now()) / 1000.0)


## Every message carries the world's time, late by its journey: the latest it can be is the truest. An answer is always fresh; a
## push may have waited for us (resume), so it never turns the clock back.
func _set_clock(ts: float, answer: bool, sure := false) -> void:
	if ts <= 0.0:
		return
	var o := ts - Time.get_ticks_msec() * speed
	if not _clocked or sure or o > _offset:
		_offset = o
	elif answer:
		_offset = o if _offset - o > 2000.0 * speed else lerpf(_offset, o, 0.05)
	_clocked = true


# ------------------------------------------------------------------------------------------------------ asking

## Sends a command. `answer` gets (ok: bool, d: Dictionary, code: String). Commands that spend get their key and are sent again after a lost line.
## `quiet`: the caller shows the refusal itself.
func ask(command: String, d := {}, answer := Callable(), quiet := false) -> void:
	var w := {"t": command, "k": "" if command in READS else new_key(), "d": d, "cb": answer, "quiet": quiet, "born": Time.get_ticks_msec(), "sent": 0, "tries": 0}
	if status not in [SIGNED_IN, RECONNECTING]:
		_finish(w, false, {}, "offline")
		return
	_wait.append(w)
	if status == SIGNED_IN:
		_flush()


static func new_key() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()


func _group(t: String) -> String:
	if t.begins_with("alliance_") or t.begins_with("help_"):
		return "alliance"
	if t in ["chat_history", "chat_world", "city"]:
		return "find"
	return t if PACE.has(t) else ""


## Is there room for one more of this kind now?
func _room(t: String, take: bool) -> bool:
	var at := Time.get_ticks_msec()
	var ok := true
	for g in ([""] if _group(t) == "" else ["", _group(t)]):
		if not _buckets.has(g):
			_buckets[g] = [PACE[g][1], at]
		var b: Array = _buckets[g]
		b[0] = minf(PACE[g][1], b[0] + (at - b[1]) / 1000.0 * PACE[g][0])
		b[1] = at
		ok = ok and b[0] >= 1.0
	if ok and take:
		for g in ([""] if _group(t) == "" else ["", _group(t)]):
			_buckets[g][0] -= 1.0
	return ok


## Sends what waits, in order; a kind that has to slow down does not hold up the others.
func _flush() -> void:
	if status != SIGNED_IN or _ws == null:
		return
	if _sub_dirty and _room("sub", false):
		_sub_dirty = false
		_send_sub()
	var full := {}
	var i := 0
	while i < _wait.size():
		var w: Dictionary = _wait[i]
		var g := _group(w["t"])
		if full.has(g) or not _room(w["t"], true):
			full[g] = true
			if g == "":
				return
			i += 1
			continue
		_wait.remove_at(i)
		_send(w)


func _send(w: Dictionary) -> void:
	_next_id += 1
	w["sent"] = Time.get_ticks_msec()
	w["tries"] += 1
	_asked[_next_id] = w
	var m := {"id": _next_id, "t": w["t"], "d": w["d"]}
	if w["k"] != "":
		m["k"] = w["k"]
	_put(m)


func _put(m: Dictionary) -> void:
	var s := JSON.stringify(m)
	stats["out"] += s.length()
	_ws.send_text(s)


func _finish(w: Dictionary, ok: bool, d: Dictionary, code: String) -> void:
	if w.get("over", false):
		return
	w["over"] = true
	var cb: Callable = w["cb"]
	if not ok and not w["quiet"]:
		refused.emit(code, w["t"])
	if cb.is_valid():
		cb.call(ok, d, code)


## An answer that does not come: the same wish again under its old key, then the line counts as dead.
func _look_for_answers() -> void:
	var t := Time.get_ticks_msec()
	for id in _asked.keys():
		var w: Dictionary = _asked[id]
		if w.get("over", false):
			_asked.erase(id)
		elif t - int(w["sent"]) > PATIENCE * 1000.0:
			if int(w["tries"]) % 2 == 0:
				_lost(-1)
				return
			stats["resent"] += 1
			_send(w)      # (the old number stays in _asked: whichever is answered first counts)
			_asked.erase(id)
	for w in _wait.duplicate():
		var life := KEEP_LIFE if int(w["sent"]) > 0 else WISH_LIFE
		if t - int(w["born"]) > life * 1000.0:
			_wait.erase(w)
			_finish(w, false, {}, "no_answer" if int(w["sent"]) > 0 else "offline")


# ------------------------------------------------------------------------------------------------------ the line

func _dial() -> void:
	_shut(1000)
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 1 << 20
	_ws.outbound_buffer_size = 1 << 17
	_ws.max_queued_packets = 4096
	_ws.supported_protocols = [SUB]
	_ws.handshake_headers = []
	_ws.heartbeat_interval = 15.0      # a line that died without a word is noticed
	_dial_at = Time.get_ticks_msec()
	retry_at = 0
	var err := _ws.connect_to_url(url, TLSOptions.client() if url.begins_with("wss://") else null)
	if err != OK:
		_lost(-1)


func _shut(code: int) -> void:
	if _ws != null:
		if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			_ws.close(code)
			_ws.poll()
		_ws = null
	_open = false
	_said = false


func _process(_delta: float) -> void:
	if _ws == null:
		if retry_at > 0 and Time.get_ticks_msec() >= retry_at:
			_dial()
		_look_for_answers()
		return
	_ws.poll()
	match _ws.get_ready_state():
		WebSocketPeer.STATE_CONNECTING:
			if Time.get_ticks_msec() - _dial_at > HANDSHAKE * 1000.0:
				_lost(-1)
		WebSocketPeer.STATE_OPEN:
			if not _said:
				_open = true
				_hello()
			_read()
			if _ws == null:
				return
			if status == SIGNED_IN:
				if _token_until > 0 and Time.get_ticks_msec() > _token_until:
					_token_until = 0
					ask("token", {}, _on_token, true)
				_flush()
			elif Time.get_ticks_msec() - _dial_at > (HANDSHAKE + PATIENCE) * 1000.0:
				_lost(-1)
				return
			_look_for_answers()
		WebSocketPeer.STATE_CLOSED:
			_read()      # what came before the farewell
			if _ws != null:
				_lost(_ws.get_close_code())


## The line is gone. What was asked and not answered waits to be asked again.
func _lost(code: int) -> void:
	var was := status
	_shut(1000)
	if status in [OFF, UPDATE_NEEDED]:
		_drop_wishes()
		return
	var ids := _asked.keys()
	ids.sort()
	var back: Array = []
	for id in ids:
		var w: Dictionary = _asked[id]
		if not w.get("over", false) and w["t"] != "hello":
			w["tries"] = 0
			back.append(w)
	_asked = {}
	_wait = back + _wait
	match code:
		4002:
			_drop_wishes()
			_set_status(REPLACED)
			return
		4003:
			problem = "banned"
			_drop_wishes()
			_set_status(OFF)
			return
		4006:
			OnlineAccount.forget(url)
			for w in _wait:      # the farewell can overtake the answer
				if w["t"] == "account_delete":
					_finish(w, true, {}, "")
			_forget_all()
			problem = "deleted"
			_set_status(OFF)
			return
		4007:
			_drop_wishes()
			_set_status(UPDATE_NEEDED)
			return
	if was == SIGNED_IN:
		_fails = 0
	problem = "restart" if code == 1012 else "no_answer"
	var wait: float = WAITS[mini(_fails, WAITS.size() - 1)]
	if code == 1012:
		wait = maxf(wait, 1.0)
	elif code == 4005:
		wait = maxf(wait, 5.0)
	_fails += 1
	retry_at = Time.get_ticks_msec() + int(wait * randf_range(0.85, 1.2) * 1000.0)
	if was == SIGNED_IN:
		_set_status(RECONNECTING)
	else:
		status_changed.emit()      # the next try, or a new reason


func _drop_wishes() -> void:
	var all := _wait + _asked.values()
	_wait = []
	_asked = {}
	for w in all:
		_finish(w, false, {}, "offline")
	_end_join(false, {}, "offline")


func _hello() -> void:
	_said = true
	var d := {"v": PROTOCOL}
	if _token != "":
		d["token"] = _token
		if _session != "":
			d["resume"] = {"session": _session, "seq": _seq}
	elif OnlineAccount.secret(url) != "":
		d["device"] = OnlineAccount.secret(url)
	elif _register:
		d["register"] = true
	else:
		problem = "sign_in"
		_shut(1000)
		_set_status(OFF)
		return
	_next_id += 1
	_hello_id = _next_id
	_put({"id": _hello_id, "t": "hello", "d": d})


func _read() -> void:
	while _ws != null and _ws.get_available_packet_count() > 0:
		var b := _ws.get_packet()
		stats["in"] += b.size()
		if not _ws.was_string_packet():
			b = b.decompress_dynamic(8 << 20, FileAccess.COMPRESSION_GZIP)
			stats["packed"] += 1
		var m: Variant = JSON.parse_string(b.get_string_from_utf8())
		if not m is Dictionary:
			stats["faults"] += 1
			continue
		if m.has("t"):
			_push(m)
		elif int(m.get("id", 0)) == _hello_id:
			_welcome(m)
		else:
			_answer(m)


func _answer(m: Dictionary) -> void:
	var id := int(m.get("id", 0))
	_set_clock(float(m.get("ts", 0.0)), true)
	if not _asked.has(id):
		return
	var w: Dictionary = _asked[id]
	_asked.erase(id)
	if m.get("ok", false):
		if m.get("replay", false):
			stats["replayed"] += 1
		var d: Variant = m.get("d", {})
		_finish(w, true, d if d is Dictionary else {}, "")
		return
	var code := String(m.get("err", {}).get("code", "internal"))
	if code == "rate_limited" and int(w["tries"]) < 4:      # our count was off: it waits its turn again
		var g := _group(w["t"])
		_buckets[g] = [0.0, Time.get_ticks_msec()]
		_wait.push_front(w)
		return
	_finish(w, false, {}, code)


# ------------------------------------------------------------------------------------------------------ signing in

func _welcome(m: Dictionary) -> void:
	_hello_id = 0
	if not m.get("ok", false):
		_not_welcome(String(m.get("err", {}).get("code", "internal")), String(m.get("err", {}).get("msg", "")))
		return
	var d: Dictionary = m["d"]
	if d.has("device"):      # the account itself: written down before anything else
		if not OnlineAccount.keep(url, String(d["device"])):
			problem = "no_room"
			_shut(1000)
			_set_status(OFF)
			_end_join(false, {}, "no_room")
			return
		_register = false
	speed = float(d.get("speed", 1.0))
	_set_clock(float(d.get("world", 0.0)), true, true)
	account = int(d["account"])
	_token = String(d["token"])
	_token_until = Time.get_ticks_msec() + maxi(60000, int(float(d["expires"]) * 1000.0 - float(d.get("real", 0.0))) - 300000)
	_session = String(d["session"])
	season = d.get("season", {})
	has_city = bool(d.get("player", false))
	_fails = 0
	problem = ""
	retry_at = 0
	if d.get("resumed", false):
		stats["resumed"] += 1
	else:      # everything comes anew; what stands on the screen stays until it is replaced
		stats["fresh"] += 1
		_seq = 0
		_shelf = {}
		for c in chunks:
			chunks[c]["v"] = 0
		if not others.is_empty():
			var ids := others.keys()
			others = {}
			for id in ids:
				march_lost.emit(id)
			marches_changed.emit()
		_sub_dirty = not _watching.is_empty()
	_get_land(String(d.get("land", "")))
	_set_status(SIGNED_IN)
	pushed.emit("season", season)
	if not _join.is_empty():
		if has_city:      # the join had arrived, only its answer was lost
			_end_join(true, {}, "")
		else:
			_send_join()
	if _chat != "" and has_city and not d.get("resumed", false):
		var c := _chat
		_chat = ""
		open_chat(c)
	_flush()


func _not_welcome(code: String, words: String) -> void:
	if code in ["token_expired", "sign_in"] and _token != "":      # the hour is over, or the server has a new key: the phone's own secret
		_token = ""
		_shut(1000)
		_dial()
		return
	for w in _wait:      # the account is gone, and that was the wish: only the answer was lost
		if w["t"] == "account_delete" and code == "sign_in":
			OnlineAccount.forget(url)
			_finish(w, true, {}, "")
			_forget_all()
			_shut(1000)
			problem = "deleted"
			_set_status(OFF)
			return
	problem = code
	match code:
		"version":
			_drop_wishes()
			_shut(1000)
			_set_status(UPDATE_NEEDED)
		"rate_limited", "unavailable", "internal":
			_lost(4005)
			problem = code
			status_changed.emit()
		_:
			if code == "banned":
				season = {"banned": words}      # the day it ends
			_drop_wishes()
			_shut(1000)
			_set_status(OFF)


func _on_token(ok: bool, d: Dictionary, _code: String) -> void:
	if ok:
		_token = String(d["token"])
		_token_until = Time.get_ticks_msec() + 55 * 60000


func _send_join() -> void:
	ask("join", {"name": _join["name"], "domain": _join["domain"]}, _on_join, true)


func _on_join(ok: bool, d: Dictionary, code: String) -> void:
	if ok or code == "have_player":
		has_city = true
		if not ok:
			ask("me", {}, func(o: bool, x: Dictionary, _c: String): if o: _take_me(x), true)
		_end_join(true, d, "")
	else:
		_end_join(false, d, code)


func _end_join(ok: bool, d: Dictionary, code: String) -> void:
	if _join.is_empty():
		return
	var cb: Callable = _join["cb"]
	_join = {}
	if cb.is_valid():
		cb.call(ok, d, code)


# ------------------------------------------------------------------------------------------------------ what the server says by itself

func _push(m: Dictionary) -> void:
	var s := int(m.get("s", 0))
	if s <= _seq:
		return
	if s != _seq + 1:
		stats["faults"] += 1
	_seq = s
	_set_clock(float(m.get("ts", 0.0)), false)
	var kind := String(m["t"])
	var d: Dictionary = m["d"] if m.get("d") is Dictionary else {}
	match kind:
		"me":
			_take_me(d)
		"map":
			_take_map(d)
		"clock":
			speed = float(d.get("speed", speed))
			_set_clock(float(d.get("world", 0.0)), true, true)
			pushed.emit(kind, d)
		"season":
			season = d
			pushed.emit(kind, d)
		"chat":
			_add_line(d)
			pushed.emit(kind, d)
		"alliance":
			lines["ally"] = []
			chat_changed.emit("ally")
			pushed.emit(kind, d)
		_:
			pushed.emit(kind, d)


func _take_me(d: Dictionary) -> void:
	for k in d:
		me[k] = d[k]
	has_city = has_city or me.has("who")
	me_changed.emit(PackedStringArray(d.keys()))
	if d.has("marches"):
		marches_changed.emit()


func _take_map(d: Dictionary) -> void:
	for c in d.get("chunks", []):
		var n := int(c["c"])
		var v := int(c["v"])
		if c.get("full", false) or not chunks.has(n):
			if not c.get("full", false):
				_again_chunk(n)
				continue
			chunks[n] = {"v": v, "cities": {}, "sites": {}}
		elif int(chunks[n]["v"]) != v - 1:      # a change on top of one we never saw
			stats["faults"] += 1
			_again_chunk(n)
			continue
		var k: Dictionary = chunks[n]
		k["v"] = v
		for id in c.get("gone", []):
			k["cities"].erase(int(id))
		for x in c.get("cities", []):
			k["cities"][int(x["i"])] = x
		for x in c.get("sites", []):
			if float(x[2]) <= 0.0 and _whole(int(x[0]), int(x[1])):
				k["sites"].erase(int(x[0]))
			else:
				k["sites"][int(x[0])] = [int(x[1]), int(x[2])]
		if _watching.has(n):
			chunk_changed.emit(n)
	for x in d.get("marches", []):
		others[int(x["i"])] = x
	for id in d.get("lost", []):
		if others.erase(int(id)):
			march_lost.emit(int(id))
	if d.has("marches") or d.has("lost"):
		marches_changed.emit()


## A site that is as it was made: a full field, a lair that stands ([id, 0, 0]).
func _whole(id: int, left_: int) -> bool:
	if land == null:
		return left_ == 0
	var s := land.site(id)
	return s.get("kind", "") != "node" or left_ >= OnlineLand.field_size(int(s["level"]))


# ------------------------------------------------------------------------------------------------------ the map's chunks

## The map tells which chunks are on the screen (at most 36, nearest first); the rest is let go.
func watch(numbers: PackedInt32Array) -> void:
	var want := numbers.slice(0, MAX_CHUNKS)
	var same := want.size() == _watching.size()
	for c in want:
		same = same and _watching.has(c)
	if same:
		return
	for c in chunks.keys():
		if not want.has(c):
			_shelf[c] = chunks[c]
			chunks.erase(c)
	_watching = want
	for c in want:
		if not chunks.has(c) and _shelf.has(c):
			chunks[c] = _shelf[c]
			_shelf.erase(c)
			chunk_changed.emit(c)
	while _shelf.size() > SHELF:
		_shelf.erase(_shelf.keys()[0])
	_sub_dirty = true
	_flush()


func _send_sub() -> void:
	var have := {}
	for c in _watching:
		if chunks.has(c) and int(chunks[c]["v"]) > 0:
			have[str(c)] = int(chunks[c]["v"])
	ask("sub", {"chunks": Array(_watching), "have": have}, Callable(), true)


## This chunk from the start: out of the list and in again.
func _again_chunk(n: int) -> void:
	if not _watching.has(n):
		return
	var rest := Array(_watching)
	rest.erase(n)
	ask("sub", {"chunks": rest}, Callable(), true)
	if chunks.has(n):
		chunks[n]["v"] = 0
	_sub_dirty = true


## A city by its id among what is on the screen (or was a moment ago); {} when it is not known here.
func city_of(id: int) -> Dictionary:
	for box in [chunks, _shelf]:
		for c in box:
			if box[c]["cities"].has(id):
				return box[c]["cities"][id]
	return {}


## A player's name by id, "" while it is not known: then the world is asked once, and `marches_changed` tells when it is there.
func name_of(id: int) -> String:
	if id == account:
		return String(me.get("who", {}).get("name", ""))
	var c := city_of(id)
	if not c.is_empty():
		names[id] = String(c["n"])
	if names.has(id):
		return names[id]
	names[id] = ""
	ask("city", {"city": id}, func(ok: bool, d: Dictionary, _code: String):
		if ok:
			names[id] = String(d["n"])
			marches_changed.emit(), true)
	return ""


## [left, back] of a field or lair; back = the world time it is there again (0 = it is there).
func site_state(id: int) -> Array:
	if land == null or id < 0 or id >= land.sites.size():
		return [0, 0]
	var s := land.site(id)
	var c := OnlineLand.chunk_of(s["q"], s["r"])
	for box in [chunks, _shelf]:
		if box.has(c) and box[c]["sites"].has(id):
			var st: Array = box[c]["sites"][id]
			if int(st[1]) == 0 or int(st[1]) > now():
				return st
	return [OnlineLand.field_size(int(s["level"])) if s["kind"] == "node" else 0, 0]


## A march's place now in tiles as floats (axial q, r), by the protocol's rule for paths.
func march_at(m: Dictionary) -> Vector2:
	var p: Array = m.get("p", [])
	var n := p.size() / 3
	if n == 0:
		return Vector2.ZERO
	var last := Vector2(float(p[n * 3 - 3]), float(p[n * 3 - 2]))
	var s := float(m.get("s", 0.0))
	var e := float(m.get("e", 0.0))
	if String(m.get("ph", "")) in ["work", "camp"] or e <= s:
		return last
	var at := float(p[n * 3 - 1]) * clampf((now() - s) / (e - s), 0.0, 1.0)
	for i in range(1, n):
		var c1 := float(p[i * 3 + 2])
		if at <= c1:
			var c0 := float(p[i * 3 - 1])
			var a := Vector2(float(p[i * 3 - 3]), float(p[i * 3 - 2]))
			var b := Vector2(float(p[i * 3]), float(p[i * 3 + 1]))
			return a.lerp(b, (at - c0) / (c1 - c0) if c1 > c0 else 1.0)
	return last


## One of mine, or somebody else's in sight; {} when there is none of that number.
func march_of(id: int) -> Dictionary:
	for m in me.get("marches", []):
		if int(m["i"]) == id:
			return m
	return others.get(id, {})


# ------------------------------------------------------------------------------------------------------ the land

func _get_land(h: String) -> void:
	if h == "" or (land != null and land.hash == h) or _land_busy:
		return
	var l := OnlineLand.kept(h)
	if l != null:
		land = l
		land_ready.emit()
		return
	_land_busy = true
	var r := _http()
	r.accept_gzip = false
	r.request_completed.connect(func(res: int, code: int, _heads: PackedStringArray, body: PackedByteArray):
		r.queue_free()
		_land_busy = false
		var got := OnlineLand.read(body) if res == HTTPRequest.RESULT_SUCCESS and code == 200 else null
		if got != null and got.hash == h:
			OnlineLand.keep(h, body)
			land = got
			land_ready.emit()
		elif status != OFF:      # once more in a moment
			get_tree().create_timer(3.0, true).timeout.connect(func(): if status != OFF: _get_land(h)))
	if r.request(OnlineAccount.web(url, "/v1/land")) != OK:
		_land_busy = false
		r.queue_free()


func _http() -> HTTPRequest:
	var r := HTTPRequest.new()
	r.timeout = 20.0
	r.body_size_limit = 8 << 20
	add_child(r)
	return r


## What stands at the world's door: is it open, which day is it, how many are there. `answer`: (ok, d). Tells the server nothing.
func look(answer: Callable) -> void:
	var u := OnlineAccount.url()
	if u == "":
		answer.call(false, {})
		return
	var r := _http()
	r.timeout = 8.0
	r.request_completed.connect(func(res: int, code: int, _heads: PackedStringArray, body: PackedByteArray):
		r.queue_free()
		var d: Variant = JSON.parse_string(body.get_string_from_utf8()) if res == HTTPRequest.RESULT_SUCCESS and code == 200 else null
		if answer.is_valid():
			answer.call(d is Dictionary, d if d is Dictionary else {}))
	if r.request(OnlineAccount.web(u, "/v1/info")) != OK:
		r.queue_free()
		answer.call(false, {})


# ------------------------------------------------------------------------------------------------------ chat

func _add_line(d: Dictionary) -> void:
	var c := "world" if String(d.get("c", "world")) == "world" else "ally"
	var l: Array = lines[c]
	if l.any(func(x): return int(x["i"]) == int(d["i"])):
		return
	l.append(d)
	if l.size() > LINES:
		l.pop_front()
	chat_changed.emit(c)


## The chat is on the screen: the last lines, and for the world's channel the new ones as they come.
func open_chat(channel: String) -> void:
	if channel == _chat:
		return
	if _chat == "world":
		ask("chat_world", {"on": false}, Callable(), true)
	_chat = channel
	if channel == "":
		return
	ask("chat_history", {"to": channel}, func(ok: bool, d: Dictionary, _code: String):
		if ok:
			var old: Array = lines[channel]
			lines[channel] = d.get("chat", [])
			for x in old:      # one that came while we asked
				if not lines[channel].is_empty() and int(x["i"]) > int(lines[channel][-1]["i"]):
					lines[channel].append(x)
			chat_changed.emit(channel), true)
	if channel == "world":
		ask("chat_world", {"on": true}, Callable(), true)


func close_chat() -> void:
	open_chat("")


## The players whose lines this one does not want to see.
func ask_blocked(answer := Callable()) -> void:
	ask("blocked", {}, func(ok: bool, d: Dictionary, _code: String):
		if ok:
			blocked = {}
			for k in d.get("blocked", {}):
				blocked[int(k)] = String(d["blocked"][k])
		if answer.is_valid():
			answer.call(ok), true)


func block(player: int, player_name: String, on: bool, answer := Callable()) -> void:
	ask("block" if on else "unblock", {"player": player}, func(ok: bool, _d: Dictionary, _code: String):
		if ok and on:
			blocked[player] = player_name
			for c in lines:
				lines[c] = lines[c].filter(func(x): return int(x["f"]) != player)
				chat_changed.emit(c)
		elif ok:
			blocked.erase(player)
		if answer.is_valid():
			answer.call(ok))


# ------------------------------------------------------------------------------------------------------ my data

## Everything the server holds about this player, as text. `answer`: (ok, json).
func export_data(answer: Callable) -> void:
	if _token == "":
		answer.call(false, "")
		return
	var r := _http()
	r.request_completed.connect(func(res: int, code: int, _heads: PackedStringArray, body: PackedByteArray):
		r.queue_free()
		if answer.is_valid():
			answer.call(res == HTTPRequest.RESULT_SUCCESS and code == 200, body.get_string_from_utf8()))
	if r.request(OnlineAccount.web(url, "/v1/account/export"), ["Authorization: Bearer " + _token]) != OK:
		r.queue_free()
		answer.call(false, "")


## Deletes the account and all that belongs to it, on the server and here. `answer`: (ok).
func delete_account(answer: Callable) -> void:
	ask("account_delete", {"confirm": "DELETE"}, func(ok: bool, _d: Dictionary, _code: String):
		if ok:
			OnlineAccount.forget(url)
		if answer.is_valid():
			answer.call(ok))


# ------------------------------------------------------------------------------------------------------ the phone

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		_shut(1000)
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		_paused_at = Time.get_ticks_msec()
		if _ws != null:
			_ws.poll()
	elif what == NOTIFICATION_APPLICATION_RESUMED and is_processing():
		_paused_at = 0
		if status in [RECONNECTING, CONNECTING]:      # no waiting for the next turn: the player looks at it
			_fails = 0
			if _ws == null:
				_dial()
		elif status == SIGNED_IN:
			# the line may have died while the app slept: a question tells, and it sets the clock (the phone's own stood still)
			ask("time", {}, func(ok: bool, d: Dictionary, _code: String):
				if ok:
					speed = float(d.get("speed", speed))
					_set_clock(float(d["world"]), true, true), true)
			for id in _asked:
				_asked[id]["sent"] = mini(int(_asked[id]["sent"]), Time.get_ticks_msec() - int((PATIENCE - 4.0) * 1000.0))
				_asked[id]["tries"] = 2


## For the probes: the line breaks now, without a farewell, as in a tunnel.
func cut() -> void:
	if _ws == null:
		return
	var w := _ws
	_ws = null
	_open = false
	_said = false
	w.close(-1)
	_lost(-1)
