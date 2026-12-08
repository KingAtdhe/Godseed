"""Control rig for Flameborn: IK for arms/legs with pole targets, foot/hand orientation, sword grip switch."""
import bpy,math
from mathutils import Vector,Quaternion,Matrix
def setup(A):
    sc=bpy.context.scene; ctl={}
    col=bpy.data.collections.get('COL_Controls') or bpy.data.collections.new('COL_Controls')
    if col.name not in sc.collection.children: sc.collection.children.link(col)
    def empty(name,loc,shape='SPHERE',size=0.06):
        e=bpy.data.objects.get(name) or bpy.data.objects.new(name,None)
        if e.name not in col.objects: col.objects.link(e)
        e.empty_display_type=shape; e.empty_display_size=size; e.location=loc; e.rotation_mode='QUATERNION'; ctl[name]=e; return e
    B=A.data.bones
    for s in 'LR':
        sg=1 if s=='L' else -1
        empty(f'IK_{s}_hand',B[f'{s}_forearm'].tail_local)
        empty(f'POLE_{s}_elbow',B[f'{s}_upperarm'].tail_local+Vector((sg*0.15,0.5,0)))
        empty(f'IK_{s}_foot',B[f'{s}_calf'].tail_local,'CUBE',0.05)
        empty(f'POLE_{s}_knee',B[f'{s}_thigh'].tail_local+Vector((sg*0.05,-0.6,0)))
        # foot target carries the foot's rest orientation, so the foot stays flat unless the target is rotated
        ctl[f'IK_{s}_foot'].rotation_quaternion=(A.matrix_world@B[f'{s}_foot'].matrix_local).to_quaternion()
        ctl[f'IK_{s}_hand'].rotation_quaternion=(A.matrix_world@B[f'{s}_hand'].matrix_local).to_quaternion()
    P=A.pose.bones
    for pb in P:
        for c in list(pb.constraints): pb.constraints.remove(c)
        pb.rotation_mode='QUATERNION'
    for s in 'LR':
        for chain,tgt,pole in ((f'{s}_forearm',f'IK_{s}_hand',f'POLE_{s}_elbow'),(f'{s}_calf',f'IK_{s}_foot',f'POLE_{s}_knee')):
            c=P[chain].constraints.new('IK'); c.target=ctl[tgt]; c.pole_target=ctl[pole]; c.chain_count=2; c.name='IK'
        c=P[f'{s}_foot'].constraints.new('COPY_ROTATION'); c.target=ctl[f'IK_{s}_foot']; c.name='FootRot'
        c=P[f'{s}_hand'].constraints.new('COPY_ROTATION'); c.target=ctl[f'IK_{s}_hand']; c.name='HandRot'
    # sword: follows the right hand while 'held' is animated 0 -> 1
    c=P['weapon'].constraints.new('CHILD_OF'); c.target=A; c.subtarget='R_hand'; c.name='Held'; c.influence=0.0
    # pole angles: pick the angle that reproduces the rest pose exactly
    bpy.context.view_layer.update()
    for s in 'LR':
        for chain,mid in ((f'{s}_forearm',f'{s}_upperarm'),(f'{s}_calf',f'{s}_thigh')):
            c=P[chain].constraints['IK']; rest=A.matrix_world@B[mid].tail_local; best=(9,0)
            for a in range(-180,181,2):
                c.pole_angle=math.radians(a); bpy.context.view_layer.update()
                d=((A.matrix_world@P[mid].tail)-rest).length
                if d<best[0]: best=(d,a)
            c.pole_angle=math.radians(best[1]); print('pole',chain,best[1],'err',round(best[0],4))
    bpy.context.view_layer.update(); return ctl
REST={}
def world_rest(A,name): return (A.matrix_world@A.data.bones[name].matrix_local).to_quaternion()
FK_ORDER=['root','pelvis','spine_01','spine_02','spine_03','neck','head','L_clavicle','R_clavicle','L_thigh','R_thigh','L_upperarm','R_upperarm','L_forearm','R_forearm','L_hand','R_hand','L_toe','R_toe']
def q_axis(spec):
    """spec: list of (axis,deg) world-space rotations applied in order"""
    q=Quaternion()
    for ax,deg in spec: q=Quaternion(Vector({'X':(1,0,0),'Y':(0,1,0),'Z':(0,0,1)}[ax]) if isinstance(ax,str) else Vector(ax),math.radians(deg))@q
    return q
def apply_fk(A,rot):
    """rot: {bone: [(axis,deg),...]} world-space deltas, inherited down the hierarchy -> local quaternions"""
    acc={}
    for pb in A.pose.bones:
        name=pb.name; par=pb.parent.name if pb.parent else None
        P=acc.get(par,Quaternion()) if par else Quaternion()
        D=q_axis(rot.get(name,[]))
        R=world_rest(A,name)
        pb.rotation_quaternion=R.inverted()@P.inverted()@D@P@R if name not in ('L_upperarm','R_upperarm','L_forearm','R_forearm','L_thigh','R_thigh','L_calf','R_calf') else Quaternion()
        acc[name]=D@P
    return acc
