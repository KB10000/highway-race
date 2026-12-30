# rigsplit.py D [open] : p992_test.blend -> p992_rig.blend. Cuts the car into moving parts by face tag + island place. "open" also writes p992_open.blend (doors, front boot, wheel turned) for checks.
import bpy,sys,math,collections,os
from mathutils import Matrix,Vector
A=sys.argv[sys.argv.index("--")+1:]; D=A[0]; bpy.ops.wm.open_mainfile(filepath=D+"/p992_test.blend"); T=list(bpy.context.scene["tags"]); ob=bpy.data.objects
PIV=dict(Door_L=((.882,-.712,.60),(0,0,1)),Door_R=((-.882,-.712,.60),(0,0,1)),Hatch=((0,-.745,.885),(1,0,0)),SteeringWheel=((.3395,-.2285,.7625),(0,.965,.2623)))      # Hatch = the front boot
OPEN=dict(Door=58,Hatch=-50)
SMALL=dict(Shadow="Trim",Screens="Trim",Chrome="InteriorTrim",Headlights="Trim")
HM={"Body":"Hatch","Accents":"HatchAccent","Chrome":"HatchChrome","InteriorTrim":"HatchMetal"}
DOORT=("p_door","p_glass_D","d_beltF","d_handleF")
ipl=lambda x,X,Y: Y[0] if x<=X[0] else Y[-1] if x>=X[-1] else next(Y[i]+(Y[i+1]-Y[i])*(x-X[i])/(X[i+1]-X[i]) for i in range(len(X)-1) if X[i]<=x<=X[i+1])
def side(b): return "L" if b[0][0]+b[0][1]>0 else "R"
def where(o,t,b):
    """(object, tag, island box) -> new mesh name"""
    s=side(b); ax=max(abs(b[0][0]),abs(b[0][1])); cz=(b[2][0]+b[2][1])/2; cy=(b[1][0]+b[1][1])/2
    if t in DOORT: return {"Body":"Door_"+s,"Glass":"GlassDoor_"+s}.get(o,"DoorDark_"+s)
    if t=="d_mirror" and o not in("Mirrors","MirrorGlass","Amber"):
        if "mlist" in A and s=="L": print("MIR",o,[tuple(round(q,3) for q in e) for e in b])
        if ax>.97: return "MirrorShell_"+s     # goes with the housing when it snaps off; arm and foot stay on the door
    if t in("d_mirror","d_mirrorglass"): return {"Mirrors":"Mirror_","MirrorGlass":"MirrorGlass_","Amber":"MirrorSignal_"}.get(o,"DoorDark_")+s
    if t in("cardF","cardE"): return {"DoorCards":"DoorTrim_","Interior":"DoorInner_","Ambient":"AmbientDoor_","Accents":"DoorAccent_"}.get(o,"DoorDetail_" if SMALL.get(o,o)=="InteriorTrim" else "DoorDark_")+s
    if t in("p_hood","d_crest"): return HM.get(o,"HatchDark")
    if t=="hoodin": return HM.get(o,"HatchInner")
    if o=="Headlights": return "ReverseLights" if t=="d_reverse" else "LowBeam" if .66<cz<.74 and b[2][1]-b[2][0]>.03 else "DRL"
    if o=="Chrome" and t=="d_front" and cz>.6: return "HighBeam"      # the two bars above and below the projector
    if t=="d_brake": return "BrakeLights"
    if t=="d_signal": return "RearSignal_"+s      # looks like the brake light until it blinks amber
    if t=="p_refl": return "TailLens"
    if o=="Taillights": return "BrakeLight3" if cz>.90 else "RunningLights"
    if o=="Amber": return "Indicator_"+s
    if t=="display" and o in("Ambient","Accents"): return None      # painted dials: the live displays take over
    if t=="wheel" and o=="Accents": return "NitroButton"
    if t in("wheel","shifter"):
        n=dict(wheel="SteeringWheel",shifter="Shifter")[t]; k={"Interior":"","Accents":"Accent","InteriorTrim":"Metal","Chrome":"Metal"}.get(o,"Dark"); return n+k
    if t in("pedalB","pedalT"): return dict(pedalB="PedalBrake",pedalT="PedalThrottle")[t]+("" if o=="InteriorTrim" else "Dark")
    if o in("Trim","Carbon") and t in("d_rear","p_diffuser","p_vent_R"): return "Diffuser"
    if o=="Trim" and t=="hatchin": return "TrimFront"      # keeps Trim under the 20,000 triangle limit of one mesh
    if o=="Body" and t in("p_deck","d_wing","d_rear"): return "RearDeck"      # same for Body; painted like it
    if o in("Trim","Carbon") and (t in("d_front","p_frame","p_lip","p_drlT")): return "TrimFront"
    if t=="d_wheels" and o=="Chrome": return "Rims"
    if o=="Glass" and t in("p_glass_Q","p_hatch"): return "GlassRear"      # side windows behind the doors and the rear window; the windscreen stays "Glass" (the part that cracks)
    if o=="Glass" and t in("d_front","d_rear"): return "Screens"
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
    b=bx(ps); C=lambda p:sum((q[0] for q in p),Vector())/len(p)
    if (o=="Shadow" and t in("p_fender","d_top","p_quarter")) or (o=="Trim" and t in("floor","p_wborder")):      # hidden returns out of the front door's path
        if o=="Shadow": ps=[p for p in ps if not(C(p).z>.852 and -.68<C(p).y<-.44 and abs(C(p).x)>.66 and min(over(q[0]) for q in p)<.0035)]      # at the pillar foot they would come up through the joint: the door brings its own dark edge
        for p in ps:
            for q in p: clear(q[0])
    if t=="p_hood" and o=="Shadow":      # shallower return along the rear edge: it dips when the bonnet opens
        for p in ps:
            for q in p:
                if q[0].y>-1.04: k=min(_hl,key=lambda c:(c.x-abs(q[0].x))**2+(c.y-q[0].y)**2); q[0].z=max(q[0].z,k.z-(.0012 if .44<abs(q[0].x)<.58 or abs(q[0].x)>.64 else .0055))
    if o=="Shadow" and t in("p_hood","p_fender"): ps=[p for p in ps if not(abs(C(p).x)>.635 and -.80<C(p).y<-.70 and C(p).z>.80)]      # at the pointed rear corner of the bonnet they would grind on each other
    if t in("p_pillar","roofin") and b[2][0]<.93 and max(abs(b[0][0]),abs(b[0][1]))>.70:      # window seal along the belt goes with the door
        far=[p for p in ps if abs(C(p).x)<.69]; ps=[p for p in ps if abs(C(p).x)>=.69]
        th=lambda q:q.z-ZB(q.y)-ipl(q.y,[-.478,-.400],[.004,.0165])
        a,ps=cut(ps,lambda q:q.y+.478); ps,c_=cut(ps,lambda q:q.y-.530); lo,hi=cut(ps,th); f_,a=cut(a,lambda q:q.y+.60); l2,h2=cut(a,th); lo+=cut(l2,lambda q:q.y+.522)[1]; far+=f_+h2+c_
        if lo: BELT.add(id(lo[0]))
        return [lo,far+hi]
    return [ps]
import pickle
_dl=[Vector([float(c) for c in p]) for p in max(pickle.load(open(D+"/cache/door.pkl","rb"))["loops"],key=len)]; _hl=[Vector([float(c) for c in p]) for p in max(pickle.load(open(D+'/cache/hood.pkl','rb'))['loops'],key=len)]; _dc=sum(_dl,Vector())/len(_dl); _dn=[]
for i,p in enumerate(_dl):
    v=_dl[(i+1)%len(_dl)]-_dl[i-1]; v=Vector((0,v.z,-v.y)).normalized(); _dn.append(v if v.dot(p-_dc)>0 else -v)
def over(q):
    a=Vector((abs(q.x),q.y,q.z)); i=min(range(len(_dl)),key=lambda k:(_dl[k].yz-a.yz).length); return (a-_dl[i]).dot(_dn[i])
def clear(q,g=.0045):
    """moves a hidden point that reaches over the front edge of the door to g outside of it"""
    if abs(q.x)<.70 or not(-.74<q.y<-.45) or q.z<.26: return
    if q.z>.86: g=.009
    a=Vector((abs(q.x),q.y,q.z)); i=min(range(len(_dl)),key=lambda k:(_dl[k].yz-a.yz).length); e=(a-_dl[i]).dot(_dn[i])
    if -.045<e<g and (_dn[i].y<-.2 or q.y<-.49): q.y+=_dn[i].y*(g-e); q.z+=_dn[i].z*(g-e)
_db=sorted((float(p[1]),float(p[2])) for p in max(pickle.load(open(D+"/cache/door.pkl","rb"))["loops"],key=len) if p[2]>.872); ZB=lambda y:ipl(y,[a for a,_ in _db],[b for _,b in _db])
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
# The game seats the driver at the middle of Glass: a 2 mm speck hidden inside the rear seat back stretches its box back so the middle is y .065
_g=[q[0].y for p in NEW["Glass"][0] for q in p]; YS_=.13-min(_g); print("SPECK y",round(YS_,3))
NEW["Glass"][0].append([(Vector(c),Vector((0,0,1))) for c in ((.300,YS_,.890),(.302,YS_,.890),(.301,YS_-.002,.890))])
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
print("PART total",tot,"meshes",len(NEW)); bpy.ops.wm.save_as_mainfile(filepath=D+"/p992_rig.blend")
if "open" in A:
    def turn(names,p,ax,deg):
        M=Matrix.Translation(p)@Matrix.Rotation(math.radians(deg),4,Vector(ax).normalized())@Matrix.Translation(-Vector(p))
        for o in ob:
            if o.name in names: o.matrix_world=M
    for s,d in (("L",-OPEN["Door"]),("R",OPEN["Door"])): turn([o.name for o in ob if o.name.endswith("_"+s) and ("Door" in o.name or "Mirror" in o.name)],*PIV["Door_"+s],d)
    turn([o.name for o in ob if o.name.startswith("Hatch")],*PIV["Hatch"],OPEN["Hatch"])
    turn([o.name for o in ob if o.name.startswith("SteeringWheel") or o.name=="NitroButton"],*PIV["SteeringWheel"],90)
    bpy.ops.wm.save_as_mainfile(filepath=D+"/p992_open.blend")
