# rigsplit.py D [open] : s5_test.blend -> s5_rig.blend. Cuts the car into moving parts by face tag + island place. "open" also writes s5_open.blend (doors, boot, wheel turned) for checks.
import bpy,sys,math,collections,os
from mathutils import Matrix,Vector
A=sys.argv[sys.argv.index("--")+1:]; D=A[0]; bpy.ops.wm.open_mainfile(filepath=D+"/s5_test.blend"); T=list(bpy.context.scene["tags"]); ob=bpy.data.objects
YL=1.2502   # the roof lining parts here, behind it belongs to the lid
YF=-.762   # window frame and belt strip ahead of this stay on the car: they sit in front of the hinge
YC=.190    # the front card stops here so its rear edge clears the pillar
PIV=dict(Door_L=((.890,-.775,.60),(0,0,1)),Door_R=((-.890,-.775,.60),(0,0,1)),Hatch=((0,1.285,1.372),(1,0,0)),SteeringWheel=((.366,-.358,.874),(0,1,.50)))
OPEN=dict(Door=58,Hatch=56)
SMALL=dict(Shadow="Trim",Screens="Trim",Chrome="InteriorTrim",Headlights="Trim")
YS=lambda z:.2895+max(0,z-.956)*.27     # shut line between the two doors above the belt (leans with the pillar)
HM={"Body":"Hatch","Accents":"HatchAccent","Chrome":"HatchChrome","InteriorTrim":"HatchMetal","TailLens":"HatchLens","Interior":"HatchLining","Glass":"RearGlass"}
def side(b): return "L" if b[0][0]+b[0][1]>0 else "R"
def where(o,t,b):
    """(object, tag, island box) -> new mesh name"""
    cy=(b[1][0]+b[1][1])/2; s=side(b); w=b[0][1]-b[0][0]; cz=(b[2][0]+b[2][1])/2
    if t in("p_doorF","p_glassF","d_handle"): return {"Body":"Door_"+s,"Glass":"GlassDoor_"+s}.get(o,"DoorDark_"+s)
    if t in("p_doorR","d_handleR") and o=="Body": return "RearDoors"
    if t=="p_hood" and o=="Body": return "Bonnet"     # own mesh: Body alone would pass 20,000 triangles
    if t=="d_mirror" and o not in("Mirrors","MirrorGlass","Amber"):
        if "mlist" in A and s=="L": print("MIR",o,[tuple(round(q,3) for q in e) for e in b])
        if b[0][1]*(1 if s=="L" else -1)>.99 or -b[0][0]>.99: return "MirrorShell_"+s     # goes with the housing when it snaps off; arm and foot stay on the door
    if t in("d_mirror","d_mirrorglass"): return {"Mirrors":"Mirror_","MirrorGlass":"MirrorGlass_","Amber":"MirrorSignal_"}.get(o,"DoorDark_")+s
    if t in("p_dloT","d_doorside","d_quarter") and b[2][0]>.85 and b[1][1]<YF+.001: return o
    if t in("p_dloT","d_doorside","d_quarter") and cy<YS(cz) and b[1][1]<.45: return "DoorDark_"+s
    if t=="roofin" and o=="Interior" and w<.01 and b[2][0]>.90 and b[2][1]<1.0 and b[0][0]*b[0][1]>0 and max(abs(b[0][0]),abs(b[0][1]))>.76: return "DoorDark_"+s if cy<YC else o
    if t=="card":
        if cy>.25: return o
        if b[1][0]>YC-.001: return None      # card behind the swing line: the pillar covers it
        return {"DoorCards":"DoorTrim_","Interior":"DoorInner_","Ambient":"AmbientDoor_","Accents":"DoorAccent_"}.get(o,"DoorDetail_" if SMALL.get(o,o)=="InteriorTrim" else "DoorDark_")+s
    if t=="d_boot" and o=="Amber": return "HatchSignal_"+s
    if t=="d_boot" and o=="Taillights": return "BrakeLight3" if cy<1.6 else "HatchLight" if cz>.862 else "HatchBrake"
    if o=="Trim" and t=="p_trunk" and b[2][1]-b[2][0]<1e-4 and abs(cz-1.022)<1e-3: return None      # loose plates of plugs.py: the lid's inner frame closes that gap
    if t=="p_surB" or t in("p_hatchS","p_trunk","p_trunkP","p_tailI","p_tailIb","p_glassB","heating","d_boot"): return HM.get(o,"HatchDark")
    if t=="mirrorin" and o=="Interior": return None      # trim along the foot of the rear glass: the lid's inner frame (rigparts.py) does this now
    if t=="roofin" and w>.9 and b[1][0]>YL-.001: return "HatchLining"      # rear end of the roof lining sits on the lid
    if o=="Taillights" and t=="d_rear": return "RunningLights" if b[2][1]>.87 else "BrakeLights"
    if o=="Headlights" and t=="d_rear": return "ReverseLights"
    if o=="Amber": return "Indicator_"+s
    if o=="Headlights" and t=="d_headlamp": return "DRL"
    if o=="Screens" and t=="d_headlamp": return "HighBeam" if min(abs(b[0][0]),abs(b[0][1]))<.60 else "LowBeam"
    if t=="display" and o!="Trim" and (w<.15 or o in("Ambient","Accents")): return None      # painted dials: the live displays take over
    if t=="wheel" and o=="Accents" and b[2][1]<.95: return "NitroButton"
    if t=="shifter" and not(b[1][0]>-.335 and b[1][1]<-.245 and b[2][1]>.6085 and w<.06): return o      # plate, start button and dial stay on the console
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
    for p in me.polygons: G[f(K[p.vertices[0]])].append(p)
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
    if o=="Trim" and t=="p_hatchS": ps=[[(Vector((p.x-math.copysign(.003,p.x),p.y,p.z)) if abs(p.x)>.53 and 1.225<p.y<1.35 and p.z>1.225 else p,n) for p,n in q] for q in ps]      # hidden fold of the lid keeps clear of the frame
    if o=="Trim" and t=="p_doorF": ps=[[(p-Vector((0,0,.011)) if .762<abs(p.x)<.786 and -.780<p.y<-.764 and .914<p.z<.935 else p,n) for p,n in q] for q in ps]      # and the fold at the front window corner
    b=bx(ps)
    if t in("p_dloT","d_quarter") and b[1][0]<0 and b[1][1]>1: l,h=cut(ps,lambda p:p.y-YS(p.z)); return [q for q in (*cut(l,lambda p:p.y-YF),h) if q]      # window frame parts at the door shut line
    if t=="card" and b[1][0]<YC<b[1][1] and b[1][1]<.3: return [q for q in cut(ps,lambda p:p.y-YC) if q]
    if t=="roofin" and b[0][1]-b[0][0]<.01 and b[1][0]<YC<b[1][1] and b[2][1]<1.0: return [q for q in (cut(ps,lambda p:p.y-YC)[0],cut(ps,lambda p:p.y-YC-.012)[1]) if q]
    if t=="d_doorside" and b[2][0]>.90 and b[1][0]<YF<b[1][1]: return [q for q in cut(ps,lambda p:p.y-YF) if q]
    if t=="roofin" and b[0][1]-b[0][0]>.9 and b[1][0]<YL<b[1][1]: return [q for q in cut(ps,lambda p:p.y-YL) if q]
    if o=="Trim" and t in("p_fender","p_frame"):      # the dark strips behind the shut line would stand in the way of the opening door: the jamb closes the view there
        return [[p for p in ps if not (lambda c:abs(c.x)>.78 and -.905<c.y<-.735 and .232<c.z<.975)(sum((q[0] for q in p),Vector())/len(p))]]
    return [ps]
NEW=collections.defaultdict(lambda:[[],None]); FRAME={}; SRC={}
for o in [o for o in ob if o.type=="MESH"]:
    me=o.data; tg=me.attributes["tag"].data; cn=[n.vector.copy() for n in me.corner_normals]
    for g in islands(me):
        sub=collections.defaultdict(list)
        for p in g: sub[tg[p.index].value].append([(me.vertices[i].co.copy(),cn[l]) for i,l in zip(p.vertices,p.loop_indices)])
        for t,ps in sub.items():
            for q in pieces(o.name,T[t],ps):
                if not q: continue
                n=where(o.name,T[t],bx(q))
                if n and n.startswith("DoorDark") and T[t]=="p_dloT": FRAME.update({id(p):1 for p in q})
                if n: NEW[n][0]+=q; NEW[n][1]=NEW[n][1] or me.materials[0]
MATS={m.name:m for m in bpy.data.materials}
if os.path.exists(D+"/rigparts.py") and "bare" not in A: exec(open(D+"/rigparts.py").read())
for n in NEW:
    if "Dark" in n: NEW[n][1]=MATS["Trim"]
    elif "Metal" in n and n!="Metal" or "Detail" in n: NEW[n][1]=MATS["InteriorTrim"]
# The game seats the driver at the middle of Glass: a 2 mm speck hidden between roof and lining stretches its box back so the middle is y .02
NEW["Glass"][0].append([(Vector(c),Vector((0,0,1))) for c in ((.250,.9565,1.349),(.252,.9565,1.349),(.251,.9545,1.349))])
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
print("PART total",tot,"meshes",len(NEW)); bpy.ops.wm.save_as_mainfile(filepath=D+"/s5_rig.blend")
if "open" in A:
    def turn(names,p,ax,deg):
        M=Matrix.Translation(p)@Matrix.Rotation(math.radians(deg),4,Vector(ax).normalized())@Matrix.Translation(-Vector(p))
        for o in ob:
            if o.name in names: o.matrix_world=M
    for s,d in (("L",-OPEN["Door"]),("R",OPEN["Door"])): turn([o.name for o in ob if o.name.endswith("_"+s) and ("Door" in o.name or "Mirror" in o.name)],*PIV["Door_"+s],d)
    turn([o.name for o in ob if o.name.startswith("Hatch") or o.name in("RearGlass","BrakeLight3")],*PIV["Hatch"],OPEN["Hatch"])
    turn([o.name for o in ob if o.name.startswith("SteeringWheel")],*PIV["SteeringWheel"],90)
    bpy.ops.wm.save_as_mainfile(filepath=D+"/s5_open.blend")
