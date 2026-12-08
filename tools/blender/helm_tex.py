import sys,json,math; sys.path.insert(0,'/home/claude/godseed/scripts')
import bpy,bmesh,numpy as np
from mathutils import Vector,Matrix
import projtex as P
bpy.ops.wm.read_homefile(use_empty=True)
bpy.ops.wm.obj_import(filepath='/home/claude/godseed/src3d/mesh_a.obj')
H=[o for o in bpy.data.objects if o.type=='MESH'][0]; H.name='SM_Flameborn_Helm_High'
bpy.context.view_layer.objects.active=H; H.select_set(True); bpy.ops.object.transform_apply(rotation=True,scale=True); bpy.ops.object.shade_smooth()
W,Hh=P.image_maps('/home/claude/godseed/src3d/ref_helm.jpg','/home/claude/godseed/export/helm')
c=json.load(open('/home/claude/godseed/src3d/helm_cam.json'))
R=Matrix.Rotation(math.radians(c['roll']),3,'Z')@Matrix.Rotation(math.radians(-c['el']),3,'X')@Matrix.Rotation(math.radians(-c['az']),3,'Z')
d_cam=(R.inverted()@Vector((0,1,0))).normalized()          # viewing direction into the scene
def cam_a(p):
    q=R@p; X=c['bx']+(q.x-c['xmin'])*c['sx']; Y=c['by']+(-q.z-c['ymin'])*c['sy']; return (X/W,1-Y/Hh)
def cam_b(p): return cam_a(Vector((-p.x,p.y,p.z)))       # symmetric helm: the other side uses the mirrored view
d_b=Vector((-d_cam.x,d_cam.y,d_cam.z))
L=H.copy(); L.data=H.data.copy(); L.name='SM_Flameborn_Helm'; bpy.context.scene.collection.objects.link(L)
bpy.context.view_layer.objects.active=L; m=L.modifiers.new('D','DECIMATE'); m.ratio=0.42; bpy.ops.object.modifier_apply(modifier='D'); print('helm tris',len(L.data.polygons))
P.smart_uv(L)
seen=P.project_uv(L,[(cam_a,d_cam),(cam_b,d_b)])
# inner surface of the shell (normals pointing to the centre) is never visible in the concept: treat as unseen, dark
ctr=sum((v.co for v in L.data.vertices),Vector())/len(L.data.vertices)
for p in L.data.polygons:
    if p.normal.dot(p.center-ctr)<0 and (p.center-ctr).length<0.75: seen[p.index]=-1
def fill(nt,key):
    """unseen back: rocky obsidian with sparse lava cracks; gold on the crest band and the neck rim"""
    N=nt.nodes; L_=nt.links; tc=N.new('ShaderNodeTexCoord')
    vor=N.new('ShaderNodeTexVoronoi'); vor.feature='DISTANCE_TO_EDGE'; vor.inputs['Scale'].default_value=2.6; L_.new(tc.outputs['Object'],vor.inputs['Vector'])
    rock=N.new('ShaderNodeTexVoronoi'); rock.feature='DISTANCE_TO_EDGE'; rock.inputs['Scale'].default_value=7; L_.new(tc.outputs['Object'],rock.inputs['Vector'])
    nz=N.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value=1.4; L_.new(tc.outputs['Object'],nz.inputs['Vector'])
    mk=N.new('ShaderNodeMapRange'); mk.inputs['From Min'].default_value=0.52; mk.inputs['From Max'].default_value=0.6; L_.new(nz.outputs['Fac'],mk.inputs['Value'])
    cr=N.new('ShaderNodeMapRange'); cr.inputs['From Min'].default_value=0.03; cr.inputs['From Max'].default_value=0.0; L_.new(vor.outputs['Distance'],cr.inputs['Value'])
    crack=N.new('ShaderNodeMath'); crack.operation='MULTIPLY'; L_.new(cr.outputs['Result'],crack.inputs[0]); L_.new(mk.outputs['Result'],crack.inputs[1])
    sep=N.new('ShaderNodeSeparateXYZ'); L_.new(tc.outputs['Object'],sep.inputs[0])
    ax=N.new('ShaderNodeMath'); ax.operation='ABSOLUTE'; L_.new(sep.outputs['X'],ax.inputs[0])
    band=N.new('ShaderNodeMath'); band.operation='LESS_THAN'; band.inputs[1].default_value=0.085; L_.new(ax.outputs[0],band.inputs[0])
    rim=N.new('ShaderNodeMath'); rim.operation='LESS_THAN'; rim.inputs[1].default_value=-0.86; L_.new(sep.outputs['Z'],rim.inputs[0])
    gold=N.new('ShaderNodeMath'); gold.operation='MAXIMUM'; L_.new(band.outputs[0],gold.inputs[0]); L_.new(rim.outputs[0],gold.inputs[1])
    def mixc(f,a,b):
        m=N.new('ShaderNodeMix'); m.data_type='RGBA'; L_.new(f,m.inputs['Factor']); 
        for i,v in ((6,a),(7,b)):
            if isinstance(v,tuple): m.inputs[i].default_value=v
            else: L_.new(v,m.inputs[i])
        return m.outputs[2]
    if key=='BC':
        rr=N.new('ShaderNodeMapRange'); rr.inputs['From Max'].default_value=0.08; L_.new(rock.outputs['Distance'],rr.inputs['Value'])
        base=mixc(rr.outputs['Result'],(0.012,0.011,0.014,1),(0.05,0.048,0.056,1))
        c1=mixc(crack.outputs[0],base,(1.0,0.45,0.05,1)); return mixc(gold.outputs[0],c1,(0.55,0.42,0.18,1))
    if key=='E':
        c1=mixc(crack.outputs[0],(0,0,0,1),(1.0,0.5,0.06,1)); return mixc(gold.outputs[0],c1,(0,0,0,1))
    return mixc(gold.outputs[0],(1,0.45,0.35,1),(1,0.33,1.0,1))
pre='/home/claude/godseed/export/helm'
maps=P.bake_maps(L,{'BC':pre+'_BC_img.png','E':pre+'_E_img.png','ORM':pre+'_ORM_img.png'},'T_Helm',seen=seen,fill=fill)
N=P.bake_normal_from(H,L,'T_Helm')
P.game_material(L,'MAT_Helm',maps,N)
L.data.uv_layers.remove(L.data.uv_layers['proj'])
bpy.data.objects.remove(H,do_unlink=True)
bpy.ops.wm.save_as_mainfile(filepath='/home/claude/godseed/blend/helm.blend')
print('OK', 'seen faces',sum(1 for s in seen if s>0.25),'of',len(seen))
