extends SceneTree
## The way through the mountain wall (not shipped): shut until a Pass is held, open while it is, shut again the moment
## it is lost, also after the map was closed and opened again and in a new realm. Prints PASSES PASS or PASSES FAIL.
## godot --headless --path . --fixed-fps 30 -s tests/probes/pass_probe.gd
const WORLD := "res://scenes/world/WorldMap.tscn"
var f := 0
var fails := 0
var g: Node
var inner := {}
var outer_passes := []


func _ok(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += 0 if ok else 1


func _way() -> bool:
	return current_scene._route_from_home(current_scene.gen.approach(inner)).size() >= 2


func _process(_d: float) -> bool:
	f += 1
	match f:
		3:
			g = root.get_node("Game")
			g._reset()
			g.tut = -1
			change_scene_to_file(WORLD)
		15:
			for s in current_scene.gen.sites:
				if s["kind"] == "lair" and WorldGen.ring_of(s["pos"]) == "heart" and inner.is_empty():
					inner = s
				if s["kind"] == "pass" and s["tier"] == 1:
					outer_passes.append(s["id"])
			_ok(not inner.is_empty() and not outer_passes.is_empty(), "a Heartlands lair, %d outer Passes" % outer_passes.size())
			_ok(not _way(), "no Pass held: the way is shut")
			g.site_state(outer_passes[0])["held"] = true
			change_scene_to_file(WORLD)
		30:
			_ok(_way(), "a Pass held: the way is open")
			g.site_lost.emit(outer_passes[0], "Besieged.")   # Saga says a siege's start with the same signal
			_ok(_way() and not "lost" in current_scene._toast.text, "besieged, still held: the way stays open (%s)" % current_scene._toast.text)
			g.sites[outer_passes[0]]["held"] = false
			g.site_lost.emit(outer_passes[0], "QA.")
			_ok(not _way(), "lost while the map is open: shut")
			g.sites[outer_passes[0]]["held"] = true
			change_scene_to_file(WORLD)
		45:
			_ok(_way(), "taken again: open")
			g._reset()
			change_scene_to_file(WORLD)
		60:
			_ok(not _way(), "a new realm: shut")
			print("PASSES ", "PASS" if fails == 0 else "FAIL")
			return true
	return false
