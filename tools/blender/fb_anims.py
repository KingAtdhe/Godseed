import sys,math; sys.path.insert(0,'/home/claude/godseed/scripts')
import bpy
from mathutils import Vector,Quaternion,Matrix
import importlib, fb_anim_rig as R; importlib.reload(R)
bpy.ops.wm.open_mainfile(filepath='/home/claude/godseed/blend/flameborn_full.blend')
for n in ('SM_Flameborn_High',):
    if n in bpy.data.objects: bpy.data.objects.remove(bpy.data.objects[n],do_unlink=True)
sc=bpy.context.scene; sc.render.fps=30
A=bpy.data.objects['ARM_Flameborn']; ctl=R.setup(A); P=A.pose.bones; B=A.data.bones
REST={k:v.location.copy() for k,v in ctl.items()}; RESTQ={k:v.rotation_quaternion.copy() for k,v in ctl.items()}
pel_rest=R.world_rest(A,'pelvis')
G=B['weapon'].head_local.copy()                                   # sword grip on the back
BLADE_REST=(B['weapon'].head_local-B['weapon'].tail_local).normalized()  # grip -> tip direction (opposite the pommel)
sock=bpy.data.objects.new('SOCKET_R_grip',None); sc.collection.objects.link(sock); sock.parent=A; sock.parent_type='BONE'; sock.parent_bone='R_hand'
c=P['weapon'].constraints['Held']; P['weapon'].constraints.remove(c)
ct=P['weapon'].constraints.new('COPY_TRANSFORMS'); ct.target=sock; ct.name='Held'; ct.influence=0
STANCE={'fk':{'pelvis':[('Z',4)],'spine_02':[('X',-2)],'spine_03':[('Z',-4),('X',-1)],'head':[('X',4)],'L_clavicle':[('Y',3)],'R_clavicle':[('Y',-3)]},
        'pel':(-0.02,0,-0.025),'LF':(0,-0.04,0),'RF':(0,0.04,0),'LFr':[('Z',8)],'RFr':[('Z',-14)],
        'LH':(-0.04,-0.06,0.05),'RH':(0.04,-0.05,0.04)}
def keypose(f,pose,base=STANCE):
    p={**base,**pose}; fk={**base.get('fk',{}),**pose.get('fk',{})}
    R.apply_fk(A,fk)
    off=Vector(p.get('pel',(0,0,0))); P['pelvis'].location=pel_rest.inverted()@off
    for k,cname in (('LH','IK_L_hand'),('RH','IK_R_hand'),('LF','IK_L_foot'),('RF','IK_R_foot')):
        v=p.get(k,(0,0,0)); e=ctl[cname]
        e.location=Vector(v) if (k+'abs') in p or p.get(k+'_abs') else REST[cname]+Vector(v)
        e.rotation_quaternion=R.q_axis(p.get(k+'r',[]))@RESTQ[cname]
        if p.get(k+'q') is not None: e.rotation_quaternion=p[k+'q']
    for s,sg in (('L',1),('R',-1)):
        kd=Vector(p.get('kneedir',(0,-1,0))); hip=B[f'{s}_thigh'].head_local+off; ft=ctl[f'IK_{s}_foot'].location
        ctl[f'POLE_{s}_knee'].location=(hip+ft)/2+kd*0.6+Vector((sg*0.05,0,0))
        ed=Vector(p.get('elbowdir',(0,1,0))); sh=B[f'{s}_upperarm'].head_local+off; hd=ctl[f'IK_{s}_hand'].location
        ctl[f'POLE_{s}_elbow'].location=(sh+hd)/2+ed*0.5+Vector((sg*0.2,0,0))
    ct.influence=p.get('held',0)
    for pb in P:
        pb.keyframe_insert('rotation_quaternion',frame=f)
    P['pelvis'].keyframe_insert('location',frame=f)
    for e in ctl.values(): e.keyframe_insert('location',frame=f); e.keyframe_insert('rotation_quaternion',frame=f)
    ct.keyframe_insert('influence',frame=f)
def new_action(name):
    for o in [A]+list(ctl.values()):
        o.animation_data_create(); o.animation_data.action=None
    act=bpy.data.actions.new(name); act.use_fake_user=True; A.animation_data.action=act
    for e in ctl.values():
        ea=bpy.data.actions.new(name+'_'+e.name); ea.use_fake_user=True; e.animation_data.action=ea
    return act
ACTIONS={}
# ---------------- IDLE (2.4 s loop) ----------------
new_action('Idle')
for f,br in ((0,0),(36,1),(72,0)):
    keypose(f,{'fk':{**STANCE['fk'],'spine_03':[('Z',-4),('X',-1-2.0*br)],'head':[('X',4-1.5*br)],'L_clavicle':[('Y',3+1.5*br)],'R_clavicle':[('Y',-3-1.5*br)]},
               'pel':(-0.02,0,-0.025+0.006*br),'LH':(-0.04,-0.06,0.05+0.012*br),'RH':(0.04,-0.05,0.04+0.012*br)})
ACTIONS['Idle']=(0,72)
# ---------------- WALK (in place, 32-frame loop, 0.5 m stride) ----------------
new_action('Walk')
def walk(f,ph):
    # ph 0: L contact forward; 0.5: R contact forward
    s=math.sin(ph*2*math.pi); c=math.cos(ph*2*math.pi)
    Ly=-0.25*c; Ry=0.25*c
    Lz=max(0,-math.sin(ph*2*math.pi))*0.12; Rz=max(0,math.sin(ph*2*math.pi))*0.12
    bob=-0.03*abs(c)+0.01
    keypose(f,{'fk':{'pelvis':[('Z',-5*c)],'spine_01':[('X',4)],'spine_03':[('Z',8*c),('X',-1)],'head':[('X',3),('Z',-2*c)]},
               'pel':(0,-0.02,bob-0.02),'LF':(0,Ly,Lz),'RF':(0,Ry,Rz),'LFr':[('X',-12*max(0,c)+18*max(0,-s)*(Ly>0))],'RFr':[('X',12*max(0,c)*0+(-12*max(0,-c))+18*max(0,s)*(Ry>0))],
               'LH':(-0.03,0.14*c,0.05+0.03*abs(c)),'RH':(0.03,-0.14*c,0.05+0.03*abs(c))})
for i in range(0,33,4): walk(i,i/32)
ACTIONS['Walk']=(0,32)
# ---------------- ATTACK: draw, two-handed overhead chop, sheathe (2.2 s) ----------------
new_action('Attack')
def blade_q(d):
    """hand rotation that points the held blade along world direction d (relative to the grip pose)"""
    return Vector(BLADE_REST).rotation_difference(Vector(d).normalized())@RESTQ['IK_R_hand']
keypose(0,{})
reach=dict(fk={**STANCE['fk'],'spine_03':[('Z',-16),('X',-3)],'head':[('Z',-12),('X',2)],'R_clavicle':[('Y',-14),('X',-8)]},RH_abs=1,RH=tuple(G+Vector((-0.02,0.02,0.07))),elbowdir=(0.3,-0.2,1),LH=(0.02,-0.12,0.06))
keypose(10,reach); keypose(13,reach)
grab=dict(reach); grab['held']=1; keypose(14,grab)
# windup overhead, both hands on the grip
keypose(24,{'fk':{'pelvis':[('Z',8)],'spine_02':[('X',-6)],'spine_03':[('Z',-10),('X',-8)],'head':[('X',-4)],'R_clavicle':[('Y',-10)],'L_clavicle':[('Y',8)]},
            'pel':(0,0.02,-0.05),'RH_abs':1,'RH':(-0.12,0.05,2.28),'LH_abs':1,'LH':(-0.05,0.0,2.2),'held':1,'elbowdir':(0,0.3,-1),
            'RHq':blade_q((0.15,0.75,-0.35))})
# chop: step in with the left foot, weight forward
chop=dict(fk={'pelvis':[('Z',-10),('X',3)],'spine_01':[('X',4)],'spine_02':[('X',6)],'spine_03':[('Z',10),('X',5)],'head':[('X',2)],'R_clavicle':[('Y',6)],'L_clavicle':[('Y',-4)]},
          pel=(0.02,-0.1,-0.07),LF=(0.02,-0.2,0),RF=(0,0.06,0),RH_abs=1,RH=(0.02,-0.5,1.08),LH_abs=1,LH=(0.1,-0.48,1.02),held=1,elbowdir=(0,1,0.3),
          RHq=blade_q((0.12,-0.62,-0.78)))
keypose(31,chop)
fol=dict(chop); fol['RH']=(0.1,-0.45,0.95); fol['LH']=(0.18,-0.42,0.9); fol['RHq']=blade_q((0.3,-0.45,-0.85)); keypose(36,fol)
keypose(46,{'pel':(0,-0.04,-0.05),'LF':(0.02,-0.1,0),'RH_abs':1,'RH':(-0.2,-0.32,1.38),'LH':(0,-0.12,0.08),'held':1,'RHq':blade_q((0.0,-0.25,1.0)),
            'fk':{**STANCE['fk'],'spine_03':[('Z',-6)]}})
sheath=dict(reach); sheath['held']=1; keypose(56,sheath)
rel=dict(reach); rel['held']=0; keypose(57,rel)
keypose(66,{})
ACTIONS['Attack']=(0,66)
# ---------------- CAST: gather fire, thrust the left hand (1.6 s) ----------------
new_action('Cast')
keypose(0,{})
keypose(12,{'fk':{**STANCE['fk'],'spine_02':[('X',-6)],'spine_03':[('X',-6)],'head':[('X',-4)]},'pel':(0,0.03,-0.05),
            'LH_abs':1,'LH':(0.13,-0.33,1.38),'RH_abs':1,'RH':(-0.13,-0.33,1.38),'elbowdir':(0,0.5,-1),'LHr':[('Y',-30)],'RHr':[('Y',30)]})
keypose(22,{'fk':{'pelvis':[('Z',-8)],'spine_01':[('X',5)],'spine_02':[('X',8)],'spine_03':[('Z',12),('X',6)],'head':[('X',2)]},'pel':(0,-0.08,-0.06),'LF':(0,-0.18,0),
            'LH_abs':1,'LH':(0.22,-0.62,1.62),'RH':(0.02,0.12,0.06),'LHr':[('X',-70)],'elbowdir':(0.3,0.5,-0.5)})
keypose(34,{'fk':{'pelvis':[('Z',-8)],'spine_01':[('X',5)],'spine_02':[('X',8)],'spine_03':[('Z',12),('X',6)],'head':[('X',2)]},'pel':(0,-0.08,-0.06),'LF':(0,-0.18,0),
            'LH_abs':1,'LH':(0.24,-0.64,1.64),'RH':(0.02,0.12,0.06),'LHr':[('X',-70)],'elbowdir':(0.3,0.5,-0.5)})
keypose(48,{})
ACTIONS['Cast']=(0,48)
# ---------------- DEATH: hit, knees buckle, fall onto the back (2.4 s) ----------------
new_action('Death')
keypose(0,{})
keypose(6,{'fk':{'spine_02':[('X',-12)],'spine_03':[('X',-10)],'head':[('X',-18)]},'pel':(0,0.06,-0.02),'LH':(0.12,0.05,0.25),'RH':(-0.12,0.05,0.25)})
keypose(18,{'fk':{'pelvis':[('X',-8)],'spine_02':[('X',14)],'spine_03':[('X',10)],'head':[('X',22)]},'pel':(0,0.1,-0.3),'LH':(0.05,-0.05,0.0),'RH':(-0.05,-0.08,0.0)})
keypose(32,{'fk':{'pelvis':[('X',-40)],'spine_02':[('X',6)],'head':[('X',10)]},'pel':(0,0.32,-0.5),'LF':(0,-0.1,0),'RF':(0,-0.12,0.02),
            'LH':(0.15,0.25,-0.3),'RH':(-0.15,0.25,-0.3),'kneedir':(0,-0.6,0.8)})
lie={'fk':{'pelvis':[('X',-86)],'spine_02':[('X',-3)],'head':[('X',-6),('Z',15)],'L_clavicle':[('Y',-10)],'R_clavicle':[('Y',10)]},'pel':(0,0.42,-0.5),
     'LF_abs':1,'LF':(0.3,-0.42,0.1),'RF_abs':1,'RF':(-0.26,-0.36,0.1),'LFr':[('X',-70)],'RFr':[('X',-70),('Y',10)],
     'LH_abs':1,'LH':(0.55,0.62,0.1),'RH_abs':1,'RH':(-0.55,0.55,0.1),'kneedir':(0,0,1),'elbowdir':(0,0,1)}
keypose(44,lie)
b={**lie,'pel':(0,0.42,-0.47),'fk':{**lie['fk'],'head':[('X',-10),('Z',18)]}}; keypose(50,b)
keypose(56,lie); keypose(72,lie)
ACTIONS['Death']=(0,72)
def fcurves(act):
    if hasattr(act,'fcurves'): return list(act.fcurves)
    return [fc for ly in act.layers for st in ly.strips for cb in st.channelbags for fc in cb.fcurves]
for act in bpy.data.actions:
    for fc in fcurves(act):
        for k in fc.keyframe_points: k.interpolation='BEZIER'
        if 'Held' in fc.data_path or 'influence' in fc.data_path:
            for k in fc.keyframe_points: k.interpolation='CONSTANT'
import json; json.dump(ACTIONS,open('/tmp/actions.json','w'))
bpy.ops.wm.save_as_mainfile(filepath='/home/claude/godseed/blend/flameborn_anim.blend')
print('ACTIONS',ACTIONS)
