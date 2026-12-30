# orient.py (last build step): Roblox hides back faces. Look at the car from the seats, the footwells and all round;
# a piece that only ever shows its back is inside-out -> turn it round (winding and shading).
def orient_():
    from mathutils.bvhtree import BVHTree; import collections
    GL_={"Glass","LampCover","Lens","TailLens"}
    def isl():
        I=[];nI=0;own={}
        for k,m in ms.items():
            par=list(range(len(m.v)))
            def f(a):
                while par[a]!=a: par[a]=par[par[a]]; a=par[a]
                return a
            for t in m.f:
                r=f(t[0])
                for i in t[1:]: par[f(i)]=r
            for j,t in enumerate(m.f): own[(k,j)]=(k,f(t[0]))
        return own
    own=isl(); E=[]
    for e in ((.362,.42,1.03),(.10,.40,1.05),(.25,.05,.93),(-.362,.45,1.03),(-.2,.2,.90),(.35,1.15,.98),(-.35,1.15,.98),(.36,-.20,.58),(-.36,-.20,.58),(0,1.25,1.00),(0,.95,.62),(0,.25,.85),(.02,.80,.95),(.36,.25,.80),(-.36,.25,.80),(.655,.30,.74),(-.655,.30,.74)):
        E+=[(Vector(e),Vector((math.cos(a)*math.cos(b),math.sin(a)*math.cos(b),math.sin(b)))) for a in (2*math.pi*i/140 for i in range(140)) for b in (math.radians(-85+j*2.7) for j in range(63))]
    for q in range(16):
        a=2*math.pi*q/16
        for hz in (.30,1.0,2.2):
            e=Vector((3.6*math.sin(a),4.6*math.cos(a),hz)); d=(Vector((0,0,.65))-e).normalized(); r=d.cross(Vector((0,0,1))).normalized(); u=r.cross(d)
            E+=[(e,(d+r*i*.0095+u*j*.0100).normalized()) for i in range(-62,63) for j in range(-20,21)]
    SK_={TAGS.index(n) for n in ("cardE","pillar","hatchin","hoodin","d_cowlside") if n in TAGS}; SK_={o for (k,j),o in own.items() if ms[k].t[j] in SK_}      # only seen with a door or the front boot open: built the right way round, not judged from outside
    for it in range(6):
        V=[];F=[];W=[]
        for k,m in ms.items():
            b=len(V); V+=[Vector(v) for v in m.v]
            for j,t in enumerate(m.f): F.append(tuple(i+b for i in t)); W.append((k,j))
        T=BVHTree.FromPolygons(V,F); fr=collections.Counter(); bk=collections.Counter()
        for e,d in E:
            p=e
            for _ in range(10):
                h=T.ray_cast(p,d)
                if h[0] is None: break
                w=W[h[2]]; o=own[w]
                if h[1].dot(d)<0:
                    fr[o]+=1
                    if w[0] not in GL_: break
                elif w[0] not in GL_: bk[o]+=1; break      # what lies behind an inside-out piece is judged in the next pass
                p=h[0]+d*1e-4
        bad={o for o,n in bk.items() if o[0]!="Body" and n>=4 and n>3*fr[o] and o[0] not in GL_ and o not in SK_}
        cn=collections.Counter(o[0] for o in bad); say("orient pass",it,"turned",len(bad),dict(cn))
        if it==5 or not bad:
            mix=sorted(((min(n,fr[o]),n,fr[o],o) for o,n in bk.items() if fr[o] and n>25 and n>.35*fr[o]),reverse=True)[:14]
            for a_,n,f_,o in mix:
                P=[m_ for m_ in (ms[o[0]].f[j] for (k,j),q in own.items() if q==o)]; c=np.array([ms[o[0]].v[i] for t in P for i in t]); say("mixed",o[0],"back",n,"front",f_,"tag",[TAGS[ms[o[0]].t[j]] if hasattr(ms[o[0]],"t") else "" for (k,j),q in own.items() if q==o][:1],c.min(0).round(2).tolist(),c.max(0).round(2).tolist())
            break
        for k,m in ms.items():
            n=0; nn=list(m.n)
            for j,t in enumerate(m.f):
                L=len(t)
                if own[(k,j)] in bad: m.f[j]=tuple(reversed(t)); nn[n:n+L]=[tuple(-c for c in v) for v in reversed(m.n[n:n+L])]
                n+=L
            m.n=nn
orient_()
