# one smooth sheet per continuous piece of metal: fields/<name>.npy
import sys,time,traceback
A=sys.argv[sys.argv.index("--")+1:]; W,G=A[0],A[1]; log=open(f"{W}/bf{G}.log","w"); t0=time.time()
try:
    for f in("panelkit","field","panels"): exec(open(f"{W}/{f}.py").read())
    names=json.load(open(W+"/labels.json"))
    for g in A[2].split(","):
        mem,o=FIELDS[g]; o=dict(o); ch=PANELS[mem[0]][1]; sc=Scan(W,ch,names); good=np.zeros(sc.L.shape,bool); dom=good.copy()
        for n in mem:
            _,_,mf,po=PANELS[n]; m=mf(sc); fl=po["fill"](sc) if "fill" in po else np.zeros_like(m); dom|=m; gm=m&ero(m,o.get("edge",4))&~fl
            gy,gx=np.gradient(inpaint(np.where(m&~fl,sc.r,np.nan),~(m&~fl)&dil(m,3),0)); gm&=~(np.nan_to_num(np.hypot(gx,gy)/sc.h,nan=9)>o.get("steep",2.2)); good|=gm
        o.pop("edge",0); o.pop("steep",0); nk=o.pop('nrm'); F,n,a,b,c=fitfield(sc.r,good,dom,sc.h,it=2500,**o); np.save(f"{W}/fields/{g}.npy",F.astype(np.float32)); sk=nk.pop('skip',None); o.update(nk); good=good if sk is None else good&~((np.abs(grid(sc)[0])<sk[0])&(grid(sc)[1]>sk[1])&(grid(sc)[1]<sk[2])); F2,n2,a2,b2,c2=fitfield(sc.r,good,dom,sc.h,it=4000,**o); np.save(f"{W}/fields/{g}_n.npy",F2.astype(np.float32)); log.write(f'n: it={n2} dev50={a2:.2f} dev95={b2:.2f}  '); log.write(f"{g:9} it={n} dev50={a:.2f} dev95={b:.2f} max={c:.1f}mm {time.time()-t0:.0f}s\n"); log.flush()
except Exception: log.write(traceback.format_exc())
log.write("done"); log.close()
