class_name SfxBus
extends RefCounted
## Static door to the Sfx autoload, safe to call from any script at any time (also from tools and probes that
## compile scripts before autoloads exist). See scripts/game/sfx.gd.


static func _sfx() -> Node:
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("Sfx") if ml != null else null


static func play(n: String, vol_db: float = 0.0, pitch: float = 1.0) -> void:
	var s := _sfx()
	if s:
		s.play(n, vol_db, pitch)


static func play_at(n: String, pos: Vector3, vol_db: float = 0.0, from: float = 0.0) -> void:
	var s := _sfx()
	if s:
		s.play_at(n, pos, vol_db, from)


## How far into its file a sound's moment is (Sfx.MOMENT).
static func moment(n: String) -> float:
	var s := _sfx()
	return float(s.MOMENT.get(n, 0.0)) if s else 0.0


static func leave_battle() -> void:
	var s := _sfx()
	if s:
		s.leave_battle()


static func music(n: String, fade: float = 1.5) -> void:
	var s := _sfx()
	if s:
		s.music(n, fade)


## The bed of a place ("city", a biome, "coast"; "" = none) and the roar of a battle (0..1).
static func ambient(n: String, fade: float = 2.5) -> void:
	var s := _sfx()
	if s:
		s.ambient(n, fade)


static func crowd(level: float) -> void:
	var s := _sfx()
	if s:
		s.crowd(level)


static func voice(n: String) -> void:
	var s := _sfx()
	if s:
		s.voice(n)


## A line of the domain's god (Lore.GOD_VOICE keys, or "stage1".."stage4"); `variant` is the god's body or the
## Aspect id, for the lines that belong to it.
static func god(domain: String, key: String, variant: String = "") -> void:
	voice("%s_%s" % [domain, Lore.voice_key(domain, key, variant)])


## The god's line at a new stage where no card shows its words (the city): with its subtitle.
static func stage_line(domain: String, st: int) -> void:
	var s := _sfx()
	if s:
		s.voice("%s_stage%d" % [domain, st], true)


## The god's line for a chapter of the Missions (1-10): after `delay` s, when no other line sounds. `begun` is called as
## it starts. Its words stand on the mission card; with the card closed they are a subtitle (Sfx.chapter).
static func chapter(domain: String, ch: int, delay: float, begun: Callable = Callable()) -> void:
	var s := _sfx()
	if s:
		s.chapter("%s_chapter%d" % [domain, ch], delay, begun)


## Is there a recording of it (the extra pack may still be on its way)?
static func has_chapter(domain: String, ch: int) -> bool:
	var s := _sfx()
	return s != null and s._stream(s.VOICE_DIR, "%s_chapter%d" % [domain, ch]) != null


## A Saga moment (Sfx.CUES); a sound that gives way to one in the same moment; the war drums under the map.
static func cue(n: String, always: bool = false) -> void:
	var s := _sfx()
	if s:
		s.cue(n, always)


static func soft(n: String) -> void:
	var s := _sfx()
	if s:
		s.soft(n)


static func war_bed(on: bool) -> void:
	var s := _sfx()
	if s:
		s.war_bed(on)


## A tiding answered (world_map's Mail): "tiding_good" or "tiding_bad" by what the answer did. Bad: troops lost, goods
## taken, a mood that hurts (less of something, or more damage taken), or the odds went against you (the outcome text
## is the failure's). Everything else (gains, a good mood, a map event woken, a polite no) is good.
static func tiding_tone(id: String, i: int, done: String) -> String:
	var e: Dictionary = Tidings.all().get(id, {})
	if e.is_empty() or i < 0 or i >= e["opts"].size():
		return "tiding_good"
	var o: Dictionary = e["opts"][i]
	if o.has("fail") and done != "" and done == Lang.t(String(o["fail"].get("done", ""))):
		o = o["fail"]
	if o.has("lose") or o.has("take"):
		return "tiding_bad"
	var md: Dictionary = o.get("mood", {})
	for k in md:
		var v := float(md[k])
		if (k == "defence" and v > 1.0) or (k != "defence" and v < 1.0):
			return "tiding_bad"
	return "tiding_good"


## A lair's named chief stands in this battle (Battlefield._make_chief): its call after the opening drums, a sound of
## its own when it falls.
static func chief(u: Node) -> void:
	cue("chief")
	if u != null and u.has_signal("died"):
		u.connect("died", func(_who): cue("chief_fall"), CONNECT_ONE_SHOT)
