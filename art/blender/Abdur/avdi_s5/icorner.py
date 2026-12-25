# icorner.py (exec'd by asm.py): rounds the upper outer corner of the side intake: extra points on the three edges next to the corner, moved onto a curve
def icorner():
    d=PD["bumperF"]; K=[(.7607,-2.0511,.4404),(.8019,-2.0273,.4490),(.8250,-2.0045,.4414),(.8327,-1.9930,.4156)]; NEW=[(.7830,-2.0386,.4462),(.8145,-2.0150,.4466),(.8303,-1.9966,.4300)]
    V=[tuple(p) for p in d["v"]]; F=[tuple(t) for t in d["f"]]; N=[[np.array(d["n"][3*k+i]) for i in range(3)] for k in range(len(F))]; c_=0; ns=2*d["nsurf"]
    assert ns==0
    for s in (1,-1):
        for a,b,m in zip(K,K[1:],NEW):
            a,b,m=[(s*q[0],q[1],q[2]) for q in (a,b,m)]; near=lambda p,q:math.dist(p,q)<.0012; G=[];H=[]
            for t,nn in zip(F,N):
                w=[(0 if near(V[i],a) else 1 if near(V[i],b) else 2) for i in t]
                if sorted(w)!=[0,1,2]: G.append(t); H.append(nn); continue
                V.append(m); j=len(V)-1; ia,ib=w.index(0),w.index(1); r=np.array(m)-a; f=float(np.linalg.norm(r)/(np.linalg.norm(r)+math.dist(m,b))); nm=nn[ia]*(1-f)+nn[ib]*f; nm/=np.linalg.norm(nm)
                for x in (ia,ib):
                    q=list(t); h=list(nn); q[x]=j; h[x]=nm; G.append(tuple(q)); H.append(h)
                c_+=1
            F,N=G,H
    d["v"]=V; d["f"]=F; d["n"]=[tuple(q) for h in N for q in h]; say("icorner split",c_)
icorner()
def flangeout():     # the folded inner edge of the body stays behind the dark frame of the intake
    V=PD["bumperF"]["v"]; c_=0
    for i,p in enumerate(V):
        for q in ((.8141,-1.9957,.4424),(.8212,-1.985,.4165),(.8269,-1.9716,.3719),(.8301,-1.9437,.2833)):
            if math.dist((abs(p[0]),p[1],p[2]),q)<.0008: V[i]=(p[0]+math.copysign(.0052,p[0]),p[1],p[2]+(.003 if q[2]>.43 else 0)); c_+=1; break
    say("flangeout",c_)
flangeout()
