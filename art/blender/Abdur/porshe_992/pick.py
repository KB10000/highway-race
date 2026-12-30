# pick.py D blend W H "px,py,pz,tx,ty,tz,lens:x/y x/y .." ... : what a picture of vs.py shows at a pixel (first 3 hits: tag, material, place)
import bpy,sys,math
from mathutils import Vector
from mathutils.bvhtree import BVHTree
D,B,W,H,*V=sys.argv[sys.argv.index("--")+1:]; W=int(W);H=int(H); bpy.ops.wm.open_mainfile(filepath=f"{D}/{B}"); vv=[];F=[];L=[]; T=list(bpy.context.scene.get("tags",[]))
for o in bpy.context.scene.objects:
    if o.type!="MESH": continue
    b=len(vv); vv+=[o.matrix_world@v.co for v in o.data.vertices]; a=o.data.attributes.get("tag")
    for i,p in enumerate(o.data.polygons): F.append([b+k for k in p.vertices]); L.append((T[a.data[i].value] if a else "")+"/"+o.name)
t=BVHTree.FromPolygons(vv,F)
for v in V:
    q,px=v.split(":"); q=[float(x) for x in q.split(",")]; p=Vector(q[:3]); m=(Vector(q[3:6])-p).to_track_quat("-Z","Y")
    for s in px.split():
        x,y=map(float,s.split("/")); k=36/q[6]/W; d=m@Vector(((x-W/2)*k,-(y-H/2)*k,-1)).normalized(); o=p.copy(); r=[]
        for _ in range(4):
            h=t.ray_cast(o,d)
            if h[0] is None: r.append("open"); break
            r.append(L[h[2]]+" "+",".join(f"{c:.3f}" for c in h[0])); o=h[0]+d*.0004
        print("PICK",s," | ".join(r))
