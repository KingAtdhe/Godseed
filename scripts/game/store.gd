extends Node
## What the player buys and owns (autoload "Store"; the rules are the GDD's "Monetization and fair play"): money buys time,
## convenience and looks, never troops, resources, Faith, Sigils or powers, and no paid chance: every price shows all it gives.
## Kept in its own file (PATH), apart from the realm: a new realm or a new Age keeps what was paid for.
##   real     the "PlayStore" plugin (addons/play_store: Google Play Billing) knows the products: Google's price and payment
##   test     a debug build without them: everything can be tried, nothing is charged, the shop says so
##   closed   a release build that cannot reach Google Play: the offers stay shut
## A purchase is granted and written down before Google is told that it was delivered (consume / acknowledge): one that was
## cut short is found again at the next start (_found). Checked on the phone only: with the server (GDD "Technology") every
## purchase token has to be validated there as well.

signal changed
signal bought(id: String, words: String)
signal failed(why: String)

const PATH := "user://purchases.dat"
const PLUGIN := "PlayStore"
const DAY := 86400.0
const TEEN_CAP := 50.0             # EUR a calendar month for players under 18
const TITHE_DAYS := 30
const TITHE_ICHOR := 100
const COLLECT_EVERY := 15.0        # seconds: the Tithe's collectors, while the game is open

## Play product id -> price in the EU (what Play is to be set to; Play's own price is shown when it answers), what it gives.
## "keep": bought once and kept (acknowledged); the rest is used up and can be bought again (consumed).
const PRODUCTS := {
	"ichor_80": {"eur": 0.99, "ichor": 80},
	"ichor_450": {"eur": 4.99, "ichor": 450},
	"ichor_1000": {"eur": 9.99, "ichor": 1000},
	"ichor_2200": {"eur": 19.99, "ichor": 2200},
	"ichor_6000": {"eur": 49.99, "ichor": 6000},
	"ichor_13000": {"eur": 99.99, "ichor": 13000},
	"starter_pact": {"eur": 1.99, "ichor": 500, "keep": true, "name": "Starter Pact"},
	"temple_tithe": {"eur": 4.99, "name": "Temple Tithe"},
	"season_pass": {"eur": 9.99, "keep": true, "name": "Season Pass"},
	"look_ember": {"eur": 4.99, "keep": true, "look": "ember"},
	"look_tide": {"eur": 4.99, "keep": true, "look": "tide"},
	"look_verdant": {"eur": 4.99, "keep": true, "look": "verdant"},
	"look_umbra": {"eur": 4.99, "keep": true, "look": "umbra"},
	"look_aurum": {"eur": 4.99, "keep": true, "look": "aurum"},
	"looks_all": {"eur": 14.99, "keep": true, "look": "all", "name": "All five looks"},
}
const PACKS := ["ichor_80", "ichor_450", "ichor_1000", "ichor_2200", "ichor_6000", "ichor_13000"]
## Looks for Ichor: banners (the cloth over the city and on the marches) and trails behind the marches (Trails).
const BANNERS := {"rose": ["Rose gold", 200], "obsidian": ["Obsidian", 200], "ivory": ["Ivory", 200],
		"founder": ["Founder's copper", 0], "pilgrim": ["Pilgrim's sun", 0], "vigil": ["Vigil blue", 0]}
const BANNER_COL := {"rose": Color(0.86, 0.46, 0.42), "obsidian": Color(0.09, 0.08, 0.11), "ivory": Color(0.92, 0.87, 0.74),
		"founder": Color(0.72, 0.36, 0.14), "pilgrim": Color(0.96, 0.62, 0.10), "vigil": Color(0.12, 0.22, 0.50)}

var adult := -1                    # -1 not asked, 0 under 18, 1 grown up
var owned := []                    # "look:ember", "banner:rose", "trail:petals", "starter_pact"
var wears := {}                    # domain -> true: the looks put on
var trail_on := ""
var builder_until := 0.0           # unix time the Starter Pact's second builder leaves
var tithe := {"from": 0.0, "days": 0, "paid": 0}   # days bought in all since `from`, days paid out
var season_pass := {}              # {token}: the Season Pass of the running Age
var bought_ichor := 0              # paid Ichor not yet spent (what was earned is spent first); a new realm starts with it
var ledger := []                   # [{id, token, at, eur}] newest last
var prices := {}                   # id -> Google's own price text
var _play: Object
var _busy := ""
var _t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load()
	if Engine.has_singleton(PLUGIN):
		_play = Engine.get_singleton(PLUGIN)
		_play.connect("products", _on_products)
		_play.connect("purchases", _on_purchases)
		_play.connect("failed", _on_failed)
		_play.start(",".join(PRODUCTS.keys()))


func _process(delta: float) -> void:
	_t += delta
	if _t < COLLECT_EVERY:
		return
	_t = 0.0
	if not Game.playing or Game.tut >= 0:
		return
	pay_tithe()
	if tithe_on():
		for id in Game.buildings.keys():
			Game.collect(id, false)


## The phone comes back to the game: a payment finished elsewhere (a card confirmed in the bank's app) is fetched.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and _play:
		_play.restore()


# ------------------------------------------------------------------------------------------------- prices, rules

func mode() -> String:
	if not prices.is_empty():
		return "real"
	return "test" if OS.is_debug_build() else "closed"


func price(id: String) -> String:
	if prices.has(id):
		return prices[id]
	return euro(PRODUCTS[id]["eur"])


static func euro(v: float) -> String:
	return "€%.2f" % v if TranslationServer.get_locale().begins_with("en") else Lang.num("%.2f" % v) + "\u00a0€"


## What `n` Ichor is worth in money, at the pack most players buy.
static func ichor_worth(n: int) -> String:
	return euro(n * 4.99 / 450.0)


func has(what: String) -> bool:
	return owned.has(what)


## Euro spent this calendar month (for the cap under 18).
func month_spent() -> float:
	var now := Time.get_datetime_dict_from_system()
	var sum := 0.0
	for e in ledger:
		var d := Time.get_datetime_dict_from_unix_time(int(e["at"]))
		if d["year"] == now["year"] and d["month"] == now["month"]:
			sum += float(e["eur"])
	return sum


## "" when `id` can be bought now, else why not.
func blocked(id: String) -> String:
	if not PRODUCTS.has(id):
		return "This offer is not open."
	var p: Dictionary = PRODUCTS[id]
	if p.get("look", "") == "all" and Skins.DEFS.keys().all(func(d): return has("look:" + d)):
		return "Yours already"
	if p.has("look") and has("look:" + String(p["look"])):
		return "Yours already"
	if id == "starter_pact" and has(id):
		return "Yours already"
	if id == "season_pass" and not season_pass.is_empty():
		return "Yours already"
	if mode() == "closed" or (mode() == "real" and not prices.has(id)):
		return "Google Play does not answer. Try again later."
	if adult == 0 and month_spent() + float(p["eur"]) > TEEN_CAP + 0.001:
		return "Under 18, the shop closes at 50 euros a month."
	return ""


## Starts the purchase. "" when it is under way (`bought` or `failed` follows).
func buy(id: String) -> String:
	var why := blocked(id)
	if why != "":
		return why
	if _busy != "":
		return "One purchase at a time."
	_busy = id
	if mode() == "real":
		_play.buy(id)
	else:
		_test.call_deferred(id)
	return ""


func _test(id: String) -> void:
	await get_tree().create_timer(0.3).timeout
	_grant(id, "test-%d-%d" % [int(Time.get_unix_time_from_system() * 1000.0), ledger.size()])


# ------------------------------------------------------------------------------------------------- giving

## Gives a paid purchase once (by its token) and writes it down.
func _grant(id: String, token: String, paid := true) -> void:
	_busy = ""
	if ledger.any(func(e): return e["token"] == token):
		return
	var p: Dictionary = PRODUCTS[id]
	var now := Time.get_unix_time_from_system()
	ledger.append({"id": id, "token": token, "at": now, "eur": float(p["eur"]) if paid else 0.0})
	if int(p.get("ichor", 0)) > 0:
		bought_ichor = mini(bought_ichor, Game.ichor) + int(p["ichor"])
		Game.add({"ichor": int(p["ichor"])}, "shop")
	match id:
		"starter_pact":
			_own(id)
			_own("banner:founder")
			builder_until = maxf(now, now + (8 - Game.day) * DAY if Game.season <= 1 else now) + 7.0 * DAY
		"temple_tithe":
			if not tithe_on():
				tithe = {"from": now, "days": 0, "paid": 0}
			tithe["days"] = int(tithe["days"]) + TITHE_DAYS
			pay_tithe()
		"season_pass":
			season_pass = {"token": token}
	if p.has("look"):
		for d in (Skins.DEFS.keys() if p["look"] == "all" else [p["look"]]):
			_own("look:" + d)
			wears[d] = true
		Skins.on = wears
	save()
	if Game.playing:
		Game.save_game()
	changed.emit()
	Game.changed.emit()
	bought.emit(id, title(id))


## Something won or bought to keep (the Season Pass gives some).
func own(what: String) -> void:
	_own(what)
	save()
	changed.emit()


func _own(what: String) -> void:
	if not owned.has(what):
		owned.append(what)


## The name of a product, in the player's language.
static func title(id: String) -> String:
	var p: Dictionary = PRODUCTS[id]
	if p.has("name"):
		return Lang.t(p["name"])
	if p.has("look"):
		return Lang.t(Skins.DEFS[p["look"]]["name"])
	return Lang.f("%d Ichor", int(p["ichor"]))


## Buys a banner or a trail with Ichor. "" when done.
func buy_look(what: String, cost: int) -> String:
	if has(what):
		return "Yours already"
	if Game.ichor < cost:
		return Lang.f("Needs %d Ichor.", cost)
	Game.ichor -= cost
	spent()
	_own(what)
	save()
	Game.save_game()
	Game.changed.emit()
	changed.emit()
	return ""


## Ichor was spent: the earned part goes first, the paid part is what is left at most.
func spent() -> void:
	if bought_ichor > Game.ichor:
		bought_ichor = maxi(0, Game.ichor)
		save()


## Puts a god's look on or off.
func wear(domain: String, on: bool) -> void:
	wears[domain] = on and has("look:" + domain)
	Skins.on = wears
	save()
	changed.emit()


func set_trail(id: String) -> void:
	trail_on = id if id == "" or has("trail:" + id) else ""
	save()
	changed.emit()


# ------------------------------------------------------------------------------------------------- the Tithe, the Pact

func tithe_on() -> bool:
	return tithe_left() > 0.0


## Seconds the Temple Tithe still runs.
func tithe_left() -> float:
	return maxf(0.0, float(tithe["from"]) + int(tithe["days"]) * DAY - Time.get_unix_time_from_system())


## The Tithe's Ichor for every day begun and not paid yet, by mail: a day away is not lost, and never more than was bought.
func pay_tithe() -> int:
	if int(tithe["paid"]) >= int(tithe["days"]) or not Game.playing:
		return 0
	var due := clampi(int((Time.get_unix_time_from_system() - float(tithe["from"])) / DAY) + 1, 0, int(tithe["days"])) - int(tithe["paid"])
	if due <= 0:
		return 0
	tithe["paid"] = int(tithe["paid"]) + due
	var n := due * TITHE_ICHOR
	bought_ichor = mini(bought_ichor, Game.ichor) + n
	Game.add({"ichor": n}, "shop")
	Game.send_mail(Lang.k("The Temple Tithe"), Lang.k("The temple has sent %d Ichor. It is in your stock already.", n))
	save()
	Game.save_game()
	return n


## The second builder of the Pact or the Tithe.
func extra_builder() -> bool:
	return tithe_on() or Time.get_unix_time_from_system() < builder_until


## The Age ends: its Season Pass is used up and the next one can be bought.
func end_pass() -> void:
	if season_pass.is_empty():
		return
	if _play and not String(season_pass["token"]).begins_with("test"):
		_play.consume(String(season_pass["token"]))
	season_pass = {}
	save()


# ------------------------------------------------------------------------------------------------- Google Play

func _on_products(json: String) -> void:      # {id: "4,99 €"}
	var d = JSON.parse_string(json)
	if d is Dictionary and not (d as Dictionary).is_empty():
		prices = d
		changed.emit()


## Paid purchases, just made or found at the start: [{id, token, acknowledged}] (pending ones do not come here).
func _on_purchases(json: String) -> void:
	var list = JSON.parse_string(json)
	if not list is Array:
		return
	for p in list:
		var id := String(p.get("id", ""))
		var token := String(p.get("token", ""))
		if not PRODUCTS.has(id) or token == "":
			continue
		if ledger.any(func(e): return e["token"] == token):
			if id == "season_pass" and String(season_pass.get("token", "")) != token:
				_play.consume(token)     # a past Age's pass that could not be used up then (no network): else no new one could be bought
			else:
				_deliver(id, token, bool(p.get("acknowledged", false)))
			continue
		if bool(p.get("acknowledged", false)):
			_restore(id, token)      # bought on another phone or before a new install: the look, not the Ichor again
			continue
		if not Game.playing:
			_wait.append(p)          # paid Ichor needs a realm to go to: given when one is open
			continue
		_grant(id, token)
		_deliver(id, token, false)
	_busy = ""


var _wait := []

## A realm was opened: what was paid for before that comes now.
func realm_open() -> void:
	var w := _wait
	_wait = []
	if not w.is_empty():
		_on_purchases(JSON.stringify(w))
	pay_tithe()


func _deliver(id: String, token: String, done: bool) -> void:
	if _play == null:
		return
	if not PRODUCTS[id].get("keep", false):
		_play.consume(token)
	elif not done:
		_play.acknowledge(token)


func _restore(id: String, token: String) -> void:
	ledger.append({"id": id, "token": token, "at": Time.get_unix_time_from_system(), "eur": 0.0})
	var p: Dictionary = PRODUCTS[id]
	if p.has("look"):
		for d in (Skins.DEFS.keys() if p["look"] == "all" else [p["look"]]):
			_own("look:" + d)
	elif id == "starter_pact":
		_own(id)
		_own("banner:founder")
	elif id == "season_pass":
		season_pass = {"token": token}
	save()
	changed.emit()


func _on_failed(code: int, _why: String) -> void:
	var was := _busy
	_busy = ""
	if was == "" or code == 1:       # nothing was being bought, or the player changed his mind
		changed.emit()
		return
	failed.emit("Your card is being checked. What you bought comes as soon as it is paid." if code == -100 else
			"The purchase did not go through. Nothing was charged.")


func can_restore() -> bool:
	return _play != null


func restore() -> void:
	if _play:
		_play.restore()


# ------------------------------------------------------------------------------------------------- the file

const KEPT := ["adult", "owned", "wears", "trail_on", "builder_until", "tithe", "season_pass", "bought_ichor", "ledger"]

func save() -> void:
	var d := {}
	for k in KEPT:
		d[k] = get(k)
	var f := FileAccess.open(PATH + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("purchases not saved: %s" % FileAccess.get_open_error())
		return
	f.store_buffer(var_to_bytes(d))
	f.close()
	var dir := DirAccess.open("user://")
	if FileAccess.file_exists(PATH):
		dir.copy(PATH, PATH + ".old")
	dir.rename(PATH + ".tmp", PATH)


func _load() -> void:
	for p in [PATH, PATH + ".old"]:
		if not FileAccess.file_exists(p):
			continue
		var d = bytes_to_var(FileAccess.get_file_as_bytes(p))
		if d is Dictionary:
			for k in KEPT:
				if d.has(k) and typeof(d[k]) == typeof(get(k)):
					set(k, d[k])
			break
	Skins.on = wears
