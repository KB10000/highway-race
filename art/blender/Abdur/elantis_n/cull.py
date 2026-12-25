# cull.py D blend out.jpg name=px,py,pz,tx,ty,tz,vfov ... : perspective close-ups drawn like the game (back faces invisible), holes show as magenta
import bpy,sys,math,os
import numpy as np
from mathutils import Vector
A=sys.argv[sys.argv.index("--")+1:]; D=A[0]; bpy.ops.wm.open_mainfile(filepath=f"{D}/{A[1]}"); s=bpy.context.scene
C=dict(Seats=(.45,.42,.60),DoorCards=(.60,.45,.45),Ambient=(1,.4,0),Body=(.30,.75,.45),Roof=(.30,.60,.75),Trim=(.25,.25,.28),Accents=(.85,.05,.10),Interior=(.55,.50,.62),InteriorTrim=(.8,.8,.8),Screens=(.1,.1,.35),Shadow=(.45,.35,.15),Chrome=(1,1,1),GrilleMesh=(.10,.55,.20),Headlights=(1,.9,.7),Taillights=(1,.2,.3),TailLens=(.6,.1,.2),Wheels=(.25,.2,.15),Rims=(.75,.75,.4),Mirrors=(.3,.5,.3))
for o in s.objects:
    if o.type=="MESH":
        o.color=(*C.get(o.name,(.5,.5,.5)),1)
        if o.name in("Glass","RearGlass","LampCover","Lens"): o.hide_render=True
w=bpy.data.worlds.new("w"); s.world=w
s.render.engine="BLENDER_WORKBENCH"; sh=s.display.shading; sh.color_type="OBJECT"; sh.light="STUDIO"; sh.show_backface_culling=True; sh.background_type="WORLD"; w.color=(1,0,1); s.display.render_aa="8"; s.view_settings.view_transform="Standard"; s.render.film_transparent=False
cam=bpy.data.objects.new("c",bpy.data.cameras.new("c")); s.collection.objects.link(cam); s.camera=cam; cam.data.clip_start=.02; cam.data.sensor_fit="VERTICAL"
W,H=840,470; s.render.resolution_x=W; s.render.resolution_y=H; s.render.image_settings.file_format="PNG"; I=[]
for a in A[3:]:
    v=[float(q) for q in a.split("=")[1].split(",")]; p=Vector(v[:3]); cam.location=p; cam.rotation_euler=(Vector(v[3:6])-p).to_track_quat("-Z","Y").to_euler(); cam.data.angle=math.radians(v[6])
    f=f"{D}/cache/_c{os.getpid()}.png"; s.render.filepath=f; bpy.ops.render.render(write_still=True); im=bpy.data.images.load(f,check_existing=False); I.append(np.array(im.pixels[:]).reshape(H,W,4)); bpy.data.images.remove(im)
n=2; r=(len(I)+n-1)//n; S=np.ones((r*H,n*W,4))
for i,p in enumerate(I): y=(r-1-i//n)*H; S[y:y+H,(i%n)*W:(i%n+1)*W]=p
im=bpy.data.images.new("o",n*W,r*H); im.pixels=S.ravel(); im.filepath_raw=f"{D}/{A[2]}"; im.file_format="JPEG"; im.save()
os.remove(f)
