def off(P,d):   # convex or mildly concave outline moved inwards by d
    P=[np.array(p,float) for p in P]; n=len(P); A=sum(P[i][0]*P[(i+1)%n][1]-P[(i+1)%n][0]*P[i][1] for i in range(n)); sg=1 if A>0 else -1; out=[]
    for i in range(n):
        a,b,c=P[i-1],P[i],P[(i+1)%n]; u=(b-a)/np.linalg.norm(b-a); v=(c-b)/np.linalg.norm(c-b); m=np.array((-u[1],u[0]))*sg; k=np.array((-v[1],v[0]))*sg; q=1+m@k
        out.append(tuple(b+(m+k)/max(q,.35)*d))
    return out
def xspan(P,z):
    x=[a+(c_-a)*(z-b)/(e-b) for (a,b),(c_,e) in zip(P,P[1:]+P[:1]) if (b-z)*(e-z)<=0 and abs(b-e)>1e-9]; return (min(x),max(x)) if x else None
def flatp(part,P,f,d,out=BKV,ext=()):   # flat face as strips from bottom to top
    zs=sorted({round(p[1],5) for p in P}|{round(z,5) for z in ext if min(p[1] for p in P)<z<max(p[1] for p in P)}); zs[0]+=1e-5; zs[-1]-=1e-5; k=[zs[0]]
    for z in zs[1:-1]:
        if z-k[-1]>.0012 and zs[-1]-z>.0012: k.append(z)
    R=[[f(*(xspan(P,z)[0],z),d),f(xspan(P,z)[1],z,d)] for z in k+[zs[-1]]]; skin(part,R,out,60)
def quad(part,x0,x1,z0,z1,f,d,out=BKV,m=1): skin(part,[[f(x,z0,d),f(x,z1,d)] for x in np.linspace(x0,x1,m+1)],out,60)
def dense(T,ts,n=2):      # rows between measured stations, evened along the way
    a=np.array([table(t,T) for t in ts],float)
    for _ in range(n): b=a.copy(); b[1:-1]=.25*a[:-2]+.5*a[1:-1]+.25*a[2:]; a=b
    return a
def orient_skin(part,R,out,ang=40): skin(part,[[tuple(p) for p in r] for r in R],out,ang)
def disc(part,c,ax,r,h,m=20,ch=.001): add_bm(part,lathe(tuple(c),tuple(ax),[(r,-.003),(r,h-ch),(r-ch,h)],m,False,True),False,40)
