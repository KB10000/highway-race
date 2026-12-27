# asm.py D [no<step>] : panels + details + cabin -> m44_test.blend (BMV M44)
import sys,time,traceback,pickle,glob,os
A=sys.argv[sys.argv.index("--")+1:]; D=A[0]; W=D+"/cache"
OUTB=next((a[4:] for a in A if a[:4]=="out="),"m44_test")
for f in("panelkit","common","panels"): exec(open(f"{D}/{f}.py").read())
bpy.ops.wm.read_factory_settings(use_empty=True)
def mat(n,c,m=0,r=.4,a=1):
    x=bpy.data.materials.new(n); x.use_nodes=True; b=x.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value=(*c,1); b.inputs["Metallic"].default_value=m; b.inputs["Roughness"].default_value=r; x.diffuse_color=(*c,a); x.metallic=m; x.roughness=r; return x
MT=dict(Body=mat("Body",(.55,.58,.62),.3,.28),Mirrors=mat("Mirrors",(.55,.58,.62),.3,.28),Glass=mat("Glass",(.08,.12,.16),.1,.05,.45),Trim=mat("Trim",(.05,.05,.055),0,.45),Carbon=mat("Carbon",(.075,.075,.082),.2,.25),Chrome=mat("Chrome",(.62,.63,.65),.6,.2),GrilleMesh=mat("GrilleMesh",(.030,.032,.038)),MirrorGlass=mat("MirrorGlass",(.42,.48,.54),.9,.06),
    Headlights=mat("Headlights",(.95,.96,.98)),Taillights=mat("Taillights",(.80,.03,.03)),TailLens=mat("TailLens",(.42,.012,.02),.1,.08),LampCover=mat("LampCover",(.30,.36,.42),.1,.05,.25),Wheels=mat("Wheels",(.03,.03,.034),0,.9),Rims=mat("Rims",(.20,.20,.21),.4,.4),Brakes=mat("Brakes",(.36,.36,.38),.5,.4),Calipers=mat("Calipers",(.65,.03,.03),.1,.35),Amber=mat("Amber",(.95,.42,.03),0,.2),
    Seats=mat("Seats",(.10,.10,.108),0,.65),DoorCards=mat("DoorCards",(.12,.12,.13),0,.75),Ambient=mat("Ambient",(.95,.12,.10),0,.3),Interior=mat("Interior",(.13,.13,.14),0,.8),InteriorTrim=mat("InteriorTrim",(.30,.31,.33),.5,.35),Screens=mat("Screens",(.01,.012,.016),0,.1),Shadow=mat("Shadow",(.018,.018,.02),0,.9),Accents=mat("Accents",(.62,.03,.03),0,.45))
ms={k:Mesh() for k in MT}; PD={}
TAGS=["rest"]; CUR=[0]      # every face remembers which step made it, so rigsplit.py can cut doors, hatch, wheel, pedals ... apart
def tag(name="rest"):
    for m in ms.values():
        t=m.__dict__.setdefault("t",[]); t+= [CUR[0]]*(len(m.f)-len(t))
    if name not in TAGS: TAGS.append(name)
    CUR[0]=TAGS.index(name)
def say(*a): print(*a,flush=True)
WHL=((-1.428,.3356),(1.428,.3356)); ARCH=.44
SEAMP=("hood","fender","doorF","doorR","quarter","roof","lidT","lidB","bumper_F","bumper_R","skirt")
def addpanel(n,d,m):      # painted skin; the folded return behind a shut line is dark, round a wheel it stays painted
    ns=2*d["nsurf"]
    if n not in SEAMP: b=len(m.v); m.v+=d["v"]; m.n+=d["n"]; m.f+=[tuple(i+b for i in t) for t in d["f"]]; return
    o=0; parts={0:([],[]),1:([],[])}
    for i,t in enumerate(d["f"]):
        c=np.mean([d["v"][j] for j in t],0); arch=min(math.hypot(abs(c[1])-1.428,c[2]-.3356),9)<ARCH
        k=int(i>=ns and not arch); parts[k][0].append(t); parts[k][1].extend(d["n"][o:o+len(t)]); o+=len(t)
    for k,M_ in ((0,m),(1,ms["Shadow"])):
        F,N=parts[k]; u=sorted({i for t in F for i in t}); mp={i:j for j,i in enumerate(u)}; b=len(M_.v); M_.v+=[d["v"][i] for i in u]; M_.n+=N; M_.f+=[tuple(mp[i]+b for i in t) for t in F]
for n in PANELS:
    if not os.path.exists(f"{W}/{n}.pkl"): say("skip",n); continue
    PD[n]=pickle.load(open(f"{W}/{n}.pkl","rb"))
if os.path.exists(D+"/fixpd.py"): exec(open(D+"/fixpd.py").read())
if "nosmooth" not in A: exec(open(D+"/smoothn.py").read()); smoothn([n for n in PD if PD[n]["part"]=="Body" and n!="hood"],R=.055,rounds=4,TH=4.0,SPLIT=9.,SOFT=()); smoothn(["diff"],R=.040,rounds=4,TH=4.0,SPLIT=12.,SOFT=()); smoothn(["hood"],R=.022,rounds=3,TH=3.0,SPLIT=7.,SOFT=())
if "noseams" not in A: exec(open(D+"/seams.py").read())
if 1:      # shade the diffuser along its length, so its few long triangles do not show; its crease stays
    d=PD["diff"]; v=np.array(d["v"],float); nn=np.array([tuple(x) for x in d["n"]],float); fs=d["f"][:d["nsurf"]]; S_=[];N_=[];W_=[]
    for f in fs:
        a,b,c=v[f[0]],v[f[1]],v[f[2]]; q=np.cross(b-a,c-a); l=np.linalg.norm(q)
        if l<1e-9 or q[1]/l<.55: continue
        m=max(1,int(l/2/4e-5)**.5); m=min(9,int(m)+1)
        for r in range(m):
            for s in range(m-r): u,w=(r+1/3)/m,(s+1/3)/m; S_.append(a+(b-a)*u+(c-a)*w); N_.append(q/l); W_.append(l/m/m)
    S_,N_,W_=map(np.array,(S_,N_,W_)); V_=[tuple(p) for p in v]; it=iter(range(len(nn))); A_=[[list(f),[nn[next(it)] for _ in f]] for f in d["f"]]; ns=ns0=d["nsurf"]
    for _ in range(14):      # split its long inner edges; an edge goes when it is the longest one of both its triangles
        E_={}; ln=lambda a,b:round(float(np.linalg.norm((np.array(V_[a])-V_[b])*(.55,1,1.6))),6); Lg=[]
        for q,(f,_n) in enumerate(A_[:ns]):
            e=[(ln(f[r],f[(r+1)%3]),r) for r in range(3)]; m=max(e)[0]; Lg.append(m)
            for l,r in e: E_.setdefault(tuple(sorted((f[r],f[(r+1)%3]))),[]).append((q,r,l))
        used=set(); add=[]; cut=0
        for (i,j),u in E_.items():
            if len(u)!=2 or u[0][2]<.024 or (V_[i][2]+V_[j][2])/2<.372 or any(l<Lg[q]-1e-5 or q in used for q,r,l in u): continue
            V_.append(tuple((np.array(V_[i])+V_[j])/2)); x=len(V_)-1; cut+=1
            for q,r,l in u:
                f,n_=A_[q]; used.add(q); r1,r2=(r+1)%3,(r+2)%3; h=np.array(n_[r])+n_[r1]; h=h/np.linalg.norm(h); add.append([[x,f[r1],f[r2]],[h,n_[r1],n_[r2]]]); A_[q]=[[f[r],x,f[r2]],[n_[r],h,n_[r2]]]
        A_[ns:ns]=add; ns+=len(add)
        if not cut: break
    d["v"]=[Vector(p) for p in V_] if isinstance(d["v"][0],Vector) else V_; d["f"]=[type(d["f"][0])(f) for f,_ in A_]; d["nsurf"]=ns; nn=np.array([n for _,q in A_ for n in q],float); v=np.array(V_,float); fs=d["f"][:ns]; say("diff faces now",ns); k=0; m_=0
    for f in fs:
        for i in f:
            p=v[i]; o=nn[k]
            if o[1]>.55 and abs(p[0])<.68 and p[2]>.33:
                g=W_*np.exp(-((S_[:,0]-p[0])/.075)**2/2-((S_[:,2]-p[2])/.010)**2/2); q=(N_*g[:,None]).sum(0); e=np.linalg.norm(q)
                if e>1e-12: nn[k]=q/e; m_+=1
            k+=1
    d["n"]=[tuple(x) for x in nn]; say("diff corners set",m_)
    B0=d["f"][ns:ns+ns0]; assert all(max(d["v"][i][0] for i in f)<1e-4 for f in B0),"diff: second half is not the mirror"      # the other half: exact mirror of this one
    VV=[tuple(p) for p in d["v"]]; mp={}
    for f in d["f"][:ns]:
        for i in f:
            if i not in mp:
                if abs(VV[i][0])<1e-6: mp[i]=i
                else: mp[i]=len(VV); VV.append((-VV[i][0],VV[i][1],VV[i][2]))
    tf=type(d["f"][0]); nl=[tuple(x) for x in nn]; H=[tf([mp[i] for i in f[::-1]]) for f in d["f"][:ns]]; Hn=[(-nl[3*q+r][0],nl[3*q+r][1],nl[3*q+r][2]) for q in range(ns) for r in (2,1,0)]
    d["f"]=list(d["f"][:ns])+H+list(d["f"][ns+ns0:]); d["n"]=nl[:3*ns]+Hn+nl[3*(ns+ns0):]; d["v"]=[Vector(p) for p in VV] if isinstance(d["v"][0],Vector) else VV
exec(open(D+"/mirrorn.py").read())
if os.path.exists(D+"/strip.py"): exec(open(D+"/strip.py").read())
if os.path.exists(D+"/doorcup.py"): exec(open(D+"/doorcup.py").read())
if "nofold" not in A: exec(open(D+"/fold.py").read())
for n in PD:
    b_=int(np.sum(~np.isfinite(np.array(PD[n]["n"],float)).all(1))); assert not b_,(n,b_)
for n in PD:
    if n not in("sail","sill1"): tag("p_"+n); addpanel(n,PD[n],ms[PD[n]["part"]])      # mirror triangle and black skirt are built by hand in side.py
for n,v,nv,f in globals().get("PATCH",[]): tag("p_"+n); ms["Body"].add(v,nv,f,False)
tag()
for f in("detkit","seamback","front","rear","side","wheels","under","cabin","extras","detail","orient"):
    if os.path.exists(f"{D}/{f}.py") and "no"+f not in A: tag("d_"+f); exec(open(f"{D}/{f}.py").read()); tag()
tot=0; L_=[]
for k,m in ms.items():
    if m.f: o_=m.obj(k,MT[k]); o_.data.attributes.new("tag","INT","FACE").data.foreach_set("value",m.t); tot+=m.ntri(); L_.append(f"{k} {m.ntri()}")
say(" | ".join(L_)); bpy.context.scene["tags"]=TAGS; say("TOTAL",tot); bpy.ops.wm.save_as_mainfile(filepath=f"{D}/{OUTB}.blend")
