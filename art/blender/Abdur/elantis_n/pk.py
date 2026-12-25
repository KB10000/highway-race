# pk.py D cam(px,py,pz,tx,ty,tz,lens) x,y;x,y... on a 900x630 picture : what is under each pixel
import bpy,sys,math
from mathutils import Vector
from mathutils.bvhtree import BVHTree
A=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=A[0]+"/elantis_test.blend"); q=[float(v) for v in A[1].split(",")]; p,t,l=Vector(q[:3]),Vector(q[3:6]),q[6]
R=(t-p).to_track_quat("-Z","Y").to_matrix(); S=[(o.name,BVHTree.FromPolygons([o.matrix_world@v.co for v in o.data.vertices],[tuple(f.vertices) for f in o.data.polygons])) for o in bpy.context.scene.objects if o.type=="MESH"]
for c in A[2].split(";"):
    x,y=[float(v) for v in c.split(",")]; d=(R@Vector(((x-450)/900*36,(315-y)/900*36,-l))).normalized(); H=sorted((h[3],n,tuple(round(v,3) for v in h[0]),tuple(round(v,2) for v in h[1])) for n,b in S for h in [b.ray_cast(p,d)] if h[0]); print(c,[(n,a,k) for _,n,a,k in H[:3]])
