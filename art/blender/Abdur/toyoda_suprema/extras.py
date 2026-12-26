# extras.py (Suprema): openings in panels get a real inside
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
tag("p_hood"); P,N,O=holeset("hood",1,[(-.003,.0030,0),(.0015,.0035,0),(.0045,.0120,.5),(.0085,.0260,1)],"Shadow","Trim")
tag("d_mirror"); holeset("pillar",1,[(-.004,.0035,0)],"Trim")
tag("p_pillar"); skirt("pillar",lambda p,o:p[2]<.90 and p[1]<.0,.018,.004,"Trim",which=0)
# high brake light in the trailing edge of the wing, aerial fin
tag("d_top"); R=[]
for x in np.linspace(-.135,.135,9): y,z=spx(abs(x),0,Wo),spx(abs(x),1,Wo); R.append([(x,y-.0006,z-.0085),(x,y+.0022,z-.0080),(x,y+.0022,z-.0028),(x,y-.0006,z-.0022)])
add_bm("Taillights",loft(R),False,30)
tag("p_roof"); R=[]
for t,w,h in ((0,.0030,.003),(.06,.0110,.010),(.25,.0200,.024),(.55,.0225,.043),(.80,.0190,.056),(.95,.0100,.060),(1,.0025,.055)):
    y=.800+.150*t; z=(SKIN.ray_cast(Vector((0,y,2)),Vector((0,0,-1)))[0]).z; R.append([(-w,y,z-.0030),(-w*.92,y+.004*t,z+h*.35),(-w*.45,y+.012*t,z+h*.85),(0,y+.014*t,z+h),(w*.45,y+.012*t,z+h*.85),(w*.92,y+.004*t,z+h*.35),(w,y,z-.0030)])
add_bm("Trim",loft(R),False,60)
tag()
# dark plate behind the slit under the outer tip of each tail lamp
tag("d_rear")
for s in (1,-1):
    f=[(.700,1.8800,.585),(.700,1.8800,.722),(.806,1.6900,.722),(.806,1.6900,.585)]; ms["Shadow"].add([(s*x,y,z) for x,y,z in f],[(s*.89,.45,0)]*4,[(0,1,2,3) if s<0 else (3,2,1,0)],False)
tag()
