# asm.py D [no<step>] : panels + details + cabin -> p992_test.blend (Porshe 992)
import sys,time,traceback,pickle,glob,os
A=sys.argv[sys.argv.index("--")+1:]; D=A[0]; W=D+"/cache"
OUTB=next((a[4:] for a in A if a[:4]=="out="),"p992_test")
for f in("panelkit","common","panels"): exec(open(f"{D}/{f}.py").read())
bpy.ops.wm.read_factory_settings(use_empty=True)
def mat(n,c,m=0,r=.4,a=1):
    x=bpy.data.materials.new(n); x.use_nodes=True; b=x.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value=(*c,1); b.inputs["Metallic"].default_value=m; b.inputs["Roughness"].default_value=r; x.diffuse_color=(*c,a); x.metallic=m; x.roughness=r; return x
MT=dict(Body=mat("Body",(.55,.58,.62),.3,.28),Mirrors=mat("Mirrors",(.55,.58,.62),.3,.28),Glass=mat("Glass",(.08,.12,.16),.1,.05,.45),Trim=mat("Trim",(.05,.05,.055),0,.45),Carbon=mat("Carbon",(.075,.075,.082),.2,.25),Chrome=mat("Chrome",(.62,.63,.65),.6,.2),GrilleMesh=mat("GrilleMesh",(.030,.032,.038)),MirrorGlass=mat("MirrorGlass",(.42,.48,.54),.9,.06),
    Headlights=mat("Headlights",(.95,.96,.98)),Taillights=mat("Taillights",(.80,.03,.03)),TailLens=mat("TailLens",(.42,.012,.02),.1,.08),LampCover=mat("LampCover",(.30,.36,.42),.1,.05,.25),Wheels=mat("Wheels",(.03,.03,.034),0,.9),Rims=mat("Rims",(.20,.20,.21),.4,.4),Brakes=mat("Brakes",(.36,.36,.38),.5,.4),Calipers=mat("Calipers",(.80,.58,.02),.1,.35),CaliperMetal=mat("CaliperMetal",(.12,.12,.13),.5,.4),Amber=mat("Amber",(.95,.42,.03),0,.2),
    Seats=mat("Seats",(.10,.10,.108),0,.65),DoorCards=mat("DoorCards",(.12,.12,.13),0,.75),Ambient=mat("Ambient",(.95,.12,.10),0,.3),Interior=mat("Interior",(.13,.13,.14),0,.8),InteriorTrim=mat("InteriorTrim",(.30,.31,.33),.5,.35),Screens=mat("Screens",(.01,.012,.016),0,.1),Shadow=mat("Shadow",(.018,.018,.02),0,.9),Accents=mat("Accents",(.62,.03,.03),0,.45))
ms={k:Mesh() for k in MT}; PD={}
TAGS=["rest"]; CUR=[0]      # every face remembers which step made it, so rigsplit.py can cut doors, hatch, wheel, pedals ... apart
def tag(name="rest"):
    for m in ms.values():
        t=m.__dict__.setdefault("t",[]); t+= [CUR[0]]*(len(m.f)-len(t))
    if name not in TAGS: TAGS.append(name)
    CUR[0]=TAGS.index(name)
def say(*a): print(*a,flush=True)
WHL=((-1.225,.3445),(1.225,.363)); ARCH=.435
SEAMP=("hood","fender","door","quarter","roof","deck","bumper_F","bumper_R")
def addpanel(n,d,m):      # painted skin; the folded return behind a shut line is dark, round a wheel it stays painted
    ns=2*d["nsurf"]
    if n not in SEAMP: b=len(m.v); m.v+=d["v"]; m.n+=d["n"]; m.f+=[tuple(i+b for i in t) for t in d["f"]]; return
    o=0; parts={0:([],[]),1:([],[])}
    for i,t in enumerate(d["f"]):
        c=np.mean([d["v"][j] for j in t],0); arch=min(math.hypot(abs(c[1])-1.225,c[2]-.354),9)<ARCH
        k=int(i>=ns and not arch); parts[k][0].append(t); parts[k][1].extend(d["n"][o:o+len(t)]); o+=len(t)
    for k,M_ in ((0,m),(1,ms["Shadow"])):
        F,N=parts[k]; u=sorted({i for t in F for i in t}); mp={i:j for j,i in enumerate(u)}; b=len(M_.v); M_.v+=[d["v"][i] for i in u]; M_.n+=N; M_.f+=[tuple(mp[i]+b for i in t) for t in F]
for n in PANELS:
    if n in ("drl","lampB","wing","brake3"): continue      # light bars and wing are built by hand in front.py, rear.py
    if not os.path.exists(f"{W}/{n}.pkl"): say("skip",n); continue
    PD[n]=pickle.load(open(f"{W}/{n}.pkl","rb"))
if os.path.exists(D+"/fixpd.py"): exec(open(D+"/fixpd.py").read())
if "nosmooth" not in A: exec(open(D+"/smoothn.py").read()); smoothn([n for n in PD if PD[n]["part"]=="Body" and n!="hood"],R=.055,rounds=4,TH=4.0,SPLIT=9.,SOFT=()); smoothn(["diffuser","vent_R","frame"],R=.030,rounds=4,TH=4.0,SPLIT=12.,SOFT=()); smoothn(["hood"],R=.022,rounds=3,TH=3.0,SPLIT=7.,SOFT=())
if "noseams" not in A: exec(open(D+"/seams.py").read())
exec(open(D+"/mirrorn.py").read())
if os.path.exists(D+"/strip.py"): exec(open(D+"/strip.py").read())
if os.path.exists(D+"/doorcup.py"): exec(open(D+"/doorcup.py").read())
if "nofold" not in A and os.path.exists(D+"/fold.py"): exec(open(D+"/fold.py").read())
for n in PD:
    b_=int(np.sum(~np.isfinite(np.array(PD[n]["n"],float)).all(1))); assert not b_,(n,b_)
for n in PD:
    if n=="scoop": continue      # bowl built by hand in side.py
    tag("p_"+n); addpanel(n,PD[n],ms[PD[n]["part"]])      # mirror triangle and black skirt are built by hand in side.py
for n,v,nv,f in globals().get("PATCH",[]): tag("p_"+n); ms["Body"].add(v,nv,f,False)
tag()
NOF={a for a in A}      # A is overwritten by a later file
for f in("detkit","seamback","front","rear","side","wheels","under","cabin","frunk","extras","detail","orient"):
    if os.path.exists(f"{D}/{f}.py") and "no"+f not in NOF: tag("d_"+f); exec(open(f"{D}/{f}.py").read()); tag()
tot=0; L_=[]
for k,m in ms.items():
    if m.f: o_=m.obj(k,MT[k]); o_.data.attributes.new("tag","INT","FACE").data.foreach_set("value",m.t); tot+=m.ntri(); L_.append(f"{k} {m.ntri()}")
say(" | ".join(L_)); bpy.context.scene["tags"]=TAGS; say("TOTAL",tot); bpy.ops.wm.save_as_mainfile(filepath=f"{D}/{OUTB}.blend")
