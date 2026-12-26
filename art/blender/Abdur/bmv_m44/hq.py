import bpy,sys,math
from mathutils import Matrix,Vector
from mathutils.bvhtree import BVHTree
bpy.ops.wm.open_mainfile(filepath=sys.argv[sys.argv.index("--")+1]+"/m44_rig.blend"); O=bpy.data.objects; T=0
def pol(n): o=O[n]; return [v.co.copy() for v in o.data.vertices],[tuple(p.vertices) for p in o.data.polygons],[""]*len(o.data.polygons)
r=lambda q:tuple(round(c,3) for c in q)
def go(mvn,P,ax,ang,sts):
    M=Matrix.Translation(P)@Matrix.Rotation(math.radians(ang),4,ax)@Matrix.Translation(-Vector(P)); v,f,g=pol(mvn); B=BVHTree.FromPolygons([M@q for q in v],f)
    for s in sts:
        V,F,G=pol(s); ov=B.overlap(BVHTree.FromPolygons(V,F)); print("##",mvn,ang,s,len(ov)); seen=set()
        for i,j in ov:
            if j in seen or V[F[j][0]].x<0 or len(seen)>3: continue
            seen.add(j); print("  A",g[i],[r(v[k]) for k in f[i]],"\n  B",G[j],[r(V[k]) for k in F[j]])

for a in (-8,-46): go("DoorDark_L",(.880,-.735,.60),Vector((0,0,1)),a,["Trim"])
O_=O["DoorDark_L"]; q=[v.co for v in O_.data.vertices if v.co.y<-.72 and .45<v.co.z<.65]; print("## front verts",sorted({(round(c.x,3),round(c.y,3)) for c in q},key=lambda c:c[1])[:12])
