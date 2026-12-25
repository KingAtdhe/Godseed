extends SceneTree
## Proof that Godot 4.3's own WebSocketPeer speaks PROTOCOL.md: signs in, founds a city, reads a compressed map,
## loses the connection and resumes. Also the shortest example of a client.
##   godot --headless --path <any project> -s server/tools/godot_smoke.gd -- ws://127.0.0.1:7400/v1/ws

var url := "ws://127.0.0.1:7400/v1/ws"
var ws: WebSocketPeer
var next_id := 0
var last_push := 0
var answers := {}
var me := {}
var cities := {}
var packed := 0          # compressed frames read


func _init() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		url = OS.get_cmdline_user_args()[0]
	_run.call_deferred()


func _open() -> bool:
	ws = WebSocketPeer.new()
	ws.inbound_buffer_size = 1 << 20
	ws.max_queued_packets = 4096
	ws.supported_protocols = ["godseed.v1"]
	ws.connect_to_url(url)
	for i in 200:
		ws.poll()
		if ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			return true
		await create_timer(0.02).timeout
	return false


func _read() -> void:
	ws.poll()
	while ws.get_available_packet_count() > 0:
		var b := ws.get_packet()
		if not ws.was_string_packet():
			b = b.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
			packed += 1
		var m: Dictionary = JSON.parse_string(b.get_string_from_utf8())
		if not m.has("t"):
			answers[int(m["id"])] = m
			continue
		last_push = int(m["s"])
		match m["t"]:
			"me":
				me.merge(m["d"], true)
			"map":
				for c in m["d"].get("chunks", []):
					for x in c.get("cities", []):
						cities[int(x["i"])] = x


func ask(cmd: String, d := {}) -> Dictionary:
	next_id += 1
	var id := next_id
	ws.send_text(JSON.stringify({"id": id, "t": cmd, "k": "godot-%d-%d" % [Time.get_ticks_usec(), id], "d": d}))
	for i in 300:
		_read()
		if answers.has(id):
			return answers[id]
		await create_timer(0.02).timeout
	return {"ok": false, "err": {"code": "no answer"}}


func _fail(what: String, a = null) -> void:
	printerr("SMOKE FAILED: ", what, " ", a)
	quit(1)


func _run() -> void:
	if not await _open():
		return _fail("no connection")
	var hi := await ask("hello", {"v": 1, "register": true})
	if not hi["ok"]:
		return _fail("hello", hi)
	var w: Dictionary = hi["d"]
	var name := "Godot %d" % (randi() % 100000)
	var j := await ask("join", {"name": name, "domain": "tide"})
	if not j["ok"]:
		return _fail("join", j)
	var q := int(j["d"]["q"])
	var r := int(j["d"]["r"])
	var chunk := ((r + 256) >> 5) * 17 + ((q + 256) >> 5)
	await ask("sub", {"chunks": [chunk]})
	var t := await ask("train", {"type": "Militia", "n": 2})
	if not t["ok"] or me.get("who", {}).get("name", "") != name or not cities.has(int(w["account"])) or packed == 0:
		return _fail("state", [t, me, cities.size(), packed])
	# lose the line and come back
	ws = null
	if not await _open():
		return _fail("no second connection")
	var back := await ask("hello", {"v": 1, "token": w["token"], "resume": {"session": w["session"], "seq": last_push}})
	if not back["ok"] or not back["d"]["resumed"]:
		return _fail("resume", back)
	var c := await ask("collect")
	if not c["ok"]:
		return _fail("collect", c)
	print("SMOKE OK: %s at (%d, %d), %d cities in sight, %d compressed frames, push %d" % [name, q, r, cities.size(), packed, last_push])
	quit()
