# vs.py D out W H "a.blend,b.blend" "dx,dy,dz,x,y,z,size" ... [p:"px,py,pz,tx,ty,tz,lens"] : same cameras for each file, one row per file (wraps every 4 views)
import bpy,sys,os,numpy as np
from mathutils import Vector
A=sys.argv[sys.argv.index("--")+1:]; D,OUT,W,H,FS=A[:5]; W=int(W);H=int(H); V=A[5:]; FS=FS.split(","); NC=int(os.environ.get("NC","4")); HD=[h for h in os.environ.get("HIDE","").split(",") if h]; IM={}
PC=dict(Body=(.42,.45,.52),Paint=(.42,.45,.52))
for fi,f in enumerate(FS):
    bpy.ops.wm.open_mainfile(filepath=f"{D}/{f}"); s=bpy.context.scene
    for o in list(s.objects):
        if o.type!="MESH" or any(o.name.startswith(h) for h in HD): bpy.data.objects.remove(o,do_unlink=True)
    s.render.engine="BLENDER_WORKBENCH"; sh=s.display.shading; sh.color_type="MATERIAL"; sh.light="STUDIO"; sh.show_cavity=True; sh.cavity_type="BOTH"; sh.show_specular_highlight=True; s.display.render_aa="8"; s.view_settings.view_transform="Standard"
    if "ref" not in f and "old" not in f: exec(open(D+"/asgame.py").read())
    s.world=bpy.data.worlds.new("w"); sh.background_type="VIEWPORT"; sh.background_color=(.30,.33,.37) if not os.environ.get("GREEN") else (.2,.8,.3)
    c=bpy.data.objects.new("cc",bpy.data.cameras.new("cc")); s.collection.objects.link(c); s.camera=c; c.data.clip_start=.005; s.render.resolution_x=W; s.render.resolution_y=H; s.render.image_settings.file_format="PNG"; tmp=f"{D}/cache/_vs_{OUT}.png"
    for i,v in enumerate(V):
        q=[float(x) for x in v.lstrip("p:").split(",")]
        if v[:2]=="p:": c.data.type="PERSP"; c.location=q[:3]; c.data.lens=q[6]; c.rotation_euler=(Vector(q[3:6])-Vector(q[:3])).to_track_quat("-Z","Y").to_euler()
        else:
            d=Vector(q[:3]).normalized(); c.data.type="ORTHO"; c.data.ortho_scale=q[6]; c.location=Vector(q[3:6])+d*8; c.rotation_euler=(-d).to_track_quat("-Z","Y").to_euler()
        s.render.filepath=tmp; bpy.ops.render.render(write_still=True); m=bpy.data.images.load(tmp); IM[fi,i]=np.array(m.pixels[:],np.float32).reshape(H,W,4)[::-1]; bpy.data.images.remove(m)
R=[]; n=len(V)
for a in range(0,n,NC):
    for fi in range(len(FS)): R.append(np.concatenate([np.pad(IM[fi,i],((0,4),(0,4),(0,0)),constant_values=1) if i<n else np.ones((H+4,W+4,4),np.float32) for i in range(a,a+NC)],1))
m=np.concatenate(R,0)[::-1]; i=bpy.data.images.new("o",m.shape[1],m.shape[0]); i.pixels.foreach_set(m.ravel()); i.filepath_raw=f"{D}/compare/{OUT}.jpg"; i.file_format="JPEG"; i.save()
