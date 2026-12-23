extends SceneTree
## Sound probe (not shipped): plays a battle of about 40 units headless, in real time, and counts what is heard:
## sounds started a second, voices playing at once, copies of one sound at once. It also records the whole mix, so the
## loudness can be measured (python3 tools/audio/measure.py --wav <file>).
## godot --headless --path . -s tests/probes/sound_probe.gd      SECS=40  WAV=out.wav  DOMAIN=ember  QUICK=1  BIG=1 (a Behemoth and its host) (no --fixed-fps:
## the audio clock runs in real time)
## The second part checks the rules: limits, ducking, sliders, pause.
var game: Node
var sfx: Node
var t0 := 0
var f := 0
var stage := 0
var last := {}          # player id -> last playback position
var starts := {}        # sound -> times started
var per_sec := {}       # second -> starts
var most := 0
var most_same := {}
var sum := 0
var rec: AudioEffectRecord
var secs := float(OS.get_environment("SECS")) if OS.get_environment("SECS") != "" else 40.0


func _players(n: Node, out: Array) -> Array:
	if n is AudioStreamPlayer or n is AudioStreamPlayer3D:
		out.append(n)
	for c in n.get_children():
		_players(c, out)
	return out


func _process(_d: float) -> bool:
	f += 1
	if f == 1:
		game = root.get_node("Game")
		sfx = root.get_node("Sfx")
		game._reset()
		var dm := OS.get_environment("DOMAIN")
		if dm != "":
			game.set_domain(dm)
		game.pending_battle = {"march_id": -1, "camp": "probe", "level": 5, "biome": "steppe", "site_kind": "lair",
				"name": "Sound probe", "tier": 1, "player": {"Militia": 8, "Slinger": 6, "Outrider": 6}, "hero": true,
				"enemy": {"Militia": 8, "Slinger": 6, "Outrider": 4, "Husk": 4, "PassGuardian": 1}, "champion": game.champion}
		if OS.get_environment("BIG") != "":   # a whole late march against a Behemoth with its host of 10 lairs
			game.pending_battle["site_kind"] = "behemoth"
			game.pending_battle["level"] = 14
			game.pending_battle["player"] = {"Militia": 80, "Slinger": 60, "Outrider": 60, "Catapult": 20}
			game.pending_battle["enemy"] = game.garrison(14, "behemoth", 10.0)
			print("BIG enemy ", game.pending_battle["enemy"])
		change_scene_to_file("res://scenes/game/Battlefield.tscn")
		rec = AudioEffectRecord.new()
		AudioServer.add_bus_effect(0, rec)
		return false
	if current_scene == null:
		return false
	if stage == 0:
		stage = 1
		t0 = Time.get_ticks_msec()
		rec.set_recording_active(true)
		print("units ", root.get_tree().get_nodes_in_group("units").size())
	var t := (Time.get_ticks_msec() - t0) / 1000.0
	if stage == 1:
		_sample(t)
		if t >= secs:
			_report(t)
			stage = 2
			if not sfx.has_method("ambient"):   # the sound code before this probe
				return true
			_checks()
	return stage == 3


func _sample(t: float) -> void:
	var now := {}
	var n := 0
	for p in _players(root, []):
		if not p.playing or p.stream == null:
			last.erase(p.get_instance_id())
			continue
		var path: String = p.stream.resource_path
		if not path.contains("/sfx/"):
			continue
		n += 1
		var nm := path.get_file().get_basename()
		now[nm] = now.get(nm, 0) + 1
		var pos: float = p.get_playback_position()
		if not last.has(p.get_instance_id()) or pos < last[p.get_instance_id()] - 0.001:
			starts[nm] = starts.get(nm, 0) + 1
			per_sec[int(t)] = per_sec.get(int(t), 0) + 1
		last[p.get_instance_id()] = pos
	for nm in now:
		most_same[nm] = maxi(most_same.get(nm, 0), now[nm])
	most = maxi(most, n)
	sum += n


func _report(t: float) -> void:
	rec.set_recording_active(false)
	var wav := OS.get_environment("WAV")
	if wav != "" and rec.get_recording() != null:
		rec.get_recording().save_to_wav(wav)
	var total := 0
	var peak := 0
	for k in starts:
		total += starts[k]
	for k in per_sec:
		peak = maxi(peak, per_sec[k])
	var battle: float = current_scene.time
	print("battle %.0f s: %d sounds, %.1f a second (busiest second %d), voices at once: most %d, mean %.1f" % [
			t, total, total / t, peak, most, sum / float(f)])
	print("  %.1f frames a second; the battle's own clock ran %.0f s%s" % [f / t, battle, "" if battle > t * 0.95 else \
			": THE MACHINE IS TOO BUSY, the fight ran slow and the numbers above are too low (%.1f a second of battle)" % (total / battle)])
	var names := starts.keys()
	names.sort_custom(func(a, b): return starts[a] > starts[b])
	for k in names:
		print("  %-16s started %3d   at once %d" % [k, starts[k], most_same.get(k, 0)])
	if sfx.get("refused") != null:
		print("  held back by the limits: ", sfx.refused)


func _ok(what: String, good: bool) -> void:
	print(("  ok    " if good else "  FAIL  ") + what)


func _bus(n: String) -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(n))


func _copies(n: String) -> int:
	var c := 0
	for p in _players(sfx, []):
		if p.playing and p.stream != null and p.stream.resource_path.get_file().get_basename() == n:
			c += 1
	return c


func _checks() -> void:
	print("rules:")
	for i in 30:
		sfx.play_at("death", Vector3.ZERO)
	var deaths := 0   # the whole family: in a big battle the two places may already be taken by Hollow deaths
	for p in _players(sfx, []):
		if p.playing and p.get_meta("fam", "") == "deaths":
			deaths += 1
	_ok("30 deaths in one frame: %d of the family heard" % deaths, deaths >= 1 and deaths <= 2)
	var m0 := _bus("Music")
	var b0 := _bus("Battle")
	sfx.voice("ember_win")
	await create_timer(0.5).timeout
	_ok("a god line ducks music %.1f dB, battle %.1f dB" % [_bus("Music") - m0, _bus("Battle") - b0], _bus("Music") < m0 - 6.0)
	sfx.voice("")
	await create_timer(1.2).timeout
	_ok("back to %.1f dB after it" % _bus("Music"), absf(_bus("Music") - m0) < 0.1)
	sfx.set_volumes(-20.0, -14.0)
	sfx.music("world")
	_ok("sliders reach every bus", _bus("Music") < m0 - 5.0 and _bus("Voice") < -8.0 and _bus("Ambient") < -10.0)
	sfx.set_volumes(-88.0, -82.0)
	_ok("sliders at 0: silent", AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")) \
			and AudioServer.is_bus_mute(AudioServer.get_bus_index("Battle")))
	sfx.set_volumes(-8.0, -2.0)
	sfx.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var p0 := []
	for p in _players(sfx, []):
		if p.playing and not p.stream_paused:
			p0.append(p)
	_ok("app in the background: %d players still running %s" % [p0.size(), p0.map(func(p): return "%s(%s, parent %s)" % [
			p.stream.resource_path.get_file() if p.stream else "-", p.get_class(), p.get_parent().name])], p0.is_empty())
	sfx.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await create_timer(0.3).timeout
	_ok("music is back after it", _players(sfx, []).any(func(p): return p.playing and p.stream.resource_path.contains("/music/") \
			and not p.stream_paused))
	var stray := _players(root, []).filter(func(p): return p.bus == &"Master")
	_ok("players outside the sliders: %d" % stray.size(), stray.is_empty())
	stage = 3
