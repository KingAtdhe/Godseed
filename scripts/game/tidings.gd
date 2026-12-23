class_name Tidings
## The day's tidings (19 Dec 2026, design): one short choice a day, a letter with buttons, from a pool of 24 (a merchant,
## a lost champion, a festival, a plague, a fallen star, deserters, a Hollow nest...). Each answer costs or gives
## something, a day-long mood (a small boon or bane), troops, or wakes a map event (a Hollow wave, a caravan, a
## wandering Behemoth) that the world map's own site panels then show. Left unanswered for a day, a letter's "default"
## answer happens (the plague takes its toll). The pool turns: the least-seen tidings come first, counted over every
## Age, so each Age opens with ones the player has not had yet.
## Also the first hour's free speed-up: in the first Age's first hour, each time every builder and the research are
## busy, a 5-minute speed-up comes by mail (at most FREE_MAX, one per FREE_EVERY).
## More tidings (21 Dec 2026) in TidingsMore.POOL: ones for one Age, one god or the war, and answers that come back
## days later ("later"); all() reads both pools.
## State: g.saga["tidings"] (Saga.fresh/fix/carry). This script must not name the autoload: rules take the state as `g`.

const FIRST_AT := [25 * 60, 47 * 60]   # the first Age's first hour: two tidings in its quiet stretches (pacing_sim FIRST_HOUR)
const EVERY_MIN := 24 * 3600     # 20-28 h brought Sanctum 25 four days early (pacing_sim); about 45 an Age now
const EVERY_MAX := 32 * 3600
const LASTS := 86400               # a letter can be answered this long; then its default (if any) happens
const MOOD_SECS := 12 * 3600
const FREE_MAX := 8
const FREE_EVERY := 240
const FREE_FROM := 1200            # the first 20 minutes have no waits (three builders); after that they do
const FREE_UNTIL := 3600.0

## id -> {title, text, from (first day), map (needs the map events' days), opts: [{b, done, pay, get, mood, troops,
## lose, take, spawn, odds, fail, default}]}. Amounts of grain/timber/stone/ore/faith are per Sanctum level.
const POOL := {
	"merchant": {"title": "A merchant from the far coast", "text": "A merchant with a string of mules asks to trade at your gate. He wants Timber and pays in Stone, and he says he knows a fair price when he sees one.",
		"opts": [{"b": "Trade Timber for Stone", "pay": {"timber": 300}, "get": {"stone": 150}, "done": "The mules leave lighter, and your quarry yard is fuller."},
				{"b": "Send him on", "done": "The merchant shrugs and takes the coast road."}]},
	"lost_champion": {"title": "A champion, lost", "text": "A wounded champion of a fallen city limps to your gate. She asks for bread, a bed and a week. She says she can pay you back in her own coin.",
		"opts": [{"b": "Shelter her", "pay": {"grain": 200}, "get": {"sigils": 6}, "done": "She leaves at dawn, healed, and leaves her seal behind: Sigils for your champions."},
				{"b": "Close the gate", "done": "She limps on. Your watchmen do not look at each other."}]},
	"festival": {"title": "The harvest festival", "text": "The farmers want a festival. They will dance either way, but they would dance harder with your Grain on the tables.",
		"opts": [{"b": "Pay for the feast", "pay": {"grain": 400}, "mood": {"production": 1.15}, "done": "The feast is loud and long. For half a day your fields and camps make 15% more."},
				{"b": "Tax the fair", "get": {"grain": 150}, "mood": {"train_speed": 0.9}, "done": "The tax is paid, and the barracks sulk: for half a day troops train 10% slower."}]},
	"plague": {"title": "Sickness in the barracks", "text": "A fever runs through the barracks. The healers can stop it, if they have Grain for broth and the sick are kept apart. Left alone, it will take some of your troops.",
		"opts": [{"b": "Pay the healers", "pay": {"grain": 250}, "done": "The fever breaks. Nobody died."},
				{"b": "Let it run its course", "lose": 0.03, "default": true, "done": "The fever burns out, and takes some of your troops with it."}]},
	"meteor": {"title": "A star fell", "text": "A star fell in the hills last night. It is still warm. The miners want to dig it out; the priests want to leave it where the sky put it.",
		"opts": [{"b": "Dig it out", "pay": {"timber": 250}, "get": {"ore": 150, "relics": 6}, "done": "The star is iron all through. Ore for the forge, and Relics in the core."},
				{"b": "Leave it as a sign", "mood": {"faith": 1.2}, "done": "Pilgrims come to see it: for half a day every source of Faith pays 20% more."}]},
	"deserters": {"title": "A deserter army", "text": "A company of deserters camps in sight of your walls. Their captain says they are tired of fighting for lords who never paid them. They would fight for you, for bread.",
		"opts": [{"b": "Take them in", "pay": {"grain": 150}, "troops": 3, "done": "The deserters swear to your banner. Your army is larger."},
				{"b": "Turn them away", "done": "They break camp before dawn. Someone else will feed them."}]},
	"nest": {"title": "A Hollow nest found", "text": "Hunters found a Hollow nest about to hatch. If you stir it now, the Hollow pour out over a whole stretch of land: harder lairs, but richer ones. Or you can burn it quietly while it is small.", "map": true,
		"opts": [{"b": "Stir the nest", "spawn": "wave", "done": "The nest bursts. A Hollow wave floods a stretch of the island: lairs there fight harder and pay more."},
				{"b": "Burn it while small", "pay": {"timber": 150}, "get": {"faith": 30}, "done": "The nest burns. The priests call it a good deed, and Faith follows."}]},
	"lost_caravan": {"title": "A lost caravan", "text": "A caravan lost its way in the night and the Hollow are on its trail. Its master begs for an escort and promises a share of the goods.", "map": true,
		"opts": [{"b": "Send an escort", "spawn": "save", "done": "The caravan waits at a field for your march. Find it on the world map."},
				{"b": "Leave it to luck", "done": "Nobody hears of the caravan again."}]},
	"pilgrims": {"title": "Pilgrims at the gate", "text": "Pilgrims on the road to the Godwell ask for food and a roof for the night. They have nothing to pay with but prayers.",
		"opts": [{"b": "Feed them", "pay": {"grain": 150}, "get": {"faith": 40}, "done": "They pray all night, loudly. Your god hears every word."},
				{"b": "Keep the gate shut", "done": "The pilgrims sleep on the road and pray for someone else."}]},
	"smith": {"title": "A wandering smith", "text": "A smith with a cart of tools offers a day's work at your forges. He wants paying in Ore, and he says your blades will thank you.",
		"opts": [{"b": "Hire him for a day", "pay": {"ore": 80}, "mood": {"attack": 1.08}, "done": "The blades ring sharper: for half a day your troops strike 8% harder."},
				{"b": "We have smiths", "done": "The smith rolls his cart on to the next town."}]},
	"flood": {"title": "The river rises", "text": "The river is rising after the rains. Levees of Stone would hold it. Without them it will take the low granaries.",
		"opts": [{"b": "Build levees", "pay": {"stone": 150}, "done": "The levees hold. The river goes back to its bed."},
				{"b": "Let the river take its share", "take": {"grain": 300}, "default": true, "done": "The water takes the low granaries and the Grain in them."}]},
	"bandits": {"title": "Bandits on the road", "text": "Bandits hold the timber road and stop every cart. Your garrison could clear them out, or you could pay them to move on.",
		"opts": [{"b": "Send the garrison", "odds": 0.6, "get": {"timber": 200}, "done": "The bandits run, and leave their loot behind.",
					"fail": {"lose": 0.02, "done": "The bandits were more than the scouts said. Your garrison comes back smaller."}},
				{"b": "Pay them off", "pay": {"grain": 150}, "done": "The bandits take the Grain and the road is open again."}]},
	"oracle": {"title": "An oracle at the well", "text": "An old woman at the well says she can see how long things will take, and make them shorter, for a little Faith.",
		"opts": [{"b": "Pay for a reading", "pay": {"faith": 80}, "get": {"h1": 1}, "done": "She looks at your builders and laughs. You get a one-hour speed-up."},
				{"b": "Send her away", "done": "She leaves, still laughing."}]},
	"tracks": {"title": "Behemoth tracks", "text": "Herders found tracks as wide as a hut. Something huge passed in the night. You could follow it, or hide the herds and wait.", "map": true,
		"opts": [{"b": "Follow the tracks", "spawn": "wander", "done": "Your scouts found it: a Behemoth stands at a lair for a few hours. Find it on the world map."},
				{"b": "Hide the herds", "mood": {"production": 1.05}, "done": "The herds stay safe and fat: for half a day your fields and camps make 5% more."}]},
	"envoy": {"title": "An envoy asks for passage", "text": "An envoy of %s asks to cross your lands with a column of carts. They offer Grain for the right, and swear the carts hold nothing but goods.", "rival": true,
		"opts": [{"b": "Let them pass", "get": {"grain": 150}, "mood": {"defence": 1.05}, "done": "The carts roll through. Your captains count soldiers among the drivers: for half a day your troops take 5% more damage."},
				{"b": "Search the carts", "odds": 0.5, "get": {"ore": 150, "sigils": 4}, "done": "Under the cloth: weapons. You keep them, and the envoy leaves without a word.",
					"fail": {"done": "Grain, nothing but Grain. The envoy leaves offended."}}]},
	"scholars": {"title": "Scholars from the ruins", "text": "Scholars ask for money to dig in an old ruin outside your walls. They are sure there is something down there. Scholars are always sure.",
		"opts": [{"b": "Fund the dig", "pay": {"timber": 200}, "get": {"relics": 10}, "done": "They found it: old gear, rusted but whole. Relics for your forge."},
				{"b": "Not this year", "done": "The scholars go to dig somewhere else."}]},
	"drought": {"title": "A dry summer", "text": "No rain for weeks. Wells lined with Stone would keep the fields green; without them the harvest will be thin for a while.",
		"opts": [{"b": "Dig wells", "pay": {"stone": 150}, "done": "The wells are deep and the water is sweet. The fields stay green."},
				{"b": "Ration and wait", "mood": {"production": 0.85}, "default": true, "done": "The fields wilt: for half a day they make 15% less."}]},
	"tournament": {"title": "A champions' tournament", "text": "Champions from all over the island want to hold a tournament in your city. Hosting is costly, but the winner's seal is worth having.",
		"opts": [{"b": "Host the tournament", "pay": {"grain": 200, "timber": 100}, "get": {"sigils": 5}, "mood": {"attack": 1.05}, "done": "Three days of jousting. Sigils for your champions, and your troops strike 5% harder for half a day."},
				{"b": "Decline politely", "done": "The tournament goes to another city."}]},
	"fog": {"title": "A Hollow fog", "text": "A grey fog creeps out of the lairs. Inside it, the Hollow feel no pain. Beacons fed with Faith would burn it off.",
		"opts": [{"b": "Light the beacons", "pay": {"faith": 25}, "done": "The beacons burn all night. By morning the fog is gone."},
				{"b": "Wait it out", "mood": {"defence": 1.08}, "default": true, "done": "The fog stays for half a day: your troops take 8% more damage in it."}]},
	"relic_market": {"title": "A relic in the market", "text": "A trader is selling a relic in the market: a helm that he swears was worn by a god's champion. He wants Ore for it.",
		"opts": [{"b": "Buy the relic", "pay": {"ore": 100}, "get": {"relics": 12}, "done": "The helm is real. The forge will make something of it."},
				{"b": "It is a fake", "done": "Perhaps. You will never know."}]},
	"omen": {"title": "Two moons", "text": "Two moons rose last night. The priests want a vigil; the people want a holiday. Both want Grain.",
		"opts": [{"b": "Hold a vigil", "pay": {"grain": 120}, "mood": {"faith": 1.15}, "done": "The vigil lasts until dawn: for half a day Faith pays 15% more."},
				{"b": "Declare a holiday", "pay": {"grain": 120}, "mood": {"build_speed": 1.1}, "done": "Rested builders work harder: for half a day they build 10% faster."}]},
	"refugees": {"title": "Refugees from the west", "text": "Families from a burned city ask to settle by your walls. They are hungry, but they know how to work a field.",
		"opts": [{"b": "Take them in", "pay": {"grain": 350}, "mood": {"production": 1.1}, "done": "They work hard: for half a day your fields and camps make 10% more."},
				{"b": "Point them to the alliances", "done": "They walk on, to cities richer than yours."}]},
	"scouts": {"title": "Rival scouts caught", "text": "Your watch caught scouts of %s mapping your walls. Their alliance will pay to have them back. Or you could let them go, and let them tell what they saw.", "rival": true,
		"opts": [{"b": "Ask a ransom", "get": {"timber": 120, "stone": 50}, "done": "The ransom came in carts, with a cold letter."},
				{"b": "Show them the walls and let them go", "mood": {"defence": 0.95}, "done": "They saw strong walls and they will say so: for half a day your troops take 5% less damage."}]},
	"cartographer": {"title": "A cartographer's maps", "text": "A cartographer offers maps of the island's back roads, drawn by her own feet. With them your marches would find the short ways.",
		"opts": [{"b": "Buy her maps", "pay": {"timber": 150}, "mood": {"march": 1.15}, "done": "The maps are good: for half a day your marches move 15% faster."},
				{"b": "We know the roads", "done": "She rolls up her maps and sells them to someone else."}]},
}


static func fresh() -> Dictionary:
	return {"next": 0, "count": {}, "mood": {}, "free": 0, "free_next": 0, "last": "", "later": []}


static var _all := {}


## Every tiding: POOL and TidingsMore.POOL.
static func all() -> Dictionary:
	if _all.is_empty():
		_all = POOL.duplicate()
		_all.merge(TidingsMore.POOL)
	return _all


## The map event an answer's "spawn" wakes (its slot in Game.saga), and what the letter says when one is already on by the
## time it is answered: nothing new comes then, so it must not send the player looking for it.
const SPAWN_SLOT := {"wave": "wave", "save": "caravan", "raid": "caravan", "wander": "wander"}
const SPAWN_BUSY := {
	"wave": "The nest bursts, and its Hollow join the wave that already floods the island. No second wave comes.",
	"save": "Another caravan already waits at a field, and one is all your scouts can watch. This one turns back for home.",
	"raid": "The maps were true, but another caravan is on the road already, and theirs stays at home until it is gone. Your ambush comes to nothing.",
	"wander": "It was no new Behemoth: this one already stands at a lair, and its letter says for how long. No second one comes.",
}


## Is the map event this answer wakes on already? (one of each at a time)
static func _busy(g, o: Dictionary) -> bool:
	return o.has("spawn") and not g.saga[SPAWN_SLOT[o["spawn"]]].is_empty()


## A tiding the realm can have today (map events only on their days; the first hour only plain ones; one Age, one god,
## the war; answers that come back are never drawn).
static func _can(g, id: String) -> bool:
	var e: Dictionary = all()[id]
	# its answer can come a day later, and the map events end with day ASC_END (QA 21 Dec 2026: a day-54 nest woke a
	# Hollow wave on day 55)
	if e.get("map", false) and (int(g.day) < Saga.MAP_FROM or int(g.day) >= Saga.ASC_END):
		return false
	if e.get("follow", false):
		return false
	for o in e["opts"]:
		# an answer that comes back must do so, and run out, before the Age is decided: a loan taken in the last days was
		# never paid back (QA 22 Dec 2026). A day to answer, the days it takes, a day to answer again.
		if o.has("later") and int(g.day) + 1 + int(o["later"][1]) + 1 > Saga.ASC_END + 1:
			return false
		if _busy(g, o):   # its map event is on already: nothing new would come
			return false
	if e.has("age") and e["age"] != String(g.age):
		return false
	if e.has("god") and e["god"] != String(g.domain):
		return false
	if e.get("war", false) and (int(g.day) < Saga.WAR_DAY or int(g.day) > Saga.ASC_END):
		return false
	return true


## A letter written under another Age's clock (the clock starts again at 0 each Age, the mail is kept): run out.
static func stale(g, td: Dictionary) -> bool:
	return int(td.get("until", 0)) > int(g.clock) + LASTS
	return true


## The next tiding: the one seen least over every Age; ties go by the Age so each Age begins differently.
static func pick(g) -> String:
	var t: Dictionary = g.saga["tidings"]
	var best := ""
	var best_k := 1 << 30
	var ids: Array = all().keys()
	for i in ids.size():
		var id: String = ids[(i + int(g.season) * 7) % ids.size()]
		if not _can(g, id):
			continue
		var k := int(t["count"].get(id, 0)) * 100 + (i * 37 + int(g.day)) % 100
		if id == String(t.get("last", "")):   # never the same two days running (after a full round all counts are equal)
			k += 1 << 20
		if k < best_k:
			best_k = k
			best = id
	return best


static func tick(g) -> void:
	var t: Dictionary = g.saga["tidings"]
	var now := int(g.clock)
	_free_speedup(g, t, now)
	fix_mood(t)
	for side in t["mood"].keys():
		if now >= int(t["mood"][side]["until"]):
			t["mood"].erase(side)
	for m in g.mail:   # letters left unanswered: their default happens
		if m.get("kind", "") == "tiding" and int(m["tiding"]["answer"]) < 0 and stale(g, m["tiding"]):
			m["tiding"]["answer"] = 99   # the last Age's letter: its Age is over, nothing happens
			continue
		if m.get("kind", "") == "tiding" and int(m["tiding"]["answer"]) < 0 and now >= int(m["tiding"]["until"]):
			var e: Dictionary = all().get(m["tiding"]["id"], {})
			m["tiding"]["answer"] = 99
			for i in e.get("opts", []).size():
				if e["opts"][i].get("default", false):
					_apply(g, m, i)
					Saga._cue(g, "tiding_lapsed")
	for l in t["later"].duplicate():   # an answer that comes back
		if now >= int(l[1]):
			var le: Dictionary = all().get(String(l[0]), {})
			if le.get("opts", []).any(func(o): return _busy(g, o)) and int(g.day) < Saga.ASC_END:
				continue   # the captain's maps wait until the caravan now on the road is gone
			t["later"].erase(l)
			# a map follow-up comes on days MAP_FROM..ASC_END-1 only, as _can: answered a day later it must not wake
			# an event after the map events' days (QA 22 Dec 2026)
			if not le.is_empty() and not (le.get("map", false) and (int(g.day) < Saga.MAP_FROM or int(g.day) >= Saga.ASC_END)):
				send(g, String(l[0]), int(l[2]))
				Saga._cue(g, "tiding_return")
	if int(t["next"]) == 0:
		t["next"] = (FIRST_AT[0] if int(g.season) <= 1 and now < FIRST_AT[0] else now + 2 * 3600)
	if now < int(t["next"]) or int(g.day) > Saga.ASC_END + 1:
		return
	t["next"] = now + EVERY_MIN + randi() % (EVERY_MAX - EVERY_MIN)
	if int(g.season) <= 1 and now < FIRST_AT[1]:
		t["next"] = FIRST_AT[1]
	send(g, pick(g))
	Saga._cue(g, "tiding")


static func send(g, id: String, r: int = -1) -> Dictionary:
	if not all().has(id):
		return {}
	var e: Dictionary = all()[id]
	var t: Dictionary = g.saga["tidings"]
	t["count"][id] = int(t["count"].get(id, 0)) + 1
	t["last"] = id
	if r < 0 or r >= Season.RIVALS.size():
		r = randi() % Season.RIVALS.size()
	var body := Lang.k(e["text"], Season.RIVALS[r]["name"]) if e.get("rival", false) else Lang.k(e["text"])
	var m: Dictionary = g.send_mail(Lang.k(e["title"]), body + "\n" + Lang.k("Answer within a day."))
	m["kind"] = "tiding"
	m["tiding"] = {"id": id, "until": int(g.clock) + LASTS, "answer": -1, "r": r}
	return m


## The buttons of an open tiding letter: [[label, why-not or ""], ...] ([] when answered or run out).
static func buttons(g, m: Dictionary) -> Array:
	var td: Dictionary = m.get("tiding", {})
	if td.is_empty() or int(td["answer"]) >= 0 or int(g.clock) >= int(td["until"]) or stale(g, td) or not all().has(td["id"]):
		return []
	var out: Array = []
	for o in all()[td["id"]]["opts"]:
		var cost := _scale(g, o.get("pay", {}))
		var why := ""
		if not g.can_afford(cost):
			why = "Not enough resources"
		var lab := Lang.t(o["b"])
		if not cost.is_empty():
			lab = Lang.f("%s (%s)", [lab, _cost_text(cost)])
		out.append([lab, why])
	return out


## Answers a tiding: [why-not, what happened] (why-not "" when done).
static func answer(g, m: Dictionary, i: int) -> Array:
	var td: Dictionary = m.get("tiding", {})
	if td.is_empty() or int(td["answer"]) >= 0:
		return ["Already answered.", ""]
	if int(g.clock) >= int(td["until"]) or stale(g, td):
		return ["The offer has run out.", ""]
	var o: Dictionary = all()[td["id"]]["opts"][i]
	var cost := _scale(g, o.get("pay", {}))
	if not cost.is_empty() and not g.spend(cost, 1, "spent_tidings"):
		return ["Not enough resources", ""]
	td["answer"] = i
	m["read"] = true
	var done := _apply(g, m, i)
	g.note("tiding")
	g.changed.emit()
	return ["", done]


## What an answer does; the outcome is added to the letter. Returns the outcome text (translated).
static func _apply(g, m: Dictionary, i: int) -> String:
	var o: Dictionary = all()[m["tiding"]["id"]]["opts"][i]
	if o.has("later"):   # set before the odds: the story comes back either way
		g.saga["tidings"]["later"].append([String(o["later"][0]), int(g.clock) + int(o["later"][1]) * 86400, int(m["tiding"].get("r", -1))])
	if o.has("odds") and randf() >= float(o["odds"]):
		o = o.get("fail", {})
	var got := _scale(g, o.get("get", {}))
	if not got.is_empty():
		g.add(got, "tidings")
	if o.has("take"):
		var take := _scale(g, o["take"])
		for r in take:
			take[r] = mini(int(take[r]), int(g.resources.get(r, 0)))
		g.spend(take, 1, "spent_tidings")
	if o.has("troops"):
		var best := "Militia"
		for tp in g.TROOPS:
			if g.unlocked(tp) and UnitDefs.TROOPS[tp]["cls"] == "infantry" and not UnitDefs.TROOPS[tp].has("elite") \
					and not UnitDefs.TROOPS[tp].get("special", false) and UnitDefs.TROOPS[tp]["tier"] > UnitDefs.TROOPS[best]["tier"]:
				best = tp
		g.army[best] = int(g.army.get(best, 0)) + int(o["troops"]) * _lv(g)
	if o.has("lose"):
		for tp in g.army:
			if not UnitDefs.TROOPS.has(tp) or UnitDefs.TROOPS[tp].get("special", false):
				continue
			g.army[tp] = int(g.army[tp]) - int(floor(int(g.army[tp]) * float(o["lose"])))
	if o.has("mood"):
		set_mood(g, o["mood"])
	if o.has("xp") and g.champion != "":
		g.add_champion_xp(g.champion, int(o["xp"]) * Champions.battle_xp(_lv(g), true))
	if o.has("heal"):
		var healed := 0
		for tp in g.wounded.keys():
			var n := int(ceil(int(g.wounded[tp]) * float(o["heal"])))
			if n <= 0:
				continue
			g.wounded[tp] = int(g.wounded[tp]) - n
			if int(g.wounded[tp]) <= 0:
				g.wounded.erase(tp)
			g.army[tp] = int(g.army.get(tp, 0)) + n
			healed += n
		if healed > 0:
			g.note("heal", healed)
	var busy := _busy(g, o)
	var woke := true
	match o.get("spawn", ""):
		"raid":
			woke = Saga.spawn_caravan(g, true, true, int(m["tiding"].get("r", -1)))   # the alliance the letter names
		"wave":
			woke = Saga.spawn_wave(g)
		"save":
			woke = Saga.spawn_caravan(g, false)
		"wander":
			woke = Saga.spawn_wander(g)
	var done: String = o.get("done", "") if woke else (SPAWN_BUSY[o["spawn"]] if busy else "Nothing comes of it: the island is quiet just now.")
	if done != "":
		m["text"] = String(m["text"]) + "\n" + Lang.k(done)
	g.changed.emit()
	return Lang.t(done)


## Moods (22 Dec 2026): a boon and a bane sit side by side, each for MOOD_SECS. A new boon replaces only the boon and a
## new bane only the bane, so an unanswered letter's default (a bane) never wipes out a boon the player paid for.
## State: tidings.mood = {"boon": {mods, until}, "bane": {mods, until}} (either may be missing).
static func set_mood(g, md: Dictionary) -> void:
	var t: Dictionary = g.saga["tidings"]
	fix_mood(t)
	for side in ["boon", "bane"]:
		var part := {}
		for k in md:
			if good(String(k), float(md[k])) == (side == "boon"):
				part[k] = float(md[k])
		if not part.is_empty():
			t["mood"][side] = {"mods": part, "until": int(g.clock) + MOOD_SECS}


## Whether a mood's multiplier helps ("defence" is damage taken: lower is better, as in Game.bonus).
static func good(key: String, v: float) -> bool:
	return v < 1.0 if key == "defence" else v > 1.0


## A save from before 22 Dec 2026 held one mood as {mods, until}: it becomes the boon or the bane.
static func fix_mood(t: Dictionary) -> void:
	var md: Variant = t.get("mood", {})
	if typeof(md) != TYPE_DICTIONARY:
		t["mood"] = {}
		return
	if md.has("mods"):
		var old: Dictionary = md
		t["mood"] = {}
		for k in old["mods"]:
			var side := "boon" if good(String(k), float(old["mods"][k])) else "bane"
			if not t["mood"].has(side):
				t["mood"][side] = {"mods": {}, "until": int(old.get("until", 0))}
			t["mood"][side]["mods"][k] = float(old["mods"][k])


## A multiplier from the day's moods (Saga.bonus multiplies it in): the boon times the bane.
static func mood(g, key: String) -> float:
	var t: Dictionary = g.saga.get("tidings", {})
	var md: Dictionary = t.get("mood", {})
	if md.has("mods"):
		fix_mood(t)
		md = t["mood"]
	var k := 1.0
	for side in md:
		if int(g.clock) < int(md[side]["until"]):
			k *= float(md[side]["mods"].get(key, 1.0))
	return k


const MOOD_WORDS := {"production": "Fields and camps %s", "train_speed": "Training %s", "build_speed": "Building %s",
		"march": "March speed %s", "faith": "Faith %s", "attack": "Attack %s", "defence": "Damage taken %s", "loot": "Lair loot %s"}


## The moods in words for the Season panel: "Mood of the realm: Attack +8% (11 h) · Training -10% (6 h)", or "".
static func mood_line(g) -> String:
	var t: Dictionary = g.saga.get("tidings", {})
	fix_mood(t)
	var parts := PackedStringArray()
	for side in ["boon", "bane"]:
		var md: Dictionary = t.get("mood", {}).get(side, {})
		if md.is_empty() or int(g.clock) >= int(md["until"]):
			continue
		var h := maxi(1, int(ceil((int(md["until"]) - int(g.clock)) / 3600.0)))
		for k in md["mods"]:
			var pct := int(round((float(md["mods"][k]) - 1.0) * 100.0))
			var word: String = MOOD_WORDS.get(k, "%s")
			parts.append(Lang.f("%s%d%% (%d h)", [Lang.f(word, "+" if pct > 0 else "-"), absi(pct), h]))
	if parts.is_empty():
		return ""
	return Lang.f("Mood of the realm: %s", "   ·   ".join(parts))


static func _lv(g) -> int:
	return maxi(1, g.level("sanctum"))


## Grain, Timber, Stone, Ore and Faith go by the Sanctum level; Ichor, Sigils, Relics and speed-ups do not.
static func _scale(g, d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		out[k] = int(d[k]) * (_lv(g) if k in ["grain", "timber", "stone", "ore", "faith"] else 1)
	return out


static func _cost_text(cost: Dictionary) -> String:
	var parts := PackedStringArray()
	for k in cost:
		parts.append(Lang.f("%d %s", [int(cost[k]), Lang.t(k)]))
	return ", ".join(parts)


## The first hour: every builder and the research busy -> a 5-minute speed-up by mail (first Age, first hour).
static func _free_speedup(g, t: Dictionary, now: int) -> void:
	if int(g.season) > 1 or float(now) >= FREE_UNTIL or now < FREE_FROM or int(t["free"]) >= FREE_MAX or now < int(t["free_next"]):
		return
	if g.build_queue.size() < g.builders() or g.research_job.is_empty():
		return
	t["free"] = int(t["free"]) + 1
	t["free_next"] = now + FREE_EVERY
	g.send_mail(Lang.k("A builders' blessing"), Lang.k("Every builder is at work and the scholars are busy. Your god lends them a hand: a 5-minute speed-up. Use it on any build, research or training."),
			{"m5": 1})
