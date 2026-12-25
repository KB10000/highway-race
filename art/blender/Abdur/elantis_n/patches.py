# patches.py D : builds our own surfaces from outlines read off compare/gf.jpg / gr.jpg (pixels), depth measured on the reference -> cache/patches.pkl
import bpy,sys,math,pickle,numpy as np,collections
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import delaunay_2d_cdt
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/reference/ref.blend"); K=.95/1500; V=[];F=[];O=[];NM=[]
for o in bpy.data.objects:
    if o.type!="MESH": continue
    b=len(V); V+=[tuple(v.co) for v in o.data.vertices]; k=len(NM); NM.append(o.name)
    for p in o.data.polygons: F.append(tuple(i+b for i in p.vertices)); O.append(k)
T=BVHTree.FromPolygons(V,F)
T0=T; TR={}
def rotd(a):
    a=math.radians(a); c,q=math.cos(a),math.sin(a)
    if a not in TR: TR[a]=BVHTree.FromPolygons([(x*c-y*q,x*q+y*c,z) for x,y,z in V],F)
    return TR[a],c,q
def hit(s,x,z,ok=None):
    y=s*4.
    for _ in range(30):
        h=T.ray_cast(Vector((x,y,z)),Vector((0,-s,0)))
        if h[0] is None: return None
        if ok is None or O[h[2]] in ok: return h[0].y,O[h[2]]
        y=h[0].y-s*1e-4
def inside(p,P):
    c=False
    for (x0,y0),(x1,y1) in zip(P,np.roll(P,-1,0)):
        if (y0>p[1])!=(y1>p[1]) and p[0]<(x1-x0)*(p[1]-y0)/(y1-y0)+x0: c=not c
    return c
def dist(p,P):
    A=P; B=np.roll(P,-1,0); d=B-A; t=np.clip(((p-A)*d).sum(1)/np.maximum((d*d).sum(1),1e-12),0,1); return np.linalg.norm(A+d*t[:,None]-p,axis=1).min()
OUT={}
def patch(name,part,ax,poly,step=.05,cre=(),back=.012,ex=(),sym=False,lift=0.,only=None,quiet=False,flat=None,ang=24,fair=False):
    global T
    fr=ax if isinstance(ax,tuple) else None   # (degrees, u1, z1, metres per pixel): seen from an angle
    T,co,si=rotd(fr[0]) if fr else (T0,1,0); ax="r" if fr else ax
    s=1 if ax=="r" else -1; cv=(lambda P:np.array([(fr[1]-p[0]*fr[3],fr[2]-p[1]*fr[3]) for p in P],float)) if fr else lambda P:np.array([((.95-p[0]*K) if ax=="r" else p[0]*K,(1. if ax=="r" else .8)-p[1]*K) for p in P],float); P=cv(poly); P[np.abs(P[:,0])<.0012,0]=0 if sym else P[np.abs(P[:,0])<.0012,0]
    if only: ok={i for i,n in enumerate(NM) if any(n==q or (q[-1]=="*" and n.startswith(q[:-1])) for q in only)}
    else:
        lo,hi=P.min(0),P.max(0); C=collections.Counter(); 
        for x in np.linspace(lo[0],hi[0],26):
            for z in np.linspace(lo[1],hi[1],26):
                if inside((x,z),P) and not any(inside((x,z),cv(e)) for e in ex): h=hit(s,x,z); C[h[1] if h else -1]+=1
        n=sum(C.values()); ok={i for i,c in C.items() if c>.12*n and i>=0}
        if not quiet: print(name,[(NM[i] if i>=0 else None,round(c/n,2)) for i,c in C.most_common(4)])
    def sub(L,closed):
        R=[]; m=len(L)
        for i in range(m if closed else m-1):
            a,b=L[i],L[(i+1)%m]; k=max(1,int(math.ceil(np.linalg.norm(b-a)/step))) if not (sym and abs(a[0])<1e-6 and abs(b[0])<1e-6) else max(1,int(round(np.linalg.norm(b-a)/step))); R+=[a+(b-a)*t/k for t in range(k)]
        if not closed: R.append(L[-1])
        return R
    pts=[];ed=[]
    def addl(L,closed):
        b=len(pts); L=sub(L,closed); pts.extend(L); n=len(L); ed.extend([(b+i,b+(i+1)%n) for i in range(n if closed else n-1)])
    addl(P,True); [addl(cv(c),False) for c in cre]; EX=[cv(e) for e in ex]; [addl(e,True) for e in EX]; CR=[cv(c) for c in cre]
    lo,hi=P.min(0),P.max(0); r=0
    for z in np.arange(lo[1]+step*.5,hi[1],step*.87):
        r+=1
        for x in np.arange(lo[0]+step*(.25+.5*(r%2)),hi[0],step):
            p=np.array((x,z)); q=np.array(pts)
            if inside(p,P) and dist(p,P)>step*.42 and np.linalg.norm(q-p,axis=1).min()>step*.5: pts.append(p)
    v2,_,f2=delaunay_2d_cdt([Vector(p) for p in pts],ed,[],0,1e-5)[:3]; v2=np.array([tuple(v) for v in v2]); keep=[]
    for f in f2:
        c=v2[list(f)].mean(0)
        if inside(c,P) and not any(inside(c,e) for e in EX): keep.append(list(f))
    u=sorted({i for f in keep for i in f}); mp={i:j for j,i in enumerate(u)}; v2=v2[u]; keep=[[mp[i] for i in f] for f in keep]; cen=P.mean(0); Y=np.full(len(v2),np.nan)
    if flat is not None: Y[:]=[flat(*p) for p in v2] if callable(flat) else flat
    else:
        S=[]
        g=min(step*.35,.012)
        for x in np.arange(lo[0]+g/2,hi[0],g):
            for z in np.arange(lo[1]+g/2,hi[1],g):
                if inside((x,z),P) and dist(np.array((x,z)),P)>.0015 and not any(inside((x,z),e) for e in EX):
                    h=hit(s,x,z,ok); h and S.append((x,z,h[0]))
        S=np.array(S)
        if fair:   # one smooth sheet through everything measured, steps in the trim ignored
            m=S[:,:2].mean(0); q=lambda P:np.stack([np.ones(len(P)),P[:,0],P[:,1],P[:,0]**2,P[:,0]*P[:,1],P[:,1]**2,P[:,0]**3,P[:,0]**2*P[:,1]],-1); B=q(S[:,:2]-m); w=np.ones(len(S))
            for _ in range(20): k=np.linalg.lstsq(B*w[:,None],S[:,2]*w,rcond=None)[0]; e=S[:,2]-B@k; w=1/(1+(e/.002)**2)
            Y[:]=q(v2-m)@k; print(f"  fair {name}: median {np.median(abs(e))*1e3:.1f} p90 {np.percentile(abs(e),90)*1e3:.1f} mm")
        for i,p in enumerate(v2):
            if fair: break
            h=hit(s,*p,ok) if inside(p,P) and dist(p,P)>.002 else None
            if h: Y[i]=h[0]; continue
            d=np.linalg.norm(S[:,:2]-p,axis=1); j=np.argsort(d)[:7]; A=np.c_[np.ones(7),S[j,:2]-p] if len(j)==7 else None; Y[i]=np.median(S[j,2]) if A is None else float(np.clip(np.linalg.lstsq(np.r_[A,[[0,.004,0],[0,0,.004]]],np.r_[S[j,2],0,0],rcond=None)[0][0],S[j,2].min()-.006,S[j,2].max()+.006))
    vs=[(float(p[0]),float(y+s*lift),float(p[1])) for p,y in zip(v2,Y)]; FN=[]; A3=np.array(vs); ff=[]
    for f in keep:
        n=np.cross(A3[f[1]]-A3[f[0]],A3[f[2]]-A3[f[0]])
        if n[1]*s<0: f=f[::-1]; n=-n
        ff.append(tuple(f)); FN.append(n)
    adj=collections.defaultdict(list); [adj[i].append(k) for k,f in enumerate(ff) for i in f]; ca=math.cos(math.radians(ang)); N=[]; un=[n/max(np.linalg.norm(n),1e-15) for n in FN]
    for k,f in enumerate(ff):
        for i in f:
            t=sum((FN[j] for j in adj[i] if un[j]@un[k]>=ca),np.zeros(3)); 
            if sym and abs(vs[i][0])<1e-6: t=t*[0,1,1]
            t=t/max(np.linalg.norm(t),1e-15); N.append(tuple(t))
    cnt=collections.Counter(); [cnt.update([(f[a],f[(a+1)%3])]) for f in ff for a in range(3)]; bd=[e for e in cnt if (e[1],e[0]) not in cnt]; nf=len(ff)
    if back:
        for a,b in bd:
            if sym and abs(vs[a][0])<1e-6 and abs(vs[b][0])<1e-6: continue
            i=len(vs); pa,pb=vs[a],vs[b]; vs+= [pa,pb,(pb[0],pb[1]-s*back,pb[2]),(pa[0],pa[1]-s*back,pa[2])]; n=np.cross(np.subtract(vs[i+3],vs[i]),np.subtract(vs[i+1],vs[i])); n=n/max(np.linalg.norm(n),1e-15); ff.append((i,i+3,i+2,i+1)); N+=[tuple(n)]*4
    if fr: vs=[(x*co+y*si,-x*si+y*co,z) for x,y,z in vs]; N=[(x*co+y*si,-x*si+y*co,z) for x,y,z in N]
    OUT[name]=dict(part=part,v=vs,f=ff,n=N,nf=nf); print(f"  {name}: {nf} faces +{len(ff)-nf}")
exec(open(D+"/outlines.py").read())
pickle.dump(OUT,open(D+"/cache/patches.pkl","wb")); print("tris",sum(sum(len(f)-2 for f in d["f"])*2 for d in OUT.values()))
