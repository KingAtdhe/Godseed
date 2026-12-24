extends SceneTree
## Writes the island's shape for tools/world/paint_world.py (heights, sector weights, roads, rivers, sites):
##   OUT=/tmp/island.json godot --headless --path . -s tools/world/dump_world.gd
## Run it again, and paint_world.py after it, whenever WorldGen.VERSION moves.
func _initialize() -> void:
	var g := WorldGen.new()
	var line := func(p: PackedVector2Array) -> Array:
		var a := []
		for v in p:
			a.append([v.x, v.y])
		return a
	var sites := []
	for s in g.sites:
		var c: Dictionary = s.duplicate()
		c["pos"] = [s["pos"].x, s["pos"].y]
		c["biome"] = g.biome_at(s["pos"])
		sites.append(c)
	var bridges := []
	for b in g.bridges:
		bridges.append([b[0].x, b[0].y, b[1].x, b[1].y])
	var land := PackedFloat32Array()
	var core := PackedFloat32Array()
	var wall := PackedFloat32Array()
	for j in g.nz:
		for i in g.nx:
			var x := -WorldGen.HALF.x + i * WorldGen.STEP
			var z := -WorldGen.HALF.y + j * WorldGen.STEP
			land.append(g._island(x, z))
			core.append(g.core_mask(x, z))
			wall.append(maxf(g._wall(x, z, WorldGen.WALL1_R, WorldGen.PASS1_ANG), g._wall(x, z, WorldGen.WALL2_R, WorldGen.PASS2_ANG)))
	var layers := []   # the ten painted layers per vertex, worn ground round the sites included
	var pads: Array = g._pads()
	for q in 10:
		layers.append([])
	for j in g.nz:
		for i in g.nx:
			var k := j * g.nx + i
			var w := g._weights(-WorldGen.HALF.x + i * WorldGen.STEP, -WorldGen.HALF.y + j * WorldGen.STEP, g.heights[k], g._normal(i, j).y, k)
			for q in [1, 2]:
				g._over(w, [8, 9, 2][q], pads[q][k])
			for q in 10:
				layers[q].append(snappedf(w[q], 0.001))
	var d := {"layers": layers, "version": WorldGen.VERSION, "nx": g.nx, "nz": g.nz, "step": WorldGen.STEP, "half": WorldGen.HALF.x,
			"roads": g.roads.map(line), "rivers": g.rivers.map(line), "bridges": bridges, "sites": sites,
			"heights": Array(g.heights), "glow": Array(g.glow), "road_d": Array(g.road_d), "land": Array(land), "core": Array(core),
			"wall": Array(wall), "snow": Array(g.bw[0]), "marsh": Array(g.bw[1]), "steppe": Array(g.bw[2]), "forest": Array(g.bw[3])}
	var f := FileAccess.open(OS.get_environment("OUT"), FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	print("dump: %d roads, %d sites" % [g.roads.size(), sites.size()])
	quit()
