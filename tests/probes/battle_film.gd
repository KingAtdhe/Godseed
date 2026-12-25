extends SceneTree
## Films a camp battle close up, a picture every half second (not shipped): glitches in motion show side by side.
## DIST=9 closer (17), FROM=600 first frame (150)
## ARMY="Spearmen:60,Knights:40" (5 each without a count), ENEMY="Husk:80,BoneBell:1" (the camp's garrison without),
## BOSS=1: the camera keeps to the enemy's boss once the lines meet. The field is drawn only for the frames that are kept.
## EVERY=1 COUNT=240: every frame, that many of them, as JPEG, for a video (every 20th, 24 pictures).
## CHIEF=HollowKnight: the first of that kind is a named chief (x1.35).
## LEFT=1: the app was closed halfway (half of each type stands, at 60% health; the god at 70%).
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
		g.faith_total = UnitDefs.STAGE_FAITH[int(OS.get_environment("STAGE"))] if OS.get_environment("STAGE") != "" else 130000
		var army := {}
		for t in (OS.get_environment("ARMY") if OS.get_environment("ARMY") != "" else "Spearmen,Lancers,Longbows,Catapult").split(","):
			army[t.get_slice(":", 0)] = int(t.get_slice(":", 1)) if ":" in t else 5
		var k := OS.get_environment("KIND") if OS.get_environment("KIND") != "" else "lair"
		var lv := int(OS.get_environment("LEVEL")) if OS.get_environment("LEVEL") != "" else 8
		g.pending_battle = {"march_id": -5, "camp": "x", "level": lv, "biome": OS.get_environment("BIOME") if OS.get_environment("BIOME") != "" else "grass", "site_kind": k, "name": "Test", "tier": 1,
				"player": army, "hero": true, "enemy": g.lord_army(lv) if k == "city" else g.garrison(lv, k), "champion": OS.get_environment("CHAMP"),
				"foe_mods": g.site_mod(""), "army_mods": g.army_mods("")}
		if OS.get_environment("ENEMY") != "":
			var en := {}
			for t in OS.get_environment("ENEMY").split(","):
				en[t.get_slice(":", 0)] = int(t.get_slice(":", 1)) if ":" in t else 5
			g.pending_battle["enemy"] = en
		if OS.get_environment("CHIEF") != "":
			g.pending_battle["chief"] = {"kind": OS.get_environment("CHIEF"), "name": HollowKin.CHIEFS[OS.get_environment("CHIEF")][0][0], "epithet": ""}
		if OS.get_environment("LEFT") == "1":
			var half := func(a: Dictionary) -> Dictionary:
				var o := {}
				for t in a:
					o[t] = [maxi(1, int(a[t]) / 2), 0.6]
				return o
			g.pending_battle["left"] = {"mine": half.call(army), "foes": half.call(g.pending_battle["enemy"]), "hero": 0.7, "champ": 0.6, "second": 0.0}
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
		if OS.get_environment("BOSS") == "1":
			for u in b._units(1, true):
				if UnitDefs.HOLLOW.get(String(u.get_meta("type", "")), {}).get("boss", false):
					mid = u.global_position * c
		if c > 0:
			b.cam.distance = float(OS.get_environment("DIST")) if OS.get_environment("DIST") != "" else 17.0
			b.cam._zoom_target = b.cam.distance   # (it crept back to where the battle opens)
			b.cam.look_at_point(mid / c)
	var every := int(OS.get_environment("EVERY")) if OS.get_environment("EVERY") != "" else 20
	var count := int(OS.get_environment("COUNT")) if OS.get_environment("COUNT") != "" else 24
	var from := int(OS.get_environment("FROM")) if OS.get_environment("FROM") != "" else 150
	root.disable_3d = (f % every > 0 and f % every < every - 3) or f < from - 3
	if f > from and f % every == 0 and n < count:
		if every < 20:
			root.get_texture().get_image().save_jpg("%s/film_%04d.jpg" % [OS.get_environment("SHOT_DIR"), n], 0.93)
		else:
			root.get_texture().get_image().save_png("%s/film_%02d.png" % [OS.get_environment("SHOT_DIR"), n])
		n += 1
	return n >= count
