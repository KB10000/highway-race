# build.py D job|panel... : fit the measured sheets and cut the panels (cached in cache/*.pkl)
import sys,time,traceback,pickle,os
D,*G=sys.argv[sys.argv.index("--")+1:]; W=D+"/cache"; t0=time.time()
for f in("panelkit","field","common","panels"): exec(open(f"{D}/{f}.py").read())
names=json.load(open(W+"/labels.json")); NERR=.05; S={}; fld={}; bad=0
def sc_(ch):
    if ch not in S: S[ch]=Scan(W,ch,names); creases(S[ch])
    return S[ch]
def solve(g):
    mem,o=FIELDS[g]; o=dict(o); sc=sc_(PANELS[mem[0]][1]); good=np.zeros(sc.L.shape,bool); dom=good.copy()
    for n in mem:
        _,_,mf,po=PANELS[n]; m=mf(sc); fl=po["fill"](sc) if "fill" in po else np.zeros_like(m); dom|=m|(fl&dil(m,4)); gm=m&ero(m,o.get("edge",4))&~fl
        gy,gx=np.gradient(inpaint(np.where(m&~fl,sc.r,np.nan),~(m&~fl)&dil(m,3),0)); gm&=~(np.nan_to_num(np.hypot(gx,gy)/sc.h,nan=9)>o.get("steep",2.2)); good|=gm
    rw=o.pop("rows",None); o.pop("edge",0); o.pop("steep",0); nk=o.pop("nrm"); dom=clean(dom,3,50,4000)
    F,n,a,b,c=fitfield(sc.r,good,dom,sc.h,it=1500,crm=sc.CM,**o); o.update(nk); F2,n2,a2,b2,c2=fitfield(sc.r,good,dom,sc.h,it=1500,crm=sc.CM,**o)
    print(f"{g:9} it={n},{n2} dev50={a:.2f} dev95={b:.2f} max={c:.1f}mm | nrm sheet dev50={a2:.2f} dev95={b2:.2f} {time.time()-t0:.0f}s",flush=True)
    if rw:   # a band with one even section: every row becomes a smooth even curve across the car
        j1,j0=(int(len(sc.v)-1-q) for q in rw); Q={}
        for j in range(j0,j1+1):
            k=good[j]&(sc.u<.62)
            if k.sum()<60: continue
            u=sc.u[k]; y=sc.r[j][k]; A=np.stack([u**0,u**2,u**4,u**6],1); w=np.ones(len(u))
            for _ in range(12): c=np.linalg.lstsq(A*w[:,None],y*w,rcond=None)[0]; e=y-A@c; w=1/(1+(e/.0015)**2)
            Q[j]=c
        js=np.array(sorted(Q)); C=np.array([Q[j] for j in js]); B=np.stack([sc.u**0,sc.u**2,sc.u**4,sc.u**6],1); T_=np.array([np.interp(np.arange(j0,j1+1),js,(C@B.T)[:,i]) for i in range(len(sc.u))]).T
        for _ in range(14): T_[1:-1]=.25*T_[:-2]+.5*T_[1:-1]+.25*T_[2:]
        for FF in (F,F2): m_=np.isfinite(FF[j0:j1+1]); FF[j0:j1+1]=np.where(m_,T_,FF[j0:j1+1])
        print("   band rows",len(js),"of",j1-j0+1)
    np.savez(f"{W}/field_{g}.npz",F=F.astype(np.float32),F2=F2.astype(np.float32)); [fld.__setitem__(x,(F,F2)) for x in mem]
todo=[y for x in G for y in JOBS.get(x,[x])]; todo2=[]
for x in todo:
    if x[0]=="=": solve(x[1:])
    elif x in FIELDS and len(FIELDS[x][0])>1: solve(x); todo2+=FIELDS[x][0]
    else:
        g=next((k for k,v in FIELDS.items() if x in v[0]),None)
        if g and os.path.exists(f"{W}/field_{g}.npz"): z=np.load(f"{W}/field_{g}.npz"); fld[x]=(z["F"].astype(float),z["F2"].astype(float))
        elif g: solve(g)
        todo2.append(x)
for n in todo2:
    try:
        part,ch,mf,o=PANELS[n]; o=dict(o); sc=sc_(ch)
        if "fill" in o: o["fill"]=o["fill"](sc)
        if n in fld: o["field"],o["fieldn"]=fld[n]; o["own"]=True
        o["creases"]=sc.CL
        if n in RIDGE: o["ridge"]=[np.stack([sc.u[0]+L[:,0]*sc.h,sc.v[0]+L[:,1]*sc.h],1) for L in sc.CL]
        err=o.pop("err"); maxt=o.pop("maxt"); lift=o.pop("lift",0.); fl=o.pop("flange",.012); p=Patch(sc,mf(sc)|(o["fill"] if "fill" in o and n in("doorF","doorR") and False else False),**o); M=Mesh(); emit(M,p,err,maxt,fl,None,lift=lift)
        pickle.dump(dict(part=part,v=M.v,n=M.n,f=M.f,loops=[p.world(l) for l in p.L],ln=[p.normal(l) for l in p.L],nsurf=len(p.F)),open(f"{W}/{n}.pkl","wb"))
        print(f"  {n:9} loops={len(p.L)} tris={M.ntri()} surf={len(p.F)} max={p.emax*1000:.1f}mm {time.time()-t0:.0f}s",flush=True)
    except Exception: bad=1; print("  FAILED",n,traceback.format_exc())
sys.exit(bad)
