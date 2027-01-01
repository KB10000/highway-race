# asm.py D [noseam] : panels + details + cabin -> s5_test.blend
import sys,time,traceback,pickle,glob,os
A=sys.argv[sys.argv.index("--")+1:]; D=A[0]; W=D+"/cache"
for f in("panelkit","common","panels"): exec(open(f"{D}/{f}.py").read())
bpy.ops.wm.read_factory_settings(use_empty=True)
def mat(n,c,m=0,r=.4,a=1):
    x=bpy.data.materials.new(n); x.use_nodes=True; b=x.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value=(*c,1); b.inputs["Metallic"].default_value=m; b.inputs["Roughness"].default_value=r; x.diffuse_color=(*c,a); x.metallic=m; x.roughness=r; return x
MT=dict(Body=mat("Body",(.55,.58,.62),.3,.28),Roof=mat("Roof",(.55,.58,.62),.3,.28),Mirrors=mat("Mirrors",(.55,.58,.62),.3,.28),Glass=mat("Glass",(.08,.12,.16),.1,.05,.45),Trim=mat("Trim",(.05,.05,.055),0,.45),Chrome=mat("Chrome",(.62,.63,.65),.6,.2),GrilleMesh=mat("GrilleMesh",(.030,.032,.038)),MirrorGlass=mat("MirrorGlass",(.42,.48,.54),.9,.06),Diffuser=mat("Diffuser",(.055,.055,.06),0,.5),
    Headlights=mat("Headlights",(.95,.96,.98)),Taillights=mat("Taillights",(.80,.03,.03)),TailLens=mat("TailLens",(.42,.012,.02),.1,.08),LampCover=mat("LampCover",(.30,.36,.42),.1,.05,.25),Wheels=mat("Wheels",(.03,.03,.034),0,.9),Rims=mat("Rims",(.20,.20,.21),.4,.4),Brakes=mat("Brakes",(.36,.36,.38),.5,.4),Calipers=mat("Calipers",(.65,.03,.03),.1,.35),Amber=mat("Amber",(.95,.42,.03),0,.2),
    Seats=mat("Seats",(.10,.10,.108),0,.65),DoorCards=mat("DoorCards",(.12,.12,.13),0,.75),Ambient=mat("Ambient",(.95,.12,.10),0,.3),Interior=mat("Interior",(.13,.13,.14),0,.8),InteriorTrim=mat("InteriorTrim",(.30,.31,.33),.5,.35),Screens=mat("Screens",(.01,.012,.016),0,.1),Shadow=mat("Shadow",(.018,.018,.02),0,.9),Accents=mat("Accents",(.62,.03,.03),0,.45))
ms={k:Mesh() for k in MT}; PD={}
# every face remembers which step made it (tag), so rigsplit.py can cut doors, boot, wheel, pedals ... apart
TAGS=["rest"]; CUR=[0]
def tag(name="rest"):
    for m in ms.values():
        t=m.__dict__.setdefault("t",[]); t+= [CUR[0]]*(len(m.f)-len(t))
    if name not in TAGS: TAGS.append(name)
    CUR[0]=TAGS.index(name)
def say(*a): print(*a,flush=True)
SEAMDARK=("hood","fender","doorF","doorR","frame","trunk","trunkP","hatchS")
def addpanel(n,d,m):
    ns=2*d["nsurf"]; b=len(m.v)
    if n not in SEAMDARK: m.v+=d["v"]; m.n+=d["n"]; m.f+=[tuple(i+b for i in t) for t in d["f"]]; return
    o=0; parts={0:([],[]),1:([],[])}
    for i,t in enumerate(d["f"]):
        c=np.mean([d["v"][j] for j in t],0); arch=min(math.hypot(abs(c[1])-1.4125,c[2]-.352),9)<.42   # wheel openings keep a painted return, shut lines a dark one
        k=int(i>=ns and not arch and not(n=="trunk" and c[1]>2.0)); parts[k][0].append(t); parts[k][1].extend(d["n"][o:o+len(t)]); o+=len(t)
    for k,M_ in ((0,m),(1,ms["Trim"])):
        F,N=parts[k]; u=sorted({i for t in F for i in t}); mp={i:j for j,i in enumerate(u)}; b=len(M_.v); M_.v+=[d["v"][i] for i in u]; M_.n+=N; M_.f+=[tuple(mp[i]+b for i in t) for t in F]
for n in PANELS:
    if not os.path.exists(f"{W}/{n}.pkl"): say("skip",n); continue
    PD[n]=pickle.load(open(f"{W}/{n}.pkl","rb"))
if "nosmooth" not in A: exec(open(D+"/smoothn.py").read()); smoothn([n for n in PD if PD[n]["part"]=="Body"],R=.13,rounds=6,TH=2.4)
exec(open(D+"/seams.py").read())
exec(open(D+"/band.py").read())
PD["bumperR"]["v"]=[(p[0],p[1],.4825) if abs(p[0])<1e-4 and abs(p[2]-.4785)<1e-3 else p for p in PD["bumperR"]["v"]]     # one stray point on the crease
exec(open(D+"/chincalm.py").read())
exec(open(D+"/chin.py").read())
exec(open(D+"/shoulder.py").read())
exec(open(D+"/softn.py").read())
def dropfaces(n,bad):   # remove single triangles of a panel
    d=PD[n]; o=0; F=[];N=[];ns=0
    for i,t in enumerate(d["f"]):
        c=np.mean([d["v"][j] for j in t],0); nn=d["n"][o:o+len(t)]; o+=len(t)
        if bad(c): continue
        F.append(t); N+=list(nn); ns+=i<2*d["nsurf"]
    say("dropped",n,len(d["f"])-len(F)); d["f"]=F; d["n"]=N; d["nsurf"]=ns//2
dropfaces("dloT",lambda c:c[2]<1.0 and .03<c[1]<.205+max(0,c[2]-.97)*.8)   # pointed foot in front of the centre pillar
for n in ("tailOb","tailIb"):   # keep the dark backing of the lamps inside the lens outline
    zc=.834; PD[n]["v"]=[(p[0],p[1],zc+(p[2]-zc)*(.86 if p[2]<zc else .95)) for p in PD[n]["v"]]
exec(open(D+"/lampfold.py").read())
exec(open(D+"/headfold.py").read())
exec(open(D+"/doorcrease.py").read())
exec(open(D+"/corner2.py").read())
exec(open(D+"/handledish.py").read())
exec(open(D+"/centrefix.py").read())
k_=[i for i,p in enumerate(PD["bumperF"]["v"]) if math.dist((abs(p[0]),p[1],p[2]),(.802,-2.027,.454))<.003]; say("intake peak",[tuple(np.round(PD["bumperF"]["v"][i],4)) for i in k_])
for i in k_: p=PD["bumperF"]["v"][i]; PD["bumperF"]["v"][i]=(p[0],p[1],p[2]-.005)     # upper outer corner of the side intake less pointed
exec(open(D+"/icorner.py").read())
exec(open(D+"/cornerbits.py").read())
exec(open(D+"/creasekit.py").read())
exec(open(D+"/glasslap.py").read())
for n in PD:     # shading must be real numbers everywhere
    b_=int(np.sum(~np.isfinite(np.array(PD[n]["n"],float)).all(1))); say("bad normals",n,b_) if b_ else None
    assert not b_,(n,b_)
for n,k_ in (("tailIb",.005),("tailOb",.004)): PD[n]["v"]=[(p[0]-math.copysign(k_*.4,p[0]),p[1]-k_,p[2]) for p in PD[n]["v"]]     # backing a little further behind the lens
exec(open(D+"/tidy.py").read()); tidy_panels()
for n in PD: tag("p_"+n); addpanel(n,PD[n],ms[PD[n]["part"]])
tag()
if "seam" in A: exec(open(D+"/seamblend.py").read()); say("seamblend",*seamblend(ms["Body"],R=.03,DOT=.95))
WHL=((-1.4125,.352),(1.4125,.352))
for f in("detkit","details","front","rear","side","quarter","wheels","cabin","extras","bed","underlens","trimin","liner","unweave"):
    if os.path.exists(f"{D}/{f}.py") and "no"+f not in A: tag(f); exec(open(f"{D}/{f}.py").read()); tag(); f=="bed" and tidy_seam()
seam_back(); exec(open(D+"/plugs.py").read()); keep_size()
tot=0
for k,m in ms.items():
    if m.f: o_=m.obj(k,MT[k]); o_.data.attributes.new("tag","INT","FACE").data.foreach_set("value",m.t); tot+=m.ntri(); say(k,m.ntri())
bpy.context.scene["tags"]=TAGS; say("\nTOTAL",tot); bpy.ops.wm.save_as_mainfile(filepath=D+"/s5_test.blend")
