# split_wheels(log): one Wheels/Rims/Brakes/Calipers mesh per corner; cap rings join the rims, wheel bolts join the tyres. Then report clashes of the turned front wheels. Units: studs.
import bpy,bmesh,math
from mathutils import Vector,Matrix
from mathutils.bvhtree import BVHTree
def split_wheels(log):
    D=bpy.data.objects; T=[v.co for v in D["Wheels"].data.vertices]; HUB={}
    for k,sx,sy in (("W1",1,-1),("W2",-1,-1),("W3",1,1),("W4",-1,1)):
        q=[p for p in T if p.x*sx>0 and p.y*sy>0]; HUB[k]=(Vector([(min(p[i] for p in q)+max(p[i] for p in q))/2 for i in range(3)]),(max(p.z for p in q)-min(p.z for p in q))/2)
    def inw(c,h): return math.hypot(c.y-h[0].y,c.z-h[0].z)<h[1]*1.02 and abs(c.x-h[0].x)<.9
    def take(src,name,h,remove):
        o=D[src]; bm=bmesh.new(); bm.from_mesh(o.data); seen=set(); keep=set()
        for f0 in bm.faces:
            if f0 in seen: continue
            st=[f0]; isl=[]; seen.add(f0)
            while st:
                f=st.pop(); isl.append(f)
                for v in f.verts:
                    for g in v.link_faces:
                        if g not in seen: seen.add(g); st.append(g)
            if all(inw(v.co,h) for f in isl for v in f.verts): keep|=set(isl)
        n=len(keep)
        if n:
            b2=bm.copy(); b2.faces.ensure_lookup_table(); bm.faces.index_update(); idx={f.index for f in keep}; b2.faces.index_update()
            bmesh.ops.delete(b2,geom=[f for f in b2.faces if f.index not in idx],context="FACES"); bmesh.ops.delete(b2,geom=[v for v in b2.verts if not v.link_faces],context="VERTS")
            me=o.data.copy(); b2.to_mesh(me); b2.free(); x=D.new(name,me); bpy.context.scene.collection.objects.link(x)
            if remove: bmesh.ops.delete(bm,geom=list(keep),context="FACES"); bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context="VERTS"); bm.to_mesh(o.data)
        bm.free(); return n
    def join(a,b):
        bpy.ops.object.select_all(action="DESELECT"); D[a].select_set(True); D[b].select_set(True); bpy.context.view_layer.objects.active=D[a]; bpy.ops.object.join()
    for k,h in HUB.items():
        c=[take(s,f"{s}_{k}",h,True) for s in ("Wheels","Rims","Brakes","Calipers")]+[take("Chrome","tmpc",h,True)]
        join(f"Rims_{k}","tmpc"); c.append(take("Trim","tmpb",h,True)); join(f"Wheels_{k}","tmpb"); log.write(f"{k} hub {[round(v,3) for v in h[0]]} r {h[1]:.3f} faces {c}\n")
    for s in ("Wheels","Rims","Brakes","Calipers"): log.write(f"left in {s}: {len(D[s].data.polygons)}\n"); D.remove(D[s],do_unlink=True)
    tv={n:BVHTree.FromPolygons([v.co.copy() for v in D[n].data.vertices],[tuple(p.vertices) for p in D[n].data.polygons]) for n in ("Body","Trim","Chrome","Interior","Headlights")}
    for deg in (0,12,16,20,24,28,-12,-16,-20,-24,-28):
        r=[]; R=Matrix.Rotation(math.radians(deg),4,"Z"); H=HUB["W1"][0]
        for s in ("Wheels","Rims","Brakes","Calipers"):
            o=D[f"{s}_W1"]; b=BVHTree.FromPolygons([H+R@(v.co-H) for v in o.data.vertices],[tuple(p.vertices) for p in o.data.polygons])
            for n,t in tv.items():
                ov=b.overlap(t)
                if ov:
                    P=[D[n].data.polygons[j].center for _,j in ov]; r.append(f"{s}x{n}:{len(ov)} z{min(p.z for p in P):.2f}..{max(p.z for p in P):.2f} y{min(p.y for p in P):.2f}..{max(p.y for p in P):.2f} x{min(p.x for p in P):.2f}..{max(p.x for p in P):.2f}")
        log.write(f"steer {deg}: {r}\n")
