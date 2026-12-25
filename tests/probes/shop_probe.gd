extends SceneTree
## The shop's rules: what every product gives, once; the Tithe's days; the cap under 18; the pass; what a new realm and a new Age keep.
##   godot --headless --path . -s tests/probes/shop_probe.gd
var g: Node
var st: Node
var bad := 0
const DAY := 86400.0


## Stands in for Google Play: notes what it is told.
class FakePlay extends Object:
	var used := []
	var acked := []
	var asked := []
	func buy(id): asked.append(id)
	func consume(t): used.append(t)
	func acknowledge(t): acked.append(t)
	func restore(): pass
	func start(_ids): pass


func _initialize() -> void:
	_run.call_deferred()


func _is(what: String, a, b) -> void:
	if a == b:
		print("  ok  %s" % what)
	else:
		bad += 1
		print("FAIL  %s: %s, should be %s" % [what, a, b])


func _clear() -> void:
	for k in {"adult": 1, "owned": [], "wears": {}, "trail_on": "", "builder_until": 0.0, "tithe": {"from": 0.0, "days": 0, "paid": 0},
			"season_pass": {}, "bought_ichor": 0, "ledger": [], "prices": {}}:
		st.set(k, {"adult": 1, "owned": [], "wears": {}, "trail_on": "", "builder_until": 0.0, "tithe": {"from": 0.0, "days": 0, "paid": 0},
			"season_pass": {}, "bought_ichor": 0, "ledger": [], "prices": {}}[k])
	g._reset()
	g.tut = -1
	g.playing = true
	g.ichor = 0
	g.clock = 10000.0      # past the first hour and its third builder


func _buy(id: String) -> String:
	var why: String = st.buy(id)
	if why == "":
		await create_timer(0.5).timeout
	return why


func _run() -> void:
	await process_frame
	g = root.get_node("Game")
	st = root.get_node("Store")
	_clear()
	_is("a debug build sells tests", st.mode(), "test")
	print("-- Ichor")
	for id in st.PACKS:
		var was: int = g.ichor
		await _buy(id)
		_is(id, g.ichor - was, st.PRODUCTS[id]["ichor"])
	_is("all of it counts as bought", st.bought_ichor, g.ichor)
	_clear()
	g.ichor = 100
	await _buy("ichor_80")
	_is("won and bought", [g.ichor, st.bought_ichor], [180, 80])
	g.ichor -= 90
	st.spent()
	_is("the won part is spent first", st.bought_ichor, 80)
	g.ichor -= 50
	st.spent()
	_is("then the bought one", st.bought_ichor, 40)
	g.new_game("tide") if g.new_game.get_argument_count() > 0 else g.new_game()
	_is("a new realm starts with the bought rest", g.ichor, 40 + int(_fresh()))
	print("-- no power for money")
	for id in st.PRODUCTS:
		_clear()
		var r0: Dictionary = g.resources.duplicate()
		var a0: Dictionary = g.army.duplicate()
		var v0 := [g.sigils, g.faith_total, g.relics]
		await _buy(id)
		if g.resources != r0 or g.army != a0 or [g.sigils, g.faith_total, g.relics] != v0:
			_is(id + " gives no troops, resources, Faith or Sigils", false, true)
	print("-- twice")
	_clear()
	_is("Starter Pact", await _buy("starter_pact"), "")
	_is("only once", await _buy("starter_pact"), "Yours already")
	_is("500 Ichor, the banner, the builder", [g.ichor, st.has("banner:founder"), st.extra_builder(), g.builders()], [500, true, true, 2])
	st._grant("ichor_80", "same")
	st._grant("ichor_80", "same")
	_is("the same purchase twice", g.ichor, 580)
	_is("one tap, then another", [st.buy("ichor_80"), st.buy("ichor_80")], ["", "One purchase at a time."])
	await create_timer(0.5).timeout
	print("-- Tithe")
	_clear()
	await _buy("temple_tithe")
	_is("100 on the first day", [g.ichor, st.tithe_on(), st.extra_builder()], [100, true, true])
	st.pay_tithe()
	_is("not twice a day", g.ichor, 100)
	st.tithe["from"] -= 4 * DAY
	st.pay_tithe()
	_is("four days away", g.ichor, 500)
	await _buy("temple_tithe")
	_is("a second month is added", int(st.tithe["days"]), 60)
	st.tithe["from"] -= 200 * DAY
	st.pay_tithe()
	_is("never more than was bought", [g.ichor, st.tithe_on(), g.builders()], [6000, false, 1 if g.day > 7 else g.builders()])
	print("-- under 18")
	_clear()
	st.adult = 0
	_is("49.99", await _buy("ichor_6000"), "")
	_is("99.99 more", await _buy("ichor_13000"), "Under 18, the shop closes at 50 euros a month.")
	_is("even 0.99", await _buy("ichor_80"), "Under 18, the shop closes at 50 euros a month.")
	st.ledger[0]["at"] -= 32 * DAY
	_is("next month", await _buy("ichor_80"), "")
	print("-- looks")
	_clear()
	await _buy("look_tide")
	_is("bought and worn", [st.has("look:tide"), Skins.on.get("tide", false), st.blocked("look_tide")], [true, true, "Yours already"])
	st.wear("tide", false)
	_is("taken off", Skins.on.get("tide", false), false)
	st.wear("ember", true)
	_is("not bought, not worn", Skins.on.get("ember", false), false)
	await _buy("looks_all")
	_is("all five", [st.has("look:ember"), st.has("look:aurum"), st.blocked("looks_all"), st.blocked("look_umbra")], [true, true, "Yours already", "Yours already"])
	g.ichor = 250
	_is("a trail costs more", st.buy_look("trail:petals", 300) != "", true)
	_is("a banner", [st.buy_look("banner:rose", 200), g.ichor, st.has("banner:rose")], ["", 50, true])
	print("-- Season Pass")
	_clear()
	g.pass_points = 1050
	_is("ten free gifts", g.pass_open().size(), 10)
	await _buy("season_pass")
	_is("bought late: both sides", g.pass_open().size(), 20)
	for o in g.pass_open():
		g.take_pass(o[0], o[1])
	_is("taken", [g.pass_open().size(), g.ichor, st.has("banner:pilgrim"), st.has("trail:stars")], [0, 3 * 10 + 7 * 40, true, true])
	g.take_pass(1, false)
	g.take_pass(20, true)
	_is("not again, not ahead", [g.ichor, st.has("banner:vigil")], [310, false])
	g.pass_points = 1150
	var had: int = g.ichor
	g.new_season()
	_is("a new Age: open gifts come first", g.ichor >= had + 40, true)
	_is("then the pass is over", [st.season_pass, g.pass_points, g.pass_open().size(), st.blocked("season_pass")], [{}, 0, 0, ""])
	print("-- kept on the phone")
	_clear()
	await _buy("look_umbra")
	st.owned = []
	st.ledger = []
	st._load()
	_is("read back", [st.has("look:umbra"), st.ledger.size()], [true, 1])
	print("-- Google Play")
	_clear()
	var play := FakePlay.new()
	st._play = play
	st._on_products('{"ichor_450":"4,99 €","look_ember":"4,99 €","season_pass":"9,99 €"}')
	_is("Google's price", [st.mode(), st.price("ichor_450")], ["real", "4,99 €"])
	_is("a product Google does not know", st.blocked("ichor_80") != "", true)
	_is("asked", [st.buy("ichor_450"), play.asked, g.ichor], ["", ["ichor_450"], 0])
	st._on_purchases('[{"id":"ichor_450","token":"t1","acknowledged":false}]')
	_is("paid: given and used up", [g.ichor, play.used], [450, ["t1"]])
	st._on_purchases('[{"id":"ichor_450","token":"t1","acknowledged":false}]')
	_is("found again: told again, not given again", [g.ichor, play.used], [450, ["t1", "t1"]])
	st._on_purchases('[{"id":"look_ember","token":"t2","acknowledged":false}]')
	_is("a look is acknowledged", [st.has("look:ember"), play.acked], [true, ["t2"]])
	st.owned = []
	st.ledger = []
	st._on_purchases('[{"id":"look_ember","token":"t2","acknowledged":true}]')
	_is("a new phone gets the look back", [st.has("look:ember"), g.ichor], [true, 450])
	st._on_purchases('[{"id":"nonsense","token":"t9"}]')
	st._on_purchases('[{"id":"season_pass","token":"p1","acknowledged":false}]')
	st.season_pass = {}      # the Age ended without a network: Google still holds it as owned
	st._on_purchases('[{"id":"season_pass","token":"p1","acknowledged":true}]')
	_is("an old Age's pass is used up later", [st.season_pass, play.used.has("p1")], [{}, true])
	g.playing = false
	st._on_purchases('[{"id":"ichor_450","token":"t3","acknowledged":false}]')
	_is("no realm open: waits", [g.ichor, play.used.has("t3")], [450, false])
	g.playing = true
	st.realm_open()
	_is("a realm opens: comes", [g.ichor, play.used.has("t3")], [900, true])
	st.buy("ichor_450")
	st._on_failed(1, "")
	_is("changed his mind: the shop is free again", st.buy("ichor_450"), "")
	st._play = null
	play.free()
	_clear()
	st.save()
	print("shop probe: %s" % ("pass" if bad == 0 else "%d FAILED" % bad))
	quit(bad)


func _fresh() -> int:
	return 0
