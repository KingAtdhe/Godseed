extends SceneTree
## The online client against a real world server (server/tools/local_world.sh starts one with its own PostgreSQL and a few bots): found a city, build,
## train, gather, talk, found and join an alliance, lose the line in the middle of a spending order, outlive a crash of the server, resume, a
## second phone, attack a bot after its shield, export and delete. No pictures: online_shots.gd.
##   GODSEED_PORT=7440 godot --headless --path . -s tests/probes/online_probe.gd      (no --fixed-fps: the server's time is real)
## Needs Go and PostgreSQL's programs on this machine. ONLY=words runs the parts that need no server.

const TOOL := "res://server/tools/local_world.sh"
var port := OS.get_environment("GODSEED_PORT") if OS.has_environment("GODSEED_PORT") else "7440"
var on: Node
var ally: Node
var Words: Script
var Rules: Script
var Land: Script
var Acc: Script
var bad := 0
var good := 0
var no: Array = []            # refusals seen: [code, command]
var pushes := {}


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String, more: Variant = "") -> bool:
	if ok:
		good += 1
		print("  ok   ", what)
	else:
		bad += 1
		print("  FAIL ", what, "  ", more)
	return ok


func tool_(args: Array) -> String:
	var out := []
	OS.execute(ProjectSettings.globalize_path(TOOL), args, out, true)
	return "".join(out).strip_edges()


func rest(secs: float, until := Callable()) -> bool:
	var end := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < end:
		if until.is_valid() and until.call():
			return true
		await process_frame
		OS.delay_msec(4)
	return until.is_valid() and until.call()


## Asks and waits: [ok, d, code].
func ask(n: Node, cmd: String, d := {}, secs := 15.0) -> Array:
	var got := []
	n.ask(cmd, d, func(ok: bool, a: Dictionary, code: String): got.append([ok, a, code]))
	await rest(secs, func(): return not got.is_empty())
	return got[0] if not got.is_empty() else [false, {}, "nothing"]


func found(n: Node, name_: String, dm: String) -> Array:
	var got := []
	n.found(name_, dm, func(ok: bool, a: Dictionary, code: String): got.append([ok, a, code]))
	await rest(20.0, func(): return not got.is_empty())
	return got[0] if not got.is_empty() else [false, {}, "nothing"]


func phone(world: String) -> Node:
	OS.set_environment("GODSEED_ONLINE_URL", world)
	var n: Node = load("res://scripts/net/online.gd").new()
	root.add_child(n)
	return n


func _run() -> void:
	await process_frame
	on = root.get_node("Online")
	Words = load("res://scripts/net/online_words.gd")
	Rules = load("res://scripts/net/online_rules.gd")
	Land = load("res://scripts/net/online_land.gd")
	Acc = load("res://scripts/net/online_account.gd")
	on.refused.connect(func(c: String, cmd: String): no.append([c, cmd]))
	on.pushed.connect(func(k: String, d: Dictionary): pushes[k] = d)
	_words()
	if OS.get_environment("ONLY") != "words":
		print(tool_(["stop"]))
		print(tool_(["start", "-seed", "7", "-bots", "6", "-think", "1s"]))
		await _world()
		print(tool_(["stop"]))
	for n in [on, ally]:
		if n != null:
			n.stop()
	print("online_probe: %d ok, %d FAILED" % [good, bad])
	quit(1 if bad else 0)


# ------------------------------------------------------------------------------------------------------ without a server

func _words() -> void:
	print("words and addresses")
	var doc := FileAccess.get_file_as_string("res://server/PROTOCOL.md")
	var miss := []
	for l in doc.substr(doc.find("## 9.")).split("\n"):
		if l.begins_with("| `") and not l.begins_with("| `1"):
			for c in l.get_slice("|", 1).split("`"):
				if c.strip_edges().is_valid_identifier() and not Words.REFUSED.has(c):
					miss.append(c)
	check(miss.is_empty(), "every error code of the protocol has words", miss)
	for e in [["Mira", ""], ["Mi", "x"], ["Mira  Two", "x"], ["Мира", ""], ["Mirа", "x"], ["A-b_c.d", ""], ["-abc", "x"], ["Hi\u2764you", "x"], ["Żółw 7", ""], ["abcdefghijklmnopq", "x"]]:
		check((Words.name_fault(e[0]) == "") == (e[1] == ""), "name rule: %s" % e[0], Words.name_fault(e[0]))
	check(Acc.whole("10.0.0.2:7400") == "ws://10.0.0.2:7400/v1/ws", "a bare address becomes a whole one", Acc.whole("10.0.0.2:7400"))
	check(Acc.whole("https://play.example.org") == "wss://play.example.org/v1/ws", "https becomes wss", Acc.whole("https://play.example.org"))
	check(Acc.web("wss://play.example.org/v1/ws", "/v1/land") == "https://play.example.org/v1/land", "the web address of the same world")
	check(Acc.whole("") == "" and String(ProjectSettings.get_setting("godseed/online/url", "")) == "", "no address in the project: no online world")
	var m := {"i": 1, "ph": "out", "p": [0.0, 0.0, 0.0, 4.0, 0.0, 400.0, 4.0, -2.0, 800.0], "s": 0.0, "e": 0.0}
	check(on.march_at(m) == Vector2(4, -2), "a march with no time left stands at its end")
	check(on.march_at({"p": []}) == Vector2.ZERO, "a march without a path does no harm")


# ------------------------------------------------------------------------------------------------------ with one

func _world() -> void:
	var here := "ws://127.0.0.1:%s" % port
	var there := "ws://localhost:%s" % port      # the same world, but another drawer for the key: another phone's account
	for u in [here, there]:
		Acc.forget(Acc.whole(u))
	OS.set_environment("GODSEED_ONLINE_URL", here)
	print("the door")
	check(on.available() and not on.known() and not on.start(), "an address, no account: nothing starts by itself")
	var seen := []
	on.look(func(ok: bool, d: Dictionary): seen.append([ok, d]))
	await rest(8.0, func(): return not seen.is_empty())
	check(not seen.is_empty() and seen[0][0] and int(seen[0][1]["protocol"]) == 1, "the world answers at its door", seen)
	var tag := str(randi() % 9000 + 1000)
	var j := await found(on, "Probe " + tag, "tide")
	check(j[0], "founded a city", j)
	check(Acc.secret(on.url).length() == 43, "the secret is kept in its own file")
	await rest(15.0, func(): return on.me.has("mail") and on.land != null)
	var want := ["who", "god", "power", "stock", "prod", "levels", "build", "tech", "study", "army", "wounded", "train", "marches", "guests", "incoming", "limits", "ally", "mail"]
	check(want.all(func(k): return on.me.has(k)), "all 18 sections of me", on.me.keys())
	check(on.me["who"]["name"] == "Probe " + tag and on.me["who"]["domain"] == "tide", "my name and god")
	check(on.land.sites.size() > 3000 and on.land.ground(0, 0) != 0 and on.land.tile(300, 0) == 0, "the land", on.land.sites.size())
	check(Land.kept(on.land.hash) != null, "the land is kept on the phone")
	check(absf(on.now() - float(on.season["begin"])) < 3600000.0 and on.now() > 0, "the world's clock")

	print("orders")
	var now: int = on.now()
	var secs: float = Rules.build_secs(on.me, "farm", 2, now)
	var had: int = Rules.have(on.me, "timber", now)
	var b := await ask(on, "build", {"id": "farm"})
	check(b[0] and absf(float(b[1]["end"]) - now - secs * 1000.0) < 900.0, "build: the time the client shows is the server's", [b, secs])
	check(Rules.have(on.me, "timber", on.now()) == had - int(Buildings.build_cost("farm", 2)["timber"]), "build: the price the client shows is the server's")
	check(not Rules.job(on.me, "farm").is_empty() and Rules.build_block(on.me, "farm", on.now()) == "Building", "me shows the job")
	no.clear()
	var x := await ask(on, "build", {"id": "mine"})
	check(not x[0] and x[2] == "locked" and Rules.build_block(on.me, "mine", now) != "", "a locked building is refused, and the client knew", x)
	check(no == [["locked", "build"]], "`refused` tells the screens", no)
	now = on.now()
	secs = Rules.train_secs(on.me, "Militia", now)
	var t := await ask(on, "train", {"type": "Militia", "n": 4})
	var tr: Array = on.me["train"]
	check(t[0] and tr.size() == 1 and absf(float(tr[0]["unit"]) - secs * 1000.0) < 20.0, "train: a troop takes what the client shows", [tr, secs])
	await rest(20.0, func(): return Rules.trained(tr[0], on.now()) >= 1)
	check(Rules.army(on.me, on.now()).get("Militia", 0) >= 7, "troops out of the yard are counted before the server says so", Rules.army(on.me, on.now()))

	print("the map")
	var me_at := Vector2i(int(on.me["who"]["q"]), int(on.me["who"]["r"]))
	on.watch(_around(me_at, 2))
	await rest(6.0, func(): return on.chunks.size() >= 20)
	check(not on.city_of(on.account).is_empty(), "my city stands on the map", on.chunks.size())
	var near: Array = Rules.nearest(on.land, me_at, "node", 1)
	var s: Dictionary = on.land.site(near[0])
	var way: float = on.land.way(me_at, Vector2i(s["q"], s["r"]))
	var units := {"Militia": 4, "Slinger": 2}
	now = on.now()
	var g := await ask(on, "march", {"kind": "gather", "site": near[0], "units": units})
	check(g[0], "a march to a field", g)
	var real: float = (float(g[1].get("end", 0)) - now) / 1000.0
	var guess: float = Rules.walk_secs(on.me, "gather", units, way)
	check(real > 0.0 and absf(guess / real - 1.0) < 0.35, "the way takes about what the composer said (%.1f, %.1f s)" % [guess, real])
	var m: Dictionary = on.march_of(int(g[1]["march"]))
	check(on.march_at(m).distance_to(Vector2(me_at)) < 1.0, "it starts at my city", on.march_at(m))
	await rest(real * 0.5)
	var half: Vector2 = on.march_at(m)
	check(half.distance_to(Vector2(me_at)) > 0.5 and half.distance_to(Vector2(s["q"], s["r"])) > 0.3, "half way it is under way", half)

	print("the line breaks in the middle of an order")
	var before: int = Rules.have(on.me, "grain", on.now())
	var batches: int = (on.me["train"] as Array).size()
	var got := []
	on.ask("train", {"type": "Slinger", "n": 3}, func(ok: bool, _d: Dictionary, c: String): got.append([ok, c]))
	for i in 6:      # the order goes out and is carried out; its answer is not read
		if i == 0:
			on._ws.poll()
		OS.delay_msec(20)
	on.cut()
	check(on.status == on.RECONNECTING, "reconnecting at once")
	await rest(20.0, func(): return not got.is_empty())
	check(got == [[true, ""]] and on.status == on.SIGNED_IN, "the order was answered after all", got)
	check(on.stats["resumed"] == 1, "the session went on where it was", on.stats)
	check(on.stats["replayed"] == 1, "it was asked again under its old key, and not done twice", on.stats)
	check((on.me["train"] as Array).filter(func(k): return k["type"] == "Slinger").size() == 1, "one batch, not two", on.me["train"])
	check(before - Rules.have(on.me, "grain", on.now()) in range(3 * 40, 3 * 40 + 6), "paid once", before - Rules.have(on.me, "grain", on.now()))
	check(batches <= 1, "(the first batch is separate)", batches)

	print("the server crashes and comes back")
	await rest(1.5)      # at most the last second may be missing
	var power := int(on.me["power"])
	var fresh: int = on.stats["fresh"]
	print("  ", tool_(["restart", "-kill"]))
	var c2 := await ask(on, "collect", {}, 30.0)
	check(c2[0], "an order given into the silence arrives", c2)
	check(on.stats["fresh"] == fresh + 1 and on.status == on.SIGNED_IN, "a new session, by the phone's own secret or token", on.stats)
	await rest(3.0)
	check(int(on.me["power"]) >= power and on.me["who"]["name"] == "Probe " + tag, "the city is as it was", [on.me["power"], power])
	check(not on.city_of(on.account).is_empty(), "the map came again")
	check(on.stats["faults"] == 0, "no push was missed or out of order", on.stats)
	var clock: int = on.now()
	var back := false
	for i in 100:
		await process_frame
		back = back or on.now() < clock
		clock = on.now()
	check(not back, "the clock never runs backwards")

	print("a second phone")
	var two := phone(here)
	check(two.start(), "the same account on another phone")
	await rest(10.0, func(): return two.status == two.SIGNED_IN and on.status == on.REPLACED)
	check(on.status == on.REPLACED, "the first one is told", on.status)
	await rest(2.0)
	check(on.status == on.REPLACED and two.status == two.SIGNED_IN, "and does not fight for it")
	on.again()
	await rest(10.0, func(): return on.status == on.SIGNED_IN and two.status == two.REPLACED)
	check(on.status == on.SIGNED_IN and two.status == two.REPLACED, "\"Play here\" takes it back")
	two.stop()
	two.queue_free()

	print("other Keepers")
	ally = phone(there)
	var a1 := await found(ally, "Probe " + tag, "ember")
	check(not a1[0] and a1[2] == "name_taken", "a taken name", a1)
	a1 = await found(ally, "Friend " + tag, "ember")
	check(a1[0], "the second name is good, with the same account", a1)
	OS.set_environment("GODSEED_ONLINE_URL", here)
	await rest(5.0, func(): return ally.me.has("ally"))
	var al := await ask(ally, "alliance_new", {"name": "Probe Pact " + tag, "tag": "P" + tag.left(3), "text": "We test.", "open": false})
	check(al[0], "an alliance", al)
	var l := await ask(on, "alliance_list", {"name": "Probe"})
	check(l[0] and l[1]["alliances"].size() == 1, "it is found by name", l)
	var jn := await ask(on, "alliance_join", {"alliance": int(al[1]["alliance"])})
	check(jn[0] and not jn[1]["joined"], "it asks at the door", jn)
	await rest(5.0, func(): return int(Rules.part(ally.me, "ally").get("asks", 0)) == 1)
	check(int(Rules.part(ally.me, "ally").get("asks", 0)) == 1, "the leader sees one waiting", ally.me["ally"])
	await ask(ally, "alliance_answer", {"player": on.account, "yes": true})
	await rest(5.0, func(): return pushes.has("alliance") and not Rules.part(on.me, "ally").is_empty())
	check(pushes.has("alliance") and not Rules.part(on.me, "ally").is_empty(), "let in", on.me["ally"])
	await ask(on, "build", {"id": "lumbercamp"})
	var end0: float = Rules.job(on.me, "lumbercamp").get("end", 0)
	var h := await ask(on, "help_ask", {"id": "lumbercamp"})
	await rest(5.0, func(): return int(Rules.part(ally.me, "ally").get("help", 0)) > 0)
	var ha := await ask(ally, "help_all")
	check(h[0] and ha[0] and int(ha[1].get("helped", 0)) >= 1, "help asked and given", [h, ha])
	await rest(4.0, func(): return float(Rules.job(on.me, "lumbercamp").get("end", 0)) < end0)
	check(float(Rules.job(on.me, "lumbercamp").get("end", 0)) < end0, "the timer is shorter", end0)

	print("talk")
	on.open_chat("world")
	await rest(3.0)
	await ask(ally, "chat", {"to": "world", "text": "Hello from the probe"})
	await rest(5.0, func(): return on.lines["world"].any(func(q): return int(q["f"]) == ally.account))
	check(on.lines["world"].any(func(q): return q["t"] == "Hello from the probe"), "a line of the world's chat")
	await ask(ally, "chat", {"to": "ally", "text": "Only for us"})
	await rest(5.0, func(): return on.lines["ally"].any(func(q): return q["t"] == "Only for us"))
	check(on.lines["ally"].any(func(q): return q["t"] == "Only for us"), "an alliance line comes while the world's chat is open")
	on.block(ally.account, "Friend", true)
	await rest(3.0, func(): return on.blocked.has(ally.account))
	check(on.lines["world"].all(func(q): return int(q["f"]) != ally.account), "a blocked player's lines go")
	await ask(ally, "chat", {"to": "world", "text": "Can you hear me?"})
	await rest(1.5)
	check(on.lines["world"].all(func(q): return int(q["f"]) != ally.account), "and do not come")
	on.block(ally.account, "Friend", false)
	var rp := await ask(on, "report", {"player": ally.account, "why": "Spam"})
	check(rp[0], "a report", rp)
	on.close_chat()

	print("too fast")
	no.clear()
	var n := [0]
	for i in 14:
		on.ask("city", {"city": ally.account}, func(ok: bool, _d: Dictionary, _c: String): n[0] += 1 if ok else 0)
	await rest(16.0, func(): return n[0] == 14)
	check(n[0] == 14 and no.is_empty(), "fourteen questions at once wait their turn, none is refused", [n, no])

	print("an attack")
	print("  ", tool_(["admin", "speed?x=20000"]))
	await rest(15.0)
	tool_(["admin", "speed?x=1"])
	await rest(1.0)
	check(on.speed == 1.0, "the clock push", on.speed)
	check(not Rules.shielded(on.me, on.now()), "days have passed, the shield is over", [on.season.get("day"), on.now()])
	tool_(["admin", "grant?player=Probe%20" + tag, "Spearmen=40&Ram=6&Slinger=30&grain=50000&faith=2500"])
	var o := await ask(on, "overview")
	var foe := 0
	var best := 9999
	var flat: Array = o[1].get("cities", [])
	for i in range(0, flat.size(), 5):
		var id := int(flat[i])
		if id in [on.account, ally.account]:
			continue
		var d: int = Land.dist(me_at, Vector2i(int(flat[i + 1]), int(flat[i + 2])))
		if d < best:
			best = d
			foe = id
	check(foe > 0, "a bot to fight", flat.size() / 5)
	var sc := await ask(on, "march", {"kind": "scout", "city": foe})
	check(sc[0], "scouts", sc)
	var cap := int(on.me["limits"]["march"])
	var at := await ask(on, "march", {"kind": "attack", "city": foe, "units": {"Spearmen": mini(34, cap - 6), "Ram": 6}})
	check(at[0], "an attack", at)
	tool_(["admin", "speed?x=30"])
	pushes.erase("mail")
	var letters := []
	await rest(30.0, func(): return pushes.has("home") or (pushes.has("mail") and pushes["mail"]["k"] == "attack"))
	var ml := await ask(on, "mail_list")
	letters = ml[1].get("mail", [])
	var kinds: Array = letters.map(func(q): return q["k"])
	check("attack" in kinds and "scout" in kinds, "reports of the scouts and of the battle", kinds)
	for q in letters:
		var head: Array = Words.mail_head(q, on.land)
		check(String(head[0]).length() > 5 and not String(head[0]).contains("%"), "a report in words: " + String(head[0]))
	await rest(30.0, func(): return (on.me["marches"] as Array).is_empty())
	check((on.me["marches"] as Array).is_empty(), "everybody is home")
	tool_(["admin", "speed?x=1"])

	print("my data")
	var ex := []
	on.export_data(func(ok: bool, js: String): ex.append([ok, js]))
	await rest(10.0, func(): return not ex.is_empty())
	check(not ex.is_empty() and ex[0][0] and String(ex[0][1]).contains("Probe " + tag), "everything the world knows about me", ex.size())
	tool_(["admin", "ban?player=Friend%20" + tag + "&hours=1"])
	await rest(10.0, func(): return ally.problem == "banned")
	check(ally.problem == "banned" and ally.status == ally.OFF, "a ban is said and not fought", [ally.problem, ally.status])
	var gone := []
	on.delete_account(func(ok: bool): gone.append(ok))
	await rest(10.0, func(): return on.status == on.OFF)
	check(gone == [true] and on.status == on.OFF and on.problem == "deleted" and not on.known() and on.me.is_empty(), "the account is gone, here and there", [gone, on.status, on.problem])
	var books := tool_(["admin", "speed?x=1"])
	check(books.contains("ok"), "the world still runs", books)


func _around(p: Vector2i, n: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var cx := (p.x + 256) >> 5
	var cy := (p.y + 256) >> 5
	for y in range(maxi(0, cy - n), mini(16, cy + n) + 1):
		for x in range(maxi(0, cx - n), mini(16, cx + n) + 1):
			out.append(y * 17 + x)
	return out
