# raygrid.py D blend "dx,dy,dz,x,y,z,size" stepmm : what lies under a grid of pixels of a zoom.py tile (centre rows), run lengths along each column
import bpy,sys
from mathutils import Vector
A=sys.argv[sys.argv.index("--")+1:]; D,B,q=A[:3]; st=float(A[3])/1000; bpy.ops.wm.open_mainfile(filepath=f"{D}/{B}"); s=bpy.context.scene; dg=bpy.context.evaluated_depsgraph_get()
for o in s.objects:
    if o.type!="MESH": o.hide_set(True)
v=list(map(float,q.split(","))); d=Vector(v[:3]).normalized(); c=Vector(v[3:6]); r=(-d).to_track_quat("-Z","Y"); X=r@Vector((1,0,0)); Y=r@Vector((0,1,0)); n=int(v[6]/2/st)
for i in range(-10,11):
    L=[];last=None
    for j in range(int(n*.68),-int(n*.68),-1):
        p=c+X*(i/10*v[6]/2)+Y*(j*st)+d*6; h=s.ray_cast(dg,p,-d); k=(h[4].name,h[3]) if h[0] else("SKY",0)
        if k!=last: L.append(f"{k[0]}:{k[1]}@{h[1][0]:.3f},{h[1][1]:.3f},{h[1][2]:.3f}n{h[2][0]:.1f},{h[2][1]:.1f},{h[2][2]:.1f}"); last=k
    print("COL",i,len(L)," ".join(L)[:900])
