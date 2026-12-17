class_name Notify
## Phone notifications (GDD Live ops: opt-in push, at most 3 a day apart from attack alerts). When the app goes to
## the background, plan() lists what will happen while the player is away; deliver() hands it to the Android
## local-notification plugin (addons/local_notification, in Gradle builds; a singleton named PLUGIN). Without the
## plugin nothing is shown.
## The game asks for the permission when the player turns notifications on (Settings).

const PLUGIN := "LocalNotification"
const PER_DAY := 3
const LONG_BUILD := 900.0   # a build worth leaving the game for: 15 minutes or more
const LOG := "user://notify.cfg"   # unix times of the planned non-alerts, so the 3 a day hold over many visits


## [{at (seconds from now), title, text, alert}] from Game's timers, soonest first, capped at `room` non-alerts.
static func plan(g: Object, room: int = PER_DAY) -> Array:
	var out: Array = []
	for j in g.build_queue:
		out.append({"at": float(j["left"]) / g.bonus("build_speed"), "title": Lang.t("Building done"),
				"text": Lang.f("%s reached level %d.", [Buildings.DEFS[j["id"]]["name"], int(j["to"])]), "alert": false})
	if not g.research_job.is_empty():
		out.append({"at": g.timer_left("research"), "title": Lang.t("Research done"),
				"text": Lang.f("%s is ready.", Buildings.RESEARCH[g.research_job["id"]]["name"]), "alert": false})
	if not g.training.is_empty():
		out.append({"at": g.timer_left("training"), "title": Lang.t("Troops ready"), "text": Lang.t("Your training queue is done."),
				"alert": false})
	if not g.raid.is_empty():
		out.append({"at": maxf(0.0, float(g.raid["arrive"]) - g.clock - 300.0), "title": Lang.t("Attack coming!"),
				"text": Lang.f("%s is about to reach your city.", g.raid["name"]), "alert": true})
	elif g.tut < 0 and g._raid_next > g.clock:  # the next attack sets out while the player is away
		out.append({"at": maxf(g._raid_next, g.SHIELD_SECS) - g.clock, "title": Lang.t("Attack coming!"),
				"text": Lang.f("A rival army marches on your city. It arrives in %d minutes.", int(g.warning_secs() / 60.0)),
				"alert": true})
	out = out.filter(func(n): return float(n["at"]) > 30.0 and float(n["at"]) < 86400.0)
	out.sort_custom(func(a, b): return float(a["at"]) < float(b["at"]))
	var kept: Array = []
	var normal := 0
	for n in out:
		if n["alert"] or normal < room:
			kept.append(n)
			if not n["alert"]:
				normal += 1
	return kept


## Turns notifications on and asks for the Android 13+ permission (older phones need none).
static func turn_on() -> void:
	GameSettings.notifications = true
	if OS.get_name() == "Android":
		OS.request_permission("android.permission.POST_NOTIFICATIONS")


## True when the player should be offered notifications: after the first long build (GDD Live ops), once, and only
## in builds that can show them.
static func should_offer(g: Object) -> bool:
	return g.long_build_done and g.tut < 0 and not GameSettings.notify_asked and not GameSettings.notifications \
			and Engine.has_singleton(PLUGIN)


## The offer, as a card on `parent`. Returns its backdrop. The phone's own question comes only after a yes.
static func offer(parent: Node) -> Control:
	GameSettings.notify_asked = true
	GameSettings.save()
	var box := UiKit.modal(parent, "Shall we call you?", 900, "mail")
	var t := UiKit.label(box, "Your builders work on while you are away. GODSEED can tell you when a long build, " +
			"research or training is done, and when an attack is coming. At most 3 messages a day besides attacks. " +
			"You can change this in Settings.", 27)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
	UiKit.button(row, "Yes, tell me", func():
		turn_on()
		GameSettings.save()
		UiKit.close_modal(box), 340, 76)
	UiKit.button(row, "Not now", func(): UiKit.close_modal(box), 300, 76)
	return box.get_meta("backdrop")


static func deliver(g: Object) -> int:
	if not GameSettings.notifications or not Engine.has_singleton(PLUGIN):
		return 0
	var p := Engine.get_singleton(PLUGIN)
	p.call("cancelAll")
	var now := Time.get_unix_time_from_system()
	var shown := shown_lately(now)
	var list := plan(g, PER_DAY - shown.size())
	for n in list:
		if not n["alert"]:
			shown.append(int(now) + int(n["at"]))   # whole seconds: a ConfigFile rounds big floats
	var c := ConfigFile.new()
	c.set_value("planned", "at", shown)
	c.save(LOG)
	for i in list.size():
		var n: Dictionary = list[i]
		p.call("show", n["title"], n["text"], int(n["at"]), i + 1, bool(n["alert"]))
	return list.size()


## The planned non-alerts whose time came in the last 24 h. Those still to come were cancelled with the visit.
static func shown_lately(now: float) -> Array:
	var c := ConfigFile.new()
	if c.load(LOG) != OK:
		return []
	return Array(c.get_value("planned", "at", [])).filter(func(t): return float(t) <= now and float(t) > now - 86400.0)


static func cancel() -> void:
	if Engine.has_singleton(PLUGIN):
		Engine.get_singleton(PLUGIN).call("cancelAll")
