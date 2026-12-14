class_name Batch
## Static batching for the Mobile renderer, which draws every MeshInstance3D surface on its own (and again in the
## shadow pass). `merge(root)` folds every static, opaque surface under `root` that shares a material (and shadow
## setting) with another into one mesh per material, in root space. Skinned meshes, anything under a scripted node
## (villagers, fire), transparent / shader materials (banner cloth, light pools, shade) are left alone.
## Call it after a group is fully built. `sources` lets one batch span several roots (the city plots); `unmerge`
## puts the originals back so the batch can be made again after one of them changes.

const KEEP_FORMAT := Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TANGENT | Mesh.ARRAY_FORMAT_COLOR \
		| Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_TEX_UV2


## Returns how many draws it saved (surfaces before minus meshes after).
static func merge(root: Node3D, sources: Array = []) -> int:
	var groups := {}   # key -> [material, shadow, [[mesh, surface, xform, mi], ...], [MeshInstance3D...]]
	var inv := root.global_transform.affine_inverse()
	var found := []
	for src in (sources if not sources.is_empty() else [root]):
		if not is_instance_valid(src) or (src as Node).is_queued_for_deletion():
			continue
		for n in (src as Node).find_children("*", "MeshInstance3D", true, false):
			found.append([n, src])
	for pair in found:
		var mi := pair[0] as MeshInstance3D
		if not _static(mi, pair[1]):
			continue
		var ok := true
		for s in mi.mesh.get_surface_count():
			var m := mi.get_active_material(s) as BaseMaterial3D
			if mi.has_meta("batch_any") and mi.get_active_material(s) != null:
				continue   # flat ground decals with one shared material (corner shade): safe to fold in
			if m == null or m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED \
					or m.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED:
				ok = false
				break
		if not ok or mi.mesh.get_surface_count() != 1:   # single-surface meshes only: all or nothing is simple
			continue
		var xf := inv * mi.global_transform
		var sh := mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s in mi.mesh.get_surface_count():
			if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var m: Material = mi.get_active_material(s)
			var fmt: int = (mi.mesh as ArrayMesh).surface_get_format(s) & KEEP_FORMAT if mi.mesh is ArrayMesh \
					else Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TANGENT | Mesh.ARRAY_FORMAT_TEX_UV
			var key := "%d|%d|%d" % [m.get_instance_id(), int(sh), fmt]
			if not groups.has(key):
				groups[key] = [m, sh, [], []]
			groups[key][2].append([mi.mesh, s, xf, mi])
			if not groups[key][3].has(mi):
				groups[key][3].append(mi)
	# only meshes whose every surface found company get folded in
	var lonely := {}
	for key in groups:
		if groups[key][2].size() < 2:
			for mi in groups[key][3]:
				lonely[mi] = true
	var saved := 0
	var done := {}
	for key in groups:
		var g: Array = groups[key]
		var mis: Array = g[3].filter(func(mi): return not lonely.has(mi))
		if g[2].size() < 2 or mis.is_empty():
			continue
		var st := SurfaceTool.new()
		var count := 0
		for p in g[2]:
			if lonely.has(p[3]):
				continue
			st.append_from(p[0], p[1], p[2])
			count += 1
		if count < 2:
			continue
		var out := MeshInstance3D.new()
		out.name = "Batch"
		out.set_meta("batch", true)
		out.mesh = st.commit()
		out.material_override = g[0]
		out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if g[1] \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(out)
		saved += count - 1
		for mi in mis:
			done[mi] = true
	for mi in done:
		(mi as MeshInstance3D).set_meta("batched_mesh", (mi as MeshInstance3D).mesh)
		(mi as MeshInstance3D).mesh = null   # keeps its children (and any child nodes) in place
	return saved


## Frees the batches made under `root` and gives every batched mesh under `sources` its mesh back.
static func unmerge(root: Node3D, sources: Array) -> void:
	for ch in root.get_children():
		if ch.has_meta("batch"):
			root.remove_child(ch)
			ch.queue_free()
	for src in sources:
		if not is_instance_valid(src):
			continue
		for n in (src as Node).find_children("*", "MeshInstance3D", true, false):
			if n.has_meta("batched_mesh"):
				(n as MeshInstance3D).mesh = n.get_meta("batched_mesh")
				n.remove_meta("batched_mesh")


static func _static(mi: MeshInstance3D, root: Node) -> bool:
	if mi.mesh == null or mi.skin != null or not mi.is_visible_in_tree():
		return false
	var n: Node = mi
	while n != null and n != root:
		if n is Skeleton3D or (n != mi and n.get_script() != null) or n is AnimationPlayer:
			return false
		n = n.get_parent()
	return true
