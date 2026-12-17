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
	"faith": "Shrines you hold, Hollow hunts, places you take, Daily Rites."}


## An elite's trait in words, from the numbers the battle uses.
static func trait_text(t: String) -> String:
	match t:
		"berserk":
			return "Trait: the more it bleeds the harder it strikes, up to %d%% more damage." % _pc(Unit.BERSERK)
		"swift":
			return "Trait: lightning in every blow, %d%% more damage, and faster than other riders." % _pc(Unit.TRAIT_DEALT["swift"] - 1.0)
		"regrow":
			return "Trait: fights troops at full strength, unlike other siege, and mends %d%% of its health a second." % _pc(Unit.REGROW)
		"phalanx":
			return "Trait: locked shields take %d%% less damage." % _pc(1.0 - Unit.TRAIT_TAKEN["phalanx"])
		"veiled":
			return "Trait: hard to see and harder to hit, %d%% less damage taken." % _pc(1.0 - Unit.TRAIT_TAKEN["veiled"])
	return ""


## What an active skill does at a champion's strength (its rarity; gods 1.0).
static func skill_text(kind: String, pw := 1.0) -> String:
	var secs := int(ChampionSkill.BUFF_SECS)
	match kind:
		"strike":
			return "a blow of x%s damage, and half of it on every enemy beside the target." % num(ChampionSkill.STRIKE)
		"volley":
			return "hits up to 3 enemies near the target for x%s damage each." % num(ChampionSkill.VOLLEY)
		"heal":
			return "heals every ally nearby by %d%% of their health." % _pc(ChampionSkill.HEAL * pw)
		"guard":
			return "allies nearby take %d%% less damage for %d s." % [_pc(ChampionSkill.GUARD * pw), secs]
		"rally":
			return "allies nearby deal %d%% more damage for %d s." % [_pc(ChampionSkill.RALLY * pw), secs]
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
		return "Walls stop %d%% of your damage: bring siege." % _pc(w)
	return "Walls still stop %d%% of your damage (%d%% without siege)." % [_pc(w * (1.0 - broke)), _pc(w)]


static func walls(kind: String, level: int) -> Dictionary:
	var w := UnitDefs.walls(kind, level)
	if w <= 0.0:
		return {"title": "Your march", "icon": Icons.res("ui_march"), "lines": ["The troops picked below. The War Camp sets how many fit."]}
	return {"title": "Walls", "icon": Icons.res("ui_defend"), "stats": [["Stop", "%d%% of your damage" % _pc(w)]],
			"lines": ["Passes, Gates, the Heart and the cities of lords have walls. They grow with the level.",
			"Siege in the march breaks them. They are gone when siege is a tenth of it, weighed by tier: one engine in every ten troops of the same tier.",
			"More than that is wasted: siege is weak against the troops behind the wall."]}


## How a god's strength in battle grows: "x1.25 Awakened, x2 Exalted, x3.2 Ascendant".
static func god_growth() -> String:
	var parts := PackedStringArray()
	for st in range(2, UnitDefs.STAGES.size()):
		parts.append("x%s %s" % [Divine._n(UnitDefs.GOD_GROWTH[st]) if st != 2 else "%.2f" % UnitDefs.GOD_GROWTH[st], UnitDefs.STAGES[st]])
	return ", ".join(parts)


static func num(v: float) -> String:
	return str(int(round(v))) if v >= 20.0 or is_equal_approx(v, round(v)) else "%.1f" % v


static func span(t: float) -> String:
	return WorldOverlay._clock(t)


static func amounts(c: Dictionary) -> String:
	var parts := PackedStringArray()
	for r in Game.RES:
		if int(c.get(r, 0)) > 0:
			parts.append("%s %s" % [UiKit.short(int(c[r])), r])
	for e in [["sigils", "Sigils"], ["relics", "Relics"], ["ichor", "Ichor"]]:
		if int(c.get(e[0], 0)) > 0:
			parts.append("%d %s" % [int(c[e[0]]), e[1]])
	for k in Game.SPEEDUPS:
		if int(c.get(k, 0)) > 0:
			parts.append("%d x %s speed-up" % [int(c[k]), Game.SPEEDUP_NAME[k]])
	return ", ".join(parts)


static func troops(u: Dictionary) -> String:
	var parts := PackedStringArray()
	for t in Game.TROOPS:
		if int(u.get(t, 0)) > 0:
			parts.append("%d %s" % [int(u[t]), Game.TROOP_NAME[t]])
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
			from.append("%s %d" % [d["name"], lv])
		else:
			from.append("a %s (not built)" % d["name"])
	var shrines: float = Game.shrines_held() * Game.SHRINE_FAITH if r == "faith" else 0.0
	var k := Game.bonus("faith") * (0.5 if Game.is_wounded() else 1.0) if r == "faith" else 1.0
	var income := (made + shrines) * k
	var stats := [["In stock", UiKit.short(int(Game.resources[r]))], ["Income", "+%s an hour" % num(income)]]
	if r == "grain":
		stats.append(["Troops eat", "%d an hour" % Game.upkeep()])
		stats.append(["Left over", "%+d an hour" % int(income - Game.upkeep())])
	if r != "faith":
		stats.append(["Safe from raids", UiKit.short(Game.protected_res())])
	elif Game.stage() < 4:
		stats.append(["Earned ever", UiKit.short(Game.faith_total)])
		stats.append(["Next stage at", UiKit.short(UnitDefs.STAGE_FAITH[Game.stage() + 1])])
	if ready > 0:
		stats.append(["To collect", UiKit.short(ready)])
	var lines: Array = [RES_TEXT[r], "Comes from: " + ", ".join(from) + ". " + RES_FROM[r]]
	if shrines > 0.0:
		lines.append("%d shrines held pay %d an hour of it." % [Game.shrines_held(), int(shrines * k)])
	return {"title": r.capitalize(), "icon": Icons.res(r), "stats": stats, "lines": lines,
			"bad": "Out of Grain: training and healing have stopped." if r == "grain" and Game.starving() else ""}


static func ichor() -> Dictionary:
	var sp := PackedStringArray()
	for k in Game.SPEEDUPS:
		sp.append("%d x %s" % [int(Game.speedups.get(k, 0)), Game.SPEEDUP_NAME[k]])
	return {"title": "Ichor", "icon": Icons.res("ichor"), "stats": [["In stock", Game.ichor],
			["Left this week", "%d min" % Game.ichor_week_left()]],
			"lines": ["The blood of broken gods. 1 Ichor finishes 1 minute of building, research or training, up to %d hours a week." % (Game.ICHOR_WEEK_MINS / 60),
			"Comes from Daily Rites, the weekly event and the end of an Age.", "Your speed-ups: " + ", ".join(sp) + "."]}


## The realm's status line on the world map: the day, the Age, the god, the army.
static func realm() -> Dictionary:
	var ph := Game.season_phase()
	var god := "at home" if Game.hero_home else ("recovering, %s" % span(Game.hero_recover) if Game.hero_recover > 0.0 else "with a march")
	var lines: Array = ["%s. %s" % [ph["name"], Season.phase_text(ph)],
			"At home: " + (troops(Game.army) if Game.army_size() > 0 else "no troops") + "."]
	if not Game.wounded.is_empty():
		lines.append("Wounded: " + troops(Game.wounded) + ".")
	return {"title": "Day %d of %d" % [Season.day_in_season(Game.day), Season.LENGTH],
			"sub": "%s: %s" % [Season.AGES[Game.age]["name"], Season.AGES[Game.age]["text"]], "icon": Icons.res("ui_season"),
			"stats": [["Stage", Game.stage_name()], ["Marches", "%d of %d" % [Game.marches.size(), Game.march_slots()]],
			[Game.god_name(), god], ["Troops a march", Game.march_cap()], ["Troops eat", "%d Grain an hour" % Game.upkeep()]],
			"lines": lines, "bad": wounded_god()}


static func wounded_god() -> String:
	return "Your god is Wounded for %s: half the Faith, no powers." % span(Game.god_wounded - Game.clock) if Game.is_wounded() else ""


static func raid() -> Dictionary:
	if Game.raid.is_empty():
		return {}
	var tide: bool = Game.raid["lord"] == "hollow"
	var stats := [["Arrives in", span(float(Game.raid["arrive"]) - Game.clock)]]
	if not tide:
		stats.append(["Their city", "level %d" % int(Game.raid["level"])])
	return {"title": "%s attacks" % Game.raid["name"], "icon": Icons.res("ui_defend"), "stats": stats,
			"bad": "They are %s." % Game.raid_odds(),
			"lines": ["A horde comes about once a day while the Tide lasts, each bigger than the last. On day 42 a Behemoth walks with it. Beat one for Faith, Relics and Sigils." if tide else "",
			"Troops at home, your god, your champion and the Walls defend. Call your marches back before they arrive.",
			"If the city falls they plunder a quarter of what the Storehouse does not protect, and your god is Wounded for %d hours." % int(Game.WOUND_SECS / 3600.0)]}


## The powers at work (the line under the top bar).
static func effects() -> Dictionary:
	var lines: Array = []
	var seen := {}
	for e in Game.effects:
		if seen.has(e["id"]) or not Divine.POWERS.has(e["id"]):
			continue
		seen[e["id"]] = true
		lines.append("%s, %s left: %s" % [Divine.POWERS[e["id"]]["name"], span(Game.effect_left(e["id"])), Divine.power_text(e["id"], Game.pw(e["id"]))])
	if Game.veil_marches > 0:
		lines.append("%s: %s" % [Divine.POWERS["veilstep"]["name"], Divine.power_text("veilstep", Game.pw("veilstep"))])
	if lines.is_empty() and not Game.is_wounded():
		return {}
	return {"title": "At work now", "icon": Icons.res("ui_powers"), "lines": lines, "bad": wounded_god()}


## The city's status line: builders, research, training, the wounded.
static func city() -> Dictionary:
	var lines: Array = []
	for j in Game.build_queue:
		lines.append("%s rises to level %d in %s." % [Buildings.DEFS[j["id"]]["name"], int(j["to"]), span(Game.timer_left("build:" + j["id"]))])
	if Game.build_queue.is_empty():
		lines.append("No builder at work: tap a building to raise it.")
	if not Game.research_job.is_empty():
		lines.append("Research %s %d is done in %s." % [Buildings.RESEARCH[Game.research_job["id"]]["name"],
				int(Game.research_job["to"]), span(Game.timer_left("research"))])
	if not Game.training.is_empty():
		lines.append("%d troops in training, all done in %s." % [Game.training.size(), span(Game.timer_left("training"))])
	if not Game.wounded.is_empty():
		lines.append("Wounded, healing one by one: " + troops(Game.wounded) + ".")
	return {"title": "Your city", "sub": "%s stage, day %d" % [Game.stage_name(), Game.day], "icon": Icons.res("ui_city"),
			"stats": [["Sanctum", "level %d of %d" % [Game.level("sanctum"), Game.sanctum_cap()]],
			["Builders", "%d of %d busy" % [Game.build_queue.size(), Game.builders()]],
			["Beds free", Game.hospital_room()], ["Troops home", Game.army_size()]], "lines": lines}


static func march(id: int) -> Dictionary:
	var m := Game.march_by_id(id)
	if m.is_empty():
		return {}
	var lines: Array = [troops(m["units"])]
	if int(m.get("loot", {}).size()) > 0:
		lines.append("Carrying: " + amounts(m["loot"]))
	var led := PackedStringArray()
	if m.get("hero", false):
		led.append(Game.god_name())
	if m.get("champion", "") != "":
		led.append(m["champion"])
	if not led.is_empty():
		lines.append("Led by " + " and ".join(led) + ".")
	return {"title": {"attack": "Attack march", "gather": "Gatherers", "scout": "Scout"}.get(m["kind"], "March"),
			"icon": Icons.res({"attack": "ui_attack", "gather": "ui_gather", "scout": "ui_scout"}.get(m["kind"], "ui_march")),
			"stats": [["Troops", Game.march_units(m)], ["Speed", "x%.1f" % Game.march_speed(m)]], "lines": lines}


# ------------------------------------------------------------------------------------------------------ troops

static func tier_name(t: String) -> String:
	var d: Dictionary = UnitDefs.TROOPS[t]
	if d.has("elite"):
		return "Elite"
	return "Godseed" if d.get("special", false) else "Tier %d" % int(d["tier"])


## Why a troop can't be trained yet.
static func unlock_text(t: String) -> String:
	var d: Dictionary = UnitDefs.TROOPS[t]
	if d.has("elite"):
		return "%s, Ascendant" % UnitDefs.DOMAINS[d["elite"]]["name"]
	if d.get("special", false):
		return "Ember only"
	var st: int = int(d["tier"]) - 1
	if st <= Game.stage():
		return "Build a %s" % Buildings.DEFS[Buildings.CLASS_BUILDING[d["cls"]]]["name"]
	return "%s stage" % UnitDefs.STAGES[st]


## "20% more against cavalry" from the counter table.
static func _against(cls: String, better: bool, full := false) -> String:
	var base := UnitDefs.counter(cls, "hero", false)
	var parts := PackedStringArray()
	for other in UnitDefs.CLASSES:
		var mine := UnitDefs.counter(cls, other, false) / base
		var theirs := UnitDefs.counter(other, cls, false) / UnitDefs.counter(other, "hero", false)
		if better and mine > 1.01:
			parts.append("%s (%d%% more damage)" % [CLASS_NAME[other].to_lower(), int(round((mine - 1.0) * 100.0))])
		elif not better and theirs > 1.01:
			parts.append("%s (they deal %d%% more)" % [CLASS_NAME[other].to_lower(), int(round((theirs - 1.0) * 100.0))])
	if better and cls == "siege":
		parts.append("walls (a tenth of a march in siege breaks them)")
	if not better and base < 0.99 and not full:
		parts.append("troops of every kind (x%s damage)" % num(base))
	return ", ".join(parts)


static func troop(t: String) -> Dictionary:
	var d: Dictionary = UnitDefs.TROOPS[t]
	var cls: String = d["cls"]
	var s := UnitDefs.troop_stats(t)
	var cost := Game.cost_of(t)
	var stats := [["Attack", num(s["atk"])], ["Health", num(s["hp"])], ["Defence", num(s["def"])], ["Speed", "%.2f" % s["speed"]],
			["Carries", UnitDefs.carry(t)], ["Eats", "%d Grain an hour" % UnitDefs.upkeep(t)],
			["At home", int(Game.army.get(t, 0))], ["Wounded", int(Game.wounded.get(t, 0))]]
	if d.get("special", false):   # its numbers are its own, not the class table's
		stats = stats.slice(4)
	var pace := Game.bonus("train_speed") * Game.class_speed(t)
	var strong := _against(cls, true)
	var weak := _against(cls, false, d.get("full", false))
	return {"title": d["name"], "sub": "%s %s" % [tier_name(t), CLASS_NAME[cls].to_lower()], "icon": Icons.troop(t), "stats": stats,
			"good": "Strong against " + strong + "." if strong != "" else "", "bad": "Weak against " + weak + "." if weak != "" else "",
			"lines": [trait_text(d.get("trait", "")),
			"Cost: %s; %s s to train." % [amounts(cost), num(float(cost["time"]) / pace)],
			"" if Game.unlocked(t) else "Locked. Opens at: %s%s" % [unlock_text(t), _stage_needs(t)]]}


static func _stage_needs(t: String) -> String:
	var d: Dictionary = UnitDefs.TROOPS[t]
	var st := 4 if d.has("elite") else int(d["tier"]) - 1
	if d.get("special", false) or st <= Game.stage():
		return "."
	return " (%s Faith earned, Sanctum %d)." % [UiKit.short(UnitDefs.STAGE_FAITH[st]), 5 * st]


# ------------------------------------------------------------------------------------------------------ champions, gods

static func champion(id: String) -> Dictionary:
	var cd: Dictionary = UnitDefs.CHAMPIONS[id]
	var own: bool = Game.champs.has(id)
	var kin: bool = cd["domain"] == Game.domain
	var out := {"title": cd["name"], "sub": "%s, %s" % [cd["rarity"], UnitDefs.DOMAINS[cd["domain"]]["name"]], "icon": Icons.portrait(id),
			"lines": ["%s: %s" % [cd["skill_name"], skill_text(cd["skill"], UnitDefs.RARITY[cd["rarity"]])],
			"Uses it after 5 s of fighting, then every %s s." % num(10.0 / (Champions.skill_rate(Game.champs[id]) if own else 1.0)),
			"" if cd["rarity"] == "Rare" else "%s: %d%% more health, damage and skill than a Rare champion." % [cd["rarity"],
			_pc(UnitDefs.RARITY[cd["rarity"]] - 1.0)]]}
	if own:
		var c: Dictionary = Game.champs[id]
		var pw := Game.champ_power(id)
		var mb := Champions.march_bonus(c)
		out["stats"] = [["Level", "%d of %d" % [int(c["lv"]), Champions.MAX_LV]], ["Stars", "%d of %d" % [int(c["stars"]), Champions.MAX_STARS]],
				["Health", "x%.2f" % pw["hp"]], ["Damage", "x%.2f" % pw["dmg"]]]
		if int(c["lv"]) < Champions.MAX_LV:
			out["stats"].append(["XP", "%d / %d" % [int(c["xp"]), Champions.xp_need(int(c["lv"]))]])
		if float(mb["attack"]) > 0.0 or float(mb["defence"]) > 0.0:
			out["lines"].append("The march gets +%d%% attack, +%d%% defence." % [int(round(mb["attack"] * 100)), int(round(mb["defence"] * 100))])
	else:
		out["stats"] = [["Recruit for", "%d Sigils" % Champions.RECRUIT[cd["rarity"]]], ["You have", "%d" % Game.sigils]]
	if kin:
		out["good"] = "Kinship: of your god's domain, so +%d%% health and damage." % _pc(Champions.KINSHIP)
	return out


static func god_body(body: String) -> Dictionary:
	var bodies: Array = UnitDefs.DOMAINS[Game.domain]["bodies"]
	var a := Divine.aspect(Game.domain, 2, maxi(0, bodies.find(body)))
	return {"title": UnitDefs.GODS[body]["name"], "sub": "Awakened body of %s" % UnitDefs.DOMAINS[Game.domain]["god"],
			"icon": Icons.portrait(body), "stats": [["Strength now", "x%s" % str(UnitDefs.GOD_GROWTH[Game.stage()])]],
			"lines": [_first_up(a["text"]) + ".", "Health and damage grow with the stage: %s." % god_growth(),
			"You pick one body for the Age. Only the Rite of Rebirth swaps it (%d left)." % Game.rebirths]}


static func domain(dm: String) -> Dictionary:
	var d: Dictionary = UnitDefs.DOMAINS[dm]
	var names := PackedStringArray()
	for p in Divine.ORDER[dm]:
		names.append(Divine.POWERS[p]["name"])
	return {"title": d["name"], "sub": d["god"], "icon": Icons.domain(dm), "lines": [Tutorial.PITCH[dm],
			"Powers: " + ", ".join(names) + ". Elite troop: " + UnitDefs.TROOPS[d["elite"]]["name"] + ".",
			"You can change your god for free until the seed becomes a Sapling."]}


static func power(id: String) -> Dictionary:
	var p: Dictionary = Divine.POWERS[id]
	var rk := Game.power_rank(id)
	var dur := Game.power_secs(id)
	var stats := [["Wakes at", UnitDefs.STAGES[int(p["stage"])]], ["Rank", "%d (effect x%.1f)" % [rk, Game.pw(id)]],
			["Recharges in", span(Game.power_recharge(id))]]
	if dur > 0.0:
		stats.append(["Lasts", span(dur)])
	var state := ""
	match Game.power_state(id):
		"wait": state = "Ready again in %s." % span(Game.power_wait(id))
		"locked": state = "Asleep until your god is %s." % UnitDefs.STAGES[int(p["stage"])]
		"wounded": state = wounded_god()
	return {"title": p["name"], "sub": "Divine power of " + UnitDefs.DOMAINS[p["domain"]]["name"], "icon": Icons.power(id), "stats": stats,
			"bad": state, "lines": [Divine.power_text(id, Game.pw(id)), {"hollow": "Cast it, then tap a place the Hollow hold.",
			"node": "Cast it, then tap a resource field."}.get(p["target"], "Works for your whole realm at once.")]}


static func aspect(st: int, pick: int) -> Dictionary:
	var a := Divine.aspect(Game.domain, st, pick)
	var other := Divine.aspect(Game.domain, st, 1 - pick)
	var picked: bool = Game.aspects.has(st)
	var state := "Pick one of the two; the pick holds for the Age."
	if picked and int(Game.aspects[st]) == pick:
		state = "This is your pick."
	elif picked:
		state = "You picked %s. The Rite of Rebirth can swap them (%d left)." % [other["name"], Game.rebirths]
	elif Game.stage() < st:
		state = "Opens when your god is %s." % UnitDefs.STAGES[st]
	return {"title": a["name"], "sub": "%s Aspect of %s" % [UnitDefs.STAGES[st], UnitDefs.DOMAINS[Game.domain]["name"]],
			"icon": Icons.domain(Game.domain), "lines": [_first_up(a["text"]) + ".", state, "The other: %s, %s." % [other["name"], other["text"]]]}


static func _first_up(t: String) -> String:
	return t.left(1).to_upper() + t.substr(1)


static func talent(id: String, t: String) -> Dictionary:
	var td: Dictionary = Champions.TALENTS[t]
	var rk := int(Game.champs[id].get("talents", {}).get(t, 0))
	return {"title": td["name"], "sub": "%s talent" % Champions.PATH_NAME[td["path"]], "icon": Icons.res("ui_star"),
			"stats": [["Rank", "%d of %d" % [rk, Champions.TALENT_MAX]], ["Points left", Champions.talent_points(Game.champs[id])]],
			"lines": ["Each rank: %s." % td["text"], "Works on the marches this champion leads." if td["path"] == "field" \
			else "Works for your city while this is your lead champion."]}


static func gear(id: String, slot: String) -> Dictionary:
	var t := int(Game.champs[id]["gear"][slot])
	var lines: Array = [Champions.SLOT_TEXT[slot] + "."]
	if t < Champions.TIER_NAME.size() - 1:
		lines.append("Next: %s, for %s. Needs Forge level %d (yours: %d)." % [Champions.TIER_NAME[t + 1],
				amounts(Champions.gear_cost(t + 1)), Champions.forge_needed(t + 1), Game.level("forge")])
	return {"title": Champions.SLOT_NAME[slot], "sub": "%s, tier %d" % [Champions.TIER_NAME[t], t] if t > 0 else "Nothing forged yet",
			"icon": Icons.res("ui_relic"), "stats": [["Relics", Game.relics], ["Ore", UiKit.short(int(Game.resources["ore"]))]], "lines": lines}


static func banner(b: Array) -> Dictionary:
	var ok: bool = Game.keeper_level() >= int(b[1])
	return {"title": b[2], "sub": "Banner", "icon": Icons.res("ui_banner"), "stats": [["Opens at", "Keeper level %d" % int(b[1])],
			["You are", "level %d" % Game.keeper_level()]], "lines": ["The colour of the cloth over your city and on your marches. Looks only."],
			"bad": "" if ok else "Keeper levels come from all the Faith you ever earn."}


# ------------------------------------------------------------------------------------------------------ marches, city

static func preset(i: int) -> Dictionary:
	var p: Dictionary = Game.presets[i]
	var full: bool = not p.get("units", {}).is_empty()
	return {"title": "Saved march %d" % (i + 1), "icon": Icons.res("ui_march"),
			"sub": ("with your god" if p.get("hero", false) else "without your god") if full else "Empty",
			"lines": [troops(p["units"]) + "." if full else "Pick troops below, then tap here to save them.",
			"Tap to pick these troops from the ones at home. To replace it, switch Save on and tap it." if full else ""]}


## A building's next level: what it gives, what it costs, what is missing.
static func building(id: String, effect: Callable) -> Dictionary:
	var d: Dictionary = Buildings.DEFS[id]
	var lv := Game.level(id)
	var out := {"title": d["name"], "sub": "%s, level %d of %d" % [d["group"], lv, Buildings.MAX_LEVEL], "icon": Icons.res("ui_build")}
	var lines: Array = [d["text"]]
	if lv < Buildings.MAX_LEVEL:
		var cost := Buildings.build_cost(id, lv + 1)
		var short := PackedStringArray()
		out["stats"] = []
		for r in Game.RES:
			if int(cost.get(r, 0)) > 0:
				out["stats"].append([r.capitalize(), "%s of %s" % [UiKit.short(int(Game.resources[r])), UiKit.short(int(cost[r]))]])
				if int(Game.resources[r]) < int(cost[r]):
					short.append("%s %s" % [UiKit.short(int(cost[r]) - int(Game.resources[r])), r])
		out["stats"].append(["Time", span(Buildings.build_time(id, lv + 1) / Game.bonus("build_speed"))])
		var a: String = effect.call(id, lv)
		var b: String = effect.call(id, lv + 1)
		if a != "":
			lines.append("Now: %s." % a)
		if b != "":
			out["good"] = "Level %d: %s." % [lv + 1, b]
		var why := Game.build_block(id)
		out["bad"] = ("Missing %s." % ", ".join(short)) if not short.is_empty() else why
	else:
		lines.append("The highest level.")
	out["lines"] = lines
	return out


static func research(id: String) -> Dictionary:
	var r: Dictionary = Buildings.RESEARCH[id]
	var lv := int(Game.research.get(id, 0))
	var lines: Array = [r["text"] + "."]
	if lv < 5:
		lines.append("Level %d costs %s and takes %s." % [lv + 1, amounts(Buildings.research_cost(lv + 1)),
				span(Buildings.research_time(lv + 1) / Game.bonus("build_speed"))])
	return {"title": r["name"], "sub": "%s research, level %d of 5" % [r["tree"], lv], "icon": Icons.res("ui_codex"), "lines": lines,
			"bad": Game.research_block(id)}


static func reward(title: String, loot: Dictionary) -> Dictionary:
	return {"title": title, "icon": Icons.res("ui_check"), "lines": ["Pays: " + amounts(loot) + "."]}
