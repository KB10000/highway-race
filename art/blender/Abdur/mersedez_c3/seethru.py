# seethru.py D blend : (1) straight side rays near the door edges that meet nothing at all; (2) painted faces seen from the driver's eye inside the cabin
import bpy,sys,math,numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
D,B=sys.argv[sys.argv.index("--")+1:][:2]; bpy.ops.wm.open_mainfile(filepath=D+"/"+B); V=[];F=[];O=[]
for o in bpy.data.objects:
    if o.type!="MESH" or o.name.startswith(("Glass","RearGlass")): continue
    b=len(V); M=o.matrix_world; V+=[M@v.co for v in o.data.vertices]
    for p in o.data.polygons: F.append([i+b for i in p.vertices]); O.append(o.name)
T=BVHTree.FromPolygons(V,F); H=[]
for y in np.arange(-.75,1.05,.0015):
    for z in np.arange(.20,.90,.003):
        if T.ray_cast(Vector((2,y,z)),Vector((-1,0,0)))[0] is None: H.append((y,z))
H=np.array(H); print("ST holes",len(H)); 
if len(H):
    k=np.round(H/.05).astype(int)
    for c in np.unique(k,axis=0): q=H[(k==c).all(1)]; print("ST  y %.3f..%.3f z %.3f..%.3f n %d"%(q[:,0].min(),q[:,0].max(),q[:,1].min(),q[:,1].max(),len(q)))
R={}
for e in ((.362,.30,1.03),(0,.45,1.05),(-.362,.30,1.03)):
    for a in np.arange(0,360,.6):
        for t in np.arange(-70,60,.6):
            d=Vector((math.cos(math.radians(a))*math.cos(math.radians(t)),math.sin(math.radians(a))*math.cos(math.radians(t)),math.sin(math.radians(t)))); h=T.ray_cast(Vector(e),d)
            if h[0] and O[h[2]] in("Body","Door_L","Door_R","Hatch") and abs(h[0].x)<.95 and -1.02<h[0].y<1.4: 
                g=T.ray_cast(Vector(e)+d*1e-4,d); R.setdefault((O[h[2]],round(h[0].x/.06)*.06,round(h[0].y/.06)*.06,round(h[0].z/.06)*.06),[]).append(e[0])
for k,v in sorted(R.items(),key=lambda q:-len(q[1]))[:22]: print("PT",k[0],"%.2f %.2f %.2f"%k[1:],len(v))
