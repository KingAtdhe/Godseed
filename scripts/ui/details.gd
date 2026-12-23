class_name Details
## The cards behind a long press (HoldCard): what a resource, troop, champion, god power, Aspect, building, saved
## march, banner or status line is and does. Every number is read from the data tables and Game when the card opens.
## Names Game, so only scenes may use it (HoldCard and UiKit must not).

const CLASS_NAME := {"infantry": "Infantry", "cavalry": "Cavalry", "archers": "Archers", "siege": "Siege"}
const RES_TEXT := {
	"grain": "Every troop eats it. Also pays for troops, healing and research.",
	"timber": "Pays for buildings, research, infantry, archers and siege.",
	"stone": "Pays for buildings, cavalry and siege.",
	"ore": "Pays for troops of tier 3 and up, buildings from level 11, research from level 3 and champion gear.",
	"faith": "Grows your god: all the Faith you ever earn counts toward the next stage. Also buys elites and power ranks."}
const RES_FROM := {
	"grain": "Grain fields on the map, loot from lairs and lords.",
	"timber": "Timber forests on the map, loot from lairs and lords.",
	"stone": "Stone quarries on the map, loot from lairs and lords.",
	"ore": "Ore mines on the map, loot from lairs of level 4 and up.",
	"faith": "Shrines you hold, Hollow hunts, places you take, Daily Rites and missions."}


## The message when training ends: which troops, or how many when there were more than two kinds.
static func trained(units: Dictionary) -> String:
	var parts := PackedStringArray()
	var n := 0
	for t in units:
		n += int(units[t])
		parts.append(Lang.count(int(units[t]), Game.TROOP_NAME[t]))
	return Lang.f("Training done: %s.", ", ".join(parts)) if parts.size() < 3 else Lang.f("Training done: %d [troop|troops].", n)


## An elite's trait in words, from the numbers the battle uses.
static func trait_text(t: String) -> String:
	match t:
		"berserk":
			return Lang.f("Trait: the more it bleeds the harder it strikes, up to %d%% more damage.", _pc(Unit.BERSERK))
		"swift":
			return Lang.f("Trait: lightning in every blow, %d%% more damage, and faster than other riders.", _pc(Unit.TRAIT_DEALT["swift"] - 1.0))
		"regrow":
			return Lang.f("Trait: fights troops at full strength, unlike other siege, and mends %d%% of its health a second.", _pc(Unit.REGROW))
		"phalanx":
			return Lang.f("Trait: locked shields take %d%% less damage.", _pc(1.0 - Unit.TRAIT_TAKEN["phalanx"]))
		"veiled":
			return Lang.f("Trait: hard to see and harder to hit, %d%% less damage taken.", _pc(1.0 - Unit.TRAIT_TAKEN["veiled"]))
	return ""


## What an active skill does at a champion's strength (its rarity; gods 1.0).
static func skill_text(kind: String, pw := 1.0) -> String:
	var secs := int(ChampionSkill.BUFF_SECS)
	match kind:
		"strike":
			return Lang.f("a blow of x%s damage, and half of it on every enemy beside the target.", num(ChampionSkill.STRIKE))
		"volley":
			return Lang.f("hits up to 3 enemies near the target for x%s damage each.", num(ChampionSkill.VOLLEY))
		"heal":
			return Lang.f("heals every ally nearby by %d%% of their health.", _pc(ChampionSkill.HEAL * pw))
		"guard":
			return Lang.f("allies nearby take %d%% less damage for %d s.", [_pc(ChampionSkill.GUARD * pw), secs])
		"rally":
			return Lang.f("allies nearby deal %d%% more damage for %d s.", [_pc(ChampionSkill.RALLY * pw), secs])
	return ""


static func _pc(v: float) -> int:
	return int(round(v * 100.0))


## Walls as the sender of a march meets them ("" when the place has none). `broke` = the share this march breaks.
static func walls_line(kind: String, level: int, broke: float) -> String:
	var w := UnitDefs.walls(kind, level)
	if w <= 0.0:
		return ""
	if broke >= 1.0:
		return "Their walls fall to your siege."
	if broke <= 0.0:
		return Lang.f("Walls stop %d%% of your damage: bring siege.", _pc(w))
	return Lang.f("Walls still stop %d%% (%d%% with no siege).", [_pc(w * (1.0 - broke)), _pc(w)])


static func walls(kind: String, level: int) -> Dictionary:
	var w := UnitDefs.walls(kind, level)
	if w <= 0.0:
		return {"title": "Your march", "icon": Icons.res("ui_march"), "lines": ["The troops picked below. The War Camp sets how many fit."]}
	return {"title": "Walls", "icon": Icons.res("ui_defend"), "stats": [["Stop", Lang.f("%d%% of your damage", _pc(w))]],
			"lines": ["Passes, Gates, the Heart and the cities of lords have walls. They grow with the level.",
			"Siege in the march breaks them. They are gone when siege is a tenth of it, weighed by tier: one engine in every ten troops of the same tier.",
			"More than that is wasted: siege is weak against the troops behind the wall."]}


## How a god's strength in battle grows: "x1.25 Awakened, x2 Exalted, x3.2 Ascendant".
static func god_growth() -> String:
	var parts := PackedStringArray()
	for st in range(2, UnitDefs.STAGES.size()):
		parts.append(Lang.f("x%s %s", [Lang.num(Divine._n(UnitDefs.GOD_GROWTH[st]) if st != 2 else "%.2f" % UnitDefs.GOD_GROWTH[st]), UnitDefs.STAGES[st]]))
	return ", ".join(parts)


static func num(v: float) -> String:
	return str(int(round(v))) if v >= 20.0 or is_equal_approx(v, round(v)) else Lang.num("%.1f" % v)


static func span(t: float) -> String:
	return WorldOverlay._clock(t)


static func amounts(c: Dictionary) -> String:
	var parts := PackedStringArray()
	for r in Game.RES:
		if int(c.get(r, 0)) > 0:
			parts.append(Lang.f("%s %s", [UiKit.short(int(c[r])), r]))
	for e in [["sigils", "%d [Sigil|Sigils]"], ["relics", "%d [Relic|Relics]"], ["ichor", "%d Ichor"]]:
		if int(c.get(e[0], 0)) > 0:
			parts.append(Lang.f(e[1], int(c[e[0]])))
	for k in Game.SPEEDUPS:
		if int(c.get(k, 0)) > 0:
			parts.append(Lang.f("%d [speed-up|speed-ups] (%s)", [int(c[k]), Game.SPEEDUP_NAME[k]]))
	return ", ".join(parts)


static func troops(u: Dictionary) -> String:
	var parts := PackedStringArray()
	for t in Game.TROOPS:
		if int(u.get(t, 0)) > 0:
			parts.append(Lang.count(int(u[t]), Game.TROOP_NAME[t]))
	return ", ".join(parts)


# ------------------------------------------------------------------------------------------------------ top bar

static func resource(r: String) -> Dictionary:
	var made := 0.0
	var ready := 0
	var from := PackedStringArray()
	for id in Buildings.DEFS:
		var d: Dictionary = Buildings.DEFS[id]
		if d.get("out", "") != r:
			continue
		var lv := Game.level(id)
		if lv > 0:
			made += Buildings.rate(id, lv) * 60.0 * Game.bonus("production")
			ready += Game.ready_output(id)
			from.append(Lang.f("%s %d", [d["name"], lv]))
		else:
			from.append(Lang.f("a %s (not built)", d["name"]))
	var shrines: float = Game.shrines_held() * Game.SHRINE_FAITH if r == "faith" else 0.0
	var k := Game.bonus("faith") * (0.5 if Game.is_wounded() else 1.0) if r == "faith" else 1.0
	var income := (made + shrines) * k
	var stats := [["In stock", UiKit.short(int(Game.resources[r]))], ["Income", Lang.f("+%s an hour", num(income))]]
	if r == "grain":
		stats.append(["Troops eat", Lang.f("%d an hour", Game.upkeep())])
		stats.append(["Left over", Lang.f("%+d an hour", int(income - Game.upkeep()))])
	if r != "faith":
		stats.append(["Safe from raids", UiKit.short(Game.protected_res())])
	elif Game.stage() < 4:
		stats.append(["Earned ever", UiKit.short(Game.faith_total)])
		stats.append(["Next stage at", UiKit.short(UnitDefs.STAGE_FAITH[Game.stage() + 1])])
	if ready > 0:
		stats.append(["To collect", UiKit.short(ready)])
	var lines: Array = [RES_TEXT[r], Lang.f("Comes from: %s. %s", [", ".join(from), RES_FROM[r]])]
	if shrines > 0.0:
		lines.append(Lang.f("%d [shrine held pays|shrines held pay] %d an hour of it.", [Game.shrines_held(), int(shrines * k)]))
	return {"title": Lang.cap(r), "icon": Icons.res(r), "stats": stats, "lines": lines,
			"bad": Lang.t("Out of Grain: training and healing have stopped.") if r == "grain" and Game.starving() else ""}


static func ichor() -> Dictionary:
	var sp := PackedStringArray()
	for k in Game.SPEEDUPS:
		sp.append(Lang.f("%d x %s", [int(Game.speedups.get(k, 0)), Game.SPEEDUP_NAME[k]]))
	return {"title": "Ichor", "icon": Icons.res("ichor"), "stats": [["In stock", Game.ichor],
			["Left this week", Lang.f("%d min", Game.ichor_week_left())]],
			"lines": [Lang.f("The blood of broken gods. 1 Ichor finishes 1 minute of building, research or training, up to %d hours a week.", (Game.ICHOR_WEEK_MINS / 60)),
			"Comes from Daily Rites, missions, the weekly event and the end of an Age.", Lang.f("Your speed-ups: %s.", ", ".join(sp))]}


## The realm's status line on the world map: the day, the Age, the god, the army.
static func realm() -> Dictionary:
	var ph := Game.season_phase()
	var god := Lang.t("at home") if Game.hero_home else (Lang.f("recovering, %s", span(Game.hero_recover)) if Game.hero_recover > 0.0 else Lang.t("with a march"))
	var lines: Array = [Lang.f("%s. %s", [ph["name"], Season.phase_text(ph)]),
			Lang.f("At home: %s.", (troops(Game.army) if Game.army_size() > 0 else Lang.t("no troops")))]
	if not Game.wounded.is_empty():
		lines.append(Lang.f("Wounded: %s.", troops(Game.wounded)))
	return {"title": Lang.f("Day %d of %d", [Season.day_in_season(Game.day), Season.LENGTH]),
			"sub": Lang.f("%s: %s", [Season.AGES[Game.age]["name"], Season.AGES[Game.age]["text"]]), "icon": Icons.res("ui_season"),
			"stats": [["Stage", Game.stage_name()], ["Marches", Lang.f("%d of %d", [Game.marches.size(), Game.march_slots()])],
			[Game.god_name(), god], ["Troops a march", Game.march_cap()], ["Troops eat", Lang.f("%d Grain an hour", Game.upkeep())]],
			"lines": lines, "bad": wounded_god()}


static func wounded_god() -> String:
	return Lang.f("Your god is Wounded for %s: half the Faith, no powers.", span(Game.god_wounded - Game.clock)) if Game.is_wounded() else ""


static func raid() -> Dictionary:
	if Game.raid.is_empty():
		return {}
	var tide: bool = Game.raid["lord"] == "hollow"
	var stats := [["Arrives in", span(float(Game.raid["arrive"]) - Game.clock)]]
	if not tide:
		stats.append(["Their city", Lang.f("level %d", int(Game.raid["level"]))])
	return {"title": Lang.f("%s attacks", Game.raid["name"]), "icon": Icons.res("ui_defend"), "stats": stats,
			"bad": ["They are far weaker than your defence.", "They are weaker than your defence.",
					"They are a match for your defence.", "They are stronger than your defence."][Game.raid_odds_level()],
			"lines": [Lang.t("A horde comes about once a day while the Tide lasts, each bigger than the last. On day 42 a Behemoth walks with it, apart from the one in its lair. Beat a horde for Faith, Relics and Sigils.") if tide else "",
			"Troops at home, your god, your champion and the Walls defend. Call your marches back before they arrive.",
			Lang.f("If the city falls they plunder a quarter of what the Storehouse does not protect, and your god is Wounded for %d hours.", int(Game.WOUND_SECS / 3600.0))]}


## The powers at work (the line under the top bar).
static func effects() -> Dictionary:
	var lines: Array = []
	var seen := {}
	for e in Game.effects:
		if seen.has(e["id"]) or not Divine.POWERS.has(e["id"]):
			continue
		seen[e["id"]] = true
		lines.append(Lang.f("%s, %s left: %s", [Divine.POWERS[e["id"]]["name"], span(Game.effect_left(e["id"])), Divine.power_text(e["id"], Game.pw(e["id"]))]))
	if Game.veil_marches > 0:
		lines.append(Lang.f("%s: %s", [Divine.POWERS["veilstep"]["name"], Divine.power_text("veilstep", Game.pw("veilstep"))]))
	if lines.is_empty() and not Game.is_wounded():
		return {}
	return {"title": "At work now", "icon": Icons.res("ui_powers"), "lines": lines, "bad": wounded_god()}


## The city's status line: builders, research, training, the wounded.
static func city() -> Dictionary:
	var lines: Array = []
	for j in Game.build_queue:
		lines.append(Lang.f("%s rises to level %d in %s.", [Buildings.DEFS[j["id"]]["name"], int(j["to"]), span(Game.timer_left("build:" + j["id"]))]))
	if Game.build_queue.is_empty():
		lines.append(Lang.t("No builder at work: tap a building to raise it."))
	if not Game.research_job.is_empty():
		lines.append(Lang.f("Research %s %d is done in %s.", [Buildings.RESEARCH[Game.research_job["id"]]["name"],
				int(Game.research_job["to"]), span(Game.timer_left("research"))]))
	if not Game.training.is_empty():
		lines.append(Lang.f("%d [troop|troops] in training, all done in %s.", [Game.training.size(), span(Game.timer_left("training"))]))
	if not Game.wounded.is_empty():
		lines.append(Lang.f("Wounded, healing one by one: %s.", troops(Game.wounded)))
	return {"title": "Your city", "sub": Lang.f("%s stage, day %d", [Game.stage_name(), Game.day]), "icon": Icons.res("ui_city"),
			"stats": [["Sanctum", Lang.f("level %d of %d", [Game.level("sanctum"), Game.sanctum_cap()])],
			["Builders", Lang.f("%d of %d busy", [Game.build_queue.size(), Game.builders()])],
			["Beds free", Game.hospital_room()], ["Troops home", Game.army_size()]], "lines": lines}


static func march(id: int) -> Dictionary:
	var m := Game.march_by_id(id)
	if m.is_empty():
		return {}
	var lines: Array = [troops(m["units"])]
	if int(m.get("loot", {}).size()) > 0:
		lines.append(Lang.f("Carrying: %s", amounts(m["loot"])))
	var led := PackedStringArray()
	if m.get("hero", false):
		led.append(Game.god_name())
	if m.get("champion", "") != "":
		led.append(m["champion"])
	if not led.is_empty():
		lines.append(Lang.f("Led by %s.", Lang.t(" and ").join(led)))
	return {"title": {"attack": "Attack march", "gather": "Gatherers", "scout": "Scout"}.get(m["kind"], Lang.t("March")),
			"icon": Icons.res({"attack": "ui_attack", "gather": "ui_gather", "scout": "ui_scout"}.get(m["kind"], "ui_march")),
			"stats": [["Troops", Game.march_units(m)], ["Speed", Lang.f("x%.1f", Game.march_speed(m))]], "lines": lines}


# ------------------------------------------------------------------------------------------------------ troops

## What kind of troop this is, a whole text for each kind and class: a tier or "Elite" put in front of the class's name
## in code had no gender and stood in the wrong place ("Elita łucznicy", 23 Dec 2026).
const KIND := {"infantry": "Tier %d infantry", "cavalry": "Tier %d cavalry", "archers": "Tier %d archers", "siege": "Tier %d siege"}
const KIND_ELITE := {"infantry": "Elite infantry", "cavalry": "Elite cavalry", "archers": "Elite archers", "siege": "Elite siege"}


static func kind_text(t: String) -> String:
	var d: Dictionary = UnitDefs.TROOPS[t]
	if d.has("elite"):
		return Lang.t(KIND_ELITE[d["cls"]])
	return Lang.t("Godseed infantry") if d.get("special", false) else Lang.f(KIND[d["cls"]], int(d["tier"]))


## Why a troop can't be trained yet.
static func unlock_text(t: String) -> String:
	var d: Dictionary = UnitDefs.TROOPS[t]
	if d.has("elite"):
		return Lang.f("%s, Ascendant", UnitDefs.DOMAINS[d["elite"]]["name"])
	if d.get("special", false):
		return "Ember only"
	var st: int = int(d["tier"]) - 1
	if st <= Game.stage():
		return Lang.f("Build the %s", Buildings.DEFS[Buildings.CLASS_BUILDING[d["cls"]]]["name"])
	return Lang.f("%s stage", UnitDefs.STAGES[st])


## "20% more against cavalry" from the counter table.
static func _against(cls: String, better: bool, full := false) -> String:
	var base := UnitDefs.counter(cls, "hero", false)
	var parts := PackedStringArray()
	for other in UnitDefs.CLASSES:
		var mine := UnitDefs.counter(cls, other, false) / base
		var theirs := UnitDefs.counter(other, cls, false) / UnitDefs.counter(other, "hero", false)
		if better and mine > 1.01:
			parts.append(Lang.f("%s (%d%% more damage)", [String(other), int(round((mine - 1.0) * 100.0))]))
		elif not better and theirs > 1.01:
			parts.append(Lang.f("%s (they deal %d%% more)", [String(other), int(round((theirs - 1.0) * 100.0))]))
	if better and cls == "siege":
		parts.append(Lang.t("walls (a tenth of a march in siege breaks them)"))
	if not better and base < 0.99 and not full:
		parts.append(Lang.f("troops of every kind (x%s damage)", num(base)))
	return ", ".join(parts)


static func troop(t: String) -> Dictionary:
	var d: Dictionary = UnitDefs.TROOPS[t]
	var cls: String = d["cls"]
	var s := UnitDefs.troop_stats(t)
	var cost := Game.cost_of(t)
	var stats := [["Attack", num(s["atk"])], ["Health", num(s["hp"])], ["Defence", num(s["def"])], ["Speed", Lang.f("%.2f", s["speed"])],
			["Carries", UnitDefs.carry(t)], ["Eats", Lang.f("%d Grain an hour", UnitDefs.upkeep(t))],
			["At home", int(Game.army.get(t, 0))], ["Wounded", int(Game.wounded.get(t, 0))]]
	if d.get("special", false):   # its numbers are its own, not the class table's
		stats = stats.slice(4)
	var pace := Game.bonus("train_speed") * Game.class_speed(t)
	var strong := _against(cls, true)
	var weak := _against(cls, false, d.get("full", false))
	return {"title": d["name"], "sub": kind_text(t), "icon": Icons.troop(t), "stats": stats,
			"good": Lang.f("Strong against %s.", strong) if strong != "" else "", "bad": Lang.f("Weak against %s.", weak) if weak != "" else "",
			"lines": [trait_text(d.get("trait", "")),
			Lang.f("Cost: %s; %s s to train.", [amounts(cost), num(float(cost["time"]) / pace)]),
			_locked_text(t)]}


## Why this troop can't be trained yet, as a sentence ("" when it can): another god's troop, the stage, the building.
static func _locked_text(t: String) -> String:
	if Game.unlocked(t):
		return ""
	var d: Dictionary = UnitDefs.TROOPS[t]
	var owner: String = d.get("elite", "ember" if d.get("special", false) else Game.domain)
	if owner != Game.domain:
		return Lang.f("Locked. Only the god of %s can raise them.", UnitDefs.DOMAINS[owner]["name"])
	var st := 4 if d.has("elite") else int(d["tier"]) - 1
	if st > Game.stage():
		return Lang.f("Locked. Opens when your god is %s (%s Faith earned, Sanctum %d).",
				[UnitDefs.STAGES[st], UiKit.short(UnitDefs.STAGE_FAITH[st]), 5 * st])
	return Lang.f("Locked. Build the %s to train them.", Buildings.DEFS[Buildings.CLASS_BUILDING[d["cls"]]]["name"])


# ------------------------------------------------------------------------------------------------------ champions, gods

static func champion(id: String) -> Dictionary:
	var cd: Dictionary = UnitDefs.CHAMPIONS[id]
	var own: bool = Game.champs.has(id)
	var kin: bool = cd["domain"] == Game.domain
	var out := {"title": cd["name"], "sub": Lang.f("%s, %s", [cd["rarity"], UnitDefs.DOMAINS[cd["domain"]]["name"]]), "icon": Icons.portrait(id),
			"lines": [Lang.t(SagaText.BIO.get(id, "")), Lang.f("%s: %s", [cd["skill_name"], skill_text(cd["skill"], UnitDefs.RARITY[cd["rarity"]])]),
			Lang.f("Uses it after 5 s of fighting, then every %s s.", num(10.0 / (Champions.skill_rate(Game.champs[id]) if own else 1.0))),
			"" if cd["rarity"] == "Rare" else Lang.f("%s: %d%% more health, damage and skill than a Rare champion.", [cd["rarity"],
			_pc(UnitDefs.RARITY[cd["rarity"]] - 1.0)])]}
	if own:
		var c: Dictionary = Game.champs[id]
		var pw := Game.champ_power(id)
		var mb := Champions.march_bonus(c)
		out["stats"] = [["Level", Lang.f("%d of %d", [int(c["lv"]), Champions.MAX_LV])], ["Stars", Lang.f("%d of %d", [int(c["stars"]), Champions.MAX_STARS])],
				["Health", Lang.f("x%.2f", pw["hp"])], ["Damage", Lang.f("x%.2f", pw["dmg"])]]
		if int(c["lv"]) < Champions.MAX_LV:
			out["stats"].append(["XP", "%d / %d" % [int(c["xp"]), Champions.xp_need(int(c["lv"]))]])
		if float(mb["attack"]) > 0.0 or float(mb["defence"]) > 0.0:
			out["lines"].append(Lang.f("The march gets +%d%% attack, +%d%% defence.", [int(round(mb["attack"] * 100)), int(round(mb["defence"] * 100))]))
	else:
		out["stats"] = [["Recruit for", Lang.f("%d [Sigil|Sigils]", Champions.RECRUIT[cd["rarity"]])], ["You have", "%d" % Game.sigils]]
	if kin:
		out["good"] = Lang.f("Kinship: of your god's domain, so +%d%% health and damage.", _pc(Champions.KINSHIP))
	return out


static func god_body(body: String) -> Dictionary:
	var bodies: Array = UnitDefs.DOMAINS[Game.domain]["bodies"]
	var a := Divine.aspect(Game.domain, 2, maxi(0, bodies.find(body)))
	return {"title": UnitDefs.GODS[body]["name"], "sub": Lang.f("Awakened body of %s", UnitDefs.DOMAINS[Game.domain]["god"]),
			"icon": Icons.portrait(body), "stats": [["Strength now", "x%s" % Lang.num(str(UnitDefs.GOD_GROWTH[Game.stage()]))]],
			"lines": [_first_up(a["text"]) + ".", Lang.f("Health and damage grow with the stage: %s.", god_growth()),
			Lang.f("You pick one body for the Age. Only the Rite of Rebirth swaps it (%d left).", Game.rebirths)]}


static func domain(dm: String) -> Dictionary:
	var d: Dictionary = UnitDefs.DOMAINS[dm]
	var names := PackedStringArray()
	for p in Divine.ORDER[dm]:
		names.append(Lang.t(Divine.POWERS[p]["name"]))
	return {"title": d["name"], "sub": d["god"], "icon": Icons.domain(dm), "lines": [Tutorial.PITCH[dm],
			Lang.f("Powers: %s. Elite troop: %s.", [", ".join(names), UnitDefs.TROOPS[d["elite"]]["name"]]),
			"You can change your god for free until the seed becomes a Sapling."]}


static func power(id: String) -> Dictionary:
	var p: Dictionary = Divine.POWERS[id]
	var rk := Game.power_rank(id)
	var dur := Game.power_secs(id)
	var stats := [["Wakes at", UnitDefs.STAGES[int(p["stage"])]], ["Rank", Lang.f("%d (effect x%.1f)", [rk, Game.pw(id)])],
			["Recharges in", span(Game.power_recharge(id))]]
	if dur > 0.0:
		stats.append(["Lasts", span(dur)])
	var state := ""
	match Game.power_state(id):
		"wait": state = Lang.f("Ready again in %s.", span(Game.power_wait(id)))
		"locked": state = Lang.f("Asleep until your god is %s.", UnitDefs.STAGES[int(p["stage"])])
		"wounded": state = wounded_god()
	return {"title": p["name"], "sub": Lang.f("Divine power of %s", UnitDefs.DOMAINS[p["domain"]]["name"]), "icon": Icons.power(id), "stats": stats,
			"bad": state, "lines": [Divine.power_text(id, Game.pw(id)), {"hollow": "Cast it, then tap a place the Hollow hold.",
			"node": "Cast it, then tap a resource field."}.get(p["target"], Lang.t("Works for your whole realm at once."))]}


static func aspect(st: int, pick: int) -> Dictionary:
	var a := Divine.aspect(Game.domain, st, pick)
	var other := Divine.aspect(Game.domain, st, 1 - pick)
	var picked: bool = Game.aspects.has(st)
	var state := Lang.t("Pick one of the two; the pick holds for the Age.")
	if picked and int(Game.aspects[st]) == pick:
		state = Lang.t("This is your pick.")
	elif picked:
		state = Lang.f("You picked %s. The Rite of Rebirth can swap them (%d left).", [other["name"], Game.rebirths])
	elif Game.stage() < st:
		state = Lang.f("Opens when your god is %s.", UnitDefs.STAGES[st])
	return {"title": a["name"], "sub": Lang.f("%s Aspect of %s", [UnitDefs.STAGES[st], UnitDefs.DOMAINS[Game.domain]["name"]]),
			"icon": Icons.domain(Game.domain), "lines": [_first_up(a["text"]) + ".", state, Lang.f("The other: %s, %s.", [other["name"], other["text"]])]}


static func _first_up(t: String) -> String:
	return t.left(1).to_upper() + t.substr(1)


static func talent(id: String, t: String) -> Dictionary:
	var td: Dictionary = Champions.TALENTS[t]
	var rk := int(Game.champs[id].get("talents", {}).get(t, 0))
	return {"title": td["name"], "sub": Lang.f("%s talent", Champions.PATH_NAME[td["path"]]), "icon": Icons.res("ui_star"),
			"stats": [["Rank", Lang.f("%d of %d", [rk, Champions.TALENT_MAX])], ["Points left", Champions.talent_points(Game.champs[id])]],
			"lines": [Lang.f("Each rank: %s.", td["text"]), Lang.t("Works on the marches this champion leads.") if td["path"] == "field" \
			else Lang.t("Works for your city while this is your lead champion.")]}


static func gear(id: String, slot: String) -> Dictionary:
	var t := int(Game.champs[id]["gear"][slot])
	var lines: Array = [Lang.t(Champions.SLOT_TEXT[slot]) + "."]
	if t < Champions.TIER_NAME.size() - 1:
		lines.append(Lang.f("Next: %s, for %s. Needs Forge level %d (yours: %d).", [Champions.TIER_NAME[t + 1],
				amounts(Champions.gear_cost(t + 1)), Champions.forge_needed(t + 1), Game.level("forge")]))
	return {"title": Champions.SLOT_NAME[slot], "sub": Lang.f("%s, tier %d", [Champions.TIER_NAME[t], t]) if t > 0 else Lang.t("Nothing forged yet"),
			"icon": Icons.res("ui_relic"), "stats": [["Relics", Game.relics], ["Ore", UiKit.short(int(Game.resources["ore"]))]], "lines": lines}


static func banner(b: Array) -> Dictionary:
	var ok: bool = Game.keeper_level() >= int(b[1])
	return {"title": b[2], "sub": "Banner", "icon": Icons.res("ui_banner"), "stats": [["Opens at", Lang.f("Keeper level %d", int(b[1]))],
			["You are", Lang.f("level %d", Game.keeper_level())]], "lines": ["The colour of the cloth over your city and on your marches. Looks only."],
			"bad": "" if ok else Lang.t("Keeper levels come from all the Faith you ever earn.")}


# ------------------------------------------------------------------------------------------------------ marches, city

static func preset(i: int) -> Dictionary:
	var p: Dictionary = Game.presets[i]
	var full: bool = not p.get("units", {}).is_empty()
	return {"title": Lang.f("Saved march %d", (i + 1)), "icon": Icons.res("ui_march"),
			"sub": (Lang.t("with your god") if p.get("hero", false) else Lang.t("without your god")) if full else Lang.t("Empty"),
			"lines": [troops(p["units"]) + "." if full else Lang.t("Pick troops below, then tap here to save them."),
			Lang.t("Tap to pick these troops from the ones at home. To replace it, switch Save on and tap it.") if full else ""]}


## A building's next level: what it gives, what it costs, what is missing.
static func building(id: String, effect: Callable) -> Dictionary:
	var d: Dictionary = Buildings.DEFS[id]
	var lv := Game.level(id)
	var out := {"title": d["name"], "sub": Lang.f("%s, level %d of %d", [d["group"], lv, Buildings.MAX_LEVEL]), "icon": Icons.res("ui_build")}
	var lines: Array = [d["text"]]
	if lv < Buildings.MAX_LEVEL:
		var cost := Buildings.build_cost(id, lv + 1)
		var short := PackedStringArray()
		out["stats"] = []
		for r in Game.RES:
			if int(cost.get(r, 0)) > 0:
				out["stats"].append([Lang.cap(r), Lang.f("%s of %s", [UiKit.short(int(Game.resources[r])), UiKit.short(int(cost[r]))])])
				if int(Game.resources[r]) < int(cost[r]):
					short.append(Lang.f("%s %s", [UiKit.short(int(cost[r]) - int(Game.resources[r])), r]))
		out["stats"].append(["Time", span(Buildings.build_time(id, lv + 1) / Game.bonus("build_speed"))])
		var a: String = effect.call(id, lv)
		var b: String = effect.call(id, lv + 1)
		if a != "":
			lines.append(Lang.f("Now: %s.", a))
		if b != "":
			out["good"] = Lang.f("Level %d: %s.", [lv + 1, b])
		var why := Game.build_block(id)
		out["bad"] = (Lang.f("Missing %s.", ", ".join(short))) if not short.is_empty() else why
	else:
		lines.append(Lang.t("The highest level."))
	out["lines"] = lines
	return out


static func research(id: String) -> Dictionary:
	var r: Dictionary = Buildings.RESEARCH[id]
	var lv := int(Game.research.get(id, 0))
	var lines: Array = [Lang.f("%s a level.", r["text"])]
	if lv < 5:
		lines.append(Lang.f("Level %d costs %s and takes %s.", [lv + 1, amounts(Buildings.research_cost(lv + 1)),
				span(Buildings.research_time(lv + 1) / Game.bonus("build_speed"))]))
	return {"title": r["name"], "sub": Lang.f("%s research, level %d of 5", [r["tree"], lv]), "icon": Icons.res("ui_codex"), "lines": lines,
			"bad": Game.research_block(id)}


static func reward(title: String, loot: Dictionary) -> Dictionary:
	return {"title": title, "icon": Icons.res("ui_check"), "lines": [Lang.f("Pays: %s.", amounts(loot))]}
