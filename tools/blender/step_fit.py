import bpy,math,numpy as np
from mathutils import Matrix,Vector
from PIL import Image,ImageDraw
bpy.ops.wm.read_homefile(use_empty=True); bpy.ops.wm.obj_import(filepath='/home/claude/godseed/src3d/mesh_a.obj')
o=[x for x in bpy.data.objects if x.type=='MESH'][0]
V=np.array([(o.matrix_world@v.co)[:] for v in o.data.vertices]); F=[tuple(p.vertices) for p in o.data.polygons]
ref=np.asarray(Image.open('/home/claude/godseed/src3d/ref_helm.jpg').convert('RGB')).astype(int); S=4
mask=(np.abs(ref-255).sum(2)>40)[::S,::S]; H,W=mask.shape
ys,xs=np.where(mask); bb=(xs.min(),xs.max(),ys.min(),ys.max())
def proj(az,el,roll=0):
    R=(Matrix.Rotation(math.radians(roll),3,'Z')@Matrix.Rotation(math.radians(-el),3,'X')@Matrix.Rotation(math.radians(-az),3,'Z'))
    # camera looks along +y after rotation; screen x = X, screen y = -Z
    P=np.array(R)@V.T; return P[0],-P[2],P[1]
def sil(az,el,roll=0):
    x,y,_=proj(az,el,roll); sx=(bb[1]-bb[0])/(x.max()-x.min()); sy=(bb[3]-bb[2])/(y.max()-y.min()); s=(sx+sy)/2
    X=bb[0]+(x-x.min())*sx; Y=bb[2]+(y-y.min())*sy
    im=Image.new('1',(W,H),0); d=ImageDraw.Draw(im)
    for f in F: d.polygon([(X[i],Y[i]) for i in f],fill=1)
    m=np.asarray(im); return (m&mask).sum()/(m|mask).sum(), abs(sx-sy)/s
best=[]
for az in range(-80,81,5):
    for el in range(-30,31,5):
        iou,an=sil(az,el); best.append((iou-0.5*an,az,el,iou,an))
best.sort(reverse=True); print(best[:5])
b=best[0]
ref2=[]
for az in np.arange(b[1]-4,b[1]+4.1,1):
    for el in np.arange(b[2]-4,b[2]+4.1,1):
        for roll in (-6,-3,0,3,6):
            iou,an=sil(az,el,roll); ref2.append((iou-0.5*an,az,el,roll,iou,an))
ref2.sort(reverse=True); print('BEST',ref2[0])
az,el,roll=31,7,-3
x,y,depth=proj(az,el,roll); sx=(bb[1]-bb[0])/(x.max()-x.min()); sy=(bb[3]-bb[2])/(y.max()-y.min())
X=(bb[0]+(x-x.min())*sx)*S; Y=(bb[2]+(y-y.min())*sy)*S
im=Image.open('/home/claude/godseed/src3d/ref_helm.jpg').convert('RGB'); d=ImageDraw.Draw(im)
order=np.argsort([-depth[list(f)].mean() for f in F])
for k in order[::3]:
    f=F[k]; d.polygon([(X[i],Y[i]) for i in f],outline=(0,200,255))
im.resize((1288,719)).save('/tmp/fitcheck.png')
import json; json.dump({'az':az,'el':el,'roll':roll,'xmin':float(x.min()),'ymin':float(y.min()),'sx':float(sx*S),'sy':float(sy*S),'bx':float(bb[0]*S),'by':float(bb[2]*S)},open('/home/claude/godseed/src3d/helm_cam.json','w'))
