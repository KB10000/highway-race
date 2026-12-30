import bpy,sys
from mathutils import Vector
exec(open(sys.argv[sys.argv.index("--")+1]+"/rayq.py").read().split("for az,el,x in")[0])
p0=Vector((.38,.2,1.15)); f=(Vector((.80,.3,.95))-p0).normalized(); r=f.cross(Vector((0,0,1))).normalized(); u=r.cross(f); k=.5*36/30   # picture 3:2, lens 30
for px,py in ((284,256),(288,264),(280,250)):
    d=(f+r*((px/640-.5)*2*k)+u*((.5-py/440)*2*k*440/640)).normalized(); p=p0.copy(); print("PX",px,py)
    for _ in range(8):
        h=t.ray_cast(p,d)
        if not h[0]: print("   sky"); break
        print("   ",L[h[2]][0],"FRONT" if fn[h[2]].dot(d)<0 else "back",[round(v,3) for v in h[0]]); p=h[0]+d*1e-4
