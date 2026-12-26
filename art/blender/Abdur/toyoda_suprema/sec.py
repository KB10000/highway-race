# inside space of the RS3: skin half-width and roof height per section
import bpy,sys
from mathutils import Vector
from mathutils.bvhtree import BVHTree
D=sys.argv[sys.argv.index("--")+1]
def go(f):
    bpy.ops.wm.open_mainfile(filepath=f); V=[];F=[]
    for o in bpy.data.objects:
        if o.type=="MESH" and o.name in("Body","Roof","Glass","Trim"): b=len(V); V+=[o.matrix_world@v.co for v in o.data.vertices]; F+=[[i+b for i in p.vertices] for p in o.data.polygons]
    T=BVHTree.FromPolygons(V,F)
    for y in (-.9,-.75,-.6,-.4,-.2,0,.2,.4,.6,.8,1.0,1.2,1.4):
        r=T.ray_cast(Vector((.3,y,3)),Vector((0,0,-1)))[0]; r0=T.ray_cast(Vector((0,y,3)),Vector((0,0,-1)))[0]
        print(f"{y:5}","roof0 %.3f roof.3 %.3f"%(r0.z,r.z)," ".join("%.2f:%s"%(z,(lambda h:"%.3f"%h.x if h else "-")(T.ray_cast(Vector((2,y,z)),Vector((-1,0,0)))[0])) for z in (.3,.5,.7,.9,1.0,1.1,1.2,1.3)))
print("RS3"); go(D+"/suprema_test.blend"); print("S5"); go(D+"/../S5_work/s5_test.blend")
