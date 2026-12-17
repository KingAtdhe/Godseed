extends SceneTree
## Films a camp battle close up, a picture every half second (not shipped): glitches in motion show side by side.
## DIST=9 closer (17), FROM=600 first frame (150)
## STAGE=2 DOMAIN=verdant BODY=Huntmother KIND=lair SHOT_DIR=out xvfb-run -a godot --path . --resolution 960x540 --fixed-fps 30 -s tests/probes/battle_film.gd
var f := 0
var g: Node
var n := 0


func _physics_process(_d: float) -> bool:
	f += 1
	if f == 1:
		seed(int(OS.get_environment("SEED")))
		g = root.get_node("Game")
		g._reset()
		g.tut = -1
		g.clock = 400000.0
		var dm := OS.get_environment("DOMAIN") if OS.get_environment("DOMAIN") != "" else "ember"
		g.domain = dm
		g.god_body = OS.get_environment("BODY") if OS.get_environment("BODY") != "" else UnitDefs.DOMAINS[dm]["bodies"][0]
		g.buildings["sanctum"] = 20
		g.faith_total = 130000
		var army := {}
		for t in (OS.get_environment("ARMY") if OS.get_environment("ARMY") != "" else "Spearmen,Lancers,Longbows,Catapult").split(","):
			army[t] = 5
		var k := OS.get_environment("KIND") if OS.get_environment("KIND") != "" else "lair"
		var lv := int(OS.get_environment("LEVEL")) if OS.get_environment("LEVEL") != "" else 8
		g.pending_battle = {"march_id": -5, "camp": "x", "level": lv, "biome": OS.get_environment("BIOME") if OS.get_environment("BIOME") != "" else "grass", "site_kind": k, "name": "Test", "tier": 1,
				"player": army, "hero": true, "enemy": g.lord_army(lv) if k == "city" else g.garrison(lv, k), "champion": OS.get_environment("CHAMP"),
				"foe_mods": g.site_mod(""), "army_mods": g.army_mods("")}
		change_scene_to_file("res://scenes/game/Battlefield.tscn")
		return false
	var b := current_scene
	if b == null or b.name != "Battlefield":
		return false
	if f == 40:
		b._select_all()
		b._formation_move(Vector3(0, 0, -5))
	if f > 60 and f % 15 == 0:
		var mid := Vector3.ZERO
		var c := 0
		for u in b._units(0, true) + b._units(1, true):
			mid += u.global_position
			c += 1
		if c > 0:
			b.cam.distance = float(OS.get_environment("DIST")) if OS.get_environment("DIST") != "" else 17.0
			b.cam.look_at_point(mid / c)
	if f > (int(OS.get_environment("FROM")) if OS.get_environment("FROM") != "" else 150) and f % 20 == 0 and n < 24:
		root.get_texture().get_image().save_png("%s/film_%02d.png" % [OS.get_environment("SHOT_DIR"), n])
		n += 1
	return n >= 24
