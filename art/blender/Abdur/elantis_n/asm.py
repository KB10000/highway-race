# asm.py D [noseam] : panels + details + cabin -> elantis_test.blend
import sys,time,traceback,pickle,glob,os
A=sys.argv[sys.argv.index("--")+1:]; D=A[0]; W=D+"/cache"
for f in("panelkit","common","panels"): exec(open(f"{D}/{f}.py").read())
bpy.ops.wm.read_factory_settings(use_empty=True)
def mat(n,c,m=0,r=.4,a=1):
    x=bpy.data.materials.new(n); x.use_nodes=True; b=x.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value=(*c,1); b.inputs["Metallic"].default_value=m; b.inputs["Roughness"].default_value=r; x.diffuse_color=(*c,a); x.metallic=m; x.roughness=r; return x
MT=dict(Body=mat("Body",(.55,.58,.62),.3,.28),Roof=mat("Roof",(.55,.58,.62),.3,.28),Mirrors=mat("Mirrors",(.02,.02,.022),.1,.25),Glass=mat("Glass",(.08,.12,.16),.1,.05,.45),Trim=mat("Trim",(.05,.05,.055),0,.45),Chrome=mat("Chrome",(.62,.63,.65),.6,.2),GrilleMesh=mat("GrilleMesh",(.10,.10,.105)),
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
def belt(d):
    """drop the ragged lower fringe of the window surround: the belt strip covers that zone"""
    zb=lambda y:float(np.interp(y,[-.72,-.55,-.3,0,.3,.5,.8,1.0,1.1],[.8955,.915,.938,.9622,.9836,.9957,1.0108,1.0193,1.023])); F=[];N=[];o=0;ns=2*d["nsurf"]
    for i,t in enumerate(d["f"]):
        P=[d["v"][k] for k in t]; low=all(p[2]<zb(p[1])+.024 for p in P) and P[0][1]<1.08
        if not low: F.append(t); N+=d["n"][o:o+len(t)]
        o+=len(t)
    d["f"]=F; d["n"]=N
SEAMDARK=("hood","fender","doorF","doorR","frame","trunk")
def addpanel(n,d,m):
    ns=2*d["nsurf"]; b=len(m.v)
    if n not in SEAMDARK: m.v+=d["v"]; m.n+=d["n"]; m.f+=[tuple(i+b for i in t) for t in d["f"]]; return
    o=0; parts={0:([],[]),1:([],[])}
    for i,t in enumerate(d["f"]):
        c=np.mean([d["v"][j] for j in t],0); arch=min(math.hypot(abs(c[1])-1.36,c[2]-.327),9)<.42   # wheel openings keep a painted return, shut lines a dark one
        k=int(i>=ns and not arch and not(n=="trunk" and c[1]>2.0)); parts[k][0].append(t); parts[k][1].extend(d["n"][o:o+len(t)]); o+=len(t)
    for k,M_ in ((0,m),(1,ms["Trim"])):
        F,N=parts[k]; u=sorted({i for t in F for i in t}); mp={i:j for j,i in enumerate(u)}; b=len(M_.v); M_.v+=[d["v"][i] for i in u]; M_.n+=N; M_.f+=[tuple(mp[i]+b for i in t) for t in F]
for n in PANELS:
    if n in("dloF","dloR"): continue   # replaced by the win_* patches
    if not os.path.exists(f"{W}/{n}.pkl"): say("skip",n); continue
    PD[n]=pickle.load(open(f"{W}/{n}.pkl","rb"))
if "nosmooth" not in A: exec(open(D+"/smoothn.py").read()); smoothn([n for n in PD if PD[n]["part"]=="Body"],R=.13,rounds=6,TH=2.4); exec(open(D+"/decrinkle.py").read())
exec(open(D+"/lidfix.py").read())
exec(open(D+"/seams.py").read())
for n in PD: tag("p_"+n); addpanel(n,PD[n],ms[PD[n]["part"]])
tag()
if "seam" in A: exec(open(D+"/seamblend.py").read()); say("seamblend",*seamblend(ms["Body"],R=.03,DOT=.95))
WHL=((-1.36,.327),(1.36,.327))
for f in("detkit","details","wheels","cabin","extras","trimin","liner","unweave"):
    if os.path.exists(f"{D}/{f}.py") and "no"+f not in A: tag(f); exec(open(f"{D}/{f}.py").read()); tag()
tot=0
for k,m in ms.items():
    if m.f: o_=m.obj(k,MT[k]); o_.data.attributes.new("tag","INT","FACE").data.foreach_set("value",m.t); tot+=m.ntri(); say(k,m.ntri())
bpy.context.scene["tags"]=TAGS; say("\nTOTAL",tot); bpy.ops.wm.save_as_mainfile(filepath=D+"/elantis_test.blend")
