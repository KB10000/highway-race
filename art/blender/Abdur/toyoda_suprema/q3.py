import bpy,sys,numpy as np
W=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=W+"/reference/ref.blend"); dg=bpy.context.evaluated_depsgraph_get(); A=[]
for o in bpy.data.objects:
    if o.type!="MESH": continue
    n=len(o.data.vertices); v=np.empty(n*3); o.data.vertices.foreach_get("co",v); v=v.reshape(-1,3); M=np.array(o.matrix_world); v=v@M[:3,:3].T+M[:3,3]; k=(v[:,0]>.90)&(v[:,2]>.80)&(v[:,2]<1.3)
    if k.sum(): print("MOBJ",o.name[-25:],k.sum(),v[k].min(0).round(3),v[k].max(0).round(3)); A.append(v[k])
A=np.vstack(A)
for x in np.arange(.79,1.03,.02):
    k=abs(A[:,0]-x)<.008; s=A[k]
    if len(s): print("X %.2f y %.3f %.3f z %.3f %.3f"%(x,s[:,1].min(),s[:,1].max(),s[:,2].min(),s[:,2].max()))
# windshield base, cowl, wiper objects; arch radius of body from rays
from mathutils import Vector
sc=bpy.context.scene
for wy in (-1.235,1.235):
    for ang in range(0,181,20):
        a=np.radians(ang); r_=None
        for r in np.arange(.34,.48,.003):
            y,z=wy+r*np.cos(a),.327+r*np.sin(a); h=sc.ray_cast(dg,Vector((1.2,y,z)),Vector((-1,0,0)))
            if h[0] and h[1].x>.84: r_=r; x_=h[1].x; break
        print("ARCH",wy,ang,None if r_ is None else (round(r_,3),round(x_,3)))
