# inref.py D out blend view.. : cabin views from inside (clay). view = px,py,pz,tx,ty,tz,lens ; sheet of 4 columns
import bpy,sys,os
from mathutils import Vector
D,out,b,*A=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=D+"/"+b); s=bpy.context.scene; H=os.environ.get("HIDE","").split(",")
for o in bpy.data.objects:
    if any(h and h in o.name for h in H): o.hide_render=True
s.render.engine="BLENDER_WORKBENCH"; sh=s.display.shading; sh.light="STUDIO"; sh.color_type="MATERIAL"; sh.show_cavity=True; sh.cavity_type="BOTH"; sh.show_backface_culling=os.environ.get("CULL","1")=="1"
s.view_settings.view_transform="Standard"; s.view_settings.exposure=.6
c=bpy.data.objects.new("c",bpy.data.cameras.new("c")); s.collection.objects.link(c); s.camera=c; c.data.clip_start=.02; W=640; s.render.resolution_x=W; s.render.resolution_y=420; s.render.resolution_percentage=100; T=[]
s.render.image_settings.file_format="PNG"; import numpy as np
for i,a in enumerate(A):
    q=[float(v) for v in a.split(",")]; p,t=Vector(q[:3]),Vector(q[3:6]); c.location=p; c.rotation_euler=(t-p).to_track_quat("-Z","Y").to_euler(); c.data.lens=q[6]; f=f"{D}/cache/_v{i}.png"; s.render.filepath=f; bpy.ops.render.render(write_still=True); im=bpy.data.images.load(f); im.colorspace_settings.name="Non-Color"; T.append(np.array(im.pixels[:],np.float32).reshape(420,W,4)); os.remove(f)
C=min(4,len(T)); R=-(-len(T)//C); S=np.ones((R*424,C*644,4),np.float32)
for i,t in enumerate(T): r,k=divmod(i,C); y=(R-1-r)*424; S[y:y+420,k*644:k*644+W]=t
im=bpy.data.images.new("s",C*644,R*424); im.colorspace_settings.name="Non-Color"; im.pixels.foreach_set(S.ravel()); s.render.image_settings.file_format="JPEG"; s.render.image_settings.quality=88; im.file_format="JPEG"; im.filepath_raw=f"{D}/compare/{out}.jpg"; im.save()
