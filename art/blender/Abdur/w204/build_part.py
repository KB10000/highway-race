import sys,time,traceback,pickle
A=sys.argv[sys.argv.index("--")+1:]; W,G=A[0],A[1]; NAMES=A[2].split(","); ERR=float(A[3]) if len(A)>3 else .0022; TAG=A[4] if len(A)>4 else ""
log=open(f"{W}/bp{G}.log","w"); t0=time.time()
try: exec(open(W+"/panelkit.py").read()); exec(open(W+"/panels.py").read())
except Exception: log.write("Error "+traceback.format_exc()); log.close(); raise
try:
    names=json.load(open(W+"/labels.json")); S={}
    for n in NAMES:
        part,ch,mf,o=PANELS[n]; o=dict(o); sc=S.setdefault(ch,Scan(W,ch,names) if ch not in S else None)
        if "fill" in o: o["fill"]=o["fill"](sc)
        for g,(mem,_) in FIELDS.items():
            if n in mem: o["field"]=np.load(f"{W}/fields/{g}.npy"); o["fieldn"]=np.load(f"{W}/fields/{g}_n.npy"); o["ridge"]=None; o["soft"]=0; GR=.065; break
        else: GR=None
        err=o.pop("err",None) or ERR; err=max(err,ERR) if ERR>.0023 else err; maxt=o.pop("maxt",2500); lift=o.pop("lift",0.); fl=o.pop("flange",.012)
        p=Patch(sc,mf(sc),**o); M=Mesh(); emit(M,p,err,maxt,fl,GR,lift=lift)
        loops_w=[p.world(l) for l in p.L]; loops_n=[p.normal(l) for l in p.L]
        pickle.dump(dict(part=part,v=M.v,n=M.n,f=M.f,loops=loops_w,ln=loops_n,nsurf=len(p.F)),open(f"{W}/cache/{n}{TAG}.pkl","wb"))
        log.write(f"{n:11} loops={len(p.L)} tris={M.ntri()} max={p.emax*1000:.2f}mm {time.time()-t0:.0f}s\n"); log.flush()
    log.write("done")
except Exception: log.write(traceback.format_exc())
log.close()
