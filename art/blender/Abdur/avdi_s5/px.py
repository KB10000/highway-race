# px.py D blend view:px,py[:radius] ... : which faces are seen round a pixel of a views.py picture (900 wide)
import bpy,sys,re,collections
from mathutils import Vector
from mathutils.bvhtree import BVHTree
A=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=A[0]+"/"+A[1]); T=list(bpy.context.scene["tags"]); V=[];F=[];S=[]
src=open(A[0]+"/views.py",encoding="utf8").read(); i=src.index("VW=dict("); j=src.index("\nfor n in V.split"); exec(src[i:j])
for o in bpy.data.objects:
    if o.type!="MESH": continue
    b=len(V); V+=[v.co.copy() for v in o.data.vertices]; tg=o.data.attributes["tag"].data
    for p in o.data.polygons: F.append([b+i for i in p.vertices]); S.append((o.name,T[tg[p.index].value],p.area*1e6,tuple(round(x,2) for x in p.normal),[tuple(round(1000*x,1) for x in o.data.vertices[i].co) for i in p.vertices]))
B=BVHTree.FromPolygons(V,F)
for a in A[2:]:
    n,xy,*r=a.split(":"); r=int(r[0]) if r else 8; x,y=map(float,xy.split(",")); d,c,sc,asp=VW[n]; d=Vector(d).normalized(); q=(-d).to_track_quat("-Z","Y"); R,U=q@Vector((1,0,0)),q@Vector((0,1,0)); H=collections.Counter()
    for i in range(-r,r+1):
        for k in range(-r,r+1):
            h=B.ray_cast(Vector(c)+d*8+R*((x+i-450)/900*sc)+U*((450*asp-(y+k))/900*sc),-d)
            if h[0]: H[h[2]]+=1
    print("PX",a)
    for i,c_ in H.most_common(9): print("PX  ",c_,*[round(z,2) if isinstance(z,float) else z for z in S[i]])
