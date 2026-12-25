# handledish.py (exec'd by asm.py after lampfold.py, before the panels are added): shallow scoop in the door skin behind each handle
def dish(n,cy,cz,ay=.076,az=.057,D_=.0095,L=.0200):
    d=PD[n]; V=[tuple(map(float,p)) for p in d["v"]]; ns=2*d["nsurf"]; F=[tuple(t) for t in d["f"]]; N=[[tuple(map(float,d["n"][3*k+i])) for i in range(3)] for k in range(len(F))]; S=[k<ns for k in range(len(F))]
    rr=lambda y,z:math.hypot((y-cy)/ay,(z-cz-(y-cy)*.12)/az)
    for _ in range(9):      # split long edges near the scoop; the rule looks at the edge alone, so neighbours always agree
        mid={}
        def m_(a,b):
            q=(min(a,b),max(a,b))
            if q not in mid:
                p,r=np.array(V[q[0]]),np.array(V[q[1]]); l=np.linalg.norm(p-r); near=min(rr(*(p+(r-p)*t)[1:]) for t in (0,.25,.5,.75,1))
                if l>L and near<1.0 and abs(p[0])>.7: V.append(tuple((p+r)/2)); mid[q]=len(V)-1
                else: mid[q]=None
            return mid[q]
        nF=[];nN=[];nS=[];ch=0
        for t,nn,s_ in zip(F,N,S):
            if not s_ or min(rr(V[i][1],V[i][2]) for i in t)>12: nF.append(t); nN.append(nn); nS.append(s_); continue
            ms_=[m_(t[i],t[(i+1)%3]) for i in range(3)]; P=[]
            for i in range(3):
                P.append((t[i],nn[i]))
                if ms_[i] is not None: q=np.array(nn[i])+nn[(i+1)%3]; P.append((ms_[i],tuple(q/np.linalg.norm(q))))
            if len(P)==3: nF.append(t); nN.append(nn); nS.append(s_); continue
            ch=1
            if len(P)==6: T_=[(0,1,5),(1,2,3),(3,4,5),(1,3,5)]
            else:
                M_=[i for i,q in enumerate(P) if q[0] not in t]; k=len(P)
                if len(M_)==1: b=M_[0]; T_=[(b,(b+1)%k,(b+2)%k),(b,(b+2)%k,(b+3)%k)]
                else:
                    c=next(i for i in range(5) if i not in M_ and (i-1)%5 in M_ and (i+1)%5 in M_); q=[(c+i)%5 for i in range(1,5)]; T_=[((c-1)%5,c,(c+1)%5)]; g=lambda i,j:math.dist(V[P[q[i]][0]],V[P[q[j]][0]])
                    T_+=[(q[0],q[1],q[2]),(q[0],q[2],q[3])] if g(0,2)<g(1,3) else [(q[0],q[1],q[3]),(q[1],q[2],q[3])]
            for q in T_: nF.append(tuple(P[i][0] for i in q)); nN.append([P[i][1] for i in q]); nS.append(True)
        F,N,S=nF,nN,nS
        if not ch: break
    for lv in (1.0,.66):      # clean oval rings, so the edge of the scoop does not follow the triangles
        V,F,N,own=_split(V,F,N,lambda p:(rr(p[1],p[2])-lv) if abs(p[0])>.7 else 9.); N=[list(q) for q in N]; S=[S[k] for k in own]
    dp=lambda y,z:D_*max(0,1-rr(y,z)**2)**2; h=2e-4
    for k,t in enumerate(F):
        if not S[k]: continue
        for i in range(3):
            x,y,z=V[t[i]]
            if rr(y,z)<1 and abs(x)>.7:
                m=N[k][i]; s=1 if x>0 else -1; a=max(abs(m[0]),.05); gy=-m[1]/a-(dp(y+h,z)-dp(y-h,z))/(2*h); gz=-m[2]/a-(dp(y,z+h)-dp(y,z-h))/(2*h); w=np.array([s,-gy,-gz]); N[k][i]=tuple(w/np.linalg.norm(w))
    V=[(x-(1 if x>0 else -1)*dp(y,z),y,z) if abs(x)>.7 else (x,y,z) for x,y,z in V]
    o=sorted(range(len(F)),key=lambda k:not S[k]); d["v"]=V; d["n"]=[q for k in o for q in N[k]]; say("dish",n,len(d["f"]),"->",len(F)); d["f"]=[F[k] for k in o]; d["nsurf"]=sum(S)//2
dish("doorF",.0925,.7870); dish("doorR",1.0205,.8200)
