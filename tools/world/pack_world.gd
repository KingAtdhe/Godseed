extends SceneTree
## Packs what tools/world/paint_world.py made (IN = its out folder) into art/world/nature/Nature.res, the one file the
## game loads for the painted world: kit meshes, merged props, and every tree, crag and tuft as half floats.
##   IN=/tmp/out godot --headless --path . -s tools/world/pack_world.gd
func _initialize() -> void:
	_pack("world", "res://art/world/nature/Nature.res")
	_pack("city", "res://art/world/nature/City.res")
	quit()


func _pack(what: String, out: String) -> void:
	var dir := OS.get_environment("IN")
	if not FileAccess.file_exists(dir + "/%s.json" % what):
		return
	var w: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/%s.json" % what))
	var kb := FileAccess.get_file_as_bytes(dir + "/%s_mesh.bin" % what)
	var meshes := {}
	for e in w["meshes"]:
		var nv := int(e["nv"])
		var o := int(e["off"])
		var arr := {}
		var p := PackedVector3Array()
		var nn := PackedVector3Array()
		var u := PackedVector2Array()
		var u2 := PackedVector2Array()
		var c := PackedColorArray()
		var fp := kb.slice(o, o + nv * 12).to_float32_array()
		var fn := kb.slice(o + nv * 12, o + nv * 24).to_float32_array()
		var fu := kb.slice(o + nv * 24, o + nv * 32).to_float32_array()
		var f2 := kb.slice(o + nv * 32, o + nv * 40).to_float32_array()
		var fc := kb.slice(o + nv * 40, o + nv * 56).to_float32_array()
		for i in nv:
			p.append(Vector3(fp[i * 3], fp[i * 3 + 1], fp[i * 3 + 2]))
			nn.append(Vector3(fn[i * 3], fn[i * 3 + 1], fn[i * 3 + 2]))
			u.append(Vector2(fu[i * 2], fu[i * 2 + 1]))
			u2.append(Vector2(f2[i * 2], f2[i * 2 + 1]))
			c.append(Color(fc[i * 4], fc[i * 4 + 1], fc[i * 4 + 2], fc[i * 4 + 3]))
		arr["p"] = p
		arr["n"] = nn
		arr["u"] = u
		arr["u2"] = u2
		arr["c"] = c
		arr["i"] = kb.slice(o + nv * 56, o + nv * 56 + int(e["ni"]) * 4).to_int32_array()
		meshes[e["name"]] = arr
	var wb := FileAccess.get_file_as_bytes(dir + "/%s.bin" % what)
	var chunks := []
	for ch in w["chunks"]:
		var n := int(ch["n"])
		chunks.append({"g": ch["g"], "k": ch["k"], "at": Vector2(ch["at"][0], ch["at"][1]), "n": n,
				"b": wb.slice(int(ch["off"]), int(ch["off"]) + n * 40)})
	var r := Resource.new()
	r.set_meta("version", int(w["version"]))
	r.set_meta("meshes", meshes)
	r.set_meta("chunks", chunks)
	if what == "world":
		r.set_meta("heights", FileAccess.get_file_as_bytes(dir + "/heights.bin").to_float32_array())
	for k in ["props", "mills", "boats", "streets", "ways", "herds"]:
		if w.has(k):
			r.set_meta(k, w[k])
	var err := ResourceSaver.save(r, out, ResourceSaver.FLAG_COMPRESS)
	print("pack: %s, %d meshes, %d chunks, error %d, %.2f MB" % [what, meshes.size(), chunks.size(), err,
			FileAccess.get_file_as_bytes(out).size() / 1e6])
