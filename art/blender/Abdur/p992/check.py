import sys,traceback
W=sys.argv[sys.argv.index("--")+1]; exec(open(W+"/panelkit.py").read())
from mathutils.bvhtree import BVHTree
log=open(W+"/check.log","w")
def say(*a): log.write(" ".join(str(x) for x in a)+"\n"); log.flush()
try:
    bpy.ops.wm.open_mainfile(filepath=W+"/p992.blend"); names=json.load(open(W+"/labels.json"))
    T={o.name:BVHTree.FromPolygons([v.co.copy() for v in o.data.vertices],[tuple(p.vertices) for p in o.data.polygons]) for o in bpy.data.objects if o.type=="MESH"}
    skin=[T[k] for k in ("Body","Glass","Trim","TailLens")]
    exec(open(W+"/panels.py").read(),globals()); SC={}; import pickle
    for n,(part,ch,mf,o) in PANELS.items():
        if n in("strip","lampB","brake3","drl"): continue
        s=SC.setdefault(ch,Scan(W,ch,names) if ch not in SC else None); m=mf(s)
        if "fill" in o: m=m&~o["fill"](s)
        m=ero(clean(m),4); d=pickle.load(open(f"{W}/cache/{n}.pkl","rb")); t=BVHTree.FromPolygons([tuple(x) for x in d["v"]],d["f"])
        if not m.any(): continue
        jj,ii=np.where(m); k=max(1,len(jj)//1500); jj,ii=jj[::k],ii[::k]; P=s.pos(s.u[ii],s.v[jj],s.r[jj,ii]); D=np.array([t.find_nearest(Vector(p),.2)[3] or .2 for p in P])*1000
        say(f"fit {n:10} n={len(D)} median={np.median(D):.2f} p95={np.percentile(D,95):.2f} max={D.max():.1f} mm")
    pairs=[("TailLens","Body"),("Carbon","Mirrors"),("Carbon","Wheels"),("Carbon","Body"),("Carbon","Trim"),("Mirrors","Body"),("Mirrors","Glass"),("Chrome","Body"),("Headlights","LampCover"),("Headlights","Trim"),("Chrome","LampCover"),("Trim","LampCover"),("Interior","Trim"),("InteriorTrim","Glass"),("Accent","Glass"),("Accent","Body"),("Screens","Glass"),("GrilleMesh","Body"),("GrilleMesh","Trim"),("Taillights","Body"),("Amber","Body"),("Wheels","Body"),("Wheels","Trim"),("Rims","Trim"),("Rims","Body"),("Rims","Brakes"),("Rims","Calipers"),("Brakes","Calipers"),("Brakes","Trim"),("Calipers","Trim"),("Wheels","Rims"),("Interior","Glass"),("Interior","Body"),("Lining","Body"),("InteriorTrim","Glass"),("InteriorTrim","Body"),("Screens","Body"),("Interior","Wheels"),("Interior","Trim"),("Mirrors","Body"),("Mirrors","Glass"),("Chrome","Glass"),("Chrome","Body"),("Headlights","Body"),("Headlights","Trim"),("GrilleMesh","Body"),("GrilleMesh","Chrome"),("Taillights","Body"),("Glass","Body"),("Trim","Body"),("Lining","Interior"),("Lining","Glass")]
    for a,b in sorted({q for q in pairs if q[0] in T and q[1] in T}):
        ov=T[a].overlap(T[b]); 
        if ov:
            o=bpy.data.objects[a]; c=np.array([tuple(o.data.polygons[i].center) for i in {x for x,_ in ov}]); c[:,0]=abs(c[:,0]); cl={}
            for p in c: cl.setdefault(tuple((p/.15).round().astype(int)),[]).append(p)
            say(f"cross {a}/{b}: {len(ov)}"," ".join(str(np.mean(v,0).round(2).tolist())+f"x{len(v)}" for v in sorted(cl.values(),key=len,reverse=True)[:5]))
    al=np.array([tuple(v.co) for o in bpy.data.objects if o.type=="MESH" for v in o.data.vertices]); say("bounds",al.min(0).round(3).tolist(),al.max(0).round(3).tolist())
    b=np.array([tuple(v.co) for v in bpy.data.objects["Body"].data.vertices]); say("body",(b.max(0)-b.min(0)).round(3).tolist(),"target [1.900,4.535,1.303]")
    say("done")
except Exception: say(traceback.format_exc())
log.close()
