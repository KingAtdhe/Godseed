import bpy,math
from mathutils import Vector
bpy.ops.wm.open_mainfile(filepath='/home/claude/godseed/blend/flameborn_game.blend')
L=bpy.data.objects['SM_Char_Flameborn']; A=bpy.data.objects['ARM_Flameborn']
vg={g.name:g for g in L.vertex_groups}; pel=vg['pelvis']
def dist_to_seg(p,a,b):
    ab=b-a; t=max(0,min(1,(p-a).dot(ab)/ab.length_squared)); return (p-(a+t*ab)).length
n=0
for s in ('L','R'):
    th=A.data.bones[f'{s}_thigh']; a=A.matrix_world@th.head_local; b=A.matrix_world@th.tail_local; g=vg[f'{s}_thigh']
    for v in L.data.vertices:
        if not (0.7<v.co.z<1.3): continue
        try: w=g.weight(v.index)
        except RuntimeError: continue
        d=dist_to_seg(v.co,a,b)
        # skirt plates hang outside the leg volume: hand most of their weight to the pelvis
        k=max(0.0,min(1.0,(d-0.12)/0.08))
        if k>0:
            move=w*0.75*k; g.add([v.index],w-move,'REPLACE')
            try: pw=pel.weight(v.index)
            except RuntimeError: pw=0
            pel.add([v.index],pw+move,'REPLACE'); n+=1
print('reweighted verts',n)
bpy.context.view_layer.objects.active=L; bpy.ops.object.mode_set(mode='OBJECT'); bpy.ops.object.vertex_group_normalize_all(lock_active=False)
bpy.ops.wm.save_as_mainfile(filepath='/home/claude/godseed/blend/flameborn_game.blend')
for o in bpy.context.selected_objects: o.select_set(False)
L.select_set(True); A.select_set(True)
bpy.ops.export_scene.gltf(filepath='/home/claude/godseed/export/Flameborn_game.glb',export_format='GLB',use_selection=True,export_yup=True,export_skins=True,export_animations=False)
