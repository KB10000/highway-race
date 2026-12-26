import bpy,sys,numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
W=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=W+"/reference/ref.blend"); V=[];F=[]
for o in bpy.data.objects:
    if o.type!="MESH": continue
    b=len(V); M=o.matrix_world; V+=[M@v.co for v in o.data.vertices]; F+=[tuple(b+i for i in p.vertices) for p in o.data.polygons]
T=BVHTree.FromPolygons(V,F); R=lambda p,d,m=3:(T.ray_cast(Vector(p),Vector(d),m)[0])
f=lambda v:"  .  " if v is None else "%5.0f"%(v*1000)
zs=np.arange(1.00,.42,-.02)
print("DASH y by z (rays forward from y=-.12); cols x",)
xs=(.66,.60,.52,.44,.36,.28,.20,.12,.06,0,-.10,-.25,-.40,-.55,-.66); print("  z  "," ".join("%5.0f"%(x*1000) for x in xs))
for z in zs: print("%5.0f"%(z*1000)," ".join(f((lambda h:h.y if h else None)(R((x,-.12 if abs(x-.36)>.2 else -.30,z),(0,-1,0)))) for x in xs))
print("DOWN z at x by y"); ys=np.arange(-.70,1.9,.10); xs=(0,.06,.10,.15,.36,.55,.70); print("  y  "," ".join("%5.0f"%(x*1000) for x in xs))
for y in ys: print("%5.0f"%(y*1000)," ".join(f((lambda h:h.z if h else None)(R((x,y,1.02 if y<0 else .98),(0,0,-1)))) for x in xs))
print("CARD x at z by y (rays outward from x=.62)"); ys=np.arange(-.55,.95,.15); print("  z  "," ".join("%5.0f"%(y*1000) for y in ys))
for z in np.arange(.94,.24,-.04): print("%5.0f"%(z*1000)," ".join(f((lambda h:h.x if h else None)(R((.60,y,z),(1,0,0)))) for y in ys))
print("ROOF up"); 
for y in np.arange(-.3,1.7,.1): print("%5.0f"%(y*1000)," ".join(f((lambda h:h.z if h else None)(R((x,y,1.0),(0,0,1)))) for x in (0,.2,.4,.5,.55,.6)))
