# removes the cabin-facing side of the black seam strips (Shadow) round the roof and pillars where cabin trim is right behind it. args: work blend
import bpy,sys,bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree
a=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=a[0]+"/"+a[1])
V=[];F=[];N=[]
for o in bpy.data.objects:
    if o.type!="MESH" or "Glass" in o.name or o.name in("Lens","Shadow"): continue
    b=len(V); V+=[o.matrix_world@v.co for v in o.data.vertices]
    for p in o.data.polygons: F.append(tuple(i+b for i in p.vertices)); N.append(o.name)
t=BVHTree.FromPolygons(V,F); S=bpy.data.objects["Shadow"]; M=S.matrix_world
E=[Vector((x,y,z)) for x in(-.345,0,.345) for y,z in((.265,1.145),(.9,1.1))]
bm=bmesh.new(); bm.from_mesh(S.data); cut=[]; keep=0; mv=[]
for f in bm.faces:
    c=M@f.calc_center_median(); n=M.to_3x3()@f.normal
    if not(-.75<c.y<1.75 and (c.z>1.12 or c.z>1.0 and abs(c.x)>.55)): continue
    fac=[e for e in E if (e-c).dot(n)>0]
    if not fac: continue
    ok=True; op=al=0
    for e in fac:
        for v in [c]+[c.lerp(M@q.co,.9) for q in f.verts]:
            d=(v-e).normalized(); p=v+d*1e-4; g=False
            for _ in range(8):
                h,m,i,_d=t.ray_cast(p,d,.25)
                if h is None: break
                if m.dot(d)<0: g=True; break
                p=h+d*1e-4
            # nothing behind it: seen only if nothing stands in front either
            if not g:
                h,m,i,L=t.ray_cast(e,d,(v-e).length-.002)
                al+=1; op+=h is None or m.dot(d)>0
            else: al+=1
    if op>=.3*al and abs(c.x)>.25 and c.y<.3: cut.append(f)
    else: mv.append(f)
print("LC tabs cut",len(cut),"moved to Interior",len(mv),"of",len(bm.faces))
I=bpy.data.objects["Interior"]; W=I.matrix_world.inverted()@M; bi=bmesh.new(); bi.from_mesh(I.data); vm={}
for f in mv:
    q=[]
    for v in f.verts:
        if v not in vm: vm[v]=bi.verts.new(W@v.co)
        q.append(vm[v])
    g=bi.faces.new(q); g.smooth=False
bi.to_mesh(I.data); bi.free(); I.data.calc_loop_triangles(); print("LC Interior tris",len(I.data.loop_triangles)); cut+=mv
bmesh.ops.delete(bm,geom=cut,context="FACES"); bm.to_mesh(S.data); bm.free(); bpy.ops.wm.save_as_mainfile(filepath=a[0]+"/"+(a[2] if len(a)>2 else a[1]))
