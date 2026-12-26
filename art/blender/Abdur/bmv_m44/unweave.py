# unweave.py (exec'd at the end of asm.py): where two nearly parallel skins weave through each other, lift the upper one just clear
def _key(p): return (round(p[0],5),round(p[1],5),round(p[2],5))
def unweave(top,base,lift=.0006,ang=25,reach=.004,where=None,rounds=14):
    T,B=ms[top],ms[base]; lim=math.cos(math.radians(ang)); moved=0
    BV=[Vector(p) for p in B.v]; BF=[tuple(f) for f in B.f]; bt=BVHTree.FromPolygons(BV,BF)
    bn=[((BV[f[1]]-BV[f[0]]).cross(BV[f[2]]-BV[f[0]])).normalized() for f in BF]; same={}
    for i,p in enumerate(T.v): same.setdefault(_key(p),[]).append(i)
    org=[Vector(p) for p in T.v]; keyof=[_key(p) for p in T.v]; left=0
    for r in range(rounds):
        V=[Vector(p) for p in T.v]; tt=BVHTree.FromPolygons(V,[tuple(f) for f in T.f]); up={}; left=0
        for a,b in tt.overlap(bt):
            f=T.f[a]; n=(V[f[1]]-V[f[0]]).cross(V[f[2]]-V[f[0]])
            if n.length<1e-11: continue
            n.normalize(); c=n.dot(bn[b])
            if c<lim: continue      # both must face the same way
            m=(V[f[0]]+V[f[1]]+V[f[2]])/3
            if where and not where(m): continue
            left+=1; g=BF[b]
            for i in f:             # own corners below the base skin
                d=(V[i]-BV[g[0]]).dot(bn[b])
                h=bt.find_nearest(V[i])
                if h[0] is not None and h[3]<reach: d=(V[i]-h[0]).dot(bn[h[2]]); nn=bn[h[2]]
                else: continue
                if d<lift and nn.dot(n)>lim: k=keyof[i]; q=up.get(k); w=nn*(lift-d); (q is None or w.length>q.length) and up.__setitem__(k,w)
            for j in g:             # base corners that stand through this face
                e=(BV[j]-V[f[0]]).dot(n); h=tt.find_nearest(BV[j])
                if h[0] is not None and h[2]==a and h[3]<reach and 0<e+lift*.5:
                    for i in f: k=keyof[i]; w=n*(e+lift*.5); q=up.get(k); (q is None or w.length>q.length) and up.__setitem__(k,w)
        if not up: 
            if left:                # edge over edge: raise the whole faces a little
                for a,b in tt.overlap(bt):
                    f=T.f[a]; n=(V[f[1]]-V[f[0]]).cross(V[f[2]]-V[f[0]]); 
                    if n.length<1e-11 or n.normalized().dot(bn[b])<lim or (where and not where((V[f[0]]+V[f[1]]+V[f[2]])/3)): continue
                    for i in f: up[keyof[i]]=n.normalized()*.0002
            if not up: break
        for k,w in up.items():
            for i in same[k]:
                q=V[i]+w
                if (q-org[i]).length<.0045: T.v[i]=tuple(q); moved+=1
    mx=max(((Vector(p)-o).length for p,o in zip(T.v,org)),default=0); say("unweave",top,"over",base,"left",left,"largest lift %.2f mm"%(mx*1000))
unweave("Trim","Glass")
unweave("Trim","Roof")
unweave("Trim","Body",where=lambda c:c.z>1.0 and c.y>1.1)
unweave("Shadow","Trim",where=lambda c:c.z>1.0)
unweave("Accents","Trim",where=lambda c:c.z<.3)
