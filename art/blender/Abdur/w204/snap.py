# snap.py : make neighbouring panels flush along the seam they share (moves only along the surface normal, fades out away from the seam)
import pickle,numpy as np
P=lambda n:"cache/%s.pkl"%n; ld=lambda n:pickle.load(open(P(n),"rb")); out=[]
def seam(n,refs,reach,lim=.018):
    d=ld(n); S=[];O=[];B=[]
    for r in refs:
        for l in ld(r)["loops"]: B.append(np.vstack([l+(np.roll(l,-1,0)-l)*t for t in np.linspace(0,1,16)]))
    B=np.vstack(B)
    for l,ln in zip(d["loops"],d["ln"]):
        for t in (0,.25,.5,.75):
            for p,m in zip(l+(np.roll(l,-1,0)-l)*t,ln+(np.roll(ln,-1,0)-ln)*t):
                m=m/(np.linalg.norm(m)+1e-9); e=B-p; h=e@m; q=np.linalg.norm(e-h[:,None]*m,axis=1); q[np.abs(h)>lim]=9; k=q.argmin()
                if q[k]<.008: S.append(p); O.append(h[k]*m)
    if not S: out.append(n+" no seam"); return
    S,O=np.array(S),np.array(O)
    def mv(V):
        V=np.array(V,float); D=np.linalg.norm(V[:,None]-S[None],axis=2); w=1/(D**2+.006**2)**1.5; o=(w[...,None]*O[None]).sum(1)/w.sum(1)[:,None]; t=np.clip(1-D.min(1)/reach,0,1); return V+o*(t*t*(3-2*t))[:,None]
    V=np.array(d["v"],float); sx=np.where(V[:,0]<-1e-6,-1.,1.)[:,None]*[1,0,0]+[0,1,1]; V=mv(V*sx)*sx; d["v"]=[tuple(x) for x in V]; d["loops"]=[mv(l) for l in d["loops"]]
    for l in d["loops"]: l[np.abs(l[:,0])<2e-4,0]=0
    if n=="bumper_F":   # never wider than the doors
        c=lambda X:np.sign(X)*np.where(np.abs(X)>.880,.880+(np.abs(X)-.880)*.6,np.abs(X)); V[:,0]=c(V[:,0]); d["v"]=[tuple(x) for x in V]
        for l in d["loops"]: l[:,0]=c(l[:,0])
    out.append(f"{n}: {len(S)} seam points, worst {np.abs(np.linalg.norm(O,axis=1)).max()*1000:.1f} mm"); pickle.dump(d,open(P(n),"wb"))
seam("bumper_F",["fender"],.16); seam("lip",["bumper_F"],.07); seam("bumper_R",["quarter"],.16)
seam("lamp_F",["bumper_F","fender","hood"],.08); seam("lamp_R",["quarter","bumper_R","trunk"],.08); seam("lamp_B",["lamp_R"],.08)
open("snap.txt","w").write("\n".join(out))
