extends SceneTree
## Loads every script under res://scripts and reports any that fail to compile.
## godot --headless --path . -s tests/probes/check_scripts.gd
func _initialize():
	var bad := 0
	var n := 0
	for p in _scripts("res://scripts"):
		var s = load(p)
		n += 1
		if s == null or not s.can_instantiate():
			bad += 1
			print(p, " FAIL")
	print("checked %d scripts, %d failed" % [n, bad])
	quit()


func _scripts(dir: String) -> Array:
	var out := []
	var d := DirAccess.open(dir)
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir + "/" + f)
	for sub in d.get_directories():
		out.append_array(_scripts(dir + "/" + sub))
	return out
