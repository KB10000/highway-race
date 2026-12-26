# kit63.py (C63): letters, own badge, sweeps used by front.py and rear.py
exec(open(D+"/shapekit.py").read())
exec(open(D+"/comb.py").read())
def frame(part,P,Y,sec,mirror,ang=36): ringsweep(part,[(p[0],p[2]) for p in P],sec,Y,None,mirror,ang)
def ringy(P,ys): 
    q=P[:,[0,2]]; return lambda x,z:(lambda d:float((ys[np.argsort(d)[:2]]*(lambda w:w/w.sum())(1/(np.sort(d)[:2]+1e-7))).sum()))(np.hypot(q[:,0]-x,q[:,1]-z))
def halves(n):      # the pieces of a panel outline between its points on the centre line
    P,_=loopof(n); P=P*(np.abs(P[:,:1])>1e-4)*[1,0,0]+P*[0,1,1]; c=[i for i in range(len(P)) if P[i][0]<1e-6]; R=[]
    for a,b in zip(c,c[1:]+[c[0]+len(P)]):
        if b-a>4: R.append(np.array([P[i%len(P)] for i in range(a,b+1)]))
    return R
def spany(P,n=60):   # surface across an opening: straight between its lower and upper rim
    X=np.linspace(P[:,0].min()+1e-3,P[:,0].max()-1e-3,n*2+1); K=[]
    for x in X:
        r=sorted((a[2]+(b[2]-a[2])*t,a[1]+(b[1]-a[1])*t) for a,b in zip(P,np.roll(P,-1,0)) if (a[0]-x)*(b[0]-x)<=0 and a[0]!=b[0] for t in [(x-a[0])/(b[0]-a[0])]); K.append((r[0][0],r[0][1],max(r[-1][0],r[0][0]+1e-4),r[-1][1]))
    K=np.array(K)
    for _ in range(4): K[1:-1]=.25*K[:-2]+.5*K[1:-1]+.25*K[2:]
    def Y(x,z): a=[np.interp(x,X,K[:,k]) for k in range(4)]; t=min(max((z-a[0])/(a[2]-a[0]),0),1) if a[2]-a[0]>.01 else .5; return float(a[1]+(a[3]-a[1])*t)
    return Y
def zspan(x,P):
    r=[a[2]+(b[2]-a[2])*(x-a[0])/(b[0]-a[0]) for a,b in zip(P,np.roll(P,-1,0)) if (a[0]-x)*(b[0]-x)<=0 and a[0]!=b[0]]; return (min(r),max(r)) if len(r)>1 else None
def xspan(z,P):
    r=[a[0]+(b[0]-a[0])*(z-a[2])/(b[2]-a[2]) for a,b in zip(P,np.roll(P,-1,0)) if (a[2]-z)*(b[2]-z)<=0 and a[2]!=b[2]]; return (min(r),max(r)) if len(r)>1 else None
def band(part,path,sec,Y,mirror=True,ang=34,taper=0,caps=True):      # section (sideways, depth) swept along a path (x,z) on a surface y=Y(x,z)
    P=np.array(path,float); T=np.gradient(P,axis=0); T/=np.linalg.norm(T,axis=1)[:,None]; N2=np.stack([-T[:,1],T[:,0]],1)
    if abs(P[0][0])<1e-6: N2[0]=(0,1)
    R=[]
    for i,(p,n) in enumerate(zip(P,N2)):
        e=1 if not taper else min(1,.35+.65*min(i,len(P)-1-i)/taper); R.append([(p[0]+n[0]*o*e,Y(p[0]+n[0]*o*e,p[1]+n[1]*o*e)+d,p[1]+n[1]*o*e) for o,d in sec])
    add_bm(part,loft(R,caps,caps),mirror,ang)
def star(part,c,ax,r,h,up=None):      # own mark: three long points with three short ones between them, slightly different from the real one
    x,y,z=basis(ax); c=Vector(c); bm=BM(); top_=bm.verts.new(c+z*h); P=[]
    for i in range(12):
        a=pi/2+pi*i/6; q=r*.97 if i%4==0 else r*.30 if i%4==2 else r*.205; P.append(bm.verts.new(c+(x*math.cos(a)+y*math.sin(a))*q+z*(h*.10)))
    B=[bm.verts.new(v.co-z*h*.25) for v in P]
    for i in range(12):
        j=(i+1)%12
        for f in (bm.faces.new((top_,P[i],P[j])),bm.faces.new((P[i],B[i],B[j],P[j]))): f.normal_update(); m=f.calc_center_median()-(c-z*h); f.normal.dot(m)<0 and f.normal_flip()
    add_bm(part,bm,False,5)
def emblem(c,ax,r,h=.004,disc="Trim",seg=36,metal="Chrome"):
    ax=Vector(ax).normalized(); add_bm(disc,lathe(c,ax,[(r*.92,-.003),(r*.92,h*.25),(0,h*.25)],seg),False,40); add_bm(metal,lathe(c,ax,[(r,-.003),(r,h*.6),(r*.965,h),(r*.925,h*.8),(r*.915,h*.25)],seg),False,30); star(metal,tuple(Vector(c)+ax*h*.32),ax,r*.90,h*.75)
_bow=lambda cx,cy,rx,ry,a0,a1,n=5:[(cx+rx*math.cos(math.radians(a0+(a1-a0)*k/n)),cy+ry*math.sin(math.radians(a0+(a1-a0)*k/n))) for k in range(n+1)]
GL={"C":[[(.89,.86),(.72,1),(.28,1),(.1,.82),(.1,.18),(.28,0),(.72,0),(.89,.14)]],"Z":[[(.1,1),(.9,1),(.1,0),(.9,0)]],"A":[[(.04,0),(.46,1),(.54,1),(.96,0)],[(.22,.30),(.78,.30)]],"M":[[(.08,0),(.08,1),(.5,.38),(.92,1),(.92,0)]],"V":[[(.04,1),(.5,0),(.96,1)]],"K":[[(.12,0),(.12,1)],[(.90,1),(.20,.48),(.92,0)]],"T":[[(.5,0),(.5,1)],[(.04,1),(.96,1)]],"I":[[(.5,0),(.5,1)]],
 "U":[[(.1,1),(.1,.25),(.25,.04),(.75,.04),(.9,.25),(.9,1)]],"R":[[(.1,0),(.1,1),(.72,1),(.90,.86),(.90,.62),(.72,.48),(.14,.48)],[(.55,.48),(.92,0)]],"O":[[(.5,1),(.25,1),(.1,.8),(.1,.2),(.25,0),(.75,0),(.9,.2),(.9,.8),(.75,1),(.5,1)]],"B":[[(.1,0),(.1,1),(.68,1),(.84,.88),(.84,.64),(.68,.52),(.14,.52)],[(.68,.52),(.90,.40),(.90,.13),(.72,0),(.1,0)]],
 "8":[[(.5,.53),(.24,.53),(.13,.66),(.13,.87),(.26,1),(.74,1),(.87,.87),(.87,.66),(.76,.53),(.5,.53)],[(.24,.53),(.1,.38),(.1,.14),(.26,0),(.74,0),(.9,.14),(.9,.38),(.76,.53)]],"6":[[(.84,.93),(.66,1),(.30,1),(.12,.80),(.12,.16),(.28,0),(.74,0),(.90,.14),(.90,.40),(.74,.55),(.16,.55)]],"3":[[(.12,.93),(.28,1),(.72,1),(.88,.88),(.88,.66),(.72,.54),(.34,.54)],[(.72,.54),(.90,.40),(.90,.14),(.74,0),(.26,0),(.10,.08)]],
 "0":[[(.5,1),(.25,1),(.1,.8),(.1,.2),(.25,0),(.75,0),(.9,.2),(.9,.8),(.75,1),(.5,1)]],"1":[[(.25,.80),(.55,1),(.55,0)]],"2":[[(.12,.86),(.28,1),(.74,1),(.89,.86),(.89,.66),(.12,.10),(.12,.02),(.92,.02)]],"4":[[(.70,0),(.70,1),(.08,.30),(.94,.30)]],"5":[[(.86,1),(.18,1),(.14,.56),(.70,.56),(.90,.42),(.90,.14),(.72,0),(.26,0),(.10,.10)]],"7":[[(.1,1),(.9,1),(.4,0)]],"9":[[(.86,.45),(.28,.45),(.12,.6),(.12,.86),(.28,1),(.74,1),(.89,.86),(.89,.2),(.72,0),(.3,0)]],"P":[[(.1,0),(.1,1),(.72,1),(.90,.86),(.90,.60),(.72,.45),(.14,.45)]],"N":[[(.1,0),(.1,1),(.9,0),(.9,1)]],"D":[[(.1,0),(.1,1),(.66,1),(.90,.76),(.90,.24),(.66,0),(.1,0)]],"E":[[(.90,1),(.1,1),(.1,0),(.90,0)],[(.12,.52),(.76,.52)]],"S":[[(.88,.90),(.72,1),(.26,1),(.12,.86),(.12,.66),(.26,.54),(.74,.46),(.89,.34),(.89,.14),(.74,0),(.26,0),(.10,.10)]],"-":[[(.2,.5),(.8,.5)]]," ":[]}
def text3(part,s,surf,w,h,gap,sw,lift=.0022,slant=0.,mirror=False):      # raised letters; surf(a,b) -> (point, normal) with a along the word from its middle
    W_=[w*(.45 if c=="I" else 1) for c in s]; tot=sum(W_)+gap*(len(s)-1); a0=-tot/2
    for c,wi in zip(s,W_):
        for L in GL[c]:
            P=[np.array([a0+(x if c!="I" else .5)*wi+(z-.5)*h*slant,(z-.5)*h]) for x,z in L]; cl=np.allclose(P[0],P[-1]) and len(P)>3; Q=P[:-1] if cl else P; R=[]
            for i,p in enumerate(Q):
                a=Q[i]-Q[i-1] if (i or cl) else Q[1]-Q[0]; b=Q[(i+1)%len(Q)]-Q[i] if (i<len(Q)-1 or cl) else a; a=a/np.linalg.norm(a); b=b/np.linalg.norm(b); na,nb=np.array([-a[1],a[0]]),np.array([-b[1],b[0]]); m=na+nb; m=m/max((m*na).sum(),.8); r=[]
                for o,l in ((-sw/2,-.001),(-sw/2,lift*.8),(-sw*.32,lift),(sw*.32,lift),(sw/2,lift*.8),(sw/2,-.001)): q=p+m*o; pt,n=surf(*q); r.append(tuple(Vector(pt)+Vector(n)*l))
                R.append(r)
            if cl: R.append(R[0])
            add_bm(part,loft(R,not cl,not cl),mirror,30)
        a0+=wi+gap
def yface(fy,x0,z0,sx,nsg):      # letters on a front or back face: a runs to the reader's right
    def f(a,b):
        x,z=x0+a*sx,z0+b; y=fy(x,z); g=Vector((-(fy(x+.004,z)-fy(x-.004,z))/.008,1,-(fy(x,z+.004)-fy(x,z-.004))/.008)).normalized()*nsg; return (x,y,z),g
    return f
