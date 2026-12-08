import bpy,time
bpy.ops.wm.open_mainfile(filepath='/home/claude/godseed/blend/flameborn_retopo_test.blend')
sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.device='CPU'; sc.cycles.samples=1
H=bpy.data.objects['SM_Flameborn_High']; L=bpy.data.objects['SM_Flameborn_Low']
# low gets its own material copy so the bake target node is only on the low mesh
mL=H.data.materials[0].copy(); mL.name='MAT_Flameborn'; L.data.materials.clear(); L.data.materials.append(mL)
img=bpy.data.images.new('T_Flameborn_N',2048,2048); img.colorspace_settings.name='Non-Color'
n=mL.node_tree.nodes.new('ShaderNodeTexImage'); n.image=img; mL.node_tree.nodes.active=n
for o in bpy.context.selected_objects: o.select_set(False)
H.select_set(True); L.select_set(True); bpy.context.view_layer.objects.active=L
b=sc.render.bake; b.use_selected_to_active=True; b.cage_extrusion=0.02; b.max_ray_distance=0.05; b.margin=8; b.normal_space='TANGENT'
t=time.time(); bpy.ops.object.bake(type='NORMAL'); print('bake normal',round(time.time()-t,1))
img.filepath_raw='/home/claude/godseed/export/T_Flameborn_N.png'; img.file_format='PNG'; img.save()
mL.node_tree.nodes.remove(n)
# put the baked normal map into the low material in place of the high-res one
for nd in mL.node_tree.nodes:
    if nd.type=='TEX_IMAGE' and nd.image and nd.image.name.startswith('NormalGL'): nd.image=img
bpy.ops.wm.save_as_mainfile(filepath='/home/claude/godseed/blend/flameborn_game_wip.blend')
print('saved')
