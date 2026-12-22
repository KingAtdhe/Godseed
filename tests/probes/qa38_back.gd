extends SceneTree
## Android back on the cards that move the game on (not shipped, QA 21 Dec 2026). Back closed the top card with
## queue_free, so on "Your realm is yours" the tutorial stayed at DONE for good (no Saga, tidings, Mail, Rites, raids),
## on "A champion joins you" / the first Faith it stopped until the map was opened again, and the Age's results card
## never came back. Also: a save closed on "Your realm is yours" loads with the tutorial over. And a plain card
## (the menu) still closes with back. Prints BACK PASS or BACK FAIL.
## XDG_DATA_HOME=/tmp/x godot --headless --path . --fixed-fps 30 -s tests/probes/qa38_back.gd
var g: Node
var f := 0
var fails := 0
var step := 0
var wait := 0


func _ok(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += 0 if ok else 1


func _back() -> void:
	current_scene.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)


func _cards() -> int:
	var n := 0
	for c in current_scene._blockers:
		if is_instance_valid(c) and c is ColorRect and not c.is_queued_for_deletion():
			n += 1
	return n


func _world(tut: int) -> void:
	g._reset()
	g.new_game()
	g.tut = tut
	g.buildings["sanctum"] = 2
	g.army["Militia"] = 20
	change_scene_to_file("res://scenes/world/WorldMap.tscn")


func _process(_d: float) -> bool:
	f += 1
	if f == 2:
		g = root.get_node("Game")
		_world(Tutorial.CHAMPION)
		wait = 40
	if wait > 0:
		wait -= 1
		return false
	if current_scene == null or current_scene.name == "Title":
		return false
	match step:
		0:   # "A champion joins you"
			_ok(_cards() == 1, "champion card open (%d)" % _cards())
			_back()
			wait = 5
		1:
			_ok(g.tut == Tutorial.HUNT and _cards() == 0, "back on the champion card: tutorial at HUNT (%d), card closed" % g.tut)
			g.set_tut(Tutorial.FAITH)
			wait = 10
		2:
			_ok(_cards() == 1, "first-Faith card open")
			_back()
			wait = 5
		3:
			_ok(g.tut == Tutorial.GATHER, "back on the first-Faith card: tutorial at GATHER (%d)" % g.tut)
			g.set_tut(Tutorial.DONE)   # what _update_guide does when the first gather march leaves
			current_scene._realm_is_yours()
			wait = 10
		4:
			_ok(_cards() == 1 and g.tut == Tutorial.DONE, "'Your realm is yours' open, tutorial DONE (%d)" % g.tut)
			_back()
			wait = 5
		5:
			_ok(g.tut == -1, "back on 'Your realm is yours': the tutorial is over (%d), Rites open: %s" % [g.tut, current_scene._panel.visible])
			_ok(current_scene._mail_btn.visible, "the Mail button shows")
			# a save closed on that card
			g.tut = Tutorial.DONE
			g.save_game()
			g._reset()
			g.load_game()
			_ok(g.tut == -1, "a save closed on 'Your realm is yours' loads with the tutorial over (%d)" % g.tut)
			# the menu still closes with back
			current_scene._close_panel()
			_back()
			wait = 5
		6:
			_ok(_cards() == 1, "back with nothing open: the menu")
			_back()
			wait = 5
		7:
			_ok(_cards() == 0, "back again: the menu closes")
			g.season_result = {"ranks": [["You", 1000], ["The Iron Covenant", 900], ["The Drowned Moon", 800], ["The Thornbound", 700]],
					"rank": 1, "reward": {"ichor": 100, "title": "Victor"}, "crown": ""}
			g.titles.append("Victor of the Age")
			wait = 20
		8:
			_ok(_cards() == 1, "the Age's results card is open")
			_back()
			wait = 5
		9:
			_ok(_cards() == 1, "back keeps the Age's results card (Begin the next Age is still there)")
			print("BACK PASS" if fails == 0 else "BACK FAIL (%d)" % fails)
			quit(1 if fails else 0)
			return true
	step += 1
	return false
