import sys,json,os; sys.path.insert(0,'/home/claude/godseed/scripts')
import bpy
bpy.ops.wm.open_mainfile(filepath='/home/claude/godseed/blend/flameborn_anim.blend')
sc=bpy.context.scene; A=bpy.data.objects['ARM_Flameborn']; ACT=json.load(open('/tmp/actions.json'))
ctl=[o for o in bpy.data.objects if o.name.startswith(('IK_','POLE_'))]
# socket from the QC pass (grab pose)
sc.frame_set(0)
baked=[]
for name,(a,b) in ACT.items():
    A.animation_data.action=bpy.data.actions[name]
    for e in ctl: e.animation_data.action=bpy.data.actions.get(name+'_'+e.name)
    if name=='Attack':
        P=A.pose.bones; sock=bpy.data.objects['SOCKET_R_grip']; sc.frame_set(13); sock.matrix_world=A.matrix_world@P['weapon'].matrix
    for o in bpy.context.selected_objects: o.select_set(False)
    A.select_set(True); bpy.context.view_layer.objects.active=A; bpy.ops.object.mode_set(mode='POSE'); bpy.ops.pose.select_all(action='SELECT')
    bpy.ops.nla.bake(frame_start=a,frame_end=b,step=1,only_selected=False,visual_keying=True,clear_constraints=False,clear_parents=False,use_current_action=False,bake_types={'POSE'})
    bpy.ops.object.mode_set(mode='OBJECT')
    act=A.animation_data.action; act.name='FB_'+name; act.use_fake_user=True; baked.append(act.name); print('baked',name,'->',act.name)
# strip the control rig: constraints, empties, source actions
for pb in A.pose.bones:
    for c in list(pb.constraints): pb.constraints.remove(c)
for o in ctl+[bpy.data.objects['SOCKET_R_grip']]: bpy.data.objects.remove(o,do_unlink=True)
for act in list(bpy.data.actions):
    if act.name not in baked: bpy.data.actions.remove(act)
for n in baked: bpy.data.actions[n].name=n[3:]
for i in bpy.data.images:
    if i.name.startswith(('T_Helm','T_Greatsword')) and i.size[0]>1024: i.scale(1024,1024); i.pack()
# NLA tracks so every clip exports
A.animation_data.action=None
for act in bpy.data.actions:
    tr=A.animation_data.nla_tracks.new(); tr.name=act.name; st=tr.strips.new(act.name,int(act.frame_range[0]),act); tr.mute=True
bpy.ops.wm.save_as_mainfile(filepath='/home/claude/godseed/blend/flameborn_game_anim.blend')
for o in bpy.context.selected_objects: o.select_set(False)
for n in ('SM_Char_Flameborn','SM_Flameborn_Helm','SM_Flameborn_Greatsword','ARM_Flameborn','FX_FireCrown'): bpy.data.objects[n].select_set(True)
bpy.ops.export_scene.gltf(filepath='/home/claude/godseed/export/Flameborn_anim.glb',export_format='GLB',use_selection=True,export_yup=True,export_skins=True,
    export_animations=True,export_animation_mode='ACTIONS',export_force_sampling=True,export_frame_range=False)
print('GLB',os.path.getsize('/home/claude/godseed/export/Flameborn_anim.glb'))
