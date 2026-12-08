import sys; sys.path.insert(0,'/home/claude/godseed/scripts')
import bpy,bmesh,math
from mathutils import Vector
import projtex as P
bpy.ops.wm.read_homefile(use_empty=True)
bpy.ops.wm.obj_import(filepath='/home/claude/godseed/src3d/mesh_b.obj')
H=[o for o in bpy.data.objects if o.type=='MESH'][0]; H.name='SM_Flameborn_Greatsword_High'
bpy.context.view_layer.objects.active=H; H.select_set(True); bpy.ops.object.transform_apply(rotation=True,scale=True)
bpy.ops.object.shade_smooth()
W,Hh=P.image_maps('/home/claude/godseed/src3d/ref_sword.jpg','/home/claude/godseed/export/sword')
co=[v.co for v in H.data.vertices]; xmin=min(c.x for c in co); xmax=max(c.x for c in co); zmin=min(c.z for c in co); zmax=max(c.z for c in co)
bx0,bx1,by0,by1=95,2501,416,1017
def side(p):   # side view: mesh x -> image x, mesh z -> image up
    u=(bx0+(p.x-xmin)/(xmax-xmin)*(bx1-bx0))/W; v=1-(by0+(zmax-p.z)/(zmax-zmin)*(by1-by0))/Hh; return (u,v)
# low poly game mesh (decimated copy) with its own clean UVs
L=H.copy(); L.data=H.data.copy(); L.name='SM_Flameborn_Greatsword'; bpy.context.scene.collection.objects.link(L)
bpy.context.view_layer.objects.active=L
m=L.modifiers.new('D','DECIMATE'); m.ratio=0.22; bpy.ops.object.modifier_apply(modifier='D'); print('sword tris',len(L.data.polygons))
P.smart_uv(L)
P.project_uv(L,[(side,Vector((0,1,0))),(side,Vector((0,-1,0)))])
pre='/home/claude/godseed/export/sword'
maps=P.bake_maps(L,{'BC':pre+'_BC_img.png','E':pre+'_E_img.png','ORM':pre+'_ORM_img.png'},'T_Greatsword')
N=P.bake_normal_from(H,L,'T_Greatsword')
P.game_material(L,'MAT_Greatsword',maps,N)
L.data.uv_layers.remove(L.data.uv_layers['proj'])
bpy.data.objects.remove(H,do_unlink=True)
bpy.ops.wm.save_as_mainfile(filepath='/home/claude/godseed/blend/greatsword.blend')
print('OK')
