# frunk.py (Porshe 992): front boot. Tag hatchin = stays on the car (seal, cover, carpeted tub, small things), hoodin = under the bonnet, moves with it
from mathutils.geometry import delaunay_2d_cdt
tag("hatchin"); _L=np.array(max(PD["hood"]["loops"],key=len),float); _k=next(i for i in range(4,len(_L)) if _L[i][0]<.004); HL=_L[:_k+1]; _t=int(np.argmax(HL[:,1]))      # half outline: middle of the front edge, side, rear corner, middle of the rear edge
def rs(P,step):
    P=np.array(P,float); s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]; n=max(2,int(round(s[-1]/step))+1); return np.stack([np.interp(np.linspace(0,s[-1],n),s,P[:,k]) for k in range(3)],1)
SD=HL[:_t+1]; SD=SD[SD[:,1]<-.815]; RE=HL[_t:]; RE=RE[RE[:,0]<.615]
def frame_(P):      # outward direction in plan
    t=np.gradient(P[:,:2],axis=0); w=np.stack([t[:,1],-t[:,0]],1); w/=np.linalg.norm(w,axis=1)[:,None]; c=P[:,:2]-[0,-1.5]; w*=np.sign((w*c).sum(1)).max() if (np.sign((w*c).sum(1))>0).mean()>.5 else -1
    for _ in range(2): w[1:-1]=w[1:-1]*.5+(w[:-2]+w[2:])*.25; w/=np.linalg.norm(w,axis=1)[:,None]
    return w
SD,RE=rs(SD,.038),rs(RE,.045)
def lowz(x,y,r=.006): q=[outz(max(.0005,x+a),y+b) for a in (-r,0,r) for b in (-r,0,r)]; return min([v for v in q if v] or [.86])
SEAL=((.0060,-.0200),(-.0030,-.0250),(-.0075,-.0240),(-.0100,-.0210),(-.0140,-.0195),(-.0180,-.0210),(-.0200,-.0260),(-.0260,-.0440))
INNR=[]
for P in (SD,RE):
    w=frame_(P); w[0 if P is SD else -1]=(0,-1) if P is SD else (0,1); R=[]
    for p,n in zip(P,w): R.append([(max(0,p[0]+n[0]*a) if p[0]>.001 else 0,p[1]+n[1]*a,p[2]+b-(.005 if P is RE else 0)) for a,b in SEAL])
    INNR.append([r[-1] for r in R])
    if P is SD: R=[[(p[0]+n[0]*.0085,p[1]+n[1]*.0085,p[2]-.0090)]+r for p,n,r in zip(P,w,R)]      # wall up to the wing's return: no light beside the open bonnet
    else:      # wall below the rear seal, seen from the driver's seat
        for s in (1,-1): skin("Trim",[[(s*x,y,z+.004),(s*x,y,z-.170)] for x,y,z in INNR[-1]],lambda c:Vector((0,1,0)),60)
    for s in (1,-1): skin("Trim",[[(s*x,y,z) for x,y,z in r] for r in R],lambda c:Vector((-c.x*.4,(-1.5-c.y)*.4,1)),60)
# dark corner under the pointed rear end of the bonnet
tp=[(-.850,),(-.825,),(-.800,),(-.775,),(-.745,)]; R=[]
xs_o=lambda y:float(np.interp(y,HL[:_t+1,1],HL[:_t+1,0])); xs_r=lambda y:float(np.interp(-y,-HL[_t:,1],HL[_t:,0]))
for (y,) in tp: a,b=xs_r(y)-.030,xs_o(y)+.006; R.append([(a+(b-a)*k,y,min(lowz(a+(b-a)*k,y),.90)-.0275) for k in (0,.33,.66,1)])
for s in (1,-1): skin("Trim",[[(s*x,y,z) for x,y,z in r] for r in R],UPV,60)
# cover between the seal and the mouth of the tub
def rrec(hx,y0,y1,r,m=6,ny=5,nx=4):      # half outline, front middle to rear middle
    P=[(hx-r,y0)]; P=[(x,y0) for x in np.linspace(0,hx-r,nx)][:-1]+[(hx-r+r*math.sin(a),y0+r-r*math.cos(a)) for a in np.linspace(0,pi/2,m)]+[(hx,y) for y in np.linspace(y0+r,y1-r,ny)][1:-1]+[(hx-r+r*math.cos(a),y1-r+r*math.sin(a)) for a in np.linspace(0,pi/2,m)]+[(x,y1) for x in np.linspace(hx-r,0,nx)][1:]; return P
zcov=lambda x,y:lowz(x,y)-.0460
MO=rrec(.382,-1.985,-1.440,.090); poly=[(p[0],p[1]) for p in INNR[0]]+[(p[0],p[1]) for p in INNR[1]]; ZP={(round(p[0],5),round(p[1],5)):p[2] for q in INNR for p in q}
poly=poly+[(0,y) for y in np.linspace(poly[-1][1],-1.440,7)[1:-1]]+MO[::-1]+[(0,y) for y in np.linspace(-1.985,poly[0][1],3)[1:-1]]
def inside(x,y,Q=poly):
    c=False
    for (a,b),(d,e) in zip(Q,Q[1:]+Q[:1]):
        if (b>y)!=(e>y) and x<(d-a)*(y-b)/(e-b)+a: c=not c
    return c
_pa=np.array(poly); GP=[(x,y) for x in np.arange(.06,.70,.065) for y in np.arange(-2.10,-.80,.065) if inside(x,y) and np.min(np.hypot(_pa[:,0]-x,_pa[:,1]-y))>.030]
r_=delaunay_2d_cdt([Vector(p) for p in poly+GP],[],[list(range(len(poly)))],1,1e-6); V2=[(v.x,v.y,ZP.get((round(v.x,5),round(v.y,5)),None)) for v in r_[0]]; V2=[(x,y,z if z is not None else zcov(x,y)) for x,y,z in V2]
for s in (1,-1):
    bm=BM(); vs_=[bm.verts.new((s*x,y,z)) for x,y,z in V2]
    for f in r_[2]:
        g=bm.faces.new([vs_[i] for i in f]); g.normal_update(); g.normal.z<0 and g.normal_flip()
    add_bm("Trim",bm,False,50)
#---- tub
RG=[[(x,y,zcov(x,y)) for x,y in MO]]
for (hx,y0,y1,r),zf in (((.376,-1.979,-1.446,.086),lambda x,y,z:z-.0030),((.371,-1.974,-1.452,.082),lambda x,y,z:z-.0110),((.366,-1.966,-1.470,.078),lambda x,y,z:min(z-.030,.640)),((.360,-1.958,-1.505,.074),lambda x,y,z:min(z-.036,.560)),((.352,-1.948,-1.538,.066),lambda x,y,z:.500),((.349,-1.943,-1.548,.062),lambda x,y,z:.300),((.345,-1.938,-1.553,.058),lambda x,y,z:.214),((.337,-1.930,-1.561,.052),lambda x,y,z:.196),((.318,-1.911,-1.580,.040),lambda x,y,z:.189)): Q=rrec(hx,y0,y1,r); RG.append([(x,y,zf(x,y,z0)) for (x,y),(_,_,z0) in zip(Q,RG[0])])
cT=Vector((0,-1.74,.40))
for s in (1,-1):
    skin("Trim",[[(s*x,y,z) for x,y,z in r] for r in RG[:3]],lambda c:Vector((-c.x,cT.y-c.y,.35)),60); skin("Interior",[[(s*x,y,z) for x,y,z in r] for r in RG[2:]],lambda c:Vector((-c.x,cT.y-c.y,max(0,.30-c.z)*3)),50); skin("Interior",[[(s*x,y,z) for x,y,z in RG[-1]],[(0,y,z) for x,y,z in RG[-1]]],UPV,40)
# mat with a light edge, ribs, small bag with strap, red pouch, lamp, latch, fluid caps and a ribbed cover behind the tub
Q=rcorner([(-.290,-1.890),(.290,-1.890),(.290,-1.600),(-.290,-1.600)],.030,4); plate3("Interior",[(Q,0),(Q,.006),([(x*.985,-1.745+(y+1.745)*.97) for x,y in Q],.008)],lambda x,y,d:(x,y,.1885+d),35); skin("InteriorTrim",[[(x*k,-1.745+(y+1.745)*j,.1970) for x,y in Q] for k,j in ((.960,.920),(.945,.890))],UPV,60,True)
add_bm("Seats",loft([[(-.215+a*k,-1.640+b*k,z) for a,b in rcorner([(-.095,-.055),(.095,-.055),(.095,.055),(-.095,.055)],.026,4)] for z,k in ((.196,.94),(.206,1),(.262,1.0),(.278,.95),(.284,.84))]),False,50); rbox((-.215,-1.640,.2850),(.030,.114,.004),.001,"InteriorTrim"); rbox((-.215,-1.697,.245),(.034,.006,.022),.002,"Trim")
add_bm("Accents",loft([[(.225+a*k,-1.640+b*k,z) for a,b in rcorner([(-.075,-.045),(.075,-.045),(.075,.045),(-.075,.045)],.016,4)] for z,k in ((.196,.96),(.203,1),(.240,1),(.248,.94))]),False,45); rbox((.225,-1.640,.2490),(.110,.010,.003),0,"InteriorTrim"); rbox((.225,-1.640,.2490),(.010,.060,.003),0,"InteriorTrim")
rbox((0,-1.5445,.455),(.060,.006,.018),.002,"InteriorTrim"); rbox((0,-1.5490,.455),(.050,.004,.011),.001,"Trim")
z0=zcov(0,-2.050); rbox((0,-2.050,z0+.004),(.070,.040,.010),.002,"Trim"); tube_("Chrome",[(-.018,-2.050,z0+.004),(-.018,-2.050,z0+.017),(0,-2.050,z0+.019),(.018,-2.050,z0+.017),(.018,-2.050,z0+.004)],.0030,8)
def onc(x,y,l=0): return (x,y,zcov(abs(x),y)+l)
for y0,y1,hw in ((-1.395,-1.130,.250),):      # ribbed cover
    Q=rcorner([(-hw,y0),(hw,y0),(hw*.94,y1),(-hw*.94,y1)],.024,4); ym=(y0+y1)/2; add_bm("Interior",loft([[onc(x*k,ym+(y-ym)*k,l) for x,y in Q] for l,k in ((-.004,1),(.006,1),(.0085,.975))],False,True),False,40)
    for i in range(7): y=y0+.040+i*.031; strips("Trim",[onc(x,y,.0085) for x in np.linspace(-hw*.80,hw*.80,7)],(0,-.1,1),.0045,.0003,.0022)
for x,y,r in ((.400,-1.300,.030),(-.400,-1.300,.030),(-.480,-1.180,.024)): c=Vector(onc(x,y)); disc("InteriorTrim",tuple(c),(0,-.12,1),r+.006,.0030,24); disc("Trim",tuple(c),(0,-.12,1),r,.0110,20); rbox(tuple(c+Vector((0,-.001,.0120))),(r*1.5,.007,.004),.001,"Trim")
for x,y in ((.30,-2.030),(.440,-1.620),(.470,-1.480),(.560,-1.120),(.360,-1.060),(.120,-1.080)): [button("InteriorTrim",Vector(onc(s*x,y)),(0,-.1,1),.0060,.0030,10) for s in (1,-1)]
#---- pressed panel under the bonnet
tag("hoodin"); FE=np.array([p for p in SD if p[1]<-2.09]); yF=lambda x:float(np.interp(x,FE[:,0],FE[:,1])); yR=lambda x:float(np.interp(x,HL[_t:][::-1,0],HL[_t:][::-1,1]))
HT_=BVHTree.FromPolygons([tuple(p) for p in PD["hood"]["v"]],PD["hood"]["f"][:2*PD["hood"]["nsurf"]])
def hz(x,y):
    q=[HT_.ray_cast(Vector((x+a,y+b,2)),Vector((0,0,-1)))[0] for a in (-.006,0,.006) for b in (-.006,0,.006)]; q=[h.z for h in q if h]; return min(q) if q else lowz(x,y)
FC=[(0,1),(.10,1),(.125,0),(.44,0),(.465,1),(.56,1),(.585,0),(.86,0),(.885,1),(.985,1),(1,2)]; VC=[(0,2),(.012,1),(.080,1),(.095,0),(.300,0),(.315,1),(.370,1),(.385,0),(.620,0),(.635,1),(.690,1),(.705,0),(.900,0),(.915,1),(.985,1),(1,2)]
R=[]
for v,a in VC:
    ys_=-2.080+(-.800+2.080)*v; X=xs_o(ys_)-.022; r=[]
    for f,b in FC: y0=yF(min(f*.345,.345))+.022; y1=min(yR(min(f*(xs_o(-.800)-.022),.690))-.022,-.800); y=y0+(y1-y0)*v; x=f*X; d=.0125 if 2 in (a,b) else .0235 if 1 in (a,b) else .0135; r.append((x,y,hz(x,y)-d))
    R.append(r)
for s in (1,-1): skin("Trim",[[(s*x,y,z) for x,y,z in r] for r in R],DN,30)
h=hz(0,-2.055); rbox((0,-2.055,h-.0270),(.050,.030,.010),.002,"InteriorTrim"); rbox((0,-2.115,hz(0,-2.115)-.0170),(.080,.012,.007),.002,"Accents")      # catch plate, release tab
for s in (1,-1): rbox((s*.560,-.960,hz(.560,-.960)-.0265),(.028,.110,.006),.0015,"InteriorTrim",30,0); [button("Chrome",(s*.560,y,hz(.560,y)-.0290),(0,0,-1),.0055,.0030,8) for y in (-.995,-.930)]
tag()
