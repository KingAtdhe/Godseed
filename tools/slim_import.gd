extends SceneTree
## Makes the imported files small for the phone. tools/import.sh runs it after the import:
##   godot --headless --path . -s tools/slim_import.gd      (-- check: changes nothing, fails if a file is not slimmed)
##
## It works on Godot's import output in .godot/imported, never on the art, and fixes the .md5 beside each file so
## Godot takes the result as its own import. Done here and not with import settings because (1) the settings of
## textures that come out of a GLB cannot be committed (see tools/import.sh), and (2) Godot's importer offers no
## ASTC 8x8 (2 bits per pixel, half of ETC2) and no rounding of animation keys.
##   textures    the phone's version (etc2) of every 3D texture: size and format by use (SIZES). The PC version (s3tc)
##               stays as imported. To SEE what the phone gets: tools/phone_view.sh.
##   animations  keys thinned and rounded, clips nothing plays emptied (see _slim_scene).
## SLIM_FORMAT=astc: no ETC2, for the emulator, whose software GPU reads ETC2 colours wrongly (android-run.yml).
## SLIM_FORMAT=etc2 keeps the same sizes in ETC2: the way back should a phone ever show ASTC wrongly.
## Remembers what it did in .godot/slim.json, so a second run only does what changed.
const VERSION := 2
const STAMP := "res://.godot/slim.json"

## [path pattern, colour map size, normal map size, ORM size, glow map size, colour format]: the first match counts.
## 0 = leave alone. Powers of two only (Godot 4.3 makes broken ASTC 8x8 mipmaps of other sizes).
## Worked out from the closest zoom (1080 pixels high): a unit in battle gets about 190 pixels per metre; with the new
## atlases (tools/textures/reatlas.py, 24 Dec 2026) a 1024 px map holds about 450 per metre of a man, 512 about 230.
## Formats: "fine" = ASTC 4x4 (8 bits a pixel) for the battlefield's ground and the trees. "good" = ETC2
## (4 bits): every body. (Gods in "fine" with 1024 px normals would be 19 MB more in the app.) "plain" = ASTC 8x8
## (2 bits): weapons and what is seen from far off. Normal maps are always EAC RG11 (8 bits, two exact
## channels): ASTC 8x8 broke them into flat squares, every plate and fold went to clay. Glow maps keep 1024: thin
## bright lines suffer first, and a mostly black map packs to little.
const SIZES := [
	["art/terrain/*", 0, 0, 0, 0, "plain"],
	["art/textures/T_GroundNoise.png", 0, 0, 0, 0, "plain"],
	["art/textures/T_FieldMask.png", 0, 0, 0, 0, "plain"],
	["art/textures/T_Field_*", 0, 0, 0, 0, "plain"],
	["art/textures/T_Grass*", 1024, 512, 512, 512, "fine"],
	["art/textures/T_Steppe*", 1024, 512, 512, 512, "fine"],
	["art/textures/T_Snow*", 1024, 512, 512, 512, "fine"],
	["art/textures/T_Marsh*", 1024, 512, 512, 512, "fine"],
	["art/textures/T_Ash*", 1024, 512, 512, 512, "fine"],
	["art/textures/T_Soil*", 1024, 512, 512, 512, "fine"],
	["art/textures/T_Rock*", 1024, 512, 512, 512, "fine"],
	["art/textures/*", 1024, 512, 512, 512, "plain"],
	["art/city/villager/*", 512, 256, 128, 128, "plain"],
	["art/city/*", 1024, 512, 256, 1024, "plain"],
	["art/world/nature/*", 0, 0, 0, 0, "plain"],   # painted maps and the kit: as imported
	["art/world/tree_*", 512, 256, 128, 128, "fine"],
	["art/world/*", 1024, 512, 256, 1024, "plain"],
	["art/gods/parts/*", 512, 256, 128, 512, "good"],
	["art/gods/*_*_*_*/SM_*", 512, 256, 128, 512, "good"],   # their weapons
	["art/gods/*", 1024, 512, 256, 1024, "good"],
	["art/flameborn/*", 1024, 512, 256, 1024, "good"],
	["art/champions/*_*_*/SM_*", 512, 256, 128, 512, "plain"],   # weapons
	["art/troops/*_*_*/SM_*", 512, 256, 128, 512, "plain"],
	["art/*", 1024, 512, 256, 1024, "good"],
]

var _stamp := {}
var _not_shipped: PackedStringArray   # the export preset's exclude_filter
var _check := false
var _jobs: Array = []
var _results: Array = []
var _bad: Array = []


func _initialize() -> void:
	_check = "check" in OS.get_cmdline_user_args()
	var t0 := Time.get_ticks_msec()
	if FileAccess.file_exists(STAMP):
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(STAMP))
		if j is Dictionary:
			_stamp = j
	var preset := ConfigFile.new()
	if preset.load("res://export_presets.cfg") == OK:
		_not_shipped = String(preset.get_value("preset.0", "exclude_filter", "")).split(",", false)
		# the extra pack's files leave the APK but ship all the same (tools/packs.py): slim them too
		var more := {}
		for f in preset.get_value("preset.1", "export_files", PackedStringArray()):
			more[String(f).trim_prefix("res://")] = true
		_not_shipped = PackedStringArray(Array(_not_shipped).filter(func(p): return not more.has(String(p).strip_edges())))
	_walk("res://art")
	var before := 0
	var after := 0
	var only := OS.get_environment("ONLY")   # a part of the path, for trying things out
	if only != "":
		_jobs = _jobs.filter(func(j): return only in j["src"])
	var todo := _jobs.filter(func(j): return not _done(j))
	if _jobs.is_empty():
		print("slim_import: nothing imported yet, run tools/import.sh")
		quit(1)
		return
	print("slim_import: %d files, %d to do" % [_jobs.size(), todo.size()])
	if _check:
		for j in todo:
			print("  not slimmed: ", j["src"])
		quit(1 if not todo.is_empty() else 0)
		return
	for j in _jobs:
		j["size0"] = _size(j["out"])
	var tex := todo.filter(func(j): return j["kind"] == "tex")
	_results.resize(tex.size())
	if not tex.is_empty():
		var id := WorkerThreadPool.add_group_task(func(i): _results[i] = _slim_texture(tex[i]), tex.size())
		WorkerThreadPool.wait_for_group_task_completion(id)
		for i in tex.size():
			_finish(tex[i], _results[i])
	for j in todo:
		if j["kind"] == "scene":
			_finish(j, _slim_scene(j))
	for j in _jobs:
		before += j["size0"]
		after += _size(j["out"])
	var f := FileAccess.open(STAMP, FileAccess.WRITE)
	f.store_string(JSON.stringify(_stamp, " "))
	f.close()
	print("slim_import: %.1f -> %.1f MB in %d s, %d failed" % [before / 1e6, after / 1e6, (Time.get_ticks_msec() - t0) / 1000,
			_bad.size()])
	for b in _bad:
		print("  FAILED ", b)
	quit(1 if not _bad.is_empty() else 0)


func _walk(dir: String) -> void:
	if FileAccess.file_exists(dir + "/.gdignore"):
		return
	for d in DirAccess.get_directories_at(dir):
		_walk(dir + "/" + d)
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".import"):
			_add(dir + "/" + f.trim_suffix(".import"))


func _add(src: String) -> void:
	for p in _not_shipped:
		if src.trim_prefix("res://").match(p.strip_edges()):
			return
	var cfg := ConfigFile.new()
	if cfg.load(src + ".import") != OK:
		return
	var dest: Array = cfg.get_value("deps", "dest_files", [])
	var j := {"src": src, "dest": dest}
	match cfg.get_value("remap", "importer", ""):
		"texture":
			var out: String = cfg.get_value("remap", "path.etc2", "")
			var px := _wanted(src.trim_prefix("res://"))
			if out == "" or px == 0:
				return
			j["kind"] = "tex"
			j["out"] = out
			j["px"] = px
			j["fmt"] = "etc2" if OS.get_environment("SLIM_FORMAT") == "etc2" else _format(src.trim_prefix("res://"))
			if OS.get_environment("SLIM_FORMAT") == "astc" and j["fmt"] == "etc2":
				j["fmt"] = "astc4"
			j["how"] = "v%d %s %d" % [VERSION, j["fmt"], px]
		"scene":
			j["kind"] = "scene"
			j["out"] = cfg.get_value("remap", "path", "")
			j["how"] = "v%d scene" % VERSION
		_:
			return
	if FileAccess.file_exists(j["out"]):
		_jobs.append(j)


func _wanted(path: String) -> int:
	var base := path.get_basename()
	var col := 1
	if base.ends_with("_N") or base.ends_with("_normal"):
		col = 2
	elif base.ends_with("_ORM") or base.ends_with("_rm"):
		col = 3
	elif base.ends_with("_E"):
		col = 4
	for s: Array in SIZES:
		if path.match(s[0]):
			return s[col]
	return 0


func _format(path: String) -> String:
	var base := path.get_basename()
	if base.ends_with("_N") or base.ends_with("_normal"):
		return "rg11"
	if base.ends_with("_ORM") or base.ends_with("_rm") or base.ends_with("_E"):
		return "astc8"
	for s: Array in SIZES:
		if path.match(s[0]):
			return {"fine": "astc4", "good": "etc2"}.get(s[5], "astc8")
	return "astc8"


func _size(p: String) -> int:
	var f := FileAccess.open(p, FileAccess.READ)
	return f.get_length() if f else 0


## Already slimmed, and neither the import nor the rule changed since.
func _done(j: Dictionary) -> bool:
	var s: Dictionary = _stamp.get(j["src"], {})
	return s.get("how", "") == j["how"] and s.get("md5", "") == FileAccess.get_md5(j["out"])


func _finish(j: Dictionary, ok: bool) -> void:
	if not ok:
		_bad.append(j["src"])
		return
	_stamp[j["src"]] = {"how": j["how"], "md5": FileAccess.get_md5(j["out"])}
	# Godot imports a file again when the md5 of its outputs (all of them, one after the other) is not the noted one
	var md := HashingContext.new()
	md.start(HashingContext.HASH_MD5)
	for d in j["dest"]:
		md.update(FileAccess.get_file_as_bytes(d))
	var sum := md.finish().hex_encode()
	var note := _md5_file(j["out"])
	var txt := FileAccess.get_file_as_string(note)
	var re := RegEx.create_from_string("dest_md5=\"[0-9a-f]*\"")
	var f := FileAccess.open(note, FileAccess.WRITE)
	f.store_string(re.sub(txt, "dest_md5=\"%s\"" % sum))
	f.close()


func _md5_file(out: String) -> String:
	var n := out.get_file()
	return out.get_base_dir() + "/" + n.substr(0, n.rfind("-") + 33) + ".md5"


# --------------------------------------------------------------------------------------------------- textures

func _slim_texture(j: Dictionary) -> bool:
	var img := Image.load_from_file(ProjectSettings.globalize_path(j["src"]))
	if img == null or img.is_empty():
		return false
	var n := (j["src"] as String).get_basename()
	var normal := n.ends_with("_N") or n.ends_with("_normal")
	img.convert(Image.FORMAT_RGBA8 if img.detect_alpha() != Image.ALPHA_NONE else Image.FORMAT_RGB8)
	var big := maxi(img.get_width(), img.get_height())
	if big > int(j["px"]):
		var k := float(j["px"]) / big
		img.resize(maxi(4, roundi(img.get_width() * k)), maxi(4, roundi(img.get_height() * k)), Image.INTERPOLATE_LANCZOS)
	img.generate_mipmaps(normal)
	var small := img.duplicate() as Image if OS.get_environment("SLIM_VIEW") != "" else null
	match j["fmt"]:
		"rg11":
			img.convert(Image.FORMAT_RG8)
			img.compress(Image.COMPRESS_ETC2, Image.COMPRESS_SOURCE_NORMAL)
			if img.get_format() != Image.FORMAT_ETC2_RG11:
				return false
		"etc2":
			img.compress(Image.COMPRESS_ETC2, Image.COMPRESS_SOURCE_GENERIC)
		"astc4":
			img.compress(Image.COMPRESS_ASTC, Image.COMPRESS_SOURCE_GENERIC, Image.ASTC_FORMAT_4x4)
			if img.get_format() != Image.FORMAT_ASTC_4x4:
				return false
		_:
			img.compress(Image.COMPRESS_ASTC, Image.COMPRESS_SOURCE_GENERIC, Image.ASTC_FORMAT_8x8)
			if img.get_format() != Image.FORMAT_ASTC_8x8:
				return false
	if not img.is_compressed():
		return false
	if OS.get_environment("SLIM_VIEW") != "":   # tools/phone_view.sh: the same picture where this computer looks for it
		var pc := (j["out"] as String).replace(".etc2.ctex", ".s3tc.ctex")
		if FileAccess.file_exists(pc):
			var see := img
			if j["fmt"] in ["rg11", "etc2"]:     # (nothing here unpacks EAC or ETC2; BC5 and BC1 are their twins, bit for bit)
				see = small
				see.compress(Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_NORMAL if j["fmt"] == "rg11" else Image.COMPRESS_SOURCE_GENERIC)
			_store(pc, see)
	return _store(j["out"], img)


## The .ctex layout of Godot 4.3 to 4.7 (CompressedTexture2D): keeps the imported header's flags, new size and data.
func _store(to: String, img: Image) -> bool:
	var old := FileAccess.get_file_as_bytes(to)
	if old.size() < 52 or old.slice(0, 4).get_string_from_ascii() != "GST2" or old.decode_u32(4) != 1:
		return false
	var head := old.slice(0, 36)
	head.encode_u32(8, img.get_width())
	head.encode_u32(12, img.get_height())
	var f := FileAccess.open(to, FileAccess.WRITE)
	f.store_buffer(head)
	f.store_32(0)   # raw image data
	f.store_16(img.get_width())
	f.store_16(img.get_height())
	f.store_32(img.get_mipmap_count())
	f.store_32(img.get_format())
	f.store_buffer(img.get_data())
	f.close()
	return true


# ------------------------------------------------------------------------------------------------- animations

## Keys whose removal moves a bone less than this (degrees). Fingers are a few pixels long in the closest battle view.
const TOL_BODY := 0.5
const TOL_FINGER := 1.5
const FINGERS := ["Thumb", "Index", "Middle", "Ring", "Pinky"]
## Rotations are rounded to this many steps per unit (0.02 degrees) and times to 1/960 s: the rounded-off bits pack well.
const ROT_STEPS := 4096.0
## RiggedUnit cuts its Attack out of a short window of these long clips ([from, to] in seconds, with a margin); the
## rest is never played. Keep in step with RiggedUnit._alias_clips.
const WINDOWS := {"slash": [0.4, 3.0], "shoot": [1.8, 3.5]}


func _slim_scene(j: Dictionary) -> bool:
	var ps := ResourceLoader.load(j["out"], "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if ps == null:
		return false
	var root_node := ps.instantiate()
	var changed := false
	var src: String = j["src"]
	var units: bool = src.get_file().begins_with("SK_") and not "/city/" in src
	for ap: AnimationPlayer in root_node.find_children("*", "AnimationPlayer", true, false):
		for ln in ap.get_animation_library_list():
			var lib := ap.get_animation_library(ln)
			if units and lib.has_animation("walk") and lib.has_animation("run"):
				lib.remove_animation("run")   # RiggedUnit.play("Run") is never called
			for n in lib.get_animation_list():
				var a := lib.get_animation(n)
				_thin(a, WINDOWS[n] if units and WINDOWS.has(n) and a.length > 4.0 else [])
				changed = true
	for mi: MeshInstance3D in root_node.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh is ArrayMesh and _round_mesh(mi.mesh):
			changed = true
	root_node.free()
	# not packed by Godot (4 KB blocks): the APK packs the whole file, which is smaller
	return not changed or ResourceSaver.save(ps, j["out"], 0) == OK


## The same clip with fewer keys: a key goes when the line between its neighbours passes close enough to it.
func _thin(a: Animation, window: Array) -> void:
	for t in a.get_track_count():
		var ty := a.track_get_type(t)
		if not ty in [Animation.TYPE_ROTATION_3D, Animation.TYPE_POSITION_3D, Animation.TYPE_SCALE_3D] or a.track_is_compressed(t):
			continue
		var times := PackedFloat64Array()
		var vals: Array = []
		for k in a.track_get_key_count(t):
			var at := a.track_get_key_time(t, k)
			if window.is_empty() or (at >= window[0] and at <= window[1]):
				times.append(at)
				vals.append(a.track_get_key_value(t, k))
		if vals.is_empty():
			continue
		var tol := 0.0
		var path := String(a.track_get_path(t))
		if ty == Animation.TYPE_ROTATION_3D:
			tol = deg_to_rad(TOL_FINGER if FINGERS.any(func(f): return f in path) else TOL_BODY)
		else:   # 0.2% of the track's own size
			for v: Vector3 in vals:
				tol = maxf(tol, v.length() * 0.002)
		var keep := {0: true, vals.size() - 1: true}
		var spans: Array = [[0, vals.size() - 1]]
		while not spans.is_empty():
			var s: Array = spans.pop_back()
			var worst := tol
			var wi := -1
			for i in range(s[0] + 1, s[1]):
				var u := (times[i] - times[s[0]]) / maxf(times[s[1]] - times[s[0]], 0.000001)
				var e := _turn(vals[s[0]].slerp(vals[s[1]], u), vals[i]) if ty == Animation.TYPE_ROTATION_3D \
						else (vals[s[0]].lerp(vals[s[1]], u) as Vector3).distance_to(vals[i])
				if e > worst:
					worst = e
					wi = i
			if wi >= 0:
				keep[wi] = true
				spans.append([s[0], wi])
				spans.append([wi, s[1]])
		for k in range(a.track_get_key_count(t) - 1, -1, -1):
			a.track_remove_key(t, k)
		var order := keep.keys()
		order.sort()
		for i in order:
			var v: Variant = vals[i]
			if ty == Animation.TYPE_ROTATION_3D:
				v = Quaternion(roundf(v.x * ROT_STEPS), roundf(v.y * ROT_STEPS), roundf(v.z * ROT_STEPS), roundf(v.w * ROT_STEPS)) / ROT_STEPS
			a.track_insert_key(t, minf(roundf(times[i] * 960.0) / 960.0, a.length), v)


## Skinned meshes come uncompressed from Godot's importer (32-bit floats). Positions are rounded to 1/16384 of the
## model's size, texture coordinates to 1/8192 and skin weights to 1/255: far below a pixel, and the zeroed bits pack.
func _round_mesh(m: ArrayMesh) -> bool:
	var surfs: Array = m.get("_surfaces")
	var any := false
	for d: Dictionary in surfs:
		var n: int = d["vertex_count"]
		var vd: PackedByteArray = d["vertex_data"]
		if int(d["format"]) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES or vd.size() != n * 20:
			continue   # already 16 bits, or not position + normal + tangent
		var box: AABB = d["aabb"]
		var step := pow(2.0, ceilf(log(maxf(box.get_longest_axis_size(), 0.0001)) / log(2.0)) - 14.0)
		var out := _round_floats(vd.slice(0, n * 12), step)
		out.append_array(vd.slice(n * 12))
		d["vertex_data"] = out
		var ad: PackedByteArray = d.get("attribute_data", PackedByteArray())
		if ad.size() == n * 8 and int(d["format"]) & Mesh.ARRAY_FORMAT_TEX_UV:
			d["attribute_data"] = _round_floats(ad, 1.0 / 8192.0)
		var sd: PackedByteArray = d.get("skin_data", PackedByteArray())
		if sd.size() == n * 16:
			for i in n:
				var at := i * 16 + 8
				var big := 0
				var left := 65535
				for k in 4:
					var w := sd.decode_u16(at + k * 2)
					if w > sd.decode_u16(at + big * 2):
						big = k
				for k in 4:
					if k != big:
						var w := (sd.decode_u16(at + k * 2) + 128) / 257 * 257
						sd.encode_u16(at + k * 2, w)
						left -= w
				sd.encode_u16(at + big * 2, left)
			d["skin_data"] = sd
		any = true
	if any:
		m.set("_surfaces", surfs)
	return any


func _round_floats(b: PackedByteArray, step: float) -> PackedByteArray:
	var f := b.to_float32_array()
	for i in f.size():
		f[i] = roundf(f[i] / step) * step
	return f.to_byte_array()


## Angle between two rotations; exact for small ones, where Quaternion.angle_to rounds.
func _turn(p: Quaternion, q: Quaternion) -> float:
	return 4.0 * asin(minf(1.0, 0.5 * minf((p - q).length(), (p + q).length())))
