# rigsplit.py D [open] : m44_test.blend -> m44_rig.blend. Cuts the car into moving parts by face tag + island place. "open" also writes m44_open.blend (doors, boot, wheel turned) for checks.
import bpy,sys,math,collections,os
from mathutils import Matrix,Vector
A=sys.argv[sys.argv.index("--")+1:]; D=A[0]; bpy.ops.wm.open_mainfile(filepath=D+"/m44_test.blend"); T=list(bpy.context.scene["tags"]); ob=bpy.data.objects
PIV=dict(Door_L=((.880,-.735,.60),(0,0,1)),Door_R=((-.880,-.735,.60),(0,0,1)),Hatch=((0,1.327,1.334),(1,0,0)),SteeringWheel=((.390,-.272,.837),(0,.933,.36)))
OPEN=dict(Door=58,Hatch=54)
SMALL=dict(Shadow="Trim",Screens="Trim",Chrome="InteriorTrim",Headlights="Trim")
HM={"Body":"Hatch","Accents":"HatchAccent","Chrome":"HatchChrome","InteriorTrim":"HatchMetal","TailLens":"HatchLens","Interior":"HatchLining","Glass":"RearGlass","Headlights":"HatchMetal"}
UPZ=lambda x:.830
ipl=lambda x,X,Y: Y[0] if x<=X[0] else Y[-1] if x>=X[-1] else next(Y[i]+(Y[i+1]-Y[i])*(x-X[i])/(X[i+1]-X[i]) for i in range(len(X)-1) if X[i]<=x<=X[i+1])
def side(b): return "L" if b[0][0]+b[0][1]>0 else "R"
def where(o,t,b):
    if o=="Brakes" and t=="under": return "InteriorTrim"      # exhaust pipes and box: the export throws away what is left in Brakes
    """(object, tag, island box) -> new mesh name"""
    cy=(b[1][0]+b[1][1])/2; s=side(b); w=b[0][1]-b[0][0]; cz=(b[2][0]+b[2][1])/2
    ax=max(abs(b[0][0]),abs(b[0][1]))
    if t in("p_doorF","p_glassF","p_beltF","p_sail","d_handleF"): return {"Body":"Door_"+s,"Glass":"GlassDoor_"+s}.get(o,"DoorDark_"+s)
    if t in("p_doorR","d_handleR") and o=="Body": return "RearDoors"
    if t=="d_mirror" and o not in("Mirrors","MirrorGlass","Amber"):
        if "mlist" in A and s=="L": print("MIR",o,[tuple(round(q,3) for q in e) for e in b])
        if ax>.99: return "MirrorShell_"+s     # goes with the housing when it snaps off; arm and foot stay on the door
    if t in("d_mirror","d_mirrorglass"): return {"Mirrors":"Mirror_","MirrorGlass":"MirrorGlass_","Amber":"MirrorSignal_"}.get(o,"DoorDark_")+s
    if t=="cardF": return {"DoorCards":"DoorTrim_","Interior":"DoorInner_","Ambient":"AmbientDoor_","Accents":"DoorAccent_"}.get(o,"DoorDetail_" if SMALL.get(o,o)=="InteriorTrim" else "DoorDark_")+s
    if t=="d_top" and o=="Taillights": return "BrakeLight3"
    if t=="p_rearglass": return "RearGlass"
    if t=="d_reverse": return "HatchReverse"
    if t=="d_brake": return "HatchBrake" if ax<.61 else "BrakeLights"
    if t=="d_tail" and ax<.612: return "HatchLight" if o=="Taillights" else "HatchDark"
    if t in("p_lidT","p_lidB","p_lamp_I","d_boot") or (t=="d_rear" and o=="Trim" and cz>1.0): return HM.get(o,"HatchDark")
    if t=="d_tail" and o=="Taillights": return "RunningLights"
    if o=="Amber": return "Indicator_"+s
    if o=="Headlights": return {"d_drl":"DRL","d_low":"LowBeam","d_high":"HighBeam"}[t]
    if t=="display" and o in("Ambient","Accents"): return None      # painted dials: the live displays take over
    if t=="wheel" and o=="Accents" and b[2][1]<.95: return "NitroButton"
    if t in("wheel","shifter"):
        n=dict(wheel="SteeringWheel",shifter="Shifter")[t]; k={"Interior":"","Accents":"Accent","InteriorTrim":"Metal","Chrome":"Metal"}.get(o,"Dark"); return n+k
    if t in("pedalB","pedalT"): return dict(pedalB="PedalBrake",pedalT="PedalThrottle")[t]+("" if o=="InteriorTrim" else "Dark")
    if o=="Trim" and t in("d_rear","under","p_diff","p_airR"): return "Diffuser"
    if o=="Trim" and t in("d_front","d_headlamp","d_low","d_high","d_drl"): return "TrimFront"
    if t=="d_wheels" and o=="Chrome": return "Rims"
    if o=="Roof": return "Body"
    if o=="Glass" and t in("p_glassR","p_glassQ"): return "GlassRear"      # side windows behind the doors; windscreen and roof glass stay "Glass" (the part that cracks)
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
    C=lambda p:sum((q[0] for q in p),Vector())/len(p)
    if o=="Shadow" and t=="rest": return []      # the post behind the door gap: the jamb takes its place
    if o=="Shadow" and t=="p_doorR": ps=[p for p in ps if not any(q[0].y<EDR(q[0].z)-.0012 for q in p)]      # strips that reach into the front door's path
    if o=="Shadow" and t=="p_doorF": ps=[p for p in ps if not any(q[0].y<EFF(q[0].z)-.0012 for q in p)]      # and strips that stand out ahead of the front door
    if o=="Shadow" and t in("p_roof","p_quarter","p_rearglass","rest","d_seamback"): ps=[p for p in ps if not(sum(q[0].y for q in p)/len(p)>1.29 and sum(q[0].z for q in p)/len(p)>1.04 and RGD(p)<.028)]      # the lid gutter takes over here
    if o=="Shadow" and t in("p_fender","p_quarter"): ps=[p for p in ps if not (lambda c:abs(c.x)>.70 and -.80<c.y<.372 and .270<c.z<.985)(C(p))]
    if o=="Shadow" and t in("p_quarter","p_bumper_R","d_rear","p_roof","p_lamp_R"): ps=[p for p in ps if not (lambda c:abs(c.x)<ipl(c.z,[.64,.80,.95,1.06,1.30],[.505,.575,.612,.640,.590]) and 1.34<c.y<2.395 and c.z>.640 and not(t=="p_roof" and c.y<1.352))(C(p))]
    return [ps]
import pickle
_dr=max(pickle.load(open(D+"/cache/doorR.pkl","rb"))["loops"],key=len); _dr=sorted([(float(p[2]),float(p[1])) for p in _dr if p[1]<.42 and .31<p[2]<.965]); EDR=lambda z:ipl(z,[a for a,_ in _dr],[b for _,b in _dr])
_df=max(pickle.load(open(D+"/cache/doorF.pkl","rb"))["loops"],key=len); _df=sorted([(float(p[2]),float(p[1])) for p in _df if p[1]<-.60 and .30<p[2]<.93]); EFF=lambda z:ipl(z,[a for a,_ in _df],[b for _,b in _df])
_rg=[Vector([abs(float(p[0])),float(p[1]),float(p[2])]) for p in max(pickle.load(open(D+"/cache/rearglass.pkl","rb"))["loops"],key=len)]
def RGD(p): c=sum((q[0] for q in p),Vector())/len(p); c.x=abs(c.x); return min((c-g).length for g in _rg)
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
                if n and n.startswith("DoorDark") and T[t]=="p_dframe": FRAME.update({id(p):1 for p in q})
                if n: NEW[n][0]+=q; NEW[n][1]=NEW[n][1] or me.materials[0]
MATS={m.name:m for m in bpy.data.materials}
if os.path.exists(D+"/rigparts.py") and "bare" not in A: exec(open(D+"/rigparts.py").read())
for n in NEW:
    if "Dark" in n: NEW[n][1]=MATS["Trim"]
    elif "Metal" in n or "Detail" in n: NEW[n][1]=MATS["InteriorTrim"]
# The game seats the driver at the middle of Glass: a 2 mm speck hidden between roof and lining stretches its box back so the middle is y .065
_g=[q[0].y for p in NEW["Glass"][0] for q in p]; YS_=.13-min(_g); _h=min((q[0].z for p in NEW["Body"][0] for q in p if abs(q[0].x-.25)<.05 and abs(q[0].y-YS_)<.05),default=1.31); print("SPECK y",round(YS_,3),"roof",round(_h,3))
NEW["Glass"][0].append([(Vector(c),Vector((0,0,1))) for c in ((.250,YS_,_h-.0070),(.252,YS_,_h-.0070),(.251,YS_-.002,_h-.0070))])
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
print("PART total",tot,"meshes",len(NEW)); bpy.ops.wm.save_as_mainfile(filepath=D+"/m44_rig.blend")
if "open" in A:
    def turn(names,p,ax,deg):
        M=Matrix.Translation(p)@Matrix.Rotation(math.radians(deg),4,Vector(ax).normalized())@Matrix.Translation(-Vector(p))
        for o in ob:
            if o.name in names: o.matrix_world=M
    for s,d in (("L",-OPEN["Door"]),("R",OPEN["Door"])): turn([o.name for o in ob if o.name.endswith("_"+s) and ("Door" in o.name or "Mirror" in o.name)],*PIV["Door_"+s],d)
    turn([o.name for o in ob if o.name.startswith("Hatch") or o.name in("RearGlass","BrakeLight3")],*PIV["Hatch"],OPEN["Hatch"])
    turn([o.name for o in ob if o.name.startswith("SteeringWheel")],*PIV["SteeringWheel"],90)
    bpy.ops.wm.save_as_mainfile(filepath=D+"/m44_open.blend")
