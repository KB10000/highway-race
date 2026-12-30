import bpy,sys
from mathutils import Vector
bpy.ops.wm.open_mainfile(filepath=sys.argv[sys.argv.index("--")+1]+"/p992_rig.blend")
for n in ("MirrorGlass_L","MirrorGlass_R"):
    o=bpy.data.objects[n]; V=[v.co for v in o.data.vertices]; N=sum((p.normal*p.area for p in o.data.polygons),Vector()).normalized(); c=Vector([(min(v[i] for v in V)+max(v[i] for v in V))/2 for i in range(3)]); r=N.cross(Vector((0,0,1))).normalized(); u=r.cross(N)
    print("MG",n,"studs at",(round(-c.x*4,3),round(c.z*4,3),round(c.y*4,3)),"n",(round(-N.x,3),round(N.z,3),round(N.y,3)),"w",round(4*(max(v.dot(r) for v in V)-min(v.dot(r) for v in V)),3),"h",round(4*(max(v.dot(u) for v in V)-min(v.dot(u) for v in V)),3),"dev",round(max(abs((v-c).dot(N)) for v in V)*4,4))
