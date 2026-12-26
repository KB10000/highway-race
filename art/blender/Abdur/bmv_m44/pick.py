# pick.py D file "px,py,pz,tx,ty,tz,lens,W,H,i,j" : what sits under pixel i,j
import bpy,sys,math
from mathutils import Vector
A=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=A[0]+"/"+A[1]); dg=bpy.context.evaluated_depsgraph_get()
for q in A[2:]:
    q=[float(v) for v in q.split(",")]; C=Vector(q[:3]); R=(Vector(q[3:6])-C).to_track_quat("-Z","Y"); f=q[6]/36*q[7]; d=R@Vector((q[9]-q[7]/2,-(q[10]-q[8]/2),-f)).normalized()
    h=bpy.context.scene.ray_cast(dg,C,d); print("PK",tuple(round(v,3) for v in h[1]),"n",tuple(round(v,2) for v in h[2]),h[4] and h[4].name)
