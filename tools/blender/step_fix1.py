import bpy,bmesh,math
from mathutils import Matrix
bpy.ops.wm.read_homefile(use_empty=True)
bpy.ops.import_scene.gltf(filepath='/home/claude/godseed/src3d/flameborn_src.glb')
o=[x for x in bpy.data.objects if x.type=='MESH'][0]; o.name='SM_Flameborn_High'; o.data.name='SM_Flameborn_High'
bm=bmesh.new(); bm.from_mesh(o.data)
bmesh.ops.rotate(bm,verts=bm.verts,cent=(0,0,0),matrix=Matrix.Rotation(math.radians(-90),3,'Z'))   # faces +X -> faces -Y
zs=[v.co.z for v in bm.verts]; k=2.12/(max(zs)-min(zs))
for v in bm.verts: v.co*=k
xs=[v.co.x for v in bm.verts]; ys=[v.co.y for v in bm.verts]; zs=[v.co.z for v in bm.verts]; cx=(max(xs)+min(xs))/2; cy=(max(ys)+min(ys))/2; zmin=min(zs)
for v in bm.verts: v.co.x-=cx; v.co.y-=cy; v.co.z-=zmin
n0=len(bm.verts); bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=2e-5); print('merged',n0-len(bm.verts))
bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
print('after: verts',len(bm.verts),'tris',len(bm.faces),'boundary',sum(1 for e in bm.edges if e.is_boundary),'nonmanifold',sum(1 for e in bm.edges if not e.is_manifold))
xs=[v.co.x for v in bm.verts]; ys=[v.co.y for v in bm.verts]; zs=[v.co.z for v in bm.verts]
print('bounds x',round(min(xs),3),round(max(xs),3),'y',round(min(ys),3),round(max(ys),3),'z',round(min(zs),3),round(max(zs),3))
bm.to_mesh(o.data); bm.free(); o.data.update()
bpy.ops.wm.save_as_mainfile(filepath='/home/claude/godseed/blend/flameborn_high.blend')
