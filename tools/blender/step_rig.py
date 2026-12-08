import bpy,bmesh,math,os
from mathutils import Vector
bpy.ops.wm.open_mainfile(filepath='/home/claude/godseed/blend/flameborn_game_wip.blend')
sc=bpy.context.scene; H=bpy.data.objects['SM_Flameborn_High']; L=bpy.data.objects['SM_Flameborn_Low']
H.hide_render=True; H.hide_viewport=True
# ---- export material: colour, ORM, baked normal, lava emission ----
m=L.data.materials[0]; nt=m.node_tree; N=nt.nodes
b=[n for n in N if n.type=='BSDF_PRINCIPLED'][0]
em=bpy.data.images.load('/home/claude/godseed/export/T_Flameborn_E.png'); te=N.new('ShaderNodeTexImage'); te.image=em
uv=[n for n in N if n.type=='TEX_IMAGE' and n.image and n.image.name.startswith('Color')][0]
nt.links.new(te.outputs['Color'],b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value=3.0
for i in bpy.data.images:
    if i.name.startswith('Color'): i.name='T_Flameborn_BC'
    if i.name.startswith('ORM'): i.name='T_Flameborn_ORM'
em.name='T_Flameborn_E'
# ---- armature from measured landmarks ----
arm=bpy.data.armatures.new('ARM_Flameborn'); A=bpy.data.objects.new('ARM_Flameborn',arm); sc.collection.objects.link(A)
bpy.context.view_layer.objects.active=A; bpy.ops.object.mode_set(mode='EDIT'); E=arm.edit_bones
def bone(n,h,t,p=None,c=False):
    b=E.new(n); b.head=h; b.tail=t
    if p: b.parent=E[p]; b.use_connect=c
bone('root',(0,0,0),(0,0.3,0)); bone('pelvis',(0,0.01,0.98),(0,0.01,1.15),'root'); bone('spine_01',(0,0.01,1.15),(0,0.01,1.35),'pelvis',True)
bone('spine_02',(0,0.01,1.35),(0,0.01,1.58),'spine_01',True); bone('spine_03',(0,0.01,1.58),(0,0.02,1.8),'spine_02',True)
bone('neck',(0,0.02,1.8),(0,0.0,1.92),'spine_03',True); bone('head',(0,0.0,1.92),(0,0.0,2.12),'neck',True)
for s,sd in ((1,'L'),(-1,'R')):
    bone(f'{sd}_clavicle',(s*0.05,0.02,1.76),(s*0.28,0.04,1.74),'spine_03')
    bone(f'{sd}_upperarm',(s*0.29,0.04,1.73),(s*0.405,0.05,1.39),f'{sd}_clavicle'); bone(f'{sd}_forearm',(s*0.405,0.05,1.39),(s*0.45,-0.02,1.13),f'{sd}_upperarm',True)
    bone(f'{sd}_hand',(s*0.45,-0.02,1.13),(s*0.46,-0.06,0.94),f'{sd}_forearm',True)
    bone(f'{sd}_thigh',(s*0.14,0.0,0.97),(s*0.19,-0.015,0.56),'pelvis'); bone(f'{sd}_calf',(s*0.19,-0.015,0.56),(s*0.26,0.05,0.13),f'{sd}_thigh',True)
    bone(f'{sd}_foot',(s*0.26,0.05,0.13),(s*0.28,-0.1,0.04),f'{sd}_calf',True); bone(f'{sd}_toe',(s*0.28,-0.1,0.04),(s*0.285,-0.19,0.03),f'{sd}_foot',True)
for b_ in E:
    if b_.name.endswith(('arm','forearm','hand')) and b_.name[0] in 'LR': b_.roll=0
bpy.ops.object.mode_set(mode='OBJECT')
# ---- weights: bone heat on a watertight voxel proxy, transferred to the game mesh ----
P=L.copy(); P.data=L.data.copy(); P.name='TMP_WeightProxy'; sc.collection.objects.link(P)
P.data.remesh_voxel_size=0.012
for o in bpy.context.selected_objects: o.select_set(False)
bpy.context.view_layer.objects.active=P; P.select_set(True); bpy.ops.object.voxel_remesh(); print('proxy faces',len(P.data.polygons))
for o in bpy.context.selected_objects: o.select_set(False)
P.select_set(True); A.select_set(True); bpy.context.view_layer.objects.active=A; bpy.ops.object.parent_set(type='ARMATURE_AUTO')
print('proxy groups',len(P.vertex_groups), 'empty?', [g.name for g in P.vertex_groups][:3])
for o in bpy.context.selected_objects: o.select_set(False)
bpy.context.view_layer.objects.active=L; L.select_set(True)
dt=L.modifiers.new('DT','DATA_TRANSFER'); dt.object=P; dt.use_vert_data=True; dt.data_types_verts={'VGROUP_WEIGHTS'}; dt.vert_mapping='POLYINTERP_NEAREST'
bpy.ops.object.datalayout_transfer(modifier=dt.name); bpy.ops.object.modifier_apply(modifier=dt.name)
bpy.ops.object.vertex_group_normalize_all(lock_active=False); bpy.ops.object.vertex_group_limit_total(limit=4)
am=L.modifiers.new('Armature','ARMATURE'); am.object=A; L.parent=A
bpy.data.objects.remove(P,do_unlink=True)
L.name='SM_Char_Flameborn'; L.data.name='SM_Char_Flameborn'
# unweighted verts check
uw=sum(1 for v in L.data.vertices if not v.groups); print('unweighted verts',uw)
bpy.ops.wm.save_as_mainfile(filepath='/home/claude/godseed/blend/flameborn_game.blend')
# ---- GLB ----
for o in bpy.context.selected_objects: o.select_set(False)
L.select_set(True); A.select_set(True)
bpy.ops.export_scene.gltf(filepath='/home/claude/godseed/export/Flameborn_game.glb',export_format='GLB',use_selection=True,export_yup=True,export_apply=False,export_skins=True,export_animations=False)
print('GLB',os.path.getsize('/home/claude/godseed/export/Flameborn_game.glb'))
