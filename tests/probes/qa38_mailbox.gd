extends "res://tests/probes/pacing_sim.gd"
## Can a day's tiding still be reached in Mail before it runs out? (not shipped, QA 21 Dec 2026)
## The computer player of pacing_sim.gd plays a whole Age; every letter's arrival is logged. For each tiding letter we
## count the letters that came after it within its answer window (Tidings.LASTS): the Mail list shows the newest 8
## rows, letters that wait for an answer first (before 21 Dec 2026 simply the newest: 8 newer letters pushed a tiding off
## the list before it ran out, and its default happened).
## DOMAIN=ember STEP=20 QUIET=1 godot --headless --path . --fixed-fps 30 -s tests/probes/qa38_mailbox.gd
## Prints MAILBOX <worst> and per-tiding numbers; MAILBOX PASS when no tiding drops off the list before 12 h.
var f := 0
var came: Array = []     # [clock, mail]


func _process(_d: float) -> bool:
	f += 1
	if f != 3:
		return false
	g = root.get_node("Game")
	g.battle_ready.connect(_resolve)
	g.raid_coming.connect(func(_r): stats["raids"] += 1)
	g.mail_came.connect(func(m): came.append([int(g.clock), m]))
	quiet = true
	var dm := OS.get_environment("DOMAIN") if OS.get_environment("DOMAIN") != "" else "ember"
	_play(dm)
	var shown := 8   # world_map._mail_panel shows the newest 8
	var worst := 0
	var early := 0   # tidings that left the list in their first 12 h
	var n := 0
	for i in came.size():
		var m: Dictionary = came[i][1]
		if m.get("kind", "") != "tiding":
			continue
		n += 1
		var t0: int = came[i][0]
		var newer := 0
		var before := 0   # those that also wait for an answer: only they stand above it (WorldMap._mail_panel, since 21 Dec)
		var off_at := -1
		for j in range(i + 1, came.size()):
			if int(came[j][0]) >= t0 + Tidings.LASTS:
				break
			newer += 1
			before += int(came[j][1].get("kind", "") in ["tiding", "truce"])
			if before == shown and off_at < 0:
				off_at = int(came[j][0]) - t0
		worst = maxi(worst, newer)
		if off_at >= 0 and off_at < 12 * 3600:
			early += 1
		print("  day %2d %-14s %2d newer letters in its day%s" % [int(m["day"]), m["tiding"]["id"], newer,
				("" if off_at < 0 else ", off the list after %.1f h" % (off_at / 3600.0))])
	print("MAILBOX %s: %d tidings, worst %d newer letters, %d off the list within 12 h" % [dm, n, worst, early])
	print("MAILBOX ", "PASS" if early == 0 else "FAIL")
	quit()
	return true
