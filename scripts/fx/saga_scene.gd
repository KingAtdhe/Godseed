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


## The scenery behind the enemy, or null for the usual one. ground: the battle's land, which builds the props.
static func decor(camp: Dictionary, ground: BattleGround) -> Node3D:
	match kind(camp):
		"caravan":
			return _caravan(camp, ground)
		"vault":
			return _vault(camp, ground)
		"siege", "night":
			return _siege(camp, ground)
	return null


## What belongs round the usual places, beside the model Battlefield puts there: a lair's bones and broken columns, a rival
## lord's outer works, the fields before your own walls.
static func dress(camp: Dictionary, ground: BattleGround) -> void:
	var f := ground.plan.x      # (the land is mirrored in half the battles: so is what stands on it)
	match String(camp.get("site_kind", "lair")):
		"lair", "behemoth", "":
			ground.props([["arch", Vector3(-12.5 * f, -0.2, -26.0), 0.5 * f, 0.95], ["column", Vector3(12.0 * f, -0.4, -27.0), 0.3, 1.0, 0.10, -0.12],
					["column_b", Vector3(-8.0 * f, -0.2, -29.5), 1.0, 1.1], ["ribs", Vector3(11.0 * f, -0.7, -20.0), 0.35 * f, 0.85]], Color.WHITE)
		"shrine", "ruin":
			ground.props([["column", Vector3(-9.0, -0.1, -20.5), 0.2, 1.0], ["column", Vector3(9.0, -0.1, -20.5), 0.9, 1.0], ["column_b", Vector3(-13.0, -0.2, -25.0), 0.5, 1.1],
					["column", Vector3(13.5, -0.3, -25.5), 0.1, 1.05, 0.0, 0.14], ["fallen", Vector3(10.5 * f, -0.1, -17.0), 0.8, 0.95], ["arch", Vector3(-17.0 * f, -0.2, -29.0), 0.6 * f, 1.0]], Color.WHITE)
		"pass":
			ground.props([["palisade", Vector3(-9.0, 0, -18.6), 0.10, 1.0], ["palisade", Vector3(-12.0, 0, -18.1), 0.18, 1.0], ["palisade", Vector3(9.0, 0, -18.6), -0.10, 1.0],
					["palisade", Vector3(12.0, 0, -18.1), -0.18, 1.0], ["fallen", Vector3(6.4, -0.1, -19.5), 0.9, 0.9], ["ribs", Vector3(-15.5 * f, -0.7, -21.5), 0.8 * f, 0.9]], Color.WHITE)
		"city":
			_camp_of(ground, Vector3(-17.0, 0, -20.0), 0.5, ground.foe_colour, 2)
			_camp_of(ground, Vector3(17.0, 0, -20.0), -0.5, ground.foe_colour, 3)
			ground.props([["mantlet", Vector3(-7.0, 0, -17.5), 0.1, 1.0], ["mantlet", Vector3(7.0, 0, -17.5), -0.1, 1.0]], ground.foe_colour)
		"defend":     # the fight is before your own walls: your village lies round it, the enemy's camp behind him
			ground.props([["cottage0", Vector3(-22.0, 0, 2.0), 1.3, 0.95], ["house0", Vector3(-26.0, 0, -5.5), 1.0, 0.95], ["cottage1", Vector3(22.5, 0, 0.5), -1.2, 0.95],
					["barn", Vector3(26.5, 0, -8.0), -0.8, 0.85], ["fence", Vector3(-18.4, 0, -1.5), 1.45, 1.0], ["fence", Vector3(-18.2, 0, -3.5), 1.5, 1.0], ["fence", Vector3(-18.3, 0, -5.5), 1.65, 1.0],
					["hay", Vector3(19.4, 0, 4.2), 0.0, 1.0], ["hay", Vector3(-20.5, 0, -10.5), 0.0, 1.0], ["cart", Vector3(19.0, 0, -4.4), 0.8, 1.0], ["well", Vector3(-19.0, 0, 6.4), 0.4, 1.0]], ground.our_colour)
			ground.props([["trebuchet", Vector3(-9.5, 0, -26.5), 0.15, 0.95], ["tower", Vector3(9.5, 0, -27.0), -0.12, 0.95], ["mantlet", Vector3(-4.0, 0, -20.0), 0.0, 1.0],
					["mantlet", Vector3(4.0, 0, -20.2), 0.05, 1.0]], ground.foe_colour)
			_camp_of(ground, Vector3(-19.0, 0, -24.0), 0.5, ground.foe_colour, 3)
			_camp_of(ground, Vector3(19.0, 0, -24.0), -0.5, ground.foe_colour, 4)
			Life.smoke(ground, Vector3(26.5, 3.0, -8.0), 2.2)
			SagaLook.fire(ground, Vector3(26.0, 3.2, -7.0), 0.7).visibility_range_end = 0.0


## A camp of tents round a fire at `at`, its mouths toward the field (turn): a pavilion, ridge tents, a rack, goods, standards.
static func _camp_of(ground: BattleGround, at: Vector3, turn: float, colour: Color, sd: int) -> void:
	var b := Basis(Vector3.UP, turn)
	var list: Array = []
	for q in [["pavilion", Vector3(0, 0, -5.4), 0.0, 1.0], ["tent", Vector3(-4.6, 0, -3.0), 0.55, 1.05], ["tent", Vector3(4.7, 0, -3.2), -0.5, 1.05], ["tent", Vector3(-6.4, 0, -7.4), 0.35, 1.0],
			["rack", Vector3(-2.6, 0, 1.2), 0.2, 1.0], ["goods", Vector3(3.2, 0, 0.6), -0.4 + sd, 0.95], ["brazier", Vector3(0.0, 0, -0.6), 0.0, 1.0]]:
		list.append([q[0], at + b * (q[1] as Vector3), turn + float(q[2]), q[3]])
	ground.props(list, colour)
	ground.banners([at + b * Vector3(-2.9, 0, -4.0), at + b * Vector3(2.9, 0, -4.0)], colour, ground.foe_sign, 1.05)
	SagaLook.fire(ground, at + b * Vector3(0, 1.25, -0.6), 0.34).visibility_range_end = 0.0


## The air and light: underground for a vault, night for the Last Night.
static func mood(camp: Dictionary, parent: Node3D, e: Environment, sun: DirectionalLight3D) -> void:
	match kind(camp):
		"vault":
			e.background_color = Color(0.02, 0.03, 0.05)
			e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			e.ambient_light_color = Color(0.46, 0.52, 0.64)
			e.ambient_light_energy = 0.8   # (0.65 of the old, grey light left your own troops as black shapes)
			e.fog_light_color = Color(0.03, 0.06, 0.10)
			Look.unit_air(Color(0.20, 0.42, 0.62), Color(0.70, 0.95, 1.0), Color(0.05, 0.06, 0.09), Color(0.55, 0.85, 1.0))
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
			e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			e.ambient_light_color = Color(0.28, 0.36, 0.62)
			e.ambient_light_energy = 0.95   # dark enough for night, light enough to tell the troops apart
			e.fog_light_color = Color(0.05, 0.07, 0.15)
			e.fog_density = 0.8
			sun.light_color = Color(0.58, 0.72, 1.0)   # the moon
			sun.light_energy = 1.5
			sun.rotation_degrees.x = -40.0
			e.adjustment_saturation = 0.80
			Look.unit_air(Color(0.16, 0.24, 0.46), Color(0.72, 0.84, 1.0), Color(0.05, 0.05, 0.08), Color(0.62, 0.76, 1.0))
			var l2 := OmniLight3D.new()   # the besiegers' fires behind them
			l2.light_color = Color(1.0, 0.5, 0.18)
			l2.light_energy = 2.4
			l2.omni_range = 26.0
			l2.position = Vector3(0, 3.0, -18)
			parent.add_child(l2)


static func _caravan(camp: Dictionary, ground: BattleGround) -> Node3D:
	var root := Node3D.new()
	var col := ground.foe_colour if ground.foe_colour.a > 0.0 else _ally(camp)
	var plain := Color(0.78, 0.70, 0.55)
	# the wagons stopped on the road and drew up in a half ring behind their guards; the last one lies on its side in the ditch
	ground.props([["wagon", Vector3(-8.6, 0, -19.6), 1.05, 1.12], ["wagon", Vector3(0.4, 0, -23.4), 1.5, 1.12], ["wagon", Vector3(8.8, 0, -20.4), 2.0, 1.12],
			["goods", Vector3(-4.0, 0, -18.4), 0.3, 1.0], ["goods", Vector3(4.8, 0, -18.8), 2.4, 1.0], ["rack", Vector3(11.8, 0, -16.6), -0.4, 1.0],
			["brazier", Vector3(0.0, 0, -18.8), 0.0, 1.0]], col)
	ground.props([["wagon", Vector3(-15.6, 1.05, -14.6), 0.7, 1.12, 0.0, 1.42], ["wagon", Vector3(3.0, 0, -30.5), 0.1, 1.12], ["wagon", Vector3(4.2, 0, -37.0), 0.16, 1.12],
			["goods", Vector3(-12.4, 0, -15.6), 1.6, 0.9]], plain)
	ground.banners([Vector3(-5.2, 0, -21.4), Vector3(5.0, 0, -22.2)], col, ground.foe_sign, 1.1)
	SagaLook.fire(root, Vector3(0.0, 1.25, -18.8), 0.34).visibility_range_end = 0.0
	return root


static func _vault(_camp: Dictionary, ground: BattleGround) -> Node3D:
	var root := Node3D.new()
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
	root.add_child(BattleGround.teeth(wall, "cave"))
	# the drowned hall before it: columns in two rows, some broken, an arch still standing
	ground.props([["column", Vector3(-7.5, 0, -22.0), 0.2, 1.25], ["column", Vector3(7.5, 0, -22.0), 0.6, 1.25], ["column_b", Vector3(-10.5, 0, -16.5), 0.3, 1.2],
			["column", Vector3(12.0, -0.3, -16.0), 0.9, 1.2, 0.05, -0.10], ["arch", Vector3(-17.5, -0.2, -19.0), 0.7, 1.15], ["fallen", Vector3(9.5, -0.05, -13.0), 0.7, 1.1],
			["column_b", Vector3(16.5, -0.1, -6.0), 0.1, 1.1], ["column", Vector3(-16.0, -0.2, -8.0), 1.2, 1.15, -0.06, 0.05], ["fallen", Vector3(-15.5, -0.05, 2.5), 2.0, 1.0],
			["ribs", Vector3(17.5, -0.7, -14.0), -0.7, 1.0], ["column_b", Vector3(-17.0, 0, 9.0), 0.4, 1.0], ["arch", Vector3(20.5, -0.4, -24.0), -0.6, 1.2]], Color.WHITE)
	# the cave: dark spires closing in on every side, the lane left open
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


static func _siege(camp: Dictionary, ground: BattleGround) -> Node3D:
	var root := Node3D.new()
	var col := ground.foe_colour if ground.foe_colour.a > 0.0 else _ally(camp)
	var id := String(camp.get("camp", ""))
	var night := kind(camp) == "night"
	# the place they besiege, behind their camp
	var place: Node3D
	if id == "heart":
		place = Node3D.new()
		MapProps._model(place, "sanctum", "Sanctum", Vector3(0, -0.2, 0), 1.25)
		place.position = Vector3(0, 0, -38)
	elif id.begins_with("gate"):
		place = MapProps.gate()
		place.scale = Vector3.ONE * 0.8
		place.position = Vector3(0, 0, -38)
	elif id.begins_with("shrine"):
		place = MapProps.shrine()
		place.scale = Vector3.ONE * 1.4
		place.position = Vector3(0, 0, -36)
	else:
		place = MapProps.pass_fortress(int(camp.get("tier", 1)))
		place.get_node("hollow").queue_free()
		place.scale = Vector3.ONE * 1.15
		place.position = Vector3(0, 0, -34)
	root.add_child(place)
	# their line toward you: palisade and shooting walls with gaps they sally through; behind it the engines, on both sides the tents
	ground.props([["palisade", Vector3(-10.6, 0, -18.4), 0.12, 1.0], ["palisade", Vector3(-7.7, 0, -18.7), 0.05, 1.0], ["palisade", Vector3(7.7, 0, -18.7), -0.05, 1.0], ["palisade", Vector3(10.6, 0, -18.4), -0.12, 1.0],
			["mantlet", Vector3(-3.6, 0, -18.0), 0.1, 1.05], ["mantlet", Vector3(3.6, 0, -18.0), -0.1, 1.05],
			["trebuchet", Vector3(-8.0, 0, -27.5), PI + 0.1, 0.9], ["tower", Vector3(7.8, 0, -28.0), PI - 0.15, 1.0], ["goods", Vector3(-3.8, 0, -23.0), 0.5, 1.0], ["goods", Vector3(4.2, 0, -23.6), 2.0, 1.0],
			["rack", Vector3(0.6, 0, -21.6), 0.0, 1.0], ["brazier", Vector3(-6.0, 0, -20.4), 0.0, 1.0], ["brazier", Vector3(6.0, 0, -20.4), 0.0, 1.0]], col)
	_camp_of(ground, Vector3(-17.0, 0, -21.0), 0.5, col, 2)
	_camp_of(ground, Vector3(17.0, 0, -21.0), -0.5, col, 3)
	for x in [-6.0, 6.0]:
		SagaLook.fire(root, Vector3(x, 1.25, -20.4), 0.55 if night else 0.36).visibility_range_end = 0.0
	Life.smoke(root, Vector3(-17.0, 2.0, -22.0), 1.5)
	Life.smoke(root, Vector3(17.5, 2.0, -22.0), 1.5)
	if night:
		ground.props([["brazier", Vector3(-13.0, 0, -9.0), 0.0, 1.1], ["brazier", Vector3(13.0, 0, -9.0), 0.0, 1.1], ["brazier", Vector3(-13.6, 0, 5.4), 0.0, 1.1], ["brazier", Vector3(13.6, 0, 5.4), 0.0, 1.1]], col)
		for q in [Vector3(-13.0, 1.35, -9.0), Vector3(13.0, 1.35, -9.0), Vector3(-13.6, 1.35, 5.4), Vector3(13.6, 1.35, 5.4)]:
			SagaLook.fire(root, q, 0.42).visibility_range_end = 0.0
			Look.divine_pool(root, Vector3(q.x, 0, q.z), Color(0.62, 0.30, 0.10), 11.0, 0.0).queue_free()      # (its painted light, not a lamp)
	return root
