import bpy,bmesh
bpy.ops.wm.open_mainfile(filepath='/home/claude/godseed/blend/flameborn_game.blend')
L=bpy.data.objects['SM_Char_Flameborn']; A=bpy.data.objects['ARM_Flameborn']
armidx={g.index for g in L.vertex_groups if any(k in g.name for k in ('upperarm','forearm','hand'))}
def armw(v): return sum(g.weight for g in v.groups if g.group in armidx)
aw=[armw(v) for v in L.data.vertices]
bm=bmesh.new(); bm.from_mesh(L.data); bm.verts.ensure_lookup_table()
dl=bm.verts.layers.deform.verify()
bridge=[f for f in bm.faces if f.calc_center_median().z<1.3 and max(aw[v.index] for v in f.verts)>0.5 and min(aw[v.index] for v in f.verts)<0.05]
print('bridge faces between hand and skirt',len(bridge))
bmesh.ops.delete(bm,geom=bridge,context='FACES')
bm.to_mesh(L.data); bm.free(); L.data.update()
bpy.ops.wm.save_as_mainfile(filepath='/home/claude/godseed/blend/flameborn_game.blend')
for o in bpy.context.selected_objects: o.select_set(False)
L.select_set(True); A.select_set(True)
bpy.ops.export_scene.gltf(filepath='/home/claude/godseed/export/Flameborn_game.glb',export_format='GLB',use_selection=True,export_yup=True,export_skins=True,export_animations=False)
