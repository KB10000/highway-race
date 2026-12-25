# rigsplit.py D [open] : elantis_test.blend -> elantis_rig.blend. Cuts the car into moving parts by face tag + island place. "open" also writes elantis_open.blend (doors, boot, wheel turned) for checks.
import bpy,sys,math,collections
from mathutils import Matrix,Vector
A=sys.argv[sys.argv.index("--")+1:]; D=A[0]; bpy.ops.wm.open_mainfile(filepath=D+"/elantis_test.blend"); T=list(bpy.context.scene["tags"]); ob=bpy.data.objects
YC=.186    # the card stops here so its rear edge clears the pillar
YB=.21      # shut line between the front and rear door
PIV=dict(Door_L=((.815,-.862,.60),(0,0,1)),Door_R=((-.815,-.862,.60),(0,0,1)),Hatch=((0,1.700,1.150),(1,0,0)),SteeringWheel=((.36,-.432,.893),(0,1,.47)))
SMALL=dict(Shadow="Trim",Screens="Trim",Chrome="InteriorTrim",Headlights="Trim")
def side(b): return "L" if b[0][0]+b[0][1]>0 else "R"
def where(o,t,b):
    """(object, tag, island box) -> new mesh name"""
    cy=(b[1][0]+b[1][1])/2; s=side(b); w=b[0][1]-b[0][0]; front=b[1][0]>-1.0 and cy<YB and b[1][1]<YB+.06; one=w<.6
    if t in("p_doorF","p_glassF"): return {"Body":"Door_"+s,"Glass":"GlassDoor_"+s}.get(o,"DoorDark_"+s)
    if t=="d_mirror" and one and b[1][0]>-.80 and b[1][1]<-.50: return {"Mirrors":"Mirror_"+s,"Chrome":"MirrorGlass_"+s}.get(o,"DoorDark_"+s)
    if t=="d_mirror" and o=="Trim" and b[1][0]<-.8 and b[1][1]<YB+.02: return "DoorDark_"+s
    if t=="d_mirror" and b[1][0]>-.93 and b[1][1]<-.4 and one: return "DoorDark_"+s
    if t=="details" and o=="Trim" and one and b[2][0]>.85 and ((b[1][0]<-.8 and b[1][1]<-.5) or (b[1][0]<-.55 and .2<b[1][1]<.32)): return "DoorDark_"+s   # window frame and sail
    if t=="d_repeater": return "MirrorSignal_"+s
    if t in("d_handle","d_doorside") and front and one: return {"Body":"Door_"+s,"Accents":"DoorAccent_"+s}.get(o,"DoorDark_"+s)
    if t=="card" and front and one and b[1][0]>YC-.001: return None      # card behind the swing line: the pillar covers it
    if t=="card" and front and one and b[1][0]>-.80 and cy>-.68:
        return {"DoorCards":"DoorTrim_","Interior":"DoorInner_","Ambient":"AmbientDoor_","Accents":"DoorAccent_"}.get(o,"DoorDetail_" if SMALL.get(o,o)=="InteriorTrim" else "DoorDark_")+s
    if t in("p_trunk","p_trunkP","d_boot","d_bootunder","d_spoiler") or (t=="d_badge" and cy>0): return "Hatch" if o=="Body" else "HatchAccent" if o=="Accents" else "HatchDark"
    if t=="heating" or t=="p_glassB": return "RearGlass" if o=="Glass" else o
    if t=="details" and cy>1.7:
        if o=="Taillights" and w>1: return "HatchLight"
        if o=="LampCover" and s and abs(b[0][0]+b[0][1])/2<.56: return "HatchLens"
        if o in("Trim","Chrome") and b[2][0]>.74 and b[0][0]>-.59 and b[0][1]<.59: return "HatchDark" if o=="Trim" else "HatchChrome"
        if o=="Taillights" and b[2][0]>.7: return "Indicator_"+s if b[2][1]<.85 else "BrakeLights" if b[2][1]<.89 else "RunningLights"
        if o=="Taillights": return "ReverseLights" if w<.2 else "RearFog"
    if o=="Headlights" and t in("d_headlamp","lampin"): return "DRL" if t=="lampin" or w>.1 else "LowBeam" if max(abs(b[0][0]),abs(b[0][1]))>.68 else "HighBeam"
    if t=="trimin" and o=="Shadow" and b[2][1]>.80 and b[1][0]>2.1: return None     # was only there to close the slit; the lid now has an inside
    if t=="display" and o!="Trim" and not(o=="Screens" and w>.3): return None      # painted dials: the live displays take over
    if t=="brake3" and o=="Taillights": return "BrakeLight3"
    if t in("shifter","handbrake") and b[2][1]-b[2][0]<.005 and w>.03: return "Trim"      # flat surround stays on the console
    if t=="wheel" and o=="Accents" and b[0][1]<.30 and b[2][1]<.84: return "NitroButton"
    if t in("wheel","shifter","handbrake"):
        n=dict(wheel="SteeringWheel",shifter="Shifter",handbrake="Handbrake")[t]; k={"Interior":"","Accents":"Accent","InteriorTrim":"Metal","Chrome":"Metal"}.get(o,"Dark"); return n+k
    if t in("pedalC","pedalB","pedalT"): return dict(pedalC="PedalClutch",pedalB="PedalBrake",pedalT="PedalThrottle")[t]+("" if o=="InteriorTrim" else "Dark")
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
def cut(ps,ax,at):
    """split polygons along a plane: (below, above)"""
    lo,hi=[],[]
    for p in ps:
        d=[q[0][ax]-at for q in p]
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
    if t=="d_mirror" and o=="Trim" and b[1][0]<-.80 and b[1][1]>1: return [q for q in cut(ps,1,YB+.004) if q]         # belt strip ends at the door shut line
    if t=="card" and b[1][0]>-.80 and YC+.002<b[1][1]<YB+.06 and b[0][1]-b[0][0]<.6: return [q for q in cut(ps,1,YC) if q]
    if t=="details" and o in("Trim","Chrome","TailLens") and b[1][1]>2.1 and b[1][0]>1.8 and b[2][0]>.74 and b[0][0]<-.6 and b[0][1]>.6:   # tail lamp bar: the middle belongs to the lid
        l,r=cut(ps,0,-.585); m,r=cut(r,0,.585); return [q for q in(l,m,r) if q]
    if t=="details" and o in("Trim","Chrome") and b[1][0]>1.8 and b[2][0]>.74 and b[0][1]-b[0][0]<.6 and min(abs(b[0][0]),abs(b[0][1]))<.56 and b[1][1]>2.15:
        s=1 if b[0][1]>0 else -1; return [q for q in cut(ps,0,.585*s) if q]
    if t=="details" and o=="Taillights" and b[2][0]>.7 and b[0][1]-b[0][0]<1:                                            # side lamp: running light on top, brake in the middle, signal at the foot
        l,m=cut(ps,2,.838); m,h=cut(m,2,.884); return [q for q in(l,m,h) if q]
    return [ps]
NEW=collections.defaultdict(lambda:[[],None]); FRAME={}; SRC={}
for o in [o for o in ob if o.type=="MESH"]:
    me=o.data; tg=me.attributes["tag"].data; cn=[n.vector.copy() for n in me.corner_normals]
    for g in islands(me):
        sub=collections.defaultdict(list)
        for p in g: sub[tg[p.index].value].append([(me.vertices[i].co.copy(),cn[l]) for i,l in zip(p.vertices,p.loop_indices)])
        for t,ps in sub.items():
            if T[t]=='p_cowl': SRC.setdefault('p_cowl',[]).extend(ps)
            for q in pieces(o.name,T[t],ps):
                n=where(o.name,T[t],bx(q))
                if n and n.startswith("DoorDark") and o.name=="Trim" and T[t]=="details": FRAME.update({id(p):1 for p in q})
                if n: NEW[n][0]+=q; NEW[n][1]=NEW[n][1] or me.materials[0]
COWL=[q[0] for ps in SRC.get('p_cowl',[]) for q in ps]
MATS={m.name:m for m in bpy.data.materials}
exec(open(D+"/rigparts.py").read())
for n in NEW:
    if "Dark" in n: NEW[n][1]=MATS["Trim"]
    elif "Metal" in n or "Detail" in n: NEW[n][1]=MATS["InteriorTrim"]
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
print("PART total",tot,"meshes",len(NEW)); bpy.ops.wm.save_as_mainfile(filepath=D+"/elantis_rig.blend")
if "open" in A:
    def turn(names,p,ax,deg):
        M=Matrix.Translation(p)@Matrix.Rotation(math.radians(deg),4,Vector(ax).normalized())@Matrix.Translation(-Vector(p))
        for o in ob:
            if o.name in names: o.matrix_world=M
    for s,d in (("L",-58),("R",58)): turn([o.name for o in ob if o.name.endswith("_"+s) and ("Door" in o.name or "Mirror" in o.name)],*PIV["Door_"+s],d)
    turn([o.name for o in ob if o.name.startswith("Hatch")],*PIV["Hatch"],62)
    turn([o.name for o in ob if o.name.startswith("SteeringWheel")],*PIV["SteeringWheel"],90)
    bpy.ops.wm.save_as_mainfile(filepath=D+"/elantis_open.blend")
