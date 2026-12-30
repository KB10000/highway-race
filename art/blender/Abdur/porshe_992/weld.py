# weld.py (used by finalrig.py): takes the needle-thin triangles out of a mesh without opening holes. Studio's importer gives the corners of
# such triangles a wrong shine (small dark ticks in the paint). Corner normals of everything that stays are kept as they are.
import numpy as np
from collections import defaultdict
def weld(o,log,eps=.0004,thin=.00006):
    paint=o.name in("Body","Door_L","Door_R","RearDoors","Hatch"); thin=.00025 if paint else thin
    me=o.data; me.calc_loop_triangles(); cn=[tuple(c.vector) for c in me.corner_normals]; V=[np.array(v.co) for v in me.vertices]; F=[];N=[];T=[]
    at=me.attributes.get("tag"); 
    for t in me.loop_triangles: F.append(tuple(t.vertices)); N.append([cn[l] for l in t.loops]); T.append(t.polygon_index)
    n0=len(F)
    # same point = same number, so an edge knows both its sides
    ids={}; w=[ids.setdefault(tuple(np.round(v,5)),len(ids)) for v in V]; P=[None]*len(ids)
    for v,i in zip(V,w): P[i]=v
    F=[tuple(w[i] for i in f) for f in F]; par=list(range(len(P)))
    def f_(a):
        while par[a]!=a: par[a]=par[par[a]]; a=par[a]
        return a
    # 1 short edges closed, only on needles: their long sides must be much longer
    c1=0
    for f in F:
        E=[(np.linalg.norm(P[f[i]]-P[f[(i+1)%3]]),f[i],f[(i+1)%3]) for i in range(3)]; E.sort()
        if E[0][0]<eps and E[2][0]>4*E[0][0] or E[2][0]<eps/2:
            a,b=f_(E[0][1]),f_(E[0][2])
            if a!=b: par[a]=b; c1+=1
    def drop():
        nonlocal F,N,T
        k=[i for i,f in enumerate(F) if len({f_(q) for q in f})==3]; F=[tuple(f_(q) for q in F[i]) for i in k]; N=[N[i] for i in k]; T=[T[i] for i in k]
    drop(); c2=0
    # 2 flat needles without a short edge: a point lying on the long edge of its neighbour. Split the neighbour there, drop the needle
    for _ in range(6):
        ed=defaultdict(list)
        for i,f in enumerate(F):
            for k in range(3): ed[frozenset((f[k],f[(k+1)%3]))].append(i)
        dead=set(); busy=set(); add=[]
        for i,f in enumerate(F):
            if i in busy: continue
            L=[(np.linalg.norm(P[f[k]]-P[f[(k+1)%3]]),k) for k in range(3)]; l,k=max(L); a,b,c=f[k],f[(k+1)%3],f[(k+2)%3]
            h=np.linalg.norm(np.cross(P[b]-P[a],P[c]-P[a]))/(l+1e-12)
            if h>=thin or l<.002: continue
            nb=[j for j in ed[frozenset((a,b))] if j!=i]
            if len(nb)!=1 or nb[0] in busy or c in F[nb[0]]: continue
            j=nb[0]; g=F[j]; m=next(q for q in range(3) if {g[q],g[(q+1)%3]}=={a,b}); p,q,r=g[m],g[(m+1)%3],g[(m+2)%3]; np_,nq,nr=N[j][m],N[j][(m+1)%3],N[j][(m+2)%3]
            t=np.clip(np.linalg.norm(P[c]-P[p])/(np.linalg.norm(P[q]-P[p])+1e-12),0,1); nc=np.array(np_)*(1-t)+np.array(nq)*t; nc=tuple(nc/(np.linalg.norm(nc)+1e-12))
            busy|={i,j}; dead|={i,j}; add+=[((p,c,r),[np_,nc,nr],T[j]),((c,q,r),[nc,nq,nr],T[j])]; c2+=1
        if not dead: break
        k=[i for i in range(len(F)) if i not in dead]; F=[F[i] for i in k]+[x[0] for x in add]; N=[N[i] for i in k]+[x[1] for x in add]; T=[T[i] for i in k]+[x[2] for x in add]
    # 3 hairline cracks in the paint: a point standing within .9 mm of someone else's open edge. That edge is split there, so nothing dark peeps through
    c3=0;c4=0
    if paint:
        for _ in range(4):
            cnt=defaultdict(list)
            for i,f in enumerate(F):
                for k in range(3): cnt[frozenset((f[k],f[(k+1)%3]))].append((i,k))
            op=[(tuple(e),v[0]) for e,v in cnt.items() if len(v)==1]; pts=sorted({q for e,_ in op for q in e}); X=np.array([P[q] for q in pts]); S={}
            for (a,b),(i,k) in op:
                a,b,c=F[i][k],F[i][(k+1)%3],F[i][(k+2)%3]; d=P[b]-P[a]; L=d@d
                if L<1e-6 or i in S: continue
                t=((X-P[a])@d)/L; r=np.linalg.norm(X-P[a]-np.outer(t,d),axis=1); w=[j for j in np.where((t>.01)&(t<.99)&(r<.0009))[0] if pts[j] not in F[i] and min(np.linalg.norm(X[j]-P[a]),np.linalg.norm(X[j]-P[b]))>.0004]
                if w: j=min(w,key=lambda j:r[j]); S[i]=(k,pts[j],t[j])
            if not S: break
            nF=[];nN=[];nT=[]
            for i,f in enumerate(F):
                if i not in S: nF.append(f); nN.append(N[i]); nT.append(T[i]); continue
                k,q,t=S[i]; a,b,c=f[k],f[(k+1)%3],f[(k+2)%3]; na,nb,nc=N[i][k],N[i][(k+1)%3],N[i][(k+2)%3]; nq=np.array(na)*(1-t)+np.array(nb)*t; nq=tuple(nq/(np.linalg.norm(nq)+1e-12))
                nF+=[(a,q,c),(q,b,c)]; nN+=[[na,nq,nc],[nq,nb,nc]]; nT+=[T[i]]*2; c3+=1
            F,N,T=nF,nN,nT
    left=0
    for f in F:
        l=max(np.linalg.norm(P[f[k]]-P[f[(k+1)%3]]) for k in range(3)); left+=np.linalg.norm(np.cross(P[f[1]]-P[f[0]],P[f[2]]-P[f[0]]))/(l+1e-12)<thin/3
    u=sorted({i for f in F for i in f}); mp={i:k for k,i in enumerate(u)}; tg=[at.data[t].value for t in T] if at else None; mats=list(me.materials); nm=me.name
    m2=__import__("bpy").data.meshes.new(nm+"_w"); m2.from_pydata([tuple(P[i]) for i in u],[],[tuple(mp[i] for i in f) for f in F]); m2.polygons.foreach_set("use_smooth",[True]*len(F)); m2.update()
    assert len(m2.polygons)==len(F)
    m2.normals_split_custom_set([n for x in N for n in x]); [m2.materials.append(x) for x in mats]
    if tg: m2.attributes.new("tag","INT","FACE").data.foreach_set("value",tg)
    o.data=m2; me.name=nm+"_old"; m2.name=nm; log.write(f"weld {o.name} {n0}->{len(F)} closed {c1} split {c2} cracks {c3} relit {c4} needles left {left}\n")
