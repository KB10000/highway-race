# fullscan.py D blend sheet : close-up tiles of the whole left half (sheet = sideF|sideR|ends|top), reading order printed. Run before EVERY import.
import bpy,sys,math
import numpy as np
from mathutils import Vector
A=sys.argv[sys.argv.index("--")+1:]; D,B,S=A[:3]; bpy.ops.wm.open_mainfile(filepath=B if ":" in B else f"{D}/{B}"); s=bpy.context.scene
for o in list(s.objects):
    if o.type!="MESH": bpy.data.objects.remove(o,do_unlink=True); continue
    o.color=(*o.data.materials[0].diffuse_color[:3],1) if o.data.materials and o.data.materials[0] else (.3,.3,.3,1)
    if any(k in o.name for k in("Body","Roof","Paint","DoorShell","HatchShell","Skin")): o.color=(.42,.10,.52,1)
s.render.engine="BLENDER_WORKBENCH"; sh=s.display.shading; sh.color_type="OBJECT"; sh.light="STUDIO"; sh.show_cavity=True; sh.cavity_type="BOTH"; sh.show_specular_highlight=True; s.display.render_aa="8"; s.view_settings.view_transform="Standard"
exec(open(__import__("os").path.join(__import__("os").path.dirname(__import__("os").path.abspath(__file__)),"asgame.py")).read())      # hide back faces like the game does
s.world=bpy.data.worlds.new("w"); sh.background_type="VIEWPORT"; sh.background_color=(.30,.75,.37)      # green: a hole through the car shows at once
cam=bpy.data.objects.new("cc",bpy.data.cameras.new("cc")); s.collection.objects.link(cam); s.camera=cam; cam.data.type="ORTHO"; cam.data.clip_start=.001
Y=[-2.05,-1.45,-.95,-.45,.05,.55,1.05,1.6,2.1]
T={"sideF":[((1,-.45,.12),(.85,y,z),.62) for z in(1.12,.78,.36) for y in Y],"sideR":[((1,.45,.30 if z>.5 else -.12),(.85,y,z),.62) for z in(1.12,.78,.36) for y in Y],
"ends":[((.25,-1,.12),(x,-2.1,z),.62) for z in(.72,.35) for x in(0,.4,.75)]+[((.25,1,.15),(x,2.2,z),.62) for z in(.98,.72,.36) for x in(0,.4,.75)]+[((.6,-1,.5),(x,-1.7,.75),.7) for x in(.1,.6)]+[((.6,1,.6),(x,y,1.05),.7) for x,y in((.2,1.9),(.6,1.6),(.6,2.0),(.45,1.2))],
"top":[((.1,-.35,1),(x,y,1),.7) for x in(.2,.65) for y in(-1.8,-1.25,-.75,-.25,.25,.75,1.25,1.75)]}[S]
W,H=420,300; n=9 if S[:4]=="side" else 5 if S=="ends" else 8; r=-(-len(T)//n); O=np.ones((r*H,n*W,4),np.float32); s.render.resolution_x=W-4; s.render.resolution_y=H-4; s.render.image_settings.file_format="PNG"; import os,tempfile; tmp=os.path.join(D,"cache",f"_scan_{S}.png")
for i,(d,c,sc) in enumerate(T):
    d=Vector(d).normalized(); cam.location=Vector(c)+d*6; cam.rotation_euler=(-d).to_track_quat("-Z","Y").to_euler(); cam.data.ortho_scale=sc; s.render.filepath=tmp; bpy.ops.render.render(write_still=True)
    m=bpy.data.images.load(tmp); a=np.array(m.pixels[:],np.float32).reshape(H-4,W-4,4); bpy.data.images.remove(m); y=(r-1-i//n)*H; O[y:y+H-4,(i%n)*W:(i%n)*W+W-4]=a
m=bpy.data.images.new("o",n*W,r*H); m.pixels=O.ravel(); m.filepath_raw=f"{D}/compare/scan_{S}.jpg"; m.file_format="JPEG"; m.save(); print("SCANNED",S,len(T))
