# what a player sees (Roblox hides back faces) from the driver's and passenger's eyes: rays that leave the car below the glass, or land on the outside
import bpy,sys,collections
from mathutils import Vector
from mathutils.bvhtree import BVHTree
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/suprema_rig.blend"); V=[];F=[];N=[]
TW={"RearGlass","Hatch","HatchDark"}
for o in bpy.data.objects:
    if o.type!="MESH": continue
    b=len(V); V+=[o.matrix_world@v.co for v in o.data.vertices]
    for p in o.data.polygons: F.append(tuple(i+b for i in p.vertices)); N.append(o.name)
T=BVHTree.FromPolygons(V,F); OUT={"GrilleMesh","Wheels","Rims","Brakes","Calipers","Body","Chrome"}; C=collections.Counter(); ex={}
for en,e in dict(fp=(.352,.075,1.115),lean=(.075,.05,1.125),low=(.25,-.30,1.0),pas=(-.352,.15,1.10),ps=(-.2,-.1,.95)).items():
    e=Vector(e)
    for i in range(-150,151):
        for j in range(-110,40):
            d=Vector((i*.0125,-1,j*.0125)); d.normalize(); p=e.copy(); s=0
            for _ in range(40):
                h=T.ray_cast(p,d)
                if h[0] is None: break
                if h[1].dot(d)<0 or N[h[2]] in TW or ("Glass" in N[h[2]] and "Mirror" not in N[h[2]]): break
                p=h[0]+d*1e-4
            q=h[0]; k=None
            if q is None: k="SKY" if d.z<-.02 else None
            elif N[h[2]] in OUT and q.z<.86: k=N[h[2]]
            if k:
                # first surface position along the ray, back faces included: tells where the hole is
                h0=T.ray_cast(e,d); a=h0[0] if h0[0] else e+d; key=(en,k,N[h0[2]] if h0[0] else "-",round(a.x,1),round(a.y,1),round(a.z,1)); C[key]+=1; ex.setdefault(key,(tuple(round(v,3) for v in a),q and tuple(round(v,3) for v in q)))
for k,n in C.most_common(30): print("GAP",n,k,ex[k])
print("GAP total",sum(C.values()))
