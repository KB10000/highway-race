# insideout.py D [blend] : faces a player would look straight through (Roblox hides back faces), seen from the seats, all round and the doorways
import bpy,sys,collections,math
from mathutils import Vector
from mathutils.bvhtree import BVHTree
A=sys.argv[sys.argv.index("--")+1:]; D=A[0]; bpy.ops.wm.open_mainfile(filepath=D+"/"+(A[1] if len(A)>1 else "rs3_rig.blend")); V=[];F=[];N=[]
TW={"RearGlass","Hatch","HatchDark","HatchInner","Interior","Trim","Shadow"}; GL=lambda n:"Glass" in n and "Mirror" not in n or n in("LampCover","Lens","TailLens","HatchLens")
for o in bpy.data.objects:
    if o.type!="MESH": continue
    b=len(V); V+=[o.matrix_world@v.co for v in o.data.vertices]
    for p in o.data.polygons: F.append(tuple(i+b for i in p.vertices)); N.append(o.name)
T=BVHTree.FromPolygons(V,F); C=collections.Counter(); ex={}; tot=0
def ray(tag,e,d):
    global tot
    p=e.copy(); tot+=1
    for _ in range(12):
        h=T.ray_cast(p,d)
        if h[0] is None: return
        n=N[h[2]]
        if h[1].dot(d)<0:
            if GL(n): p=h[0]+d*1e-4; continue
            return
        if n in TW or GL(n): p=h[0]+d*1e-4; continue
        # hidden back face: a real hole only if the next visible face lies more than 6 mm behind it
        q=h[0]+d*1e-4; z=None
        for _ in range(12):
            g=T.ray_cast(q,d)
            if g[0] is None: break
            if g[1].dot(d)<0: z=g[0]; break
            q=g[0]+d*1e-4
        if z is None or (z-h[0]).length>.006:
            k=(tag,n,*(round(c*10)/10 for c in h[0])); C[k]+=1; ex.setdefault(k,(tuple(round(c,3) for c in h[0]),N[g[2]] if z else "nothing","%.0fmm"%((z-h[0]).length*1000) if z else ""))
        return
for tag,e in dict(fp=(.352,.075,1.115),lean=(.075,.05,1.125),low=(.25,-.30,1.0),pas=(-.352,.15,1.10),ps=(-.2,-.1,.95),rl=(.35,.95,1.05),rr=(-.35,.95,1.05)).items():
    for i in range(130):
        for j in range(64): a=2*math.pi*i/130; b=math.radians(-78+j*2.4); ray(tag,Vector(e),Vector((math.cos(a)*math.cos(b),math.sin(a)*math.cos(b),math.sin(b))))
for k in range(16):
    a=2*math.pi*k/16
    for hz in (.35,1.0,2.0):
        e=Vector((3.6*math.sin(a),4.6*math.cos(a),hz)); f=(Vector((0,0,.65))-e).normalized(); r=f.cross(Vector((0,0,1))).normalized(); u=r.cross(f)
        for i in range(-75,76):
            for j in range(-22,23): ray("out",e,(f+r*i*.0075+u*j*.0085).normalized())
for k,n in C.most_common(45): print("IO",n,k[:2],*ex[k])
print("IO total",sum(C.values()),"of",tot)
