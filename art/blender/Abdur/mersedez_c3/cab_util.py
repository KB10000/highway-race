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
def head_(x,z0,z1,w,yc,d):
    R=[]; m=18
    for t in (-1,-.965,-.88,-.70,-.35,0,.35,.70,.88,.965,1):
        e=max(.34,(1-abs(t)**6)**.5); R.append([(x+w*t,yc+d*(.55+.45*e)*math.copysign(abs(math.cos(a))**.7,math.cos(a))+.034*math.sin(a),(z0+z1)/2-(z1-z0)/2*(1-e)*.55+(z1-z0)/2*e*math.copysign(abs(math.sin(a))**.65,math.sin(a))) for a in np.linspace(0,2*pi,m,False)])
    add_bm("Seats",loft(R),False,58)
    for q in (-.045,.045): tube_("Chrome",[(x+q,yc,z0+.014),(x+q,yc,z0-.016)],.0045,8,60,False); add_bm("Trim",lathe((x+q,yc,z0-.0165),(0,0,1),[(.0095,0),(.0095,.004)],10,False,True),False,40)
