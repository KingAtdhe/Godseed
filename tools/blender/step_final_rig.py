import bpy,bmesh,math,os,numpy as np
from mathutils import Vector
bpy.ops.wm.open_mainfile(filepath='/home/claude/godseed/blend/flameborn_full.blend')
sc=bpy.context.scene
B=bpy.data.objects['SM_Char_Flameborn']; A=bpy.data.objects['ARM_Flameborn']; Hm=bpy.data.objects['SM_Flameborn_Helm']; Sw=bpy.data.objects['SM_Flameborn_Greatsword']
def tris(o): return sum(len(p.vertices)-2 for p in o.data.polygons)
# 1) budget: bring the body down so the whole character stays at ~30k triangles
target=30000-tris(Hm)-tris(Sw)
for o in bpy.context.selected_objects: o.select_set(False)
bpy.context.view_layer.objects.active=B; B.select_set(True)
mods=[m for m in B.modifiers if m.type=='ARMATURE']
for m in mods: m.show_viewport=False
d=B.modifiers.new('D','DECIMATE'); d.ratio=target/tris(B); bpy.ops.object.modifier_apply(modifier='D')
print('body tris',tris(B),'helm',tris(Hm),'sword',tris(Sw),'total',tris(B)+tris(Hm)+tris(Sw))
# re-bake the body normal map from the 1.4M source onto the reduced mesh (same UVs)
with bpy.data.libraries.load('/home/claude/godseed/blend/flameborn_high.blend') as (src,dst): dst.objects=['SM_Flameborn_High']
Hi=dst.objects[0]; sc.collection.objects.link(Hi)
sc.render.engine='CYCLES'; sc.cycles.samples=1
img=bpy.data.images['T_Flameborn_N'] if 'T_Flameborn_N' in bpy.data.images else bpy.data.images.new('T_Flameborn_N',2048,2048)
mat=B.data.materials[0]; tn=mat.node_tree.nodes.new('ShaderNodeTexImage'); tn.image=img; mat.node_tree.nodes.active=tn
for o in bpy.context.selected_objects: o.select_set(False)
Hi.select_set(True); B.select_set(True); bpy.context.view_layer.objects.active=B
b=sc.render.bake; b.use_selected_to_active=True; b.cage_extrusion=0.02; b.max_ray_distance=0.05; b.margin=8
bpy.ops.object.bake(type='NORMAL'); b.use_selected_to_active=False; mat.node_tree.nodes.remove(tn)
img.filepath_raw='/home/claude/godseed/export/T_Flameborn_N.png'; img.file_format='PNG'; img.save()
bpy.data.objects.remove(Hi,do_unlink=True)
for m in mods: m.show_viewport=True
# 2) weapon bone along the sword grip, fire-crown socket on the head
SV=np.array([v.co[:] for v in Sw.data.vertices])
th=math.atan2(0.83,0.55); dirv=Vector((math.cos(th),0,-math.sin(th)))
proj=SV@np.array(dirv); pom=Vector(SV[proj.argmin()]); c=Vector(SV.mean(0)); c.y=SV[:,1].mean()
grip=c+dirv*(proj.min()-c.dot(dirv))*0.72
bpy.context.view_layer.objects.active=A; A.select_set(True); bpy.ops.object.mode_set(mode='EDIT')
E=A.data.edit_bones; wb=E.new('weapon'); wb.head=grip; wb.tail=grip-dirv*0.25; wb.parent=E['spine_03']
bpy.ops.object.mode_set(mode='OBJECT')
for ob,bone in ((Hm,'head'),(Sw,'weapon')):
    for g in list(ob.vertex_groups): ob.vertex_groups.remove(g)
    vg=ob.vertex_groups.new(name=bone); vg.add(range(len(ob.data.vertices)),1.0,'REPLACE')
    am=ob.modifiers.new('Armature','ARMATURE'); am.object=A; ob.parent=A
top=max((v.co for v in Hm.data.vertices),key=lambda p:p.z)
fx=bpy.data.objects.new('FX_FireCrown',None); sc.collection.objects.link(fx); fx.empty_display_type='SPHERE'; fx.empty_display_size=0.05
fx.parent=A; fx.parent_type='BONE'; fx.parent_bone='head'
fx.matrix_world=__import__('mathutils').Matrix.Translation(Vector((0,top.y,top.z-0.02)))
bpy.ops.wm.save_as_mainfile(filepath='/home/claude/godseed/blend/flameborn_full.blend')
for o in bpy.context.selected_objects: o.select_set(False)
for o in (B,Hm,Sw,A,fx): o.select_set(True)
bpy.ops.export_scene.gltf(filepath='/home/claude/godseed/export/Flameborn_full.glb',export_format='GLB',use_selection=True,export_yup=True,export_skins=True,export_animations=False)
print('GLB',os.path.getsize('/home/claude/godseed/export/Flameborn_full.glb'),'socket',[round(x,3) for x in fx.matrix_world.translation])
