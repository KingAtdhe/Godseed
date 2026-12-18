extends RefCounted
## What a long session keeps (leak_probe, monkey_probe LOG=1): monitors, the game's caches, signal connections.


## A static variable of a game script, read at run time (naming the class here would compile it before the autoloads).
static func _s(path: String, v: String) -> Dictionary:
	return load(path).get(v)


static func _deep(d: Dictionary) -> int:
	var n := 0
	for k in d:
		n += (d[k] as Dictionary).size() if d[k] is Dictionary else 1
	return n


static func take(tree: SceneTree) -> Dictionary:
	var root := tree.root
	var g := root.get_node("Game")
	var conns := 0
	for s in g.get_signal_list():
		conns += g.get_signal_connection_list(s["name"]).size()
	var sfx := root.get_node("Sfx")
	return {
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"mb": snappedf(OS.get_static_memory_usage() / 1048576.0, 0.1),
		"vmb": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1),
		"tmb": snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, 0.1),
		"tweens": tree.get_processed_tweens().size(),
		"game_conns": conns,
		"sfx_kids": sfx.get_child_count(), "sfx_streams": sfx._streams.size(), "cues": sfx.cues_heard.size(),
		"ft_glyphs": _deep(_s("res://scripts/ui/fast_text.gd", "_glyphs")), "ft_lines": _s("res://scripts/ui/fast_text.gd", "_lines").size(), "ft_seen": _deep(_s("res://scripts/ui/fast_text.gd", "_seen")),
		"skin": _s("res://scripts/ui/ui_skin.gd", "_cache").size() + _s("res://scripts/ui/ui_skin.gd", "_flat").size() + _s("res://scripts/ui/ui_skin.gd", "_wide").size(),
		"lang": _s("res://scripts/ui/lang.gd", "_tokens").size() + _s("res://scripts/ui/lang.gd", "_rev").size(),
		"props": _s("res://scripts/world/map_props.gd", "_mats").size() + _s("res://scripts/world/map_props.gd", "_prims").size() + _s("res://scripts/world/map_props.gd", "_scenes").size() + _s("res://scripts/world/map_props.gd", "_far_meshes").size(),
		"icons": _s("res://scripts/game/icons.gd", "_cache").size(), "look": _s("res://scripts/fx/look.gd", "_rim_cache").size() + _s("res://scripts/fx/look.gd", "_pool_mats").size(),
		"ground": _s("res://scripts/fx/ground_mat.gd", "_cache").size(), "siege": _s("res://scripts/units/siege_unit.gd", "_cut").size(),
		"metas": g.get_meta_list().size(),
	}


