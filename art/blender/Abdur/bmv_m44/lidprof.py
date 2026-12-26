# measure the ledge under the lid: slices of the reference body at several x, outer skin between bumper top edge and lid
import bpy,sys,numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/reference/ref_n.blend"); V=[];F=[]
for o in bpy.data.objects:
    if o.type=="MESH": b=len(V); V+=[o.matrix_world@v.co for v in o.data.vertices]; F+=[tuple(i+b for i in p.vertices) for p in o.data.polygons]
T=BVHTree.FromPolygons(V,F)
print("DOWN z (ray down) by x,y")
for x in (0,.2,.35,.45,.5,.53,.56,.59,.62): print("LP x%.2f"%x," ".join("%.2f:%s"%(y,"%.3f"%h[0].z if (h:=T.ray_cast(Vector((x,y,.90 if y>2.40 else .80)),Vector((0,0,-1))))[0] else "-") for y in np.arange(2.34,2.49,.01)))
print("OUT x (ray outward from lid gap, along +x) by z,y")
for z in (.68,.70,.72,.75,.78,.82,.86,.90,.95,1.0): print("LQ z%.2f"%z," ".join("%.2f:%s"%(y,"%.3f"%h[0].x if (h:=T.ray_cast(Vector((.40,y,z)),Vector((1,0,0))))[0] else "-") for y in np.arange(2.28,2.47,.015)))
