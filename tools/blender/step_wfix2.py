import bpy
bpy.ops.wm.open_mainfile(filepath='/home/claude/godseed/blend/flameborn_game.blend')
L=bpy.data.objects['SM_Char_Flameborn']; A=bpy.data.objects['ARM_Flameborn']
vg={g.name:g for g in L.vertex_groups}
arm_groups=[vg[f'{s}_{b}'] for s in 'LR' for b in ('clavicle','upperarm','forearm','hand')]
n=0
for v in L.data.vertices:
    if v.co.z<1.25 and abs(v.co.x)<0.37:      # skirt / hip area: no arm influence (the hands touch the plates in the A-pose)
        moved=0.0
        for g in arm_groups:
            try: w=g.weight(v.index)
            except RuntimeError: continue
            if w>0: moved+=w; g.remove([v.index])
        if moved:
            side='L' if v.co.x>0 else 'R'; tgt=vg['pelvis'] if v.co.z>1.05 else vg[f'{side}_thigh']
            try: pw=tgt.weight(v.index)
            except RuntimeError: pw=0
            tgt.add([v.index],pw+moved,'REPLACE'); n+=1
print('cleaned verts',n)
bpy.context.view_layer.objects.active=L; bpy.ops.object.vertex_group_normalize_all(lock_active=False)
bpy.ops.wm.save_as_mainfile(filepath='/home/claude/godseed/blend/flameborn_game.blend')
for o in bpy.context.selected_objects: o.select_set(False)
L.select_set(True); A.select_set(True)
bpy.ops.export_scene.gltf(filepath='/home/claude/godseed/export/Flameborn_game.glb',export_format='GLB',use_selection=True,export_yup=True,export_skins=True,export_animations=False)
