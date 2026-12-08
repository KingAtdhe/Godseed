import bpy,bmesh,math,numpy as np
from mathutils import Vector,Matrix
from mathutils.bvhtree import BVHTree
bpy.ops.wm.open_mainfile(filepath='/home/claude/godseed/blend/flameborn_game.blend')
sc=bpy.context.scene
for f,n in (('helm','SM_Flameborn_Helm'),('greatsword','SM_Flameborn_Greatsword')):
    with bpy.data.libraries.load(f'/home/claude/godseed/blend/{f}.blend') as (src,dst): dst.objects=[n]
    for o in dst.objects: sc.collection.objects.link(o)
B=bpy.data.objects['SM_Char_Flameborn']; A=bpy.data.objects['ARM_Flameborn']
Hm=bpy.data.objects['SM_Flameborn_Helm']; Sw=bpy.data.objects['SM_Flameborn_Greatsword']
dg=bpy.context.evaluated_depsgraph_get()
BV=np.array([v.co[:] for v in B.data.vertices])
head=BV[(BV[:,2]>1.9)&(np.abs(BV[:,0])<0.14)]; print('head bounds',head.min(0).round(3),head.max(0).round(3),len(head))
HV=np.array([v.co[:] for v in Hm.data.vertices]); print('helm local bounds',HV.min(0).round(3),HV.max(0).round(3))
def helm_bvh(k,off):
    bm=bmesh.new(); bm.from_mesh(Hm.data); bm.transform(Matrix.Translation(off)@Matrix.Scale(k,4)); t=BVHTree.FromBMesh(bm); bm.free(); return t
dirs=[Vector(d) for d in ((1,0,0),(-1,0,0),(0,1,0),(0,-1,0),(0,0,1))]
def hits(t,p,d):
    n=0; o=p.copy()
    for _ in range(8):
        h=t.ray_cast(o,d)
        if h[0] is None: break
        n+=1; o=h[0]+d*1e-4
    return n
def violations(k,off,pts):
    t=helm_bvh(k,off); bad=0
    for p in pts:
        p=Vector(p)
        if p.z< off.z+HV[:,2].min()*k+0.03: continue   # below the helm rim: neck, allowed
        if any(hits(t,p,d)%2==1 or hits(t,p,d)==0 for d in dirs): bad+=1
    return bad
hc=(head.min(0)+head.max(0))/2; sub=head[::3]
best=None
for k in np.arange(0.13,0.3,0.005):
    for dz in np.arange(-0.04,0.05,0.01):
        for dy in np.arange(-0.03,0.035,0.01):
            # helm cavity roughly centred on the head; top of helm a bit above the head top
            off=Vector((0,hc[1]+dy,head.max(0)[2]-HV[:,2].max()*k+0.04+dz))
            v=violations(k,off,sub)
            if v==0: best=(k,off); break
        if best: break
    if best: break
print('helm fit',best)
k,off=best; k*=1.03
Hm.matrix_world=Matrix.Translation(off)@Matrix.Scale(k,4); bpy.context.view_layer.objects.active=Hm
for o in bpy.context.selected_objects: o.select_set(False)
Hm.select_set(True); bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
# hide the bald head under the helm: delete body faces fully enclosed by it
t=helm_bvh(1.0,Vector()) if False else None
bm=bmesh.new(); bm.from_mesh(Hm.data); T=BVHTree.FromBMesh(bm); bm.free()
inside=set()
for v in B.data.vertices:
    p=v.co
    if p.z<1.9 or abs(p.x)>0.16: continue
    if all(hits(T,p,d)>=2 and hits(T,p,d)%2==0 for d in dirs): inside.add(v.index)
bmB=bmesh.new(); bmB.from_mesh(B.data); bmB.verts.ensure_lookup_table()
kill=[f for f in bmB.faces if all(v.index in inside for v in f.verts)]
print('enclosed head faces removed',len(kill)); bmesh.ops.delete(bmB,geom=kill,context='FACES'); bmB.to_mesh(B.data); bmB.free(); B.data.update()
# sword: scale to 1.15 m, lie flat on the back, hilt over the right shoulder, tip at the left hip
SV=np.array([v.co[:] for v in Sw.data.vertices]); L=SV[:,0].max()-SV[:,0].min(); ks=1.15/L
th=math.atan2(0.83,0.55)
dirv=Vector((math.cos(th),0,-math.sin(th))); centre=Vector((0.05,0,1.45))
BV=np.array([v.co[:] for v in B.data.vertices]); ymax=0
for t_ in np.linspace(-0.55,0.55,23):
    p=centre+dirv*t_; d=np.hypot(BV[:,0]-p.x,BV[:,2]-p.z); m=d<0.09
    if m.any(): ymax=max(ymax,BV[m,1].max())
sy=SV[:,1].min()*ks
centre.y=ymax-sy+0.012
Sw.matrix_world=Matrix.Translation(centre)@Matrix.Rotation(th,4,'Y')@Matrix.Scale(ks,4)@Matrix.Translation(Vector((-(SV[:,0].max()+SV[:,0].min())/2,0,-(SV[:,2].max()+SV[:,2].min())/2)))
for o in bpy.context.selected_objects: o.select_set(False)
Sw.select_set(True); bpy.context.view_layer.objects.active=Sw; bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
SVw=np.array([v.co[:] for v in Sw.data.vertices]); print('sword world bounds',SVw.min(0).round(3),SVw.max(0).round(3),'back y',round(ymax,3))
bpy.ops.wm.save_as_mainfile(filepath='/home/claude/godseed/blend/flameborn_full.blend')
