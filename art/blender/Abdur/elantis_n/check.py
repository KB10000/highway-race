# check.py D blend out.jpg : ours <-> reference distances on what can be seen from outside, a colour map, and wheel clearance through steer + travel
import bpy,sys,math,numpy as np
from mathutils import Vector,Matrix
from mathutils.bvhtree import BVHTree
A=sys.argv[sys.argv.index("--")+1:]; D=A[0]; B=A[1]
def load(f,keep):
    bpy.ops.wm.open_mainfile(filepath=f"{D}/{f}"); V=[];F=[];O=[];nm=[]
    for o in bpy.context.scene.objects:
        if o.type!="MESH" or not keep(o): continue
        b=len(V); V+=[tuple(o.matrix_world@v.co) for v in o.data.vertices]; k=len(nm); nm.append(o.name)
        for p in o.data.polygons: F.append(tuple(i+b for i in p.vertices)); O.append(k)
    return np.array(V),F,O,nm
skip=("Interior","Engine","Wheel","Caliper","Base")
rV,rF,rO,rN=load("reference/ref.blend",lambda o:not (o.get("mat") or "").startswith(skip)); R=BVHTree.FromPolygons([tuple(v) for v in rV],rF)
oV,oF,oO,oN=load(B,lambda o:o.name.split("_")[0] not in("Wheels","Rims","Brakes","Calipers","Interior","InteriorTrim","Screens")); T=BVHTree.FromPolygons([tuple(v) for v in oV],oF)
dirs=[Vector(d).normalized() for d in ((1,0,.0),(.7,-.7,.1),(.7,.7,.1),(0,-1,.05),(0,1,.05),(0,0,1),(.5,-.5,.7),(.5,.5,.7),(.9,0,.45))]; rng=np.random.default_rng(3)
def sample(S,Tb,n):
    """first surface seen from outside, by parallel rays"""
    P=[]
    for d in dirs:
        u=d.orthogonal().normalized(); w=d.cross(u); m=0
        for a,b in rng.uniform(-2.6,2.6,(n,2)):
            o=u*a+w*b+Vector((0,0,.7)); h=S.ray_cast(o+d*6,-d)
            if h[0] and h[0].x>-.02 and h[0].z>.13: P.append((h[0],h[2]))
    return P
def tyre(p): return any(math.hypot(p.y-y,p.z-.327)<.40 and p.x>.5 for y in(-1.36,1.36))
out={}
for tag,S,Tb,O,N in (("ref->ours",R,T,rO,rN),("ours->ref",T,R,oO,oN)):
    P=[p for p in sample(S,Tb,16000) if not tyre(p[0])]; d=np.array([Tb.find_nearest(p[0])[3] for p in P])*1000; out[tag]=(P,d); w=np.sort(d)[int(.95*len(d)):]
    print(f"{tag}: n={len(d)} mean={d.mean():.2f} median={np.median(d):.2f} p95={np.percentile(d,95):.1f} worst5%mean={w.mean():.1f} max={d.max():.0f} mm")
    by={}
    for (p,i),q in zip(P,d): by.setdefault(N[O[i]].split(".")[0] if tag!="ref->ours" else N[O[i]],[]).append(q)
    r=sorted(((np.mean(v),np.percentile(v,95),len(v),k) for k,v in by.items() if len(v)>25),reverse=True)[:14]; print("  ",[(k,round(a,1),round(b,1),c) for a,b,c,k in r])
# worst spots of ref->ours, clustered
P,d=out["ref->ours"]; o=np.argsort(-d); cl=[]
for i in o:
    p=np.array(P[i][0])
    if d[i]<8: break
    c=next((c for c in cl if np.linalg.norm(c[0]-p)<.10),None)
    if c: c[2]+=1
    else: cl.append([p,d[i],1,rN[rO[P[i][1]]]])
for c in sorted(cl,key=lambda c:-c[2])[:16]: print("  spot",c[0].round(2).tolist(),f"{c[1]:.0f}mm x{c[2]}",c[3])
# clearance of the front tyres: steer +-28 deg with +-25 mm travel; rear +-25 mm
bpy.ops.wm.open_mainfile(filepath=f"{D}/{B}"); fix=[o for o in bpy.context.scene.objects if o.type=="MESH" and o.name.split("_")[0] not in("Wheels","Rims","Brakes","Calipers")]
bv=[(o.name,BVHTree.FromPolygons([tuple(o.matrix_world@v.co) for v in o.data.vertices],[tuple(p.vertices) for p in o.data.polygons])) for o in fix]
prof=[(.327,-.090),(.327,0),(.327,.090),(.3245,.106),(.3185,.1185),(.308,.1265),(.290,.129),(.3245,-.106),(.3185,-.1185),(.290,-.129)]
for y,steers in ((-1.36,(-28,-20,-10,0,10,20,28)),(1.36,(0,))):
    lo={}
    for s in steers:
        for dz in (-.025,0,.010,.015,.020):
            M=Matrix.Translation((.78,y,.327+dz))@Matrix.Rotation(math.radians(s),4,"Z")
            vs=[];fs=[];n=48
            for r,x in sorted(prof,key=lambda q:q[1]): vs+=[tuple(M@Vector((x,r*math.cos(2*math.pi*i/n),r*math.sin(2*math.pi*i/n)))) for i in range(n)]
            for k in range(len(prof)-1): fs+=[(k*n+i,k*n+(i+1)%n,(k+1)*n+(i+1)%n,(k+1)*n+i) for i in range(n)]
            t=BVHTree.FromPolygons(vs,fs)
            for nm,b in bv:
                ov=len(b.overlap(t)); mn=min(b.find_nearest(Vector(v),.06)[3] or 1 for v in vs)
                if ov: lo.setdefault(nm,[]).append((s,dz,"HIT",ov))
                elif mn<.004: lo.setdefault(nm,[]).append((s,dz,f"{mn*1000:.0f}mm"))
    print("tyre",y,"clear" if not lo else {k:v[:6] for k,v in lo.items()})

# colour map + zebra pictures of ours
import colorsys
bpy.ops.wm.open_mainfile(filepath=f"{D}/{B}"); sc=bpy.context.scene
for o in list(sc.objects):
    if o.type!="MESH": bpy.data.objects.remove(o,do_unlink=True); continue
    me=o.data; a=me.color_attributes.new("d","BYTE_COLOR","POINT"); mv=o.name.split("_")[0] in("Wheels","Rims","Brakes","Calipers","Interior","Shadow")
    for v in me.vertices:
        t=0 if mv else min(R.find_nearest(o.matrix_world@v.co)[3]*1000/8,1); a.data[v.index].color=(.25,.25,.25,1) if mv else (*colorsys.hsv_to_rgb((1-t)*.62,.85,.9),1)
    me.color_attributes.active_color=a
sh=sc.display.shading; sc.render.engine="BLENDER_WORKBENCH"; sc.view_settings.view_transform="Standard"; sc.display.render_aa="8"; c=bpy.data.objects.new("c",bpy.data.cameras.new("c")); sc.collection.objects.link(c); sc.camera=c; c.data.type="ORTHO"; sc.render.resolution_x=1100; sc.render.resolution_y=620; sc.render.image_settings.file_format="JPEG"
for md in ("map","zebra"):
    sh.color_type="VERTEX" if md=="map" else "SINGLE"; sh.light="STUDIO" if md=="map" else "MATCAP"
    if md=="zebra": sh.studio_light="check_reflection_horizontal.exr" if "check_reflection_horizontal.exr" in [l.name for l in bpy.context.preferences.studio_lights] else next(l.name for l in bpy.context.preferences.studio_lights if "refl" in l.name)
    for n,d,cx,w in (("f",(.75,-1,.32),(0,.05,.68),4.7),("r",(.75,1,.32),(0,.07,.68),4.7),("s",(1,0,.0),(0,.07,.7),4.9)):
        d=Vector(d).normalized(); c.location=Vector(cx)+d*8; c.rotation_euler=(-d).to_track_quat("-Z","Y").to_euler(); c.data.ortho_scale=w; sc.render.filepath=f"{D}/compare/ck_{md}_{n}.jpg"; bpy.ops.render.render(write_still=True)
