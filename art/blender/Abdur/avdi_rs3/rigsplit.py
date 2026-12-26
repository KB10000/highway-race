# rigsplit.py D [open] : rs3_test.blend -> rs3_rig.blend. Cuts the car into moving parts by face tag + island place. "open" also writes rs3_open.blend (doors, boot, wheel turned) for checks.
import bpy,sys,math,collections,os
from mathutils import Matrix,Vector
A=sys.argv[sys.argv.index("--")+1:]; D=A[0]; bpy.ops.wm.open_mainfile(filepath=D+"/rs3_test.blend"); T=list(bpy.context.scene["tags"]); ob=bpy.data.objects
YL=1.2502   # the roof lining parts here, behind it belongs to the lid
YF=-.762   # window frame and belt strip ahead of this stay on the car: they sit in front of the hinge
YC=.190    # the front card stops here so its rear edge clears the pillar
PIV=dict(Door_L=((.876,-.806,.60),(0,0,1)),Door_R=((-.876,-.806,.60),(0,0,1)),Hatch=((0,1.600,1.090),(1,0,0)),SteeringWheel=((.352,-.358,.874),(0,1,.50)))
OPEN=dict(Door=58,Hatch=68)
SMALL=dict(Shadow="Trim",Screens="Trim",Chrome="InteriorTrim",Headlights="Trim")
YS=lambda z:.258+max(0,z-.956)*.193     # shut line between the two doors above the belt (leans with the pillar)
HM={"Body":"Hatch","Accents":"HatchAccent","Chrome":"HatchChrome","InteriorTrim":"HatchMetal","TailLens":"HatchLens","Interior":"HatchLining","Glass":"RearGlass"}
def side(b): return "L" if b[0][0]+b[0][1]>0 else "R"
def where(o,t,b):
    """(object, tag, island box) -> new mesh name"""
    cy=(b[1][0]+b[1][1])/2; s=side(b); w=b[0][1]-b[0][0]; cz=(b[2][0]+b[2][1])/2
    if t in("p_doorF","p_dloF","p_glassF","d_handle"): return {"Body":"Door_"+s,"Glass":"GlassDoor_"+s}.get(o,"DoorDark_"+s)
    if t in("p_doorR","d_handleR") and o=="Body": return "RearDoors"
    if t=="d_mirror" and o not in("Mirrors","MirrorGlass","Amber"):
        if "mlist" in A and s=="L": print("MIR",o,[tuple(round(q,3) for q in e) for e in b])
        if b[0][1]*(1 if s=="L" else -1)>.969 or -b[0][0]>.969: return "MirrorShell_"+s     # goes with the housing when it snaps off; arm and foot stay on the door
    if t in("d_mirror","d_mirrorglass"): return {"Mirrors":"Mirror_","MirrorGlass":"MirrorGlass_","Amber":"MirrorSignal_"}.get(o,"DoorDark_")+s
    if t=="roofin" and o=="Interior" and w<.09 and b[2][0]>.87 and b[2][1]<1.0 and b[0][0]*b[0][1]>0 and max(abs(b[0][0]),abs(b[0][1]))>.74: return "DoorDark_"+s if cy<YC else o
    if t=="card":
        if cy>.25: return o
        if b[1][0]>YC-.001: return None      # card behind the swing line: the pillar covers it
        return {"DoorCards":"DoorTrim_","Interior":"DoorInner_","Ambient":"AmbientDoor_","Accents":"DoorAccent_"}.get(o,"DoorDetail_" if SMALL.get(o,o)=="InteriorTrim" else "DoorDark_")+s
    if t=="d_boot" and o=="Amber": return "HatchSignal_"+s
    if t=="d_top" and o=="Taillights": return "BrakeLight3"
    if t=="p_glassB": return "RearGlass"
    if t=="d_boot" and o=="Headlights": return "HatchReverse"
    if t=="d_boot" and o=="Taillights": return "HatchLight" if cz>.862 else "HatchBrake"
    if t in("p_trunk","p_trunkM","p_trunkP","p_tailI","p_tailIb","d_boot"): return HM.get(o,"HatchDark")
    if o=="Taillights" and t=="d_rear": return "RunningLights" if b[2][1]>.87 else "BrakeLights"
    if o=="Headlights" and t=="d_rear": return "ReverseLights"
    if o=="Amber": return "Indicator_"+s
    if o=="Headlights" and t=="d_headlamp": return "DRL"
    if o=="Screens" and t=="d_headlamp": return "HighBeam" if min(abs(b[0][0]),abs(b[0][1]))<.60 else "LowBeam"
    if t=="display" and o!="Trim" and (w<.15 or o in("Ambient","Accents")): return None      # painted dials: the live displays take over
    if t=="wheel" and o=="Accents" and b[2][1]<.95: return "NitroButton"
    if t in("wheel","shifter"):
        n=dict(wheel="SteeringWheel",shifter="Shifter")[t]; k={"Interior":"","Accents":"Accent","InteriorTrim":"Metal","Chrome":"Metal"}.get(o,"Dark"); return n+k
    if t in("pedalB","pedalT"): return dict(pedalB="PedalBrake",pedalT="PedalThrottle")[t]+("" if o=="InteriorTrim" else "Dark")
    if o=="Roof": return "Body"
    if o=="Glass" and abs(b[0][0]+b[0][1])>.2: return "GlassRear"      # side windows behind the doors; windscreen and roof glass stay "Glass" (the part that cracks)
    return o
def islands(me):
    par={}
    def f(a):
        while par.setdefault(a,a)!=a: par[a]=par[par[a]]; a=par[a]
        return a
    K=[tuple(round(c,4) for c in v.co) for v in me.vertices]
    for p in me.polygons:
        for i in p.vertices[1:]: par[f(K[i])]=f(K[p.vertices[0]])
    G=collections.defaultdict(list)
    for p in me.polygons:
        if all(abs(K[i][0])<1e-4 for i in p.vertices): continue      # paper-thin flap standing on the centre line
        G[f(K[p.vertices[0]])].append(p)
    return G.values()
def cut(ps,f):
    """split polygons where f(point) changes sign: (below, above)"""
    lo,hi=[],[]
    for p in ps:
        d=[f(q[0]) for q in p]
        if max(d)<=1e-5: lo.append(p); continue
        if min(d)>=-1e-5: hi.append(p); continue
        L,H=[],[]
        for i in range(len(p)):
            q,r,dq,dr=p[i],p[(i+1)%len(p)],d[i],d[(i+1)%len(p)]
            if dq<=0: L.append(q)
            if dq>=0: H.append(q)
            if dq*dr<0: t=dq/(dq-dr); m=(q[0].lerp(r[0],t),q[1].lerp(r[1],t).normalized()); L.append(m); H.append(m)
        if len(L)>2: lo.append(L)
        if len(H)>2: hi.append(H)
    return lo,hi
def bx(ps):
    P=[q[0] for p in ps for q in p]; return [(min(v[k] for v in P),max(v[k] for v in P)) for k in range(3)]
def pieces(o,t,ps):
    """cuts before naming"""
    b=bx(ps)
    if t=="card" and b[1][0]<YC<b[1][1] and b[1][1]<.3: return [q for q in cut(ps,lambda p:p.y-YC) if q]
    if t=="roofin" and b[0][1]-b[0][0]<.09 and b[0][0]*b[0][1]>0 and max(abs(b[0][0]),abs(b[0][1]))>.74 and b[2][0]>.87 and b[1][0]<YC<b[1][1] and b[2][1]<1.0: return [q for q in (cut(ps,lambda p:p.y-YC)[0],cut(ps,lambda p:p.y-YC-.012)[1]) if q]
    if o in("Trim","Shadow") and t in("p_fender","p_frame"):      # dark strips behind the shut line would stand in the way of the opening door: the jamb closes the view there
        C=lambda p:sum((q[0] for q in p),Vector())/len(p)
        ps=[p for p in ps if not (lambda c:abs(c.x)>.72 and -.945<c.y<-.76 and .205<c.z<.985)(C(p))]
        if o=="Shadow": ps=[p for p in ps if not (lambda c:abs(c.x)>.80 and -.95<c.y<.205 and c.z<.262)(C(p))]      # strip under the door: the sill step covers it
        belt=[p for p in ps if (lambda c:abs(c.x)>.70 and -.80<c.y<.252 and .84<c.z<.985 and o=="Shadow")(C(p))]; k={id(p) for p in belt}; BELT.update(k)
        return [q for q in (belt,[p for p in ps if id(p) not in k]) if q]
    if t=="p_tailIb": return [[[(Vector((max(-.574,min(.574,p.x)),p.y,p.z)),n) for p,n in q] for q in ps]]
    return [ps]
BELT=set(); NEW=collections.defaultdict(lambda:[[],None]); FRAME={}; SRC={}
for o in [o for o in ob if o.type=="MESH"]:
    me=o.data; tg=me.attributes["tag"].data; cn=[n.vector.copy() for n in me.corner_normals]
    for g in islands(me):
        sub=collections.defaultdict(list)
        for p in g: sub[tg[p.index].value].append([(me.vertices[i].co.copy(),cn[l]) for i,l in zip(p.vertices,p.loop_indices)])
        for t,ps in sub.items():
            for q in pieces(o.name,T[t],ps):
                if not q: continue
                n=where(o.name,T[t],bx(q)) if id(q[0]) not in BELT else 'DoorDark_'+side(bx(q))
                if n and n.startswith("DoorDark") and T[t]=="p_dloF": FRAME.update({id(p):1 for p in q})
                if n: NEW[n][0]+=q; NEW[n][1]=NEW[n][1] or me.materials[0]
MATS={m.name:m for m in bpy.data.materials}
if os.path.exists(D+"/rigparts.py") and "bare" not in A: exec(open(D+"/rigparts.py").read())
for n in NEW:
    if "Dark" in n: NEW[n][1]=MATS["Trim"]
    elif "Metal" in n and n!="Metal" or "Detail" in n: NEW[n][1]=MATS["InteriorTrim"]
# The game seats the driver at the middle of Glass: a 2 mm speck hidden between roof and lining stretches its box back so the middle is y .02
NEW["Glass"][0].append([(Vector(c),Vector((0,0,1))) for c in ((.250,.991,1.3545),(.252,.991,1.3545),(.251,.989,1.3545))])
for o in [o for o in ob if o.type=="MESH"]: bpy.data.objects.remove(o,do_unlink=True)
tot=0
for n,(ps,mt) in sorted(NEW.items()):
    V=[];F=[];N=[];mp={};seen=set()
    for p in ps:
        f=[]; nn=[]
        for co,no in p:
            k=tuple(round(c,6) for c in co)
            if k not in mp: mp[k]=len(V); V.append(tuple(co))
            if mp[k] not in f: f.append(mp[k]); nn.append(no)
        if len(f)>2 and frozenset(f) not in seen: seen.add(frozenset(f)); F.append(f); N+=nn
    me=bpy.data.meshes.new(n); me.from_pydata(V,[],F); me.polygons.foreach_set("use_smooth",[True]*len(me.polygons)); me.update()
    if len(N)==len(me.loops): me.normals_split_custom_set(N)
    else: print("PART normals lost",n,len(N),len(me.loops))
    me.materials.append(mt); o=bpy.data.objects.new(n,me); bpy.context.scene.collection.objects.link(o)
    k=sum(len(f)-2 for f in F); tot+=k; print("PART",n,k)
print("PART total",tot,"meshes",len(NEW)); bpy.ops.wm.save_as_mainfile(filepath=D+"/rs3_rig.blend")
if "open" in A:
    def turn(names,p,ax,deg):
        M=Matrix.Translation(p)@Matrix.Rotation(math.radians(deg),4,Vector(ax).normalized())@Matrix.Translation(-Vector(p))
        for o in ob:
            if o.name in names: o.matrix_world=M
    for s,d in (("L",-OPEN["Door"]),("R",OPEN["Door"])): turn([o.name for o in ob if o.name.endswith("_"+s) and ("Door" in o.name or "Mirror" in o.name)],*PIV["Door_"+s],d)
    turn([o.name for o in ob if o.name.startswith("Hatch") ],*PIV["Hatch"],OPEN["Hatch"])
    turn([o.name for o in ob if o.name.startswith("SteeringWheel")],*PIV["SteeringWheel"],90)
    bpy.ops.wm.save_as_mainfile(filepath=D+"/rs3_open.blend")
