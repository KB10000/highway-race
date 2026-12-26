# softn.py : creases that run out, and small shading knots. Blends the shading direction towards its local average near each spot (x>0 side, mirrored).
SPOTS=[("bumperR",(.772,2.185,.512),.085,.030),("bumperR",(.866,1.880,.474),.060,.028),("bumperF",(.455,-2.240,.566),.035,.022),("doorF",(.876,-.765,.328),.075,.030),("frame",(.735,1.45,.985),.10,.03),("frame",(.722,1.60,.990),.10,.03),("bumperR",(.655,2.235,.655),.150,.045),("bumperR",(.536,2.303,.691),.06,.028),("bumperR",(.500,2.365,.590),.170,.045,.955),("bumperR",(.600,2.300,.640),.170,.050,.955),("bumperR",(.600,2.300,.640),.150,.045,.965),("bumperR",(.640,2.300,.540),.130,.045,.965),("frame",(.712,1.575,1.050),.085,.035,.90),("frame",(.692,1.630,1.052),.075,.035,.90),("frame",(.715,1.560,1.030),.07,.03,.90),("hood",(.792,-.880,.903),.05,.025)]
def softspots(SPOTS):
    for n,c,R_,r_,*one in SPOTS:     # one: never mix the two sides of a crease
        d=PD[n]; V=np.array(d["v"]); N=np.array(d["n"]); I=np.array([j for t in d["f"] for j in t]); fi=np.repeat(np.arange(len(d["f"])),[len(t) for t in d["f"]]); P=V[I]; ns=2*d["nsurf"]; k_=0
        for s in (1,-1):
            c_=np.array(c)*[s,1,1]; w=np.clip(1-np.linalg.norm(P-c_,axis=1)/R_,0,1); w=w*w*(3-2*w); sel=np.where((w>0)&(fi<ns))[0]; near=np.where((np.linalg.norm(P-c_,axis=1)<R_+3*r_)&(fi<ns))[0]
            if not len(sel): say("softn none",n,c); continue
            Q=N[near]; X=P[near]; out=N[sel].copy()
            for _ in range(1):
                G=np.exp(-(((X[None]-P[sel][:,None])**2).sum(2))/(2*r_*r_/2)); G=G*((N[sel]@Q.T)>one[0]) if one else G; m=G@Q; m/=np.linalg.norm(m,axis=1)[:,None]
            o=N[sel]*(1-w[sel])[:,None]+m*w[sel][:,None]; N[sel]=o/np.linalg.norm(o,axis=1)[:,None]; k_+=len(sel)
        d["n"]=[tuple(q) for q in N]; say("softn",n,c,k_)

softspots(SPOTS)
