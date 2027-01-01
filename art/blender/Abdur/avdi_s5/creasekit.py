# creasekit.py (asm.py, after cornerbits): real edges along the two bonnet lines and the fold round the side intake, slopes as measured; sharp front blade
from mathutils.bvhtree import BVHTree as _BT
from mathutils.interpolate import poly_3d_calc as _pc
_q=np.load(D+"/cache/refn.npz"); _RV=[Vector(v) for v in _q["V"]]; _RF=_q["F"].tolist(); _RN=_q["N"]; _RT=_BT.FromPolygons(_RV,_RF)
def refn(p,n,lim=.007,dot=.35):      # measured slope next to p, on the same side as n
    p=Vector(p); sx=-1 if p.x<0 else 1; p.x=abs(p.x); best=None; n=np.array([n[0]*sx,n[1],n[2]])
    for h in _RT.find_nearest_range(p,lim):
        f=_RF[h[2]]; w=_pc([_RV[i] for i in f],h[0]); m=sum(_RN[h[2]][q]*w[q] for q in range(3)); m/=np.linalg.norm(m)+1e-12
        if m@n>dot and (best is None or h[3]<best[0]): best=(h[3],m)
    return None if best is None else np.array([best[1][0]*sx,best[1][1],best[1][2]])
def cutlines(n,fns,near):           # cut panel n along every fn=0 inside near(p)
    d=PD[n]; ns=2*d["nsurf"]; F=[tuple(f) for f in d["f"]]; N=[[tuple(d["n"][3*k+i]) for i in range(3)] for k in range(len(F))]; V=[tuple(p) for p in d["v"]]; srf=[k<ns for k in range(len(F))]; n0=len(F)
    for fn in fns:
        pick=[k for k,f in enumerate(F) if all(near(V[j]) for j in f) and min(fn(V[j]) for j in f)<-3e-4 and max(fn(V[j]) for j in f)>3e-4]; S=set(pick)
        V,F2,N2,own=_split(V,[F[k] for k in pick],[N[k] for k in pick],fn); V=[tuple(p) for p in V]; s2=[srf[pick[o]] for o in own]
        F=[f for k,f in enumerate(F) if k not in S]+[tuple(f) for f in F2]; N=[q for k,q in enumerate(N) if k not in S]+[list(q) for q in N2]; srf=[s for k,s in enumerate(srf) if k not in S]+s2
    o=sorted(range(len(F)),key=lambda k:not srf[k]); d["v"]=V; d["f"]=[F[k] for k in o]; d["n"]=[tuple(N[k][i]) for k in o for i in range(3)]; d["nsurf"]=(sum(srf)+1)//2; say("crease cuts",n,n0,"->",len(F))
def measured(n,wt,pull=.06,dot=.35):       # slopes inside wt(p)>0 taken from the measurement, seen from inside each triangle so a fold stays sharp
    d=PD[n]; V=d["v"]; N=list(d["n"]); c_=0; miss=0
    for k,t in enumerate(d["f"]):
        P=np.array([V[i] for i in t]); w=[wt(p) for p in P]
        if max(w)<=0: continue
        g=np.cross(P[1]-P[0],P[2]-P[0]); g/=np.linalg.norm(g)+1e-12; c=P.mean(0); a=np.mean(N[3*k:3*k+3],0)
        if g@a<.5: continue                                                 # folded-over edges keep their own
        for i in range(3):
            if w[i]<=0: continue
            m=refn(P[i]*(1-pull)+c*pull,g,dot=dot)
            if m is None: miss+=1; continue
            q=np.array(N[3*k+i])*(1-w[i])+m*w[i]; N[3*k+i]=tuple(q/np.linalg.norm(q)); c_+=1
    d["n"]=N; say("measured",n,c_,"missed",miss)
_s=lambda e:(lambda t:t*t*(3-2*t))(min(1.,max(0.,e)))
# bonnet
_Y=[-2.15,-2.10,-2.05,-2.00,-1.95,-1.90,-1.85,-1.80,-1.75,-1.70,-1.65,-1.60,-1.55,-1.50,-1.45,-1.40,-1.35,-1.30,-1.25,-1.20,-1.15,-1.10,-1.05,-1.0]
_O=[.413,.447,.481,.507,.533,.553,.573,.591,.609,.623,.635,.649,.663,.673,.685,.695,.707,.717,.727,.735,.743,.751,.759,.767]
_YI=[-1.85,-1.80,-1.75,-1.70,-1.65,-1.60,-1.55,-1.50,-1.45,-1.40,-1.35,-1.30,-1.25,-1.20,-1.15,-1.10]; _I=[.255,.261,.269,.275,.281,.289,.295,.301,.305,.311,.317,.323,.329,.333,.339,.345]
xo=lambda p:abs(p[0])-float(np.interp(p[1],_Y,_O)); xi=lambda p:abs(p[0])-float(np.interp(p[1],[-2.0]+_YI,[.235]+_I))
cutlines("hood",[lambda p,o=o:xo(p)-o for o in(-.021,-.014,-.001,.003)],lambda p:p[2]>.5 and abs(xo(p))<.30)
cutlines("hood",[lambda p,o=o:xi(p)-o for o in(-.003,.002)],lambda p:p[1]>-2.0 and p[2]>.5 and abs(xi(p))<.25)
measured("hood",lambda p:_s((p[1]+2.235)/.02)*_s((-.93-p[1])/.05)*_s((.060-xo(p))/.035))
# fold over and round the side intake (x,z seen from the front; the flank part runs down behind the opening)
_FX=[.44,.50,.53,.56,.59,.62,.65,.68,.71,.74,.77,.80,.83]; _FZ=[.424,.438,.458,.471,.478,.486,.490,.495,.502,.506,.507,.515,.516]
fz=lambda p:p[2]-float(np.interp(abs(p[0]),_FX,_FZ))
box=lambda p:.42<abs(p[0])<.86 and p[1]<-1.90 and .36<p[2]<.60
_GZ=[.405,.424,.434,.442,.446,.450,.450,.458,.462,.466,.470,.472,.472]     # lower fold, where the bulge turns under towards the opening
gz=lambda p:p[2]-float(np.interp(abs(p[0]),_FX,_GZ))
cutlines("bumperF",[lambda p,o=o:fz(p)-o for o in(.004,-.003,-.011)],box)
cutlines("bumperF",[lambda p,o=o:gz(p)-o for o in(.005,-.005)],lambda p:box(p) and abs(p[0])>.49)
def wf(p):
    a=abs(p[0]); return _s((a-.46)/.06)*_s((.040-fz(p))/.030)*_s((-1.88-p[1])/.03)*_s((p[2]-.255)/.02) if p[1]<-1.85 else 0.
cutlines("bumperF",[lambda p,o=o:p[1]-float(np.interp(p[2],[.26,.32,.36,.40,.44,.47],[-1.945,-1.955,-1.965,-1.975,-1.995,-2.00]))-o for o in(.012,.030)],lambda p:abs(p[0])>.80 and .25<p[2]<.52 and p[1]<-1.86)
measured("bumperF",wf)
# front blade: top face, crisp edge, underside. x, then y/z of: back of the top, edge, lower edge, underside back
_B=np.array([(0,-2.262,.2325,-2.292,.2185,-2.289,.2115,-2.19,.184),(.10,-2.260,.2325,-2.290,.2185,-2.287,.2115,-2.188,.184),(.20,-2.255,.2325,-2.286,.2185,-2.283,.2115,-2.184,.184),(.30,-2.245,.2325,-2.278,.2185,-2.275,.2115,-2.176,.184),(.40,-2.230,.2325,-2.266,.2180,-2.263,.2105,-2.165,.184),(.48,-2.204,.2325,-2.244,.2180,-2.241,.2100,-2.145,.184),(.55,-2.168,.2345,-2.216,.2165,-2.213,.2090,-2.118,.186),(.60,-2.142,.2360,-2.186,.2175,-2.183,.2100,-2.092,.187),(.65,-2.107,.2380,-2.149,.2185,-2.146,.2110,-2.062,.188),(.69,-2.078,.2400,-2.117,.2215,-2.114,.2135,-2.040,.189),(.72,-2.053,.2420,-2.093,.2235,-2.090,.2160,-2.022,.190),(.75,-2.028,.2435,-2.067,.2255,-2.064,.2180,-2.000,.191),(.78,-2.000,.2460,-2.039,.2275,-2.036,.2200,-1.976,.193),(.80,-1.980,.2470,-2.016,.2290,-2.013,.2215,-1.958,.195),(.82,-1.957,.2450,-1.994,.2300,-1.991,.2225,-1.936,.197),(.838,-1.945,.2400,-1.965,.2310,-1.962,.2235,-1.915,.199),(.852,-1.915,.2360,-1.925,.2315,-1.922,.2240,-1.890,.201)],float)
def blade():
    dep=lambda x:float(np.interp(x,[0,.45,.80,.835],[.036,.036,.004,0]))     # visible width of the top face, narrows evenly towards the corner
    d=PD["bumperF"]; m_=0; T=_BT.FromPolygons([Vector(v) for v in d["v"]],[tuple(f) for f in d["f"]]); c0=(.60,-1.75)
    def skin(a,z):      # body surface round the corner, seen from a point inside the wing
        u=Vector((math.sin(a),-math.cos(a),0)); h=T.ray_cast(Vector((c0[0],c0[1],z))+u*.6,-u,.45); return None if h[0] is None else (.6-h[3],u)
    X=np.concatenate([np.linspace(0,.48,9),np.linspace(.53,.74,8)]); S=np.array([[np.interp(x,_B[:,0],_B[:,c]) for c in range(1,9)] for x in X])
    for _ in range(2): S[1:-1]=.25*S[:-2]+.5*S[1:-1]+.25*S[2:]
    for i,x in enumerate(X):
        k=_s((x-.40)/.12); w=dep(x)+.012; S[i,0]+=(S[i,2]+w-S[i,0])*k; S[i,1]+=(S[i,3]+.45*w-S[i,1])*k; S[i,6]+=(S[i,4]+.022-S[i,6])*k; S[i,7]+=(S[i,5]-.013-S[i,7])*k
    G=[[(x,s_[2*c],s_[2*c+1]) for c in range(4)] for x,s_ in zip(X,S)]; U=[(0,-1.,0)]*len(X); R=[]
    for a in np.radians(np.arange(30,108,4.)):
        e=min(1.,(math.degrees(a)-30)/40); Z=[(.2325+.006*e,-.0125,0),(.2255+.006*e,.0035,0),(.2180+.006*e,.0030,0),(.2050+.006*e,-.019,0)]; q=[skin(a,Z[1][0])]*2+[skin(a,Z[2][0])]*2
        if any(v is None for v in q) or (R and abs(q[1][0]+.0035-R[-1][1][1][1])>.05): break
        R.append((a,[(z[0],v[0]+z[1]) for z,v in zip(Z,q)],q[0][1]))
    P=np.array([[v for zr in r[1] for v in zr] for r in R])
    for _ in range(1): P[1:-1]=.25*P[:-2]+.5*P[1:-1]+.25*P[2:]
    for (a,_,u),p in zip(R,P): G.append([(c0[0]+u.x*p[2*c+1],c0[1]+u.y*p[2*c+1],p[2*c]) for c in range(4)]); U.append(tuple(u))
    say("blade wraps to",np.round(G[-1][1],3).tolist(),len(R)); G=np.array(G); U=np.array(U); V=[];F=[];N=[]
    for i,(x,y,z) in enumerate(d["v"]):      # the old rounded lip steps back behind the blade
        a=abs(x); e=float(np.interp(a,_B[:,0],_B[:,3])); f=1. if a<.835 else 0.; h_=dep(a)
        if f>0 and .1705<z<.2475 and y<e+h_: d["v"][i]=(x,e+h_,z); m_+=1
    for c in range(3):
        du=np.gradient(G[:,c]+G[:,c+1],axis=0); dv=G[:,c+1]-G[:,c]; n=np.cross(du,dv); n/=np.linalg.norm(n,axis=1)[:,None]; w=U*[.3,1.,.3][c]+np.array([[0,0,1.],[0,0,-.2],[0,0,-1.]][c]); n*=np.sign((n*w).sum(1))[:,None]
        for s in (1,-1):
            b=len(V); V+=[(s*p[0],p[1],p[2]) for p in G[:,c]]+[(s*p[0],p[1],p[2]) for p in G[:,c+1]]; k=len(G); Q=[(s*q[0],q[1],q[2]) for q in n]*2
            for i in range(k-1):
                for t in((i,i+1,k+i+1),(i,k+i+1,k+i)):
                    p_=[np.array(V[b+j]) for j in t]; f=t if np.cross(p_[1]-p_[0],p_[2]-p_[0])@np.array(Q[t[0]])>0 else t[::-1]
                    F.append(tuple(b+j for j in f)); N+=[Q[j] for j in f]
    PD["bladeF"]=dict(part="Body",v=V,f=F,n=N,nsurf=0); say("blade",len(F),"lip points moved",m_)
blade()
for _c in((.53,-2.165,.415),(.58,-2.135,.425),(.64,-2.10,.432),(.48,-2.19,.385)): weldshade("bumperF",_c,.060,.62,.030,-2); weldshade("bumperF",_c,.050,.62,.030,-2)     # even light on the face that turns under
