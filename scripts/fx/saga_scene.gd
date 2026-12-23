class_name SagaScene
extends RefCounted
## Scenery for the Saga's battles (technical artist, 18 Dec 2026), built from the models the map already has:
##   caravan     a road across the field, the wagons stopped behind their guards, crates, the alliance's banners
##   vault       underground: black air, cave spires all round, Hollow crystals giving cyan light, a sealed door
##               in the rock behind (no grass or trees: Battlefield dresses it as "cave")
##   siege       relief: the besieged place behind the besiegers, their palisade and camp, banners in their colour
##   Last Night  the siege on the Heart at night: moonlight, the Sanctum behind them, campfires and torches
## Battlefield calls decor() for the thing behind the enemy and mood() once its air and sun exist.

## What scenery a battle wants ("" = the usual): from the event in Game.pending_battle.
static func kind(camp: Dictionary) -> String:
	match String(camp.get("event", "")):
		"caravan":
			return "caravan" if camp.get("site_kind", "") == "caravan" else ""
		"vault":
			return "vault"
		"siege":
			var sg: Dictionary = Game.saga.get("siege", {})
			if String(camp.get("camp", "")) == "heart" and sg.get("last", false):
				return "night"
			return "siege"
	return ""


static func _ally(camp: Dictionary) -> Color:
	var who := String(camp.get("name", ""))
	for i in Season.RIVALS.size():
		if Season.RIVALS[i]["name"] == who:
			return SagaLook.ALLY_COL[i]
	return MapProps.RED


## The scenery behind the enemy, or null for the usual one.
static func decor(camp: Dictionary) -> Node3D:
	match kind(camp):
		"caravan":
			return _caravan(camp)
		"vault":
			return _vault(camp)
		"siege", "night":
			return _siege(camp)
	return null


## The air and light: underground for a vault, night for the Last Night.
static func mood(camp: Dictionary, parent: Node3D, e: Environment, sun: DirectionalLight3D) -> void:
	match kind(camp):
		"vault":
			e.background_color = Color(0.02, 0.025, 0.04)
			e.ambient_light_color = Color(0.42, 0.52, 0.66)
			e.ambient_light_energy = 1.2   # (0.65 left your own troops as black shapes on a black floor)
			e.ambient_light_sky_contribution = 0.0
			e.fog_light_color = Color(0.03, 0.05, 0.08)
			e.fog_density = 0.007
			sun.light_color = Color(0.62, 0.82, 0.98)
			sun.light_energy = 1.0
			sun.rotation_degrees = Vector3(-75, 20, 0)
			for at in [Vector3(-14, 3.5, -8), Vector3(14, 3.5, -10), Vector3(0, 9.0, -19)]:
				var l := OmniLight3D.new()
				l.light_color = Color(0.35, 0.85, 1.0)
				l.light_energy = 3.2 if at.x != 0.0 else 7.0   # the middle one lights the door's wall up to its teeth
				l.omni_range = 24.0 if at.x != 0.0 else 40.0
				l.position = at
				parent.add_child(l)
			var w := parent.get_node_or_null("Weather")
			if w:
				w.queue_free()   # no pollen or snow underground
		"night":
			e.background_color = Color(0.03, 0.04, 0.09)
			e.ambient_light_color = Color(0.36, 0.42, 0.62)
			e.ambient_light_energy = 1.0   # dark enough for night, light enough to tell the troops apart
			e.ambient_light_sky_contribution = 0.0
			e.fog_light_color = Color(0.06, 0.07, 0.14)
			e.fog_density = 0.006
			e.adjustment_saturation = 0.85
			sun.light_color = Color(0.6, 0.7, 1.0)   # the moon
			sun.light_energy = 1.0
			sun.rotation_degrees = Vector3(-38, -40, 0)
			var l2 := OmniLight3D.new()   # the besiegers' fires behind them
			l2.light_color = Color(1.0, 0.5, 0.18)
			l2.light_energy = 4.0
			l2.omni_range = 26.0
			l2.position = Vector3(0, 3.0, -18)
			parent.add_child(l2)


static func _caravan(camp: Dictionary) -> Node3D:
	var root := Node3D.new()
	var col := _ally(camp)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	# the road: a worn strip down the field from your march to the wagons, which stopped behind their guards
	var road := _strip(9.0, 130.0, "T_Soil", 3.0, Color(0.95, 0.85, 0.7), 0)
	road.position = Vector3(0, 0.012, 0)   # under the units' rings (0.03) and the skill rings (0.06)
	road.rotation.y = 0.06
	root.add_child(road)
	var ruts := _strip(3.2, 130.0, "T_Cobblestone", 2.0, Color(0.72, 0.66, 0.58), 1)   # the cobbled middle
	ruts.position = Vector3(0, 0.02, 0)
	ruts.rotation.y = 0.06
	root.add_child(ruts)
	for i in 4:
		var w := SagaLook.wagon(col if i != 2 else Color(0.85, 0.8, 0.66))
		w.scale = Vector3.ONE * 1.5
		w.position = Vector3(rng.randf_range(-0.8, 0.8) - 1.5 * (i % 2), 0, -20.0 - i * 5.2)
		w.rotation.y = rng.randf_range(-0.2, 0.2)
		if i == 3:   # one overturned in the ditch
			w.rotation = Vector3(0, 0.5, 1.45)
			w.position = Vector3(7.5, 1.1, -19.0)
		root.add_child(w)
	MapProps._begin()
	var wood := MapProps.tmat("T_WoodPlanks", 1.0)
	var dark := MapProps.tmat("T_Timber", 1.0, Color(0.45, 0.36, 0.3))
	for i in 14:   # spilled crates and barrels
		var p := Vector3(rng.randf_range(-9, 9), 0, rng.randf_range(-30, -16))
		var s := rng.randf_range(0.6, 1.0)
		if i % 2 == 0:
			MapProps._box(root, Vector3.ONE * s, wood, p + Vector3(0, s * 0.5, 0), rng.randf() * TAU)
		else:
			MapProps._cyl(root, s * 0.42, s * 0.48, s * 1.1, dark, p + Vector3(0, s * 0.55, 0), 8)
	for z in [-18.0, -30.0]:
		for x in [-5.5, 5.5]:
			MapProps._banner(root, Vector3(x, 0, z), col, 3.8)
	MapProps._finish(root)
	return root


## A strip of ground (w wide, l long) whose edges wander and fade into the field, so a road does not lie there like a
## carpet cut with a knife. One draw.
static func _strip(w: float, l: float, tex: String, tile: float, tint: Color, order: int) -> MeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(tex)
	var rows := int(l / 1.3)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	st.set_tangent(Plane(1, 0, 0, 1))
	var fade := minf(1.3, w * 0.22)
	for i in rows + 1:
		var z := -l * 0.5 + l * i / rows
		var left := -w * 0.5 + rng.randf_range(-0.6, 0.6) * fade
		var right := w * 0.5 + rng.randf_range(-0.6, 0.6) * fade
		for v in [[left - fade * 0.5, 0.0], [left + fade * 0.5, 1.0], [right - fade * 0.5, 1.0], [right + fade * 0.5, 0.0]]:
			st.set_color(Color(1, 1, 1, v[1]))
			st.add_vertex(Vector3(v[0], 0, z))
	for i in rows:
		for c in 3:
			var q := i * 4 + c
			for k in [q, q + 1, q + 5, q, q + 5, q + 4]:
				st.add_index(k)
	var m := MapProps.tmat(tex, tile, tint).duplicate() as StandardMaterial3D
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.render_priority = -4 + order   # under every ring and blob shadow
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _vault(camp: Dictionary) -> Node3D:
	var root := Node3D.new()
	var floor := MeshInstance3D.new()   # the cave floor over the field's grass
	var fm := PlaneMesh.new()
	fm.size = Vector2(160, 160)
	floor.mesh = fm
	floor.material_override = MapProps.tmat("T_Rock", 7.0, Color(0.5, 0.54, 0.62))
	floor.position.y = 0.02
	root.add_child(floor)
	# behind the Hollow: the vault's own sealed door (the Godwell Gate's arch and runes) in a wall of rock, crystals
	# lighting its foot; the ruin's chapel and trees stay on the surface, far above
	var door := MapProps.gate()
	door.scale = Vector3.ONE * 0.62
	door.position = Vector3(0, -0.3, -27)
	root.add_child(door)
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var wall: Array[Transform3D] = []
	for i in 22:   # the cave's back wall, the door set into it
		var x := -46.0 + i * 4.4 + rng.randf_range(-1.2, 1.2)
		if absf(x) < 5.5:
			continue
		var z := -30.0 - rng.randf_range(0.0, 3.0) - absf(x) * 0.1
		wall.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(rng.randf_range(2.6, 3.8),
				rng.randf_range(3.6, 5.4) - absf(x) * 0.01, rng.randf_range(2.4, 3.4))), Vector3(x, -0.5, z)))
	for i in 8:   # boulders fallen from the roof, either side of the door
		var side := -1.0 if i % 2 == 0 else 1.0
		wall.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(rng.randf_range(1.0, 1.6),
				rng.randf_range(0.5, 0.9), rng.randf_range(1.0, 1.6))), Vector3(side * rng.randf_range(7.0, 16.0), -0.6,
				rng.randf_range(-28.0, -23.0))))
	root.add_child(MapProps.spires(wall, Color(0.6, 0.64, 0.74), 0.03, "T_Rock"))   # (obsidian was black with ember cracks)
	# the cave: dark spires closing in on every side, the lane left open
	var xf: Array[Transform3D] = []
	for i in 46:
		var a := rng.randf() * TAU
		var r := rng.randf_range(30.0, 52.0)
		var p := Vector3(cos(a) * r, 0, sin(a) * r * 0.9 - 4.0)
		xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(rng.randf_range(1.8, 3.4),
				rng.randf_range(2.5, 5.5), rng.randf_range(1.8, 3.4))), p))
	for i in 10:   # hanging teeth far over the field, catching the crystal light
		var p2 := Vector3(rng.randf_range(-30, 30), 22.0, rng.randf_range(-60, -32))
		xf.append(Transform3D(Basis(Vector3.RIGHT, PI).scaled(Vector3(2.0, rng.randf_range(2.0, 3.5), 2.0)), p2))
	var sp := MapProps.spires(xf, Color(0.4, 0.43, 0.52), 0.02, "T_Rock")
	root.add_child(sp)
	MapProps._begin()
	for i in 12:   # Hollow crystals round the edge: the cyan light
		var side := -1.0 if i % 2 == 0 else 1.0
		var p3 := Vector3(side * rng.randf_range(16, 26), 0, rng.randf_range(-26, 30))
		MapProps._crystals(root, p3 + Vector3(0, -0.2, 0), rng.randf_range(2.0, 4.2), rng.randf() * TAU)
	for x in [-30.0, -19.0, -9.0, 9.0, 19.0, 30.0]:   # and along the foot of the back wall, so the rock reads
		MapProps._crystals(root, Vector3(x + rng.randf_range(-1.5, 1.5), -0.2, -28.0 - absf(x) * 0.1), rng.randf_range(2.2, 3.6),
				rng.randf() * TAU)
	MapProps._finish(root)
	return root


static func _siege(camp: Dictionary) -> Node3D:
	var root := Node3D.new()
	var col := _ally(camp)
	var id := String(camp.get("camp", ""))
	var night := kind(camp) == "night"
	# the place they besiege, behind them
	var place: Node3D
	if id == "heart":
		place = Node3D.new()
		MapProps._model(place, "sanctum", "Sanctum", Vector3(0, -0.2, 0), 1.25)
		place.position = Vector3(0, 0, -36)
	elif id.begins_with("gate"):
		place = MapProps.gate()
		place.scale = Vector3.ONE * 0.8
		place.position = Vector3(0, 0, -34)
	elif id.begins_with("shrine"):
		place = MapProps.shrine()
		place.scale = Vector3.ONE * 1.4
		place.position = Vector3(0, 0, -30)
	else:
		place = MapProps.pass_fortress(int(camp.get("tier", 1)))
		place.get_node("hollow").queue_free()
		place.position = Vector3(0, 0, -32)
		place.rotation.y = PI
	root.add_child(place)
	# their siege line: a palisade with gaps, their camps on both sides, banners, fires
	MapProps._begin()
	var wood := MapProps.tmat("T_Timber", 1.2, Color(0.75, 0.62, 0.5))
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for i in 34:
		var x := -26.0 + i * 1.55
		if absf(x) < 4.5 or absf(absf(x) - 14.0) < 1.4:
			continue   # the gaps they sally through
		var h := rng.randf_range(2.4, 3.1)
		MapProps._cyl(root, 0.0, 0.26, 0.6, wood, Vector3(x, h + 0.3, -21.0 + rng.randf_range(-0.2, 0.2)), 6)
		MapProps._cyl(root, 0.24, 0.26, h, wood, Vector3(x, h * 0.5, -21.0 + rng.randf_range(-0.2, 0.2)), 6,
				Vector2(rng.randf_range(-0.08, 0.08), rng.randf_range(-0.08, 0.08)))
	for x in [-18.0, -6.0, 6.0, 18.0]:
		MapProps._banner(root, Vector3(x, 0, -19.5), col, 4.2)
	MapProps._finish(root)
	for sx in [-1.0, 1.0]:
		var c := MapProps.camp(3, 5 + int(sx))
		c.position = Vector3(sx * 26.0, 0, -26.0)
		c.rotation.y = -sx * 0.6
		c.scale = Vector3.ONE * 1.3
		root.add_child(c)
	for x in [-10.0, 10.0]:
		var f := SagaLook.fire(root, Vector3(x, 0.5, -23.0), 0.55 if night else 0.42)
		f.visibility_range_end = 0.0
		Life.smoke(root, Vector3(x, 2.0, -23.0), 1.3)
	if night:
		for x in [-22.0, -3.0, 3.0, 22.0]:   # torches along the line
			SagaLook.fire(root, Vector3(x, 3.4, -20.6), 0.22).visibility_range_end = 0.0
	return root
