# chincalm.py (before chin.py): even shine on the narrow strip of the front bumper under the lower opening
def chincalm(d,z0=.190,z1=.2300,r=.045):
    V=np.array(d["v"],float); I=np.array([j for t in d["f"] for j in t]); fi=np.repeat(np.arange(len(d["f"])),[len(t) for t in d["f"]]); N=np.array(d["n"],float); P=V[I]
    s=np.where((fi<2*d["nsurf"])&(P[:,2]>z0)&(P[:,2]<z1)&(P[:,1]<-1.93))[0]; Q=N[s]; X=P[s]*[1,1,2.5]; O=Q.copy()
    for k in range(len(s)):
        g=np.exp(-((X-X[k])**2).sum(1)/(2*r*r))*np.maximum(Q@Q[k]-.45,0); m=g@Q; O[k]=m/(np.linalg.norm(m)+1e-12)
    N[s]=O; d["n"]=[tuple(q) for q in N]; say("chincalm",len(s))
chincalm(PD["bumperF"])
