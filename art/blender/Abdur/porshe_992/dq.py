import bpy,sys,math
from mathutils import Matrix,Vector
from mathutils.bvhtree import BVHTree
bpy.ops.wm.open_mainfile(filepath=sys.argv[sys.argv.index("--")+1]+"/p992_rig.blend"); O=bpy.data.objects
def pol(n): o=O[n]; return [o.data.vertices[i].co for i in range(len(o.data.vertices))],[tuple(p.vertices) for p in o.data.polygons]
V,F=pol("Trim"); T=BVHTree.FromPolygons(V,F); v,f=pol("DoorDark_L")
P=(.880,-.735,.60); M=Matrix.Translation(P)@Matrix.Rotation(math.radians(-46),4,Vector((0,0,1)))@Matrix.Translation(-Vector(P))
R={}
for i,j in BVHTree.FromPolygons([M@q for q in v],f).overlap(T):
    a=tuple(tuple(round(c,3) for c in v[k]) for k in f[i]); R.setdefault(a,tuple(tuple(round(c,3) for c in V[k]) for k in F[j]))
for a,b in list(R.items())[:7]: print("DOOR",a,"\n   TRIM",b)
g=[q for q in O["RearGlass"].data.vertices]; print("GLASS front",min((q.co.y,q.co.z,q.co.x) for q in g), max(q.co.z for q in g)); print("CENTRE",min((q.co.y,q.co.z) for q in g if abs(q.co.x)<.08))
