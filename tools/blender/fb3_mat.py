"""Flameborn v3 look-dev: materials from the reference palette, studio light rig matching the reference sheet."""
import bpy, math
from mathutils import Vector
import materials as MM
def nm(name):
    m=bpy.data.materials.get(name) or bpy.data.materials.new(name); m.use_nodes=True; nt=m.node_tree; nt.nodes.clear()
    return m,nt,nt.nodes.new('ShaderNodeOutputMaterial')
def principled(name,col,rough,metal=0.0,bump=0.0,bscale=40):
    m,nt,out=nm(name); N=nt.nodes; L=nt.links; b=N.new('ShaderNodeBsdfPrincipled')
    b.inputs['Base Color'].default_value=(*col,1); b.inputs['Roughness'].default_value=rough; b.inputs['Metallic'].default_value=metal
    if bump:
        tx=N.new('ShaderNodeTexNoise'); tx.inputs['Scale'].default_value=bscale; tx.inputs['Detail'].default_value=6
        bp=N.new('ShaderNodeBump'); bp.inputs['Strength'].default_value=bump; L.new(tx.outputs['Fac'],bp.inputs['Height']); L.new(bp.outputs['Normal'],b.inputs['Normal'])
    L.new(b.outputs[0],out.inputs[0]); m.diffuse_color=(*col,1); return m
def lava(name,base=(0.016,0.016,0.018),scale=4.5,width=0.02,strength=2.0,coverage=0.5,metal=0.5,rough=0.34):
    m,nt,out=nm(name); N=nt.nodes; L=nt.links
    tc=N.new('ShaderNodeTexCoord')
    warp=N.new('ShaderNodeTexNoise'); warp.inputs['Scale'].default_value=2.5; warp.inputs['Detail'].default_value=4
    wv=N.new('ShaderNodeVectorMath'); wv.operation='SCALE'; wv.inputs['Scale'].default_value=0.22; L.new(warp.outputs['Color'],wv.inputs[0])
    add=N.new('ShaderNodeVectorMath'); add.operation='ADD'; L.new(tc.outputs['Object'],add.inputs[0]); L.new(wv.outputs[0],add.inputs[1])
    vor=N.new('ShaderNodeTexVoronoi'); vor.feature='DISTANCE_TO_EDGE'; vor.inputs['Scale'].default_value=scale; L.new(add.outputs[0],vor.inputs['Vector'])
    # crack colour: yellow core -> orange rim -> none
    cr=N.new('ShaderNodeValToRGB'); E=cr.color_ramp.elements
    E[0].position=0.0; E[0].color=(1.0,0.55,0.05,1); E[1].position=width; E[1].color=(0,0,0,1)
    mid=cr.color_ramp.elements.new(width*0.4); mid.color=(0.9,0.16,0.005,1)
    L.new(vor.outputs['Distance'],cr.inputs['Fac'])
    # mask: keep cracks only in part of the surface so they branch and end
    mk=N.new('ShaderNodeTexNoise'); mk.inputs['Scale'].default_value=1.6; mk.inputs['Detail'].default_value=2; L.new(tc.outputs['Object'],mk.inputs['Vector'])
    mr=N.new('ShaderNodeValToRGB'); mr.color_ramp.elements[0].position=1-coverage-0.06; mr.color_ramp.elements[0].color=(0,0,0,1)
    mr.color_ramp.elements[1].position=1-coverage+0.06; mr.color_ramp.elements[1].color=(1,1,1,1); L.new(mk.outputs['Fac'],mr.inputs['Fac'])
    mul=N.new('ShaderNodeMixRGB'); mul.blend_type='MULTIPLY'; mul.inputs['Fac'].default_value=1; L.new(cr.outputs['Color'],mul.inputs[1]); L.new(mr.outputs['Color'],mul.inputs[2])
    b=N.new('ShaderNodeBsdfPrincipled'); b.inputs['Base Color'].default_value=(*base,1); b.inputs['Metallic'].default_value=metal
    b.inputs['Emission Strength'].default_value=strength; L.new(mul.outputs['Color'],b.inputs['Emission Color'])
    # hammered / pitted surface: roughness variation + bump
    pt=N.new('ShaderNodeTexNoise'); pt.inputs['Scale'].default_value=55; pt.inputs['Detail'].default_value=8; L.new(tc.outputs['Object'],pt.inputs['Vector'])
    rr=N.new('ShaderNodeMapRange'); rr.inputs['To Min'].default_value=rough-0.12; rr.inputs['To Max'].default_value=rough+0.18; L.new(pt.outputs['Fac'],rr.inputs['Value']); L.new(rr.outputs['Result'],b.inputs['Roughness'])
    bp=N.new('ShaderNodeBump'); bp.inputs['Strength'].default_value=0.1; bp.inputs['Distance'].default_value=0.01
    L.new(pt.outputs['Fac'],bp.inputs['Height']); L.new(bp.outputs['Normal'],b.inputs['Normal'])
    L.new(b.outputs[0],out.inputs[0]); m.diffuse_color=(*base,1); return m
def emissive(name,col,strength):
    m,nt,out=nm(name); e=nt.nodes.new('ShaderNodeEmission'); e.inputs['Color'].default_value=(*col,1); e.inputs['Strength'].default_value=strength
    nt.links.new(e.outputs[0],out.inputs[0]); m.diffuse_color=(*col,1); return m
def flame(name):
    m,nt,out=nm(name); N=nt.nodes; L=nt.links
    tc=N.new('ShaderNodeTexCoord'); sp=N.new('ShaderNodeSeparateXYZ'); L.new(tc.outputs['Generated'],sp.inputs[0])
    r=N.new('ShaderNodeValToRGB'); E=r.color_ramp.elements
    E[0].position=0.0; E[0].color=(1.0,0.2,0.01,1); E[1].position=1.0; E[1].color=(0.9,0.12,0.005,1)
    a=E.new(0.3); a.color=(1.0,0.62,0.12,1); b=E.new(0.65); b.color=(1.0,0.38,0.03,1)
    L.new(sp.outputs['Z'],r.inputs['Fac'])
    e=N.new('ShaderNodeEmission'); e.inputs['Strength'].default_value=1.2; L.new(r.outputs['Color'],e.inputs['Color'])
    L.new(e.outputs[0],out.inputs[0]); m.diffuse_color=(1,0.6,0.1,1); return m
def build_materials():
    lava('MAT_Obsidian_Lava'); principled('MAT_Gold_Trim',(0.48,0.32,0.11),0.38,1.0)
    principled('MAT_Leather_Red',(0.26,0.06,0.045),0.55,bump=0.08); principled('MAT_Glove_Black',(0.022,0.022,0.024),0.38,bump=0.05)
    principled('MAT_Undersuit',(0.024,0.025,0.027),0.72,bump=0.06,bscale=120); principled('MAT_Boot_Leather',(0.03,0.02,0.018),0.42,bump=0.05)
    principled('MAT_Skin_Hidden',(0.01,0.01,0.01),0.6); principled('MAT_Grille_Dark',(0.005,0.005,0.005),0.6)
    emissive('MAT_Visor_Glow',(1.0,0.4,0.04),5); flame('MAT_Flame')
    lava('MAT_Blade_Lava',base=(0.05,0.05,0.055),scale=4,width=0.03,strength=8,coverage=0.5,metal=0.8,rough=0.3)
def lights():
    sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.device='CPU'; sc.cycles.use_denoising=True
    sc.view_settings.view_transform='AgX'; sc.view_settings.look='AgX - Punchy'; sc.render.film_transparent=True
    w=sc.world or bpy.data.worlds.new('W'); sc.world=w; w.use_nodes=True; bg=w.node_tree.nodes['Background']; bg.inputs[0].default_value=(0.24,0.245,0.25,1); bg.inputs[1].default_value=0.35
    for n,loc,en,size,col in (('LGT_Key',(-2.2,-3.2,4.0),420,2.5,(1,0.97,0.93)),('LGT_Fill',(2.8,-2.5,1.5),120,3.0,(0.9,0.93,1.0)),('LGT_Rim',(1.5,3.2,3.5),300,2.0,(1,1,1))):
        L=bpy.data.objects.get(n)
        if not L: L=bpy.data.objects.new(n,bpy.data.lights.new(n,'AREA')); sc.collection.objects.link(L)
        L.data.energy=en; L.data.size=size; L.data.color=col; L.location=loc
        L.rotation_euler=(Vector((0,0,1.3))-Vector(loc)).to_track_quat('-Z','Y').to_euler()
