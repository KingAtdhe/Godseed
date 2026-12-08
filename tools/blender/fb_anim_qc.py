import sys,math,json,os,subprocess,glob; sys.path.insert(0,'/home/claude/godseed/scripts')
import bpy
from mathutils import Vector
from PIL import Image, ImageDraw
bpy.ops.wm.open_mainfile(filepath='/home/claude/godseed/blend/flameborn_anim.blend')
sc=bpy.context.scene; A=bpy.data.objects['ARM_Flameborn']; P=A.pose.bones
ACT=json.load(open('/tmp/actions.json'))
ctl=[o for o in bpy.data.objects if o.name.startswith(('IK_','POLE_'))]
def use(name):
    A.animation_data.action=bpy.data.actions[name]
    for e in ctl: e.animation_data.action=bpy.data.actions.get(name+'_'+e.name)
# sword socket: fixed in the right hand at the moment of the grab
use('Attack'); sc.frame_set(13)
sock=bpy.data.objects['SOCKET_R_grip']; Mw=A.matrix_world@P['weapon'].matrix; sock.matrix_world=Mw; sc.frame_set(14)
w14=(A.matrix_world@P['weapon'].matrix).translation; print('grab jump (m)',round((w14-Mw.translation).length,4))
bpy.ops.wm.save_as_mainfile(filepath='/home/claude/godseed/blend/flameborn_anim.blend')
# numeric checks
body=bpy.data.objects['SM_Char_Flameborn']
rep={}
for name,(a,b) in ACT.items():
    use(name); minz=9; slide={'L':[], 'R':[]}
    for f in range(a,b+1,2):
        sc.frame_set(f); dg=bpy.context.evaluated_depsgraph_get(); me=body.evaluated_get(dg).to_mesh()
        minz=min(minz,min(v.co.z for v in me.vertices)); body.evaluated_get(dg).to_mesh_clear()
        for s in 'LR': slide[s].append((A.matrix_world@P[f'{s}_foot'].head).copy())
    sl={s:round(max((p-slide[s][0]).length for p in slide[s]),3) for s in 'LR'}
    rep[name]={'min_z':round(minz,3),'foot_travel':sl}
print('QC',json.dumps(rep))
# renders
sc.render.engine='BLENDER_WORKBENCH'; sh=sc.display.shading; sh.light='STUDIO'; sh.color_type='TEXTURE'; sh.show_cavity=False
w=bpy.data.worlds.new('W'); sc.world=w; w.color=(0.5,0.5,0.5)
for o in bpy.data.objects:
    if o.type=='EMPTY': o.hide_render=True
cam=bpy.data.objects.new('C',bpy.data.cameras.new('C')); sc.collection.objects.link(cam); sc.camera=cam; cam.data.lens=50
# floor plane for contact reading
bpy.ops.mesh.primitive_plane_add(size=6); fl=bpy.context.object; m=bpy.data.materials.new('F'); m.diffuse_color=(0.35,0.35,0.37,1); fl.data.materials.append(m)
def place(a,d=5.4,tz=1.0,el=0.35):
    r=math.radians(a); t=Vector((0,0,tz)); cam.location=t+Vector((math.sin(r)*d,-math.cos(r)*d,el*d/4)); cam.rotation_euler=(t-cam.location).to_track_quat('-Z','Y').to_euler()
os.makedirs('/home/claude/godseed/renders/anim',exist_ok=True)
for name,(a,b) in ACT.items():
    use(name)
    # contact sheet: start / quarter / mid / three-quarter / end, front + side + 3/4
    sc.render.resolution_x,sc.render.resolution_y=300,420
    fr=[a,a+(b-a)//4,a+(b-a)//2,a+3*(b-a)//4,b]
    if name=='Attack': fr=[0,10,24,31,46]
    if name=='Death': fr=[6,18,32,44,72]
    rows=[]
    for ang in (0,90,40):
        row=[]
        for f in fr:
            sc.frame_set(f); place(ang,tz=0.9 if name=='Death' else 1.05); p='/tmp/cs.png'; sc.render.filepath=p; bpy.ops.render.render(write_still=True)
            im=Image.open(p).convert('RGB'); ImageDraw.Draw(im).text((6,6),f'{name} f{f} {ang}deg',fill=(255,255,255)); row.append(im)
        rows.append(row)
    S=Image.new('RGB',(300*len(fr),420*3))
    for j,row in enumerate(rows):
        for i,im in enumerate(row): S.paste(im,(i*300,j*420))
    S.save(f'/home/claude/godseed/renders/anim/{name}_sheet.png')
    # preview video, 3/4 view
    sc.render.resolution_x,sc.render.resolution_y=480,640
    d=f'/tmp/av_{name}'; os.makedirs(d,exist_ok=True); [os.remove(x) for x in glob.glob(d+'/*.png')]
    loops=2 if name in ('Idle','Walk') else 1
    k=0
    for _ in range(loops):
        for f in range(a,b+ (0 if loops>1 else 1)):
            sc.frame_set(f); place(35,tz=0.9 if name=='Death' else 1.05); sc.render.filepath=f'{d}/f{k:04d}.png'; bpy.ops.render.render(write_still=True); k+=1
    subprocess.run(['ffmpeg','-y','-loglevel','error','-framerate','30','-i',f'{d}/f%04d.png','-c:v','libx264','-preset','veryfast','-pix_fmt','yuv420p',f'/home/claude/godseed/renders/anim/Flameborn_{name}.mp4'])
print('DONE')
