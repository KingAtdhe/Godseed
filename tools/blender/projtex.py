"""Texture a bare mesh from its concept image: camera projection -> bake onto a clean UV layout."""
import bpy,bmesh,math,numpy as np
from mathutils import Vector
from PIL import Image, ImageFilter
def image_maps(src,out_prefix):
    """split the concept image into colour, lava-emission and ORM maps (image space)"""
    im=Image.open(src).convert('RGB'); c=np.asarray(im).astype(float)/255
    # push the object's own colours out over the white backdrop, so faces at the silhouette never pick up background
    from scipy import ndimage
    obj=np.abs(c-1).sum(2)>0.16; obj=ndimage.binary_erosion(obj,iterations=3)
    idx=ndimage.distance_transform_edt(~obj,return_distances=False,return_indices=True); c=c[idx[0],idx[1]]
    im=Image.fromarray((c*255).astype('uint8'))
    hsv=np.asarray(im.convert('HSV')).astype(float)/255; h=hsv[...,0]*360; s=hsv[...,1]; v=hsv[...,2]
    lava=((h>8)&(h<45)&(s>0.55)&(v>0.6)).astype(float)*np.clip((v-0.6)/0.2,0,1)
    lava=np.asarray(Image.fromarray((lava*255).astype('uint8')).filter(ImageFilter.GaussianBlur(1.5)))/255
    gold=((h>30)&(h<55)&(s>0.3)&(v>0.25)&(lava<0.2)).astype(float)
    leather=(((h<12)|(h>340))&(s>0.35)&(v<0.6)).astype(float)
    steel=((s<0.15)&(v>0.45)).astype(float)
    rough=0.45-0.12*gold+0.15*leather-0.05*steel; metal=np.clip(0.35+0.65*gold+0.6*steel-0.35*leather,0,1)
    orm=np.dstack([np.ones_like(rough),rough,metal])
    Image.fromarray((np.clip(c*lava[...,None]*1.3,0,1)*255).astype('uint8')).save(out_prefix+'_E_img.png')
    Image.fromarray((orm*255).astype('uint8')).save(out_prefix+'_ORM_img.png')
    im.save(out_prefix+'_BC_img.png'); return im.size
def project_uv(ob,cams,name='proj'):
    """cams: list of (fn(world)->(u,v), view_dir). Each face takes the camera that sees it best; returns per-face 'seen' flag"""
    me=ob.data; bm=bmesh.new(); bm.from_mesh(me); uv=bm.loops.layers.uv.new(name) if name not in bm.loops.layers.uv else bm.loops.layers.uv[name]
    M=ob.matrix_world; N=M.to_3x3().inverted().transposed(); seen=[]
    for f in bm.faces:
        n=(N@f.normal).normalized(); best=max(range(len(cams)),key=lambda i:-n.dot(cams[i][1])); score=-n.dot(cams[best][1])
        seen.append(score)
        for l in f.loops: l[uv].uv=cams[best][0](M@l.vert.co)
    bm.to_mesh(me); bm.free(); return seen
def bake_maps(ob,imgs,prefix,res=2048,seen=None,fill=None):
    """bake the projected image maps onto the object's 'UVMap' layout (Smart UV Project); seen<thr faces take the fill colour shader"""
    sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.samples=1; sc.render.bake.margin=8; sc.render.bake.use_selected_to_active=False
    me=ob.data
    if seen is not None:
        ca=me.color_attributes.new('seen','FLOAT_COLOR','CORNER')
        for p in me.polygons:
            s=1.0 if seen[p.index]>0.25 else max(0.0,seen[p.index]/0.25)
            for li in p.loop_indices: ca.data[li].color=(s,s,s,1)
    out={}
    for key,path in imgs.items():
        m=bpy.data.materials.new(f'BAKE_{key}'); m.use_nodes=True; nt=m.node_tree; Nn=nt.nodes; Nn.clear()
        o_=Nn.new('ShaderNodeOutputMaterial'); em=Nn.new('ShaderNodeEmission'); nt.links.new(em.outputs[0],o_.inputs[0])
        uvn=Nn.new('ShaderNodeUVMap'); uvn.uv_map='proj'; ti=Nn.new('ShaderNodeTexImage'); ti.image=bpy.data.images.load(path); ti.extension='EXTEND'
        if key!='BC': ti.image.colorspace_settings.name='Non-Color' if key=='ORM' else 'sRGB'
        nt.links.new(uvn.outputs[0],ti.inputs[0]); col=ti.outputs['Color']
        if seen is not None and fill is not None:
            mix=Nn.new('ShaderNodeMix'); mix.data_type='RGBA'; at=Nn.new('ShaderNodeAttribute'); at.attribute_name='seen'
            fc=fill(nt,key); nt.links.new(at.outputs['Fac'],mix.inputs['Factor']); nt.links.new(fc,mix.inputs[6]); nt.links.new(col,mix.inputs[7]); col=mix.outputs[2]
        nt.links.new(col,em.inputs['Color'])
        tgt=bpy.data.images.new(f'{prefix}_{key}',res,res); 
        if key in ('ORM',): tgt.colorspace_settings.name='Non-Color'
        tn=Nn.new('ShaderNodeTexImage'); tn.image=tgt; Nn.active=tn
        me.materials.clear(); me.materials.append(m)
        me.uv_layers.active=me.uv_layers['UVMap']
        for o in bpy.context.selected_objects: o.select_set(False)
        ob.select_set(True); bpy.context.view_layer.objects.active=ob
        bpy.ops.object.bake(type='EMIT'); tgt.filepath_raw=f'/home/claude/godseed/export/{prefix}_{key}.png'; tgt.file_format='PNG'; tgt.save(); out[key]=tgt
    return out
def game_material(ob,name,maps,normal=None,emit=3.0):
    m=bpy.data.materials.new(name); m.use_nodes=True; nt=m.node_tree; N=nt.nodes; b=N['Principled BSDF']
    t=N.new('ShaderNodeTexImage'); t.image=maps['BC']; nt.links.new(t.outputs[0],b.inputs['Base Color'])
    o=N.new('ShaderNodeTexImage'); o.image=maps['ORM']; o.image.colorspace_settings.name='Non-Color'; sp=N.new('ShaderNodeSeparateColor'); nt.links.new(o.outputs[0],sp.inputs[0])
    nt.links.new(sp.outputs['Green'],b.inputs['Roughness']); nt.links.new(sp.outputs['Blue'],b.inputs['Metallic'])
    e=N.new('ShaderNodeTexImage'); e.image=maps['E']; nt.links.new(e.outputs[0],b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value=emit
    if normal:
        nn=N.new('ShaderNodeTexImage'); nn.image=normal; normal.colorspace_settings.name='Non-Color'; nm=N.new('ShaderNodeNormalMap'); nt.links.new(nn.outputs[0],nm.inputs['Color']); nt.links.new(nm.outputs[0],b.inputs['Normal'])
    ob.data.materials.clear(); ob.data.materials.append(m); return m
def smart_uv(ob,margin=0.004):
    for o in bpy.context.selected_objects: o.select_set(False)
    ob.select_set(True); bpy.context.view_layer.objects.active=ob
    if 'UVMap' not in ob.data.uv_layers: ob.data.uv_layers.new(name='UVMap')
    ob.data.uv_layers.active=ob.data.uv_layers['UVMap']
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(66),island_margin=margin); bpy.ops.uv.pack_islands(margin=margin); bpy.ops.object.mode_set(mode='OBJECT')
def bake_normal_from(high,low,prefix,res=2048):
    sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.samples=1
    img=bpy.data.images.new(f'{prefix}_N',res,res); img.colorspace_settings.name='Non-Color'
    m=bpy.data.materials.new('BAKE_N'); m.use_nodes=True; tn=m.node_tree.nodes.new('ShaderNodeTexImage'); tn.image=img; m.node_tree.nodes.active=tn
    low.data.materials.clear(); low.data.materials.append(m); low.data.uv_layers.active=low.data.uv_layers['UVMap']
    for o in bpy.context.selected_objects: o.select_set(False)
    high.select_set(True); low.select_set(True); bpy.context.view_layer.objects.active=low
    b=sc.render.bake; b.use_selected_to_active=True; b.cage_extrusion=0.01; b.max_ray_distance=0.03; b.margin=8
    bpy.ops.object.bake(type='NORMAL'); b.use_selected_to_active=False
    img.filepath_raw=f'/home/claude/godseed/export/{prefix}_N.png'; img.file_format='PNG'; img.save(); return img
