# fcs.py D blend obj x y z r : faces near a point with their face normal and corner normals
import bpy,sys
from mathutils import Vector
A=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=f"{A[0]}/{A[1]}"); o=bpy.data.objects[A[2]]; q=Vector(map(float,A[3:6])); r=float(A[6]); TG=bpy.context.scene["tags"]; t=o.data.attributes["tag"].data; CN=o.data.corner_normals
for p in o.data.polygons:
    if min((o.data.vertices[i].co-q).length for i in p.vertices)<r: print("FF",TG[t[p.index].value],"A%.1fmm2"%(p.area*1e6),"n",[round(x,2) for x in p.normal],"|",[(tuple(round(c,4) for c in o.data.vertices[o.data.loops[l].vertex_index].co),round(CN[l].vector.dot(p.normal),2),tuple(round(c,2) for c in CN[l].vector)) for l in p.loop_indices])
