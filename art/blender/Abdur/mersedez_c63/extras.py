# extras.py (MercK63Coupe): openings in panels get a real inside
def holeset(n,li,rings,back,wall="Shadow",ang=40):
    d=PD[n]; P,N,O=outdir(n,d["loops"][li],d["ln"][li]); mN=N.mean(0); mN/=np.linalg.norm(mN); c=P.mean(0); O=O*np.sign(((c-P)*O).sum(1).sum())
    for _ in range(3): O=(np.roll(O,1,0)+2*O+np.roll(O,-1,0))/4
    O/=np.linalg.norm(O,axis=1)[:,None]; bm=BM(); R=[P+O*i-N*(1-w)*dp-mN*w*dp for i,dp,w in rings]; m=len(P)
    if len(R)>1:
        v=[[bm.verts.new(p) for p in r] for r in R]
        for a,b in zip(v,v[1:]):
            for i in range(m): f=bm.faces.new([a[i],a[(i+1)%m],b[(i+1)%m],b[i]]); f.normal_update(); f.normal.dot(Vector(O[i]+mN*.3))<0 and f.normal_flip()
        add_bm(wall,bm,True,ang)
    bm=BM(); w=[bm.verts.new(p) for p in R[-1]]; u=np.cross(mN,[0,0,1]); u/=np.linalg.norm(u); q=np.cross(mN,u)
    for t in _tess([[Vector((p@u,p@q,0)) for p in R[-1]]]):
        f=bm.faces.new([w[i] for i in t]); f.normal_update(); f.normal.dot(Vector(mN))<0 and f.normal_flip()
    add_bm(back,bm,True,20); return P,N,O
# high brake light behind the top of the rear window
tag("d_top"); HB_=np.array(max(PD["hatch"]["loops"],key=len),float); GT=BVHTree.FromPolygons([tuple(p) for p in PD["hatch"]["v"]],PD["hatch"]["f"][:PD["hatch"]["nsurf"]]); R=[]
yt=HB_[HB_[:,0]<.14][:,1].min()+.022
for x in np.linspace(-.130,.130,9): z=lambda y:GT.ray_cast(Vector((abs(x)+.001,y,3)),Vector((0,0,-1)))[0].z; R.append([(x,yt,z(yt)-.016),(x,yt,z(yt)-.0045),(x,yt+.016,z(yt+.016)-.0045),(x,yt+.016,z(yt+.016)-.016)])
add_bm("Taillights",loft(R),False,30)
tag("p_roof"); R=[]
for t,w,h in ((0,.0030,.003),(.06,.0110,.010),(.25,.0200,.024),(.55,.0225,.043),(.80,.0190,.056),(.95,.0100,.060),(1,.0025,.055)):
    y=.730+.150*t; z=(SKIN.ray_cast(Vector((0,y,2)),Vector((0,0,-1)))[0]).z; R.append([(-w,y,z-.0030),(-w*.92,y+.004*t,z+h*.35),(-w*.45,y+.012*t,z+h*.85),(0,y+.014*t,z+h),(w*.45,y+.012*t,z+h*.85),(w*.92,y+.004*t,z+h*.35),(w,y,z-.0030)])
add_bm("Trim",loft(R),False,60)
tag()
#---- strip between the two side windows, rides with the door; clean foot of the windscreen pillar
tag("p_dframe"); _yl=lambda z:float(np.interp(z,[1.010,1.173,1.290],[.557,.5945,.622]))
for s in (1,-1):
    R=[]
    for z in np.linspace(1.022,1.283,12):
        r=[]
        for o,l in ((-.0095,-.0010),(-.0075,.0062),(.0075,.0062),(.0095,-.0010)):
            y=_yl(z)+o; h=SKIN.ray_cast(Vector((1.5,y,z)),Vector((-1,0,0))); r.append((h[0].x,y,z,l))
        xs=max(q[0] for q in r); n=Vector((1,0,.52)).normalized(); R.append([(s*(xs+n.x*l),y,z+n.z*l) for _,y,z,l in r])
    bm=loft(R,False,False,False); bm.normal_update(); (sum(f.normal.x*f.calc_area() for f in bm.faces)*s<0) and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("Trim",bm,False,35)
tag("p_surr"); _v=[];_f=[]
for k_ in ("Trim","Shadow","Interior"):
    b_=len(_v); _v+=[tuple(p) for p in ms[k_].v]; _f+=[tuple(i+b_ for i in t) for t in ms[k_].f if all(.55<_v[i+b_][0]<.80 and -.85<_v[i+b_][1]<-.48 for i in t)]
OB_=BVHTree.FromPolygons(_v,_f)
PT_=[(.630,-.7915,0,-1,.011),(.655,-.782,.35,-.94,.014),(.674,-.765,.75,-.66,.017),(.682,-.742,.98,-.2,.020),(.681,-.712,1,.1,.022),(.675,-.676,.98,.2,.023),(.661,-.612,.98,.2,.023),(.646,-.545,.98,.2,.023)]
_c=lambda T,x,y:(lambda h:h[0].z if h[0] else None)(T.ray_cast(Vector((x,y,1.35)),Vector((0,0,-1))))
Q_=[]
for x,y,a,b,w in PT_:
    g=_c(SKIN,x-a*.012,y-b*.012); r=[]
    for o in (-.012,-.010,-.002,w*.35,w*.7,w):
        z=[q for q in (_c(OB_,x+a*(o+e)-b*l,y+b*(o+e)+a*l) for e in (-.004,0,.004) for l in (-.012,0,.012)) if q is not None and q<g+.055] if o>-.005 else []
        r.append(g+(.0004 if o<-.011 else .0034) if o<-.005 else max(z+[g+.003])+.0022)
    Q_.append(r)
for _ in range(2): Q_=[[r[0],r[1]]+[max(r[j],(Q_[max(i-1,0)][j]+2*r[j]+Q_[min(i+1,len(Q_)-1)][j])/4) for j in range(2,6)] for i,r in enumerate(Q_)]
Q_[0]=[z-.012 for z in Q_[0]]
for s in (1,-1):
    R=[[(s*(x+a*o),y+b*o,z) for o,z in zip((-.012,-.010,-.002,w*.35,w*.7,w,w+.002),r+[r[-1]-.009])] for (x,y,a,b,w),r in zip(PT_,Q_)]
    bm=loft(R,False,False,False); bm.normal_update(); sum(f.normal.z*f.calc_area() for f in bm.faces)<0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("Trim",bm,True,50)
tag()
