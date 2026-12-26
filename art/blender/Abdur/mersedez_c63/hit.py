# hit.py D blend "dx,dy,dz,x,y,z,size,px,py" .. : what a pixel (0..636, 0..435) of a zoom tile shows, three layers
import bpy,sys
from mathutils import Vector
D,b,*A=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=D+"/"+b); sc=bpy.context.scene; dg=bpy.context.evaluated_depsgraph_get(); T=list(sc["tags"])
for a in A:
    q=[float(v) for v in a.split(",")]; d=Vector(q[:3]).normalized(); r=Vector((0,0,1)).cross(d).normalized(); u=d.cross(r); s=q[6]/636; p=Vector(q[3:6])+r*(q[7]-318)*s+u*(218-q[8])*s+d*1.2; o=[]
    for _ in range(4):
        h=sc.ray_cast(dg,p,-d)
        if not h[0]: break
        o.append("%s:%s(%.3f,%.3f,%.3f)%s"%(h[4].name,(T[h[4].data.attributes["tag"].data[h[3]].value] if "tag" in h[4].data.attributes else "-"),*h[1],"" if h[2].dot(d)>0 else "BACK")); p=h[1]-d*.0006
    print("HT",a[-7:],o)
