import bpy, bmesh, math, random, sys, os
from mathutils import Vector, Matrix
OUT = sys.argv[sys.argv.index("--")+1]
bpy.ops.object.select_all(action="SELECT"); bpy.ops.object.delete()
V=Vector; PI=math.pi
def T(x=0,y=0,z=0): return Matrix.Translation((x,y,z))
def R(a,ax): return Matrix.Rotation(a,4,ax)
class Crate:
    def __init__(s,name,x): s.name,s.x,s.g=name,x,{}
    def bm(s,group): return s.g.setdefault(group,bmesh.new())
    def add(s,group,tmp,m=None):
        if m is not None: tmp.transform(m)
        me=bpy.data.meshes.new("t"); tmp.to_mesh(me); tmp.free(); s.bm(group).from_mesh(me); bpy.data.meshes.remove(me)
    def box(s,group,size,m=None,bev=0.08,seg=2,taper=None):
        b=bmesh.new(); bmesh.ops.create_cube(b,size=1)
        for v in b.verts:
            v.co=V((v.co.x*size[0],v.co.y*size[1],v.co.z*size[2]))
            if taper and v.co.z>0: v.co.x*=taper[0]; v.co.y*=taper[1]
        if bev: bmesh.ops.bevel(b,geom=b.edges[:],offset=min(bev,min(size)*.45),segments=seg,affect="EDGES",profile=.5)
        s.add(group,b,m)
    def cyl(s,group,r,h,m=None,n=20,r2=None,bev=0.05):
        b=bmesh.new(); bmesh.ops.create_cone(b,cap_ends=True,segments=n,radius1=r,radius2=r if r2 is None else r2,depth=h)
        if bev:
            e=[e for e in b.edges if abs(e.verts[0].co.z-e.verts[1].co.z)<1e-5]
            bmesh.ops.bevel(b,geom=e,offset=min(bev,h*.4),segments=1,affect="EDGES")
        s.add(group,b,m)
    def ring(s,group,R0,r,m=None,n=28,k=8,stretch=(1,1)):
        b=bmesh.new(); vs=[[b.verts.new(((R0+r*math.cos(q/k*2*PI))*math.cos(p/n*2*PI)*stretch[0],(R0+r*math.cos(q/k*2*PI))*math.sin(p/n*2*PI)*stretch[1],r*math.sin(q/k*2*PI))) for q in range(k)] for p in range(n)]
        for p in range(n):
            for q in range(k): b.faces.new((vs[p][q],vs[(p+1)%n][q],vs[(p+1)%n][(q+1)%k],vs[p][(q+1)%k]))
        s.add(group,b,m)
    def prism(s,group,pts,h,m=None,bev=0.08):   # pts in XY, extruded along Z, centred
        b=bmesh.new(); f=b.faces.new([b.verts.new((x,y,-h/2)) for x,y in pts]); r=bmesh.ops.extrude_face_region(b,geom=[f])
        for v in [g for g in r["geom"] if isinstance(g,bmesh.types.BMVert)]: v.co.z+=h
        bmesh.ops.recalc_face_normals(b,faces=b.faces)
        if bev: bmesh.ops.bevel(b,geom=b.edges[:],offset=bev,segments=1,affect="EDGES")
        s.add(group,b,m)
    def crystal(s,group,r,h,m,n=6,seed=0,tip=.32):
        rnd=random.Random(seed); b=bmesh.new(); rs=[r*rnd.uniform(.82,1.1) for _ in range(n)]
        low=[b.verts.new((rs[i]*.72*math.cos(i/n*2*PI),rs[i]*.72*math.sin(i/n*2*PI),0)) for i in range(n)]
        mid=[b.verts.new((rs[i]*math.cos(i/n*2*PI),rs[i]*math.sin(i/n*2*PI),h*(1-tip)*rnd.uniform(.86,1.05))) for i in range(n)]
        top=b.verts.new((r*rnd.uniform(-.25,.25),r*rnd.uniform(-.25,.25),h)); b.faces.new(low[::-1])
        for i in range(n):
            j=(i+1)%n; b.faces.new((low[i],low[j],mid[j],mid[i])); b.faces.new((mid[i],mid[j],top))
        s.add(group,b,m)
    def done(s,smooth):
        obs=[]
        for k,b in s.g.items():
            bmesh.ops.remove_doubles(b,verts=b.verts,dist=1e-5); bmesh.ops.triangulate(b,faces=b.faces); bmesh.ops.recalc_face_normals(b,faces=b.faces)
            b.transform(T(s.x)); me=bpy.data.meshes.new(s.name+"_"+k); b.to_mesh(me); b.free()
            o=bpy.data.objects.new(s.name+"_"+k,me); bpy.context.collection.objects.link(o)
            mt=bpy.data.materials.new(s.name+"_"+k); c=COL[s.name][k]; mt.diffuse_color=(*[(x/255)**2.2 for x in c],1); me.materials.append(mt)
            if k in smooth:
                bpy.context.view_layer.objects.active=o; o.select_set(True); bpy.ops.object.shade_smooth_by_angle(angle=math.radians(38)); o.select_set(False)
            obs.append(o)
        return obs
COL={"Common":dict(Wood=(146,108,68),Frame=(104,74,46),Metal=(70,72,76),Inner=(36,27,20)),
 "Rare":dict(Shell=(34,92,196),Dark=(28,31,40),Chrome=(196,204,216),Glow=(110,190,255)),
 "Epic":dict(Shell=(52,34,92),Plate=(112,58,190),Dark=(24,20,34),Glow=(200,120,255)),
 "Legendary":dict(Shell=(24,23,26),Gold=(232,170,48),Dark=(46,42,40),Glow=(255,206,90)),
 "Mythic":dict(Frame=(44,30,44),Trim=(236,170,150),Crystal=(255,72,144),Core=(255,170,205)),
 "Calamity":dict(Stone=(26,20,24),Core=(255,44,30),Chain=(92,80,82),Spike=(58,16,20))}
SIDES=[R(i*PI/2,"Z") for i in range(4)]
W=6.6; H=5.0; Z=2.8
# --- Common: planks with real gaps, corner posts, cross braces, nails, skids, one broken lid plank
c=Crate("Common",0); rnd=random.Random(4)
c.box("Inner",(W-1,W-1,H-.7),T(0,0,Z),0)
for s in SIDES:
    for i in range(4):
        h=(H-.5)/4; c.box("Wood",(W-.5,.32,h-.09),s@T(rnd.uniform(-.04,.04),-W/2+.3+rnd.uniform(-.04,.04),Z-H/2+.25+h*(i+.5))@R(rnd.uniform(-.012,.012),"Y"),.05)
    L=math.hypot(W-1.5,H-1.2); c.box("Frame",(L,.3,.62),s@T(0,-W/2-.02,Z)@R(-math.atan2(H-1.2,W-1.5),"Y"),.06)
    for z in (-1,1):
        c.box("Frame",(W-1.1,.36,.66),s@T(0,-W/2-.04,Z+z*(H/2-.36)),.06)
        for x in (-1,1):
            for d in (-.16,.16): c.cyl("Metal",.085,.1,s@T(x*(W/2-1)+d,-W/2-.24,Z+z*(H/2-.36))@R(PI/2,"X"),8,None,.02)
    c.box("Frame",(.78,.78,H+.1),s@T(-W/2+.12,-W/2+.12,Z),.08)
    c.box("Metal",(.86,.86,.5),s@T(-W/2+.12,-W/2+.12,Z-H/2+.3),.05); c.box("Metal",(.86,.86,.5),s@T(-W/2+.12,-W/2+.12,Z+H/2-.3),.05)
for i in range(6):
    w=(W-.3)/6; x=-W/2+.15+w*(i+.5)
    if i==4:
        c.prism("Wood",[(-w/2+.05,-W/2+.25),(w/2-.05,-W/2+.25),(w/2-.05,.9),(.18,.35),(.02,1.0),(-.2,.45),(-w/2+.05,1.2)],.26,T(x,0,Z+H/2+.02),.03)
    else: c.box("Wood",(w-.1,W-.5,.26),T(x,rnd.uniform(-.05,.05),Z+H/2+.02),.05)
for y in (-1,1): c.box("Frame",(W-.3,.5,.3),T(0,y*(W/2-1.1),Z+H/2+.27),.06); c.box("Frame",(W+.2,.8,.36),T(0,y*1.9,.18),.06)
common=c.done(("Wood","Frame","Metal"))
# --- Rare: steel transit case
c=Crate("Rare",12)
c.box("Shell",(W,5.6,2.9),T(0,0,1.95),.32,3); c.box("Shell",(W,5.6,1.7),T(0,0,4.45),.32,3); c.box("Dark",(W-.3,5.3,.5),T(0,0,3.5),.05)
for y in (-1,1):
    for x in (-2.0,2.0):
        c.box("Dark",(1.0,.34,1.7),T(x,y*2.86,3.5),.08); c.box("Chrome",(.72,.3,.9),T(x,y*3.04,3.75),.1); c.box("Chrome",(.5,.26,.5),T(x,y*3.04,2.95),.08); c.cyl("Chrome",.12,.9,T(x,y*3.12,3.3)@R(PI/2,"Y"),12)
    for x in (-.55,0,.55): c.box("Dark",(.26,.22,1.7),T(x,y*2.82,1.9),.08)
    c.box("Glow",(2.0,.14,.2),T(0,y*2.86,4.45),.05)
    c.box("Dark",(2.4,.2,.5),T(0,y*2.8,4.45),.08)
for x in (-1,1):
    c.box("Dark",(.3,2.6,1.1),T(x*3.28,0,2.3),.1)
    for y in (-.95,.95): c.box("Chrome",(.5,.3,.5),T(x*3.5,y,2.3),.08)
    c.cyl("Chrome",.17,2.1,T(x*3.68,0,2.3)@R(PI/2,"X"),14)
    for y in (-1,1):
        for z in (.75,5.05):
            c.box("Chrome",(.95,.95,.75),T(x*2.93,y*2.43,z),.24,2)
        c.box("Dark",(1.1,1.1,.4),T(x*2.3,y*1.8,.2),.1)
for x in (-1.6,0,1.6): c.box("Dark",(.5,4.2,.2),T(x,0,5.33),.07)
rare=c.done(("Shell","Dark","Chrome","Glow"))
# --- Epic: chamfered armour hull, plates with glowing seams, hex cores
c=Crate("Epic",24)
prof=[(-3.1,.5),(-2.5,.1),(2.5,.1),(3.1,.5),(3.1,3.6),(1.9,5.1),(-1.9,5.1),(-3.1,3.6)]
rot=R(PI/2,"Z")@R(PI/2,"X")
c.prism("Shell",[(x*.93,(y-2.6)*.93) for x,y in prof],5.9,T(0,0,2.75)@rot,.1); c.prism("Glow",[(x*.965,(y-2.6)*.965) for x,y in prof],4.9,T(0,0,2.75)@rot,0)
for x in (-2.05,0,2.05): c.prism("Plate",[(a*1.02,(b-2.6)*1.02) for a,b in prof],1.82,T(x,0,2.75)@rot,.14)
for x in (-1,1):
    c.prism("Dark",[(a*1.1,(b-2.6)*1.1) for a,b in prof],.62,T(x*3.12,0,2.85)@rot,.14)
    c.cyl("Dark",1.35,.3,T(x*3.5,0,2.8)@R(PI/2,"Y"),6); c.cyl("Glow",.92,.34,T(x*3.55,0,2.8)@R(PI/2,"Y"),6); c.cyl("Plate",.5,.42,T(x*3.6,0,2.8)@R(PI/2,"Y"),6)
    for y in (-1,1): c.box("Dark",(1.1,1.2,.6),T(x*2.3,y*2.5,.3),.12)
for y in (-1,1):
    f=R(0 if y<0 else PI,"Z"); c.cyl("Dark",1.25,.34,f@T(0,-3.2,2.1)@R(PI/2,"X"),6); c.cyl("Glow",.86,.38,f@T(0,-3.24,2.1)@R(PI/2,"X"),6); c.cyl("Plate",.46,.5,f@T(0,-3.26,2.1)@R(PI/2,"X"),6)
    for x in (-2.05,2.05):
        for z in (1.5,2.2,2.9): c.box("Dark",(1.1,.2,.22),T(x,y*3.18,z),.05)
c.box("Dark",(4.6,.9,.4),T(0,0,5.35),.12)
for x in (-1.5,0,1.5): c.box("Glow",(.9,.4,.44),T(x,0,5.38),.05)
epic=c.done(("Shell","Plate","Dark","Glow"))
# --- Legendary: black vault, gold frame, wheel lock
c=Crate("Legendary",36); B=6.2; h=5.0; z0=2.95
c.box("Shell",(B,B,h),T(0,0,z0),.14)
for sx in (-1,1):
    for sy in (-1,1):
        c.box("Gold",(.6,.6,h+.3),T(sx*(B/2-.08),sy*(B/2-.08),z0),.12); c.box("Gold",(1.05,1.05,.7),T(sx*(B/2-.1),sy*(B/2-.1),z0-h/2+.02),.16); c.box("Gold",(1.05,1.05,.7),T(sx*(B/2-.1),sy*(B/2-.1),z0+h/2-.02),.16); c.cyl("Dark",.42,.5,T(sx*(B/2-.2),sy*(B/2-.2),.22),12)
    for z in (-1,1):
        c.box("Gold",(B-.6,.5,.5),T(0,sx*(B/2-.06),z0+z*(h/2-.06)),.1); c.box("Gold",(.5,B-.6,.5),T(sx*(B/2-.06),0,z0+z*(h/2-.06)),.1)
for s in SIDES[::2]:
    f=s@T(0,-B/2,z0)@R(PI/2,"X")
    c.cyl("Dark",2.0,.36,f,36,None,.1); c.ring("Gold",1.98,.17,f@T(0,0,.16),36,8); c.ring("Glow",1.56,.07,f@T(0,0,.2),36,6); c.cyl("Shell",1.4,.5,f@T(0,0,.1),32,None,.12)
    for i in range(8): a=i/8*2*PI+PI/8; c.cyl("Gold",.15,.14,f@T(1.77*math.cos(a),1.77*math.sin(a),.2),10,None,.03)
    c.cyl("Gold",.42,.62,f@T(0,0,.36),20,None,.1); c.ring("Gold",.98,.11,f@T(0,0,.62),30,8)
    for i in range(5): a=i/5*2*PI+PI/2; c.cyl("Gold",.09,1.0,f@R(a,"Z")@T(.55,0,.6)@R(PI/2,"Y"),10,None,0); c.cyl("Gold",.17,.4,f@T(.98*math.cos(a),.98*math.sin(a),.8),12,.13,.04)
for s in SIDES[1::2]:
    for x in (-1,1): c.box("Dark",(2.2,.18,3.3),s@T(x*1.25,-B/2-.02,z0),.08)
    for x in (-2.35,-.12,.12,2.35):
        for z in (-1.35,1.35): c.cyl("Gold",.12,.14,s@T(x if abs(x)>1 else x*3.0,-B/2-.14,z0+z)@R(PI/2,"X"),10,None,.03)
top=z0+h/2; c.box("Dark",(4.4,4.4,.24),T(0,0,top+.08),.08); c.prism("Gold",[(1.35*math.cos(PI/2+i*PI/5)*(1 if i%2==0 else .45),1.35*math.sin(PI/2+i*PI/5)*(1 if i%2==0 else .45)) for i in range(10)],.26,T(0,0,top+.28),.05); c.ring("Gold",1.7,.09,T(0,0,top+.22),32,6)
leg=c.done(("Shell","Gold","Dark","Glow"))
# --- Mythic: frame burst open by crystal
c=Crate("Mythic",48); rnd=random.Random(11)
c.box("Frame",(6.4,6.4,1.1),T(0,0,.65),.18,2); c.box("Trim",(6.6,6.6,.26),T(0,0,1.15),.06)
for i,s in enumerate(SIDES):
    lean=[.16,.3,.12,.22][i]; m=s@T(-2.85,-2.85,1.2)@R(lean,"X")@R(-lean,"Y")
    c.box("Frame",(.75,.75,3.2),m@T(0,0,1.6),.14,2); c.box("Trim",(.9,.9,.4),m@T(0,0,3.1),.1); c.box("Trim",(.9,.9,.3),m@T(0,0,.4),.08)
    c.prism("Frame",[(-.36,0),(.36,0),(.36,.5),(.05,1.0),(-.1,.55),(-.36,.85)],.72,m@T(0,0,3.3)@R(PI/2,"X"),.06)
    c.box("Frame",(3.4,.3,.9),s@T(0,-3.28,.62),.1); c.cyl("Core",.3,.2,s@T(0,-3.42,.62)@R(PI/2,"X"),6,None,.03)
c.crystal("Core",1.35,5.6,T(0,0,.9),6,2,.4)
for i in range(9):
    a=i/9*2*PI+rnd.uniform(-.15,.15); t=rnd.uniform(.32,.62); c.crystal("Crystal",rnd.uniform(.55,.85),rnd.uniform(3.0,4.6),R(a,"Z")@T(.95,0,1.0)@R(t,"Y"),6,i+20)
for i in range(10):
    a=i/10*2*PI+rnd.uniform(-.2,.2); c.crystal("Crystal" if i%3 else "Core",rnd.uniform(.28,.42),rnd.uniform(1.2,2.0),R(a,"Z")@T(2.1,0,1.0)@R(rnd.uniform(.35,.8),"Y"),5,i+50)
myth=c.done(("Frame","Trim"))
# --- Calamity: cracked black stone round a red core, spikes, chains
c=Crate("Calamity",60); rnd=random.Random(7); n=3; S=6.0; hz=4.8
g={}
for i in range(n+1):
    for j in range(n+1):
        for k in range(n+1):
            jit=lambda a,m: 0 if a in (0,n) else rnd.uniform(-m,m)
            g[i,j,k]=V((-S/2+S*i/n+jit(i,.45),-S/2+S*j/n+jit(j,.45),.35+hz*k/n+jit(k,.38)))
c.box("Core",(S-.9,S-.9,hz-.7),T(0,0,.35+hz/2),0)
for i in range(n):
    for j in range(n):
        for k in range(n):
            if i==j==k==1: continue
            p=[g[i+a,j+b,k+d] for a,b,d in ((0,0,0),(1,0,0),(1,1,0),(0,1,0),(0,0,1),(1,0,1),(1,1,1),(0,1,1))]; m=sum(p,V())/8; out=(m-V((0,0,.35+hz/2)))*rnd.uniform(0,.07)
            b=bmesh.new(); vs=[b.verts.new(m+(q-m)*.93+out) for q in p]

            h_=bmesh.ops.convex_hull(b,input=b.verts); bmesh.ops.delete(b,geom=[g for g in h_["geom_interior"]+h_["geom_unused"] if isinstance(g,bmesh.types.BMVert)],context="VERTS"); bmesh.ops.dissolve_limit(b,angle_limit=.02,verts=b.verts,edges=b.edges)
            bmesh.ops.bevel(b,geom=b.edges[:],offset=.07,segments=1,affect="EDGES"); c.add("Stone",b)
for s in SIDES:
    for h2,a,l in ((.35+hz-.2,.85,1.9),(.6,2.0,1.2)): c.cyl("Spike",.42,l,s@T(-S/2+.15,-S/2+.15,h2)@R(PI/4,"Z")@R(-a,"Y")@T(0,0,l/2),5,.02,0)
def chain(path):
    pts=[]; tot=0; seg=[]
    for i in range(len(path)):
        a,b=V(path[i]),V(path[(i+1)%len(path)]); seg.append((a,b,(b-a).length)); tot+=(b-a).length
    n=int(round(tot/.62/2)*2); d=tot/n
    for i in range(n):
        t=i*d
        for a,b,l in seg:
            if t<=l: q=a+(b-a)*(t/l); dr=(b-a).normalized(); break
            t-=l
        up=V((0,0,1)) if abs(dr.z)<.9 else V((1,0,0)); side=dr.cross(up).normalized(); up=side.cross(dr); m=Matrix((dr,side,up)).transposed().to_4x4(); m.translation=q
        c.ring("Chain",.3,.095,m@R(PI/2*(i%2),"X"),10,5,(1.45,.95))
e=S/2+.24
def loop(ax):
    z1,z2,r=.12,.35+hz+.28,.55; P=[]
    for (x,z) in ((-e+r,z1),(e-r,z1),(e,z1+r),(e,z2-r),(e-r,z2),(-e+r,z2),(-e,z2-r),(-e,z1+r)): P.append((x,ax,z) if True else 0)
    return P
chain([(x,.0,z) for x,_,z in loop(0)]); chain([(.0,x,z) for x,_,z in loop(0)])
for s in SIDES[::2]: c.box("Spike",(1.7,.5,1.5),s@T(0,-e-.12,2.6),.14); c.ring("Chain",.5,.14,s@T(0,-e-.12,3.45)@R(PI/2,"X"),16,6); c.cyl("Core",.24,.2,s@T(0,-e-.38,2.7)@R(PI/2,"X"),12,None,.02); c.box("Core",(.2,.2,.5),s@T(0,-e-.34,2.4),.02)
cal=c.done(("Chain",))
print("TRIS")
for o in bpy.data.objects:
    if o.type=="MESH":
        bm=bmesh.new(); bm.from_mesh(o.data); bad=sum(1 for e in bm.edges if not e.is_manifold); print(o.name,len(o.data.polygons),"open",bad,"size",[round(x,2) for x in o.dimensions]); bm.free()
os.makedirs(OUT,exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=OUT+"/crates.blend")
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=OUT+"/supply_crates.glb",export_format="GLB",use_selection=True,export_apply=True,export_yup=True)
# pictures
sc=bpy.context.scene; sc.render.engine="BLENDER_WORKBENCH"; sh=sc.display.shading; sh.light="STUDIO"; sh.color_type="MATERIAL"; sh.show_cavity=True; sh.cavity_type="BOTH"; sh.show_shadows=True
sc.world=bpy.data.worlds.new("w"); sh.background_type="VIEWPORT"; sh.background_color=(.09,.1,.12)
cam=bpy.data.objects.new("cam",bpy.data.cameras.new("cam")); bpy.context.collection.objects.link(cam); sc.camera=cam; cam.data.lens=60
sc.render.resolution_x,sc.render.resolution_y=640,560; sc.render.image_settings.file_format="JPEG"
for i,nm in enumerate(("Common","Rare","Epic","Legendary","Mythic","Calamity")):
    for vn,off in (("a",V((9.5,-13,7.5))),("b",V((-3,16,3)))):
        t=V((i*12,0,2.9)); cam.location=t+off; cam.rotation_euler=(-off).to_track_quat("-Z","Y").to_euler()
        for o in bpy.data.objects:
            if o.type=="MESH": o.hide_render=not o.name.startswith(nm+"_")
        sc.render.filepath=f"{OUT}/shot_{i}_{vn}.jpg"; bpy.ops.render.render(write_still=True)
