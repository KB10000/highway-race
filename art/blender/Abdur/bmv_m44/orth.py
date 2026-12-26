# orth.py D blend out dir cx,cy,cz width height clip(px/m) [clipend] : straight-on view with a 10 cm grid; dir = -y (from the cabin forward), -z (from above), +x / -x
import bpy,sys,numpy as np
from mathutils import Vector
A=sys.argv[sys.argv.index("--")+1:]; D,B,OUT,DR=A[:4]; C=Vector(tuple(map(float,A[4].split(",")))); W,H=float(A[5]),float(A[6]); S=float(A[7]); CE=float(A[8]) if len(A)>8 else 3
import os
bpy.ops.wm.open_mainfile(filepath=D+"/"+B); s=bpy.context.scene
for o in bpy.data.objects:
    if o.type!="MESH": o.hide_render=True
    if o.name.split(".")[0] in os.environ.get("HIDE","Window,WindowInside,Glass").split(","): o.hide_render=True
d=Vector(dict([("-y",(0,-1,0)),("+y",(0,1,0)),("-z",(0,0,-1)),("+x",(1,0,0)),("-x",(-1,0,0))])[DR]); up=Vector((0,-1,0)) if DR=="-z" else Vector((0,0,1)); r=d.cross(up)
from mathutils import Matrix
c=bpy.data.objects.new("c",bpy.data.cameras.new("c")); s.collection.objects.link(c); s.camera=c; c.data.type="ORTHO"; c.data.ortho_scale=max(W,H); M=Matrix((r,up,-d)).transposed().to_4x4(); M.translation=C; c.matrix_world=M; c.data.clip_start=.0001; c.data.clip_end=CE
s.render.engine="BLENDER_WORKBENCH"; g=s.display.shading; g.light="STUDIO"; g.color_type="SINGLE"; g.single_color=(.62,.62,.62); g.show_cavity=True; g.cavity_type="BOTH"; g.show_object_outline=False; g.show_backface_culling=False
s.render.resolution_x=int(W*S); s.render.resolution_y=int(H*S); s.view_settings.view_transform="Standard"; s.render.image_settings.file_format="PNG"; f=D+"/cache/_o_"+OUT+".png"; s.render.filepath=f; bpy.ops.render.render(write_still=True)
i=bpy.data.images.load(f); w,h=i.size; q=np.empty(w*h*4,np.float32); i.pixels.foreach_get(q); q=q.reshape(h,w,4); ax=int(np.argmax(np.abs(np.array(r)))); az=int(np.argmax(np.abs(np.array(up))))
for a,n,L in ((ax,w,1),(az,h,0)):
    sg=(r if L else up)[a]; c0=C[a]
    for k in range(-60,60):
        p=(k*.05-c0)*sg*S+n/2
        if 0<=p<n:
            col=(1,.15,.1) if k==0 else (.1,.5,1) if k%2==0 else (.1,.75,.4); al=.75 if k%2==0 else .3; 
            if L: q[:,int(p),:3]=q[:,int(p),:3]*(1-al)+np.array(col)*al
            else: q[int(p),:,:3]=q[int(p),:,:3]*(1-al)+np.array(col)*al
m=bpy.data.images.new("m",w,h); m.pixels.foreach_set(q.ravel()); m.filepath_raw=D+"/compare/"+OUT+".jpg"; m.file_format="JPEG"; m.save(); print("ORTH",OUT,w,h)
