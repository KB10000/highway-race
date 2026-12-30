# facesat.py D blend "obj:x,y,z,r" ... : faces of obj whose centre lies within r of a point: index, centre, normal, area cm2, smooth, corner normals spread, slot
import bpy,sys
from mathutils import Vector
A=sys.argv[sys.argv.index("--")+1:]; D,B=A[:2]; bpy.ops.wm.open_mainfile(filepath=f"{D}/{B}")
for q in A[2:]:
    n,c=q.split(":"); x,y,z,r=map(float,c.split(",")); c=Vector((x,y,z)); o=bpy.data.objects[n]; m=o.data; print("AT",q)
    for f in m.polygons:
        p=o.matrix_world@f.center
        if (p-c).length<r:
            cn=[m.corner_normals[l].vector for l in f.loop_indices]; print("F",f.index,tuple(round(v,3) for v in p),"n",tuple(round(v,2) for v in f.normal),"a",round(f.area*1e4,2),"s",f.use_smooth,"cn",min(round(a.dot(f.normal),2) for a in cn))
