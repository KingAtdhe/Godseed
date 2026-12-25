extends SceneTree
## The victory card's numbers (Game.spoils) against what finish_battle really gives, for every kind of place (not shipped).
## godot --headless --path . --fixed-fps 30 -s tests/probes/spoils_probe.gd     Prints SPOILS PASS / FAIL.
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var g := root.get_node("Game")
	var bad := 0
	var n := 0
	for kind in ["lair", "pass", "shrine", "ruin", "city", "behemoth"]:
		for lv in [1, 4, 7]:
			for extra in [{}, {"brood": HollowKin.BROODS.keys()[0]}, {"chief": {"name": "x"}}]:
				if not extra.is_empty() and kind != "lair":
					continue
				g._reset()
				g.tut = -1
				g.day = 20
				var gen := WorldGen.island()
				var site := ""
				for s in gen.sites:
					if s["kind"] == kind and (kind != "city" or int(s["team"]) != 0):
						site = s["id"]
						break
				var m: Dictionary = g.send_march("attack", site, {"Militia": 2}, false, PackedVector2Array([Vector2.ZERO, Vector2(5, 0)]), {"level": lv, "site_kind": kind, "name": "x"})
				g.pending_battle = {"march_id": m["id"], "camp": site, "level": lv, "site_kind": kind, "player": {"Militia": 2}, "enemy": {"Husk": 1}}.merged(extra)
				var said: Dictionary = g.spoils(g.pending_battle)
				g.finish_battle(true, {"Militia": 2}, true)
				var got: Dictionary = m["loot"]
				n += 1
				for k in said.keys() + got.keys():
					if int(said.get(k, 0)) != int(got.get(k, 0)):
						bad += 1
						print("FAIL %s %d %s: %s said %s, got %s" % [kind, lv, extra, k, said.get(k, 0), got.get(k, 0)])
	print("SPOILS %s (%d battles, %d differences)" % ["PASS" if bad == 0 else "FAIL", n, bad])
	quit()
