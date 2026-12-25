# details.py : hand-built exterior parts. Runs inside asm.py after detkit. Numbers are measured (probe2.py, slices.py) or read off the grid pictures.
KX=.95/1500; SL=json.load(open(W+"/slices.json")); fp=lambda a,b:(a*KX,.8-b*KX); rp=lambda a,b:(.95-a*KX,1.-b*KX)
for n,d in pickle.load(open(W+"/patches.pkl","rb")).items():
    if n not in globals().get("SKIPP",()): ms[d["part"]].add(d["v"],d["n"],d["f"],True)
def sup(sec,n,ph=.5):
    """ring of n points on a convex section: the extreme point in each direction, so corners stay corners."""
    P=np.array(sec); k=(np.arange(n)+ph)*2*pi/n; D_=np.stack([np.cos(k),np.sin(k)],1); return P[np.argmax(P@D_.T,0)]
def clean(bm): bmesh.ops.dissolve_degenerate(bm,dist=2e-4,edges=bm.edges[:]); bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>4]); return bm
def bar(part,p,q,h,d,w=None,taper=1.,mirror=True):
    """box bar from p to q (x,y,z = front middle), h high, d deep"""
    p,q=Vector(p),Vector(q); t=(q-p).normalized(); up=Vector((0,-1,0)).cross(t).normalized(); up=up if up.z>=0 else -up
    if abs(up.z)<.3: up=up if up.x>=0 else -up
    R=[[c+up*(-h/2*k),c+up*(h/2*k),c+up*(h/2*k)+Vector((0,d,0)),c+up*(-h/2*k)+Vector((0,d,0))] for c,k in ((p,1.),(q,taper))]; add_bm(part,loft(R),mirror,30)
def recess(part,P,yb,cap=True,ang=30,skip=()):
    """walls from a front outline back to depth yb (callable or number of metres to go in), with a floor"""
    bm=BM(); a=[bm.verts.new(p) for p in P]; b=[bm.verts.new(yb(p)) for p in P]; n=len(P); c=sum((Vector(p) for p in P),Vector())/n
    for i in range(n):
        j=(i+1)%n
        if abs(P[i][0])<1e-6 and abs(P[j][0])<1e-6 or i in skip: continue
        f=bm.faces.new((a[i],a[j],b[j],b[i])); f.normal_update(); (f.normal.dot(c-Vector(P[i])*.5-Vector(P[j])*.5)<0) and f.normal_flip()
    if cap:
        f=bm.faces.new(b); f.normal_update(); s=-1 if c.y<0 else 1; (f.normal.y*s<0) and f.normal_flip(); bmesh.ops.triangulate(bm,faces=[f])
    add_bm(part,bm,True,ang)
tag('d_front')
#================================================================ FRONT
yG=lambda x:float(np.interp(abs(x),[0,.11,.25,.40,.46,.50,.56,.60,.65,.70],[-2.263,-2.260,-2.254,-2.237,-2.218,-2.195,-2.170,-2.145,-2.105,-2.070]))
yTilt=lambda z:float(np.interp(z,[.33,.37,.42,.50,.56,.60],[.012,.007,.001,0,.005,.008]))
def g3(a,b,dy=0): x,z=fp(a,b); return Vector((x,yG(x)+yTilt(z)+dy,z))
C1=[(182,331),(209,368),(167,446),(194,478),(152,549),(177,580),(131,656),(159,684),(118,740)]; C2=[(445,331),(469,367),(407,446),(434,476),(376,549),(399,578),(331,656),(364,684),(309,740)]; C3=[(692,331),(690,352),(652,440),(671,470),(600,546),(621,578),(545,655),(571,684),(505,740)]
for C in (C1,C2,C3):
    for i in range(0,8,2):
        A_,R_,B_=C[i],C[i+1],C[i+2]; w0,w1=(9,9) if i<6 else (9,2); lf=(-w0,3); lb=(-w1,1)
        F_=[g3(A_[0]+lf[0],A_[1]+lf[1],.004),g3(*A_),g3(*R_,.006),g3(*B_),g3(B_[0]+lb[0],B_[1]+lb[1],.004)]; bm=BM(); a=[bm.verts.new(p) for p in F_]; b=[bm.verts.new((p.x,g3(p.x/KX,(.8-p.z)/KX).y+.013,p.z)) for p in F_]
        bm.faces.new((a[0],a[1],a[3],a[4])); bm.faces.new((a[1],a[2],a[3])); [bm.faces.new((a[k],b[k],b[(k+1)%5],a[(k+1)%5])) for k in range(5)]
        bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); f=bm.faces[:][1]; f.normal_update(); (f.normal.y>0) and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("GrilleMesh",bm,True,20)
for p,q in [((0,357),(173,335)),((0,470),(158,448)),((0,580),(143,551)),((0,682),(122,658)),((209,368),(436,334)),((194,478),(398,449)),((177,580),(367,551)),((159,684),(322,658)),((469,367),(683,336)),((434,476),(643,442)),((399,578),(591,549)),((364,684),(536,658)),((671,470),(905,428)),((621,578),(812,543)),((571,684),(694,660)),((948,400),(1060,374))]: bar("GrilleMesh",g3(*p,.004),g3(*q,.004),.0058,.009)
F_=[g3(918,360,0),g3(948,400,.004),g3(872,474,.002),g3(850,394,.004)]; F_[0].y+=.004; add_bm("GrilleMesh",loft([F_,[p+Vector((0,.013,0)) for p in F_]]),True,20)
def flat_(part,poly,dy,mirror=True,sub=60):
    P=[]; 
    for (a,b),(c,d) in zip(poly,poly[1:]+poly[:1]): k=max(1,int(abs(c-a)/sub)); P+=[(a+(c-a)*t/k,b+(d-b)*t/k) for t in range(k)]
    bm=BM(); f=bm.faces.new([bm.verts.new(g3(*p,dy)) for p in P]); f.normal_update(); (f.normal.y>0) and f.normal_flip(); bmesh.ops.triangulate(bm,faces=[f]); add_bm(part,bm,mirror,40)
flat_("Trim",[(0,482),(512,478),(566,334),(705,334),(678,395),(853,391),(872,476),(880,480),(648,645),(0,645)],.0135)
flat_("Shadow",[(0,330),(705,330),(765,325),(880,350),(1090,400),(1020,428),(942,466),(890,494),(760,610),(640,718),(596,742),(0,742)],.045)
# frame round the grille opening: one ridge that follows its outline
FP=[(0,323),(300,323),(600,321),(700,320),(765,316),(880,340),(1000,367),(1112,399),(1020,436),(942,476),(890,504),(825,562),(760,620),(700,674),(640,727),(600,751),(300,752),(0,752)]
FY=[-2.2561,-2.2495,-2.2255,-2.2149,-2.1932,-2.156,-2.1142,-2.0703,-2.122,-2.172,-2.1826,-2.200,-2.2129,-2.221,-2.2277,-2.2314,-2.2433,-2.2469]; RR=[]
for i,(a,b) in enumerate(FP):
    p,q=np.array(FP[max(i-1,0)],float),np.array(FP[min(i+1,len(FP)-1)],float); c=np.array((a,b),float); d0=(c-p)/max(np.linalg.norm(c-p),1e-9); d1=(q-c)/max(np.linalg.norm(q-c),1e-9); n0,n1=np.array((d0[1],-d0[0])),np.array((d1[1],-d1[0]))
    if i==0: n0=n1=np.array((0,-1.))
    if i==len(FP)-1: n0=n1=np.array((0,1.))
    m=n0+n1; m=m/max(m@n0,.75); RR.append([(max((c+m*o)[0]*KX,0),FY[i]+dy,.8-(c+m*o)[1]*KX) for o,dy in ((8,.006),(3.5,0),(-2.5,0),(-7,.008),(-7,.045),(8,.045))])
add_bm("Trim",loft(RR,False,False),True,40)
# side intake: hole beside the textured panel, slats, ribs on the panel
IP=[(1222,566,-2.040),(1146,769,-2.050),(1254,904,-1.980),(1298,911,-1.930),(1304,886,-1.925),(1277,730,-1.985),(1240,580,-2.030)]
recess("Shadow",[(fp(a,b)[0],y+.012,fp(a,b)[1]) for a,b,y in IP],lambda p:(p[0],p[1]+.055,p[2]))
for a0,a1,b,y0,y1 in ((1219,1246,606,-2.0463,-2.030),(1186,1266,687,-2.0583,-2.0115),(1160,1285,768,-2.0581,-1.9796),(1212,1299,848,-2.0021,-1.9473)): bar("Trim",(a0*KX,y0+.012,fp(0,b)[1]),(a1*KX,y1+.012,fp(0,b)[1]),.008,.03)
for a0,a1,b,y0,y1 in ((1294,1326,606,-2.0105,-1.996),(1318,1348,687,-1.970,-1.950),(1333,1364,768,-1.935,-1.914),(1350,1380,848,-1.885,-1.860)): bar("Trim",(a0*KX,y0,fp(0,b)[1]),(a1*KX,y1,fp(0,b)[1]),.009,.022)
_pt=pickle.load(open(W+"/patches.pkl","rb")); _d=_pt["fi_panel"]; PB=BVHTree.FromPolygons(_d["v"],_d["f"][:_d["nf"]])
def onpanel(a,b,lift):
    x,z=fp(a,b); h=PB.ray_cast(Vector((x,-4,z)),Vector((0,1,0))); return Vector((x,h[0].y-lift,z)) if h[0] else None
for r in range(5):
    y0=572+r*64; x0=990-(y0-557)*.72+8; x1=(1214-(y0-560)*.345-8) if y0<760 else 1142+(y0-770)*.8-12; n=max(3,int((x1-x0)/46)); 
    for i in range(n):   # zigzag ribs, three-dimensional
        a,b=x0+(x1-x0)*(i+.06)/n,x0+(x1-x0)*(i+.94)/n; m=(a+b)/2
        for (p0,q0),(p1,q1) in (((a,y0+4),(m-3,y0+52)),((m+3,y0+52),(b,y0+4))):
            P=[onpanel(p0,q0,-.0005),onpanel(p1,q1,-.0005)]
            if None in P: continue
            t=(P[1]-P[0]).normalized(); s_=Vector((0,-1,0)).cross(t).normalized()*.0021; top=[p+Vector((0,-.0036,0)) for p in P]; bm=BM(); v=[bm.verts.new(q) for q in (P[0]-s_,top[0],P[0]+s_,P[1]-s_,top[1],P[1]+s_)]; bm.faces.new((v[0],v[1],v[4],v[3])); bm.faces.new((v[1],v[2],v[5],v[4]))
            for f in bm.faces: f.normal_update(); (f.normal.y>0) and f.normal_flip()
            add_bm("GrilleMesh",bm,True,20)
# lower intake
yB=lambda x:float(np.interp(abs(x),[0,.2,.4,.6],[-2.212,-2.207,-2.192,-2.158]))
recess("Shadow",[(fp(a,b)[0],yB(fp(a,b)[0])+.004,fp(a,b)[1]) for a,b in ((0,834),(200,834),(400,834),(560,836),(640,838),(700,853),(820,896),(940,937),(700,938),(400,938),(200,938),(0,938))],lambda p:(p[0],-2.062+max(abs(p[0])-.4,0)*.15,p[2]))
for b in (849,874,899,924): bar("Trim",(0,-2.0867,fp(0,b)[1]),(472*KX,-2.0867,fp(0,b)[1]),.007,.018)
bar("Trim",(277*KX,yB(.17)+.006,fp(0,838)[1]),(242*KX,yB(.15)+.006,fp(0,935)[1]),.007,.10)
# splitter lip
S=[[(x,p[0],p[1]) for p in sup(s,10)] for x,s in SL["split"]]; add_bm("Trim",clean(loft(S,False,True)),True,30)
tag('d_headlamp')
# headlamps: closed housing behind the cover, three projectors, light line along the lower edge
_L=PD["lampF"]; ns=_L["nsurf"]; IN=Vector((-.42,.55,0)).normalized()*.075; v=[tuple(Vector(p)+IN) for p in _L["v"][:len(_L["v"])]]; ms["Shadow"].add(v,_L["n"][:sum(len(f) for f in _L["f"][:ns])],_L["f"][:ns],True)
A_=max(_L["loops"],key=len)[::2]; add_bm("Trim",loft([[tuple(p) for p in A_],[tuple(Vector(p)+IN) for p in A_]],False,False),True,35)
_f=ms["Trim"].f; cov=BVHTree.FromPolygons(_L["v"],_L["f"][:ns])
for x,z,r in ((.612,.600,.0235),(.678,.604,.0235),(.744,.612,.0265)):
    y=cov.ray_cast(Vector((x,-4,z)),Vector((0,1,0)))[0].y; dp=.034 if x<.7 else .050; ax=(.12,-1,0); c=(x,y+dp,z)
    add_bm("Chrome",lathe(c,ax,[(r*.80,-.004),(r*.86,.004),(r,.006),(r*1.04,.002),(r*1.04,-.03 if x<.7 else -.012)],18),True,30); add_bm("Headlights",lathe(c,ax,[(r*.80,-.004),(r*.62,.003),(r*.3,.006)],18,False,True),True,60)
loopstrip("Headlights",_L,.006,.013,lift=-.010,sym=False,th=.004)
tag('d_rear')
#================================================================ REAR
c=(.610,2.297,.329); add_bm("GrilleMesh",lathe(c,(0,1,0),[(.050,-.11),(.050,-.012),(.052,-.004),(.0565,0),(.061,-.004),(.0625,-.012),(.0615,-.10)],28),True,35); add_bm("Shadow",lathe((c[0],2.19,c[2]),(0,1,0),[(.050,.0),(.0,.0)][:1]+[(.004,-.002)],28,False,True),True,35)
arc=[(537+148*math.cos(a),1068-140*math.sin(a)) for a in np.linspace(0.02,pi-.02,13)]; arc=[(685,1057)]+arc[1:-1]+[(389,1057)]; recess("Shadow",[(rp(a,b)[0],2.262-.05*abs(t),rp(a,b)[1]) for (a,b),t in zip(arc,np.zeros(15))],lambda p:(p[0],2.12,p[2]),skip=(12,))
def fin_(x,prof,base):
    add_bm("Trim",loft([[(x-wb,yb,z),(x-wf,y,z),(x+wf,y,z),(x+wb,yb,z)] for z,y,wf,wb in prof for yb in [base(y)]]),True,30)
for x,o in ((.478,0),(.181,1)):
    k=(.0375,.0373)[o]; Y_=((2.3523,2.362),(2.3937,2.4016))[o]; L_=((2.3626,2.3388,2.2238),(2.3997,2.3753,2.2501))[o]
    fin_(x,[(.4585,Y_[0]-.002,.004,.0065),(.4365,Y_[1],.0065,.009)],lambda y:y-.022); fin_(x,[(.4155,L_[0]+.004,.0065,.008),(.405,L_[0],.0065,.010),(.341,L_[1],.0055,.011),(.321,L_[2]+.004,.004,.008)],lambda y:min(y-.03,L_[0]-.06))
tag('d_spoiler')
# plate light bar stays out; spoiler
SP=[(x,[p for p in s if p[1]>1.0685]) for x,s in SL["spoiler"] if round(x,2) not in(0,.46,.48)]; SP=[(0.,[(y+.002,z) for y,z in SP[0][1]])]+SP; add_bm("Trim",clean(loft([[(x,y,z) for y,z in sup(s,12)] for x,s in SP],False,True)),True,30)
def post(x,rows,mirror):
    R=[]
    for z,y0,y1,hw in rows: R.append([(x+a*hw,(y0+y1)/2+b*(y1-y0)/2,z) for a,b in ((-.7,-1),(.7,-1),(1,-.6),(1,.6),(.7,1),(-.7,1),(-1,.6),(-1,-.6))])
    add_bm("Trim",loft(R,False,False),mirror,40)
zt=lambda x,y:outz(x,y) or 1.045
def foot_(x,rows):   # smooth tapered foot: leans forward, slim at the waist, flared where it meets the wing and the lid
    R=[]; m=14
    for z,y0,y1,hw in rows: R.append([(x+hw*math.cos(2*pi*i/m),(y0+y1)/2+(y1-y0)/2*math.copysign(abs(math.sin(2*pi*i/m))**.8,math.sin(2*pi*i/m)),z) for i in range(m)])
    add_bm("Trim",loft(R,False,False),True,50)
_z0=min(zt(.472,2.20),1.052)-.001; foot_(.472,[(_z0+(1.0925-_z0)*t,y0,y1,hw) for t,y0,y1,hw in ((0,2.170,2.230,.0195),(.12,2.166,2.229,.0165),(.35,2.158,2.229,.0150),(.62,2.150,2.233,.0160),(.85,2.142,2.239,.0195),(1,2.136,2.244,.0240))])
post(0,[(1.0455,2.193,2.222,.007),(1.0885,2.192,2.232,.008)],False)
tag('d_mirror')
#================================================================ SIDES
# mirror housing: measured sections resampled between three guide lines (top edge, front seam, bottom edge), each line smoothed along the mirror
MZ=lambda x:.950+.012*(x-.915)/.15   # front seam
def mtracks(nt=8,nb=6):
    G=[];X=[]
    for x,s in SL["mirror"]:
        if x>1.062: continue
        P=np.array(s,float); a=int(np.argmax(P.sum(1))); b=int(np.argmax(P[:,0]-P[:,1])); path=P[a:b+1] if b>a else np.r_[P[a:],P[:b+1]]
        k=next(i for i in range(len(path)-1) if path[i][1]>=MZ(x)>path[i+1][1]); t=(path[k][1]-MZ(x))/(path[k][1]-path[k+1][1]); F=path[k]*(1-t)+path[k+1]*t
        F=np.array([min(q[0] for q in path if abs(q[1]-MZ(x))<.024),MZ(x)]); path=[np.array(q) for q in path]   # skip the groove around the seam
        for q in path[:k+1]+path[k+1:]: q[0]=max(q[0],F[0])
        for h in range(1,k+1): path[h][0]=min(path[h][0],path[h-1][0])
        for h in range(len(path)-2,k,-1): path[h][0]=min(path[h][0],path[h+1][0])
        def rs(Q,n):
            L=np.r_[0,np.cumsum(np.linalg.norm(np.diff(Q,axis=0),axis=1))]; return np.stack([np.interp(np.linspace(0,L[-1],n),L,Q[:,c]) for c in (0,1)],1)
        G.append(np.r_[rs(np.array(path[:k+1]+[F]),nt),rs(np.array([F]+path[k+1:]),nb)[1:]]); X.append(x)
    if 0: [print("sec",x,g[0].round(3),g[nt-1].round(3),g[-1].round(3)) for x,g in zip(X,G)]
    return (np.array(X),np.array(G)),nt
def mloc(X,V,x,h=.013):   # local straight-line fit
    w=np.exp(-((X-x)/h)**2)+1e-7*np.exp(-((X-x)/.05)**2); A=np.stack([np.ones(len(X)),X-x],1)*w[:,None]; return float(np.linalg.solve(A.T@np.stack([np.ones(len(X)),X-x],1)+np.diag([0,1e-12]),A.T@V)[0])
MC,MN=mtracks(); MT_=MC[1].shape[1]; MX0=[float(np.interp(i,[0,MN-1,MT_-1],[.862,.876,.894])) for i in range(MT_)]
def mpt(i,w,l=0):   # track i, position w 0..1 from the inner end to the tip
    x=MX0[i]+(1.060-MX0[i])*w; y,z=(mloc(MC[0],MC[1][:,i,c],x) for c in (0,1)); return Vector((x,y,z))
MW=[0,.12,.26,.40,.54,.67,.78,.87,.94,1.]; S=[[mpt(i,w) for i in range(MT_)] for w in MW]
tipc=sum(S[-1],Vector())/MT_; S+=[[tipc+(p-tipc)*k+Vector((d,0,0)) for p in S[-1]] for k,d in ((.80,.0050),(.40,.0085),(.02,.0095))]
def strip_(part,A,ang,flip=None,both=True):
    bm=BM(); v=[[bm.verts.new(p) for p in r] for r in A]
    for a,b in zip(v,v[1:]):
        for c in range(len(a)-1):
            q=[a[c],b[c],b[c+1],a[c+1]]; q=[p for n,p in enumerate(q) if all((p.co-o.co).length>1e-5 for o in q[:n])]
            if len(q)>2: bm.faces.new(q)
    bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=1e-5); bm.normal_update(); t=sum(f.normal.dot(f.calc_center_median()-flip)*f.calc_area() for f in bm.faces); t<0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm(part,bm,both,ang)
MCN=Vector((.965,-.64,.970)); strip_("Mirrors",[r[:MN] for r in S],38,MCN); strip_("Mirrors",[r[MN-1:] for r in S],38,MCN)
bm=BM(); f=bm.faces.new([bm.verts.new(p) for p in S[0]]); f.normal_update(); f.normal.x>0 and f.normal_flip(); bmesh.ops.triangulate(bm,faces=[f]); add_bm("Mirrors",bm,True,20)
# rim, recess and glass
R=[]
for n,r in enumerate(S):
    T,B=r[0],r[-1]; h=(T-B).length; q=min(1,h/.05); m=(T+B)/2; U=(T-B)/max(h,1e-6); xi=.010*(n==0)-.003*(n>=len(S)-4)
    a=[T,T-U*.006*q+Vector((xi*.6,.0008,0)),T-U*.010*q+Vector((xi,-.007*q,0))]; b=[B+U*.010*q+Vector((xi,-.007*q,0)),B+U*.006*q+Vector((xi*.6,.0008,0)),B]; R.append((a,b))
for k in (0,1): strip_("Mirrors",[r[k] for r in R],35,Vector((.965,-.70,.97)))
strip_("Chrome",[[r[0][2],r[1][0]] for r in R[:9]],70,Vector((.965,-.70,.97))); strip_("Mirrors",[[r[0][2],r[1][0]] for r in R[8:]],70,Vector((.965,-.70,.97)))
bm=BM(); f=bm.faces.new([bm.verts.new(p) for p in R[0][0]+R[0][1]]); f.normal_update(); f.normal.y<0 and f.normal_flip(); bmesh.ops.triangulate(bm,faces=[f]); add_bm("Mirrors",bm,True,20)
tag('d_doorside')
# rubber lip closing the slot between the side glass and the belt strip
_zb=lambda y:float(np.interp(y,[-.72,-.55,-.3,0,.3,.5,.8,1.0,1.1],[.8955,.915,.938,.9622,.9836,.9957,1.0108,1.0193,1.023]))
for n in ("glassF","glassR"):
    P=sorted({(round(p[1],4),round(p[0],4),round(p[2],4)) for p in PD[n]["v"] if p[2]-_zb(p[1])<.0152}); P=[p for i,p in enumerate(P) if i==0 or p[0]-P[i-1][0]>.012]
    a,b=P[0],P[-1]; P=[(a[0]-.025,a[1]+.0015,a[2]-.001)]+P+[(b[0]+.02,b[1]-.001,b[2]+.0008)]
    strip_("Trim",[[Vector((x-.0010,y,z+.0015)),Vector((x-.0040,y,z-.0170))] for y,x,z in P],60,Vector((0,0,.9)))
tag('d_repeater')
# side repeater strip just under the front seam
R=[]
for w in np.linspace(.42,.97,9):
    p=mpt(MN-1,w); q_=mpt(MN,w); u=(q_-p).normalized(); o=(mpt(MN-1,min(w+.02,1))-mpt(MN-1,w-.02)).cross(u); o=(o if o.y<0 else -o).normalized(); k=min(1,(w-.42)*8+.15); R.append([p+u*.0012+o*.0016,p+u*(.0012+.0062*k)+o*.0016])
strip_("Headlights",R,60,MCN)
tag('d_mirror')
# arm from the door to the housing
add_bm("Trim",loft([[(x,(y0+y1)/2+a*(y1-y0)/2,(z0+z1)/2+b*(z1-z0)/2) for a,b in ((-1,-.35),(-.80,-.85),(-.4,-1),(.6,-1),(.92,-.8),(1,-.2),(.92,.6),(.55,.95),(-.1,.9),(-.65,.35))] for x,y0,y1,z0,z1 in ((.8120,-.800,-.640,.902,.934),(.826,-.790,-.638,.9025,.941),(.845,-.765,-.634,.904,.948),(.864,-.738,-.630,.906,.950),(.8765,-.720,-.626,.908,.950))]),True,50)
BP=[(-.886,None,.8800),(-.86,None,.8828),(-.83,None,.8860),(-.80,None,.8885),(-.77,None,.8912),(-.72,.8225,.8955),(-.55,.8212,.9150),(-.42,.8200,.9275),(-.3,.8182,.938),(-.15,.8150,.9500),(0,.8112,.9622),(.15,.8063,.9735),(.3,.8006,.9836),(.5,.7917,.9957),(.65,.7843,1.0035),(.8,.7758,1.0108),(1.0,.7633,1.0193),(1.10,.7565,1.0230),(1.2,None,1.0280),(1.35,None,1.0330),(1.455,None,1.0372)]
BP=[(y,x if x else (outx(y,z-.008) or outx(y,z-.02))+.0022,z) if x is None else (y,max([x]+[(outx(y+e,z-.007) or 0)+.0016 for e in (-.02,0,.02) if (outx(y+e,z-.007) or 0)<x+.008]),z) for y,x,z in BP]
add_bm("Trim",loft([[(x+a*t,y,z+b*t) for a,b in ((-.006,-.006),(-.0002,-.0052),(.0012,0),(-.0030,.0090),(-.008,.0137),(-.014,.0137),(-.021,.0105)) for t in (min(1,.25+(y+.886)*12),)] for y,x,z in BP],True,True),True,40)
tag('d_handle')
for k in ("handleF","handleR"): add_bm("Body",clean(loft([[(p[0],y,p[1]) for p in s] for y,s in SL[k]])),True,45)
_sk=[(-.991,SL["skirt"][1][1])]+SL["skirt"][1:]; S=[[(p[0]-.0006,y,p[1]) for p in sup(s,10)] for y,s in _sk]; add_bm("Trim",clean(loft(S)),True,30)
S=[]
for y,s in SL["skred"]: a=np.array(s); x=a[:,0].max()+.0008; S.append([(x-.003,y,a[:,1].min()),(x,y,a[:,1].min()),(x,y,a[:,1].max()),(x-.003,y,a[:,1].max())])
add_bm("Accents",loft(S),True,30)
tag('d_boot')
# ledge under the boot lid
_t=[(1500,452),(1300,450.5),(1100,449),(900,445),(780,441),(745,428),(692,386),(655,335),(634,306)]; _b=[(1500,471),(1300,470.5),(1100,470),(900,468),(772,465),(714,447),(668,398),(632,342),(606,305)]; R=[]
for (a,b),(c_,d) in zip(_t,_b):
    x,z=rp(a,b); x2,z2=rp(c_,d); y=rear_y(x,z+.006) or 2.25; y2=max(rear_y(x2,z2-q) or 0 for q in (.004,.008,.014,.02)); y2=y2 if y2>2.2 else 2.27; R.append([(x,y-.010,z+.004),(x2,y2-.004,z2-.002)])
LEDGE=R; bm=BM(); v=[[bm.verts.new(p) for p in r] for r in R]
for a,b in zip(v,v[1:]): f=bm.faces.new((a[0],b[0],b[1],a[1])); f.normal_update(); (f.normal.z<0) and f.normal_flip()
add_bm("Body",bm,True,60)
tag('d_bootunder')
# dark underside of the boot lip, down to the panel behind the light bar
_bb=BVHTree.FromPolygons(_pt["tl_back"]["v"],_pt["tl_back"]["f"]); R=[]
for x in np.linspace(0,.60,13):
    zl=float(np.interp(x,[0,.39,.60],[.932,.934,.948])); zb=float(np.interp(x,[0,.39,.60],[.8965,.8965,.920])); h=_bb.ray_cast(Vector((x,4,zb)),Vector((0,-1,0)))[0]; yl=rear_y(x,zl)
    if h and yl: R.append([(x,h.y-.002,zb),(x,yl-.007,zl)])
bm=BM(); v=[[bm.verts.new(p) for p in r] for r in R]
for a,b in zip(v,v[1:]): f=bm.faces.new((a[0],b[0],b[1],a[1])); f.normal_update(); (f.normal.z>0) and f.normal_flip()
add_bm("Trim",bm,True,60); print("lip rows",len(R))
tag('d_handle')
# scooped cup behind each door handle: a shallow dish shaded as a hollow
for yc,zc,ry,rz in ((.017,.853,.062,.040),(1.062,.941,.062,.040)):
    rows=[(1.,.0006,0.),(.80,.0011,.55),(.45,.0013,.30)]; vs=[];ns=[];fs=[]; m=20
    for q,l,k in rows:
        for i in range(m): a=2*pi*i/m; y,z=yc+ry*q*math.cos(a),zc+rz*q*math.sin(a); n0=SKIN.ray_cast(Vector((2,y,z)),Vector((-1,0,0))); nn=n0[1] if n0[1].x>0 else -n0[1]; vs.append((n0[0].x+l,y,z)); ns.append((nn+Vector((0,-math.cos(a)*k,-math.sin(a)*k))).normalized())
    n0=SKIN.ray_cast(Vector((2,yc,zc)),Vector((-1,0,0))); vs.append((n0[0].x+.0014,yc,zc)); ns.append(n0[1] if n0[1].x>0 else -n0[1])
    for r in range(2):
        for i in range(m): j=(i+1)%m; fs.append((r*m+i,r*m+j,(r+1)*m+j,(r+1)*m+i))
    fs+=[(2*m+i,2*m+(i+1)%m,3*m) for i in range(m)]; ms["Body"].add(vs,[tuple(ns[i]) for f in fs for i in f],fs,True)
tag('d_top')
#================================================================ TOP
S=[]
for z,y0,y1,w in ((None,1.018,1.188,.039),(1.38,1.040,1.1875,.030),(1.40,1.078,1.187,.0145),(1.415,1.124,1.186,.0100),(1.422,1.155,1.181,.0055)): S.append([(a*w,y0+(y1-y0)*b,z if z else (outz(a*w,y0+(y1-y0)*b) or 1.36)-.0005) for a,b in ((0,0),(.62,.22),(1,.62),(.45,1),(-.45,1),(-1,.62),(-.62,.22))])
add_bm("Trim",loft(S,False,True),False,38)
# slats and shut line on the rear pillar piece
_b=[BVHTree.FromPolygons(_pt[k]["v"],_pt[k]["f"][:_pt[k]["nf"]]) for k in ("win_C","win_R2")]; _k=1.15/1500
def onwin(a,b,l):
    y,z=.35+a*_k,1.36-b*_k; h=[t.ray_cast(Vector((2,y,z)),Vector((-1,0,0)))[0] for t in _b]; h=[q.x for q in h if q]; return (max(h)+l,y,z) if h else None
for a,b,c_ in ((1066,1138,248),(1100,1176,276),(1136,1236,307),(1180,1286,338),(1214,1340,374)):
    q=[[onwin(a+(b-a)*t,c_-3*t+d,.0007) for d in (-.6-1.4*t,.6+1.4*t)] for t in (0,.5,1)]
    if any(p is None for r in q for p in r): print("slat miss"); continue
    bm=BM(); v=[[bm.verts.new(p) for p in r] for r in q]
    for r0,r1 in zip(v,v[1:]): f=bm.faces.new((r0[0],r1[0],r1[1],r0[1])); f.normal_update(); (f.normal.x<0) and f.normal_flip()
    add_bm("Shadow",bm,True,60)
tag('d_fuel')
# fuel flap line, left side only
S=[]
for i in range(41):
    a=2*pi*i/40; S.append([(outx(1.454+r*math.cos(a),.890+r*math.sin(a))+.0005,1.454+r*math.cos(a),.890+r*math.sin(a)) for r in (.0836,.0850)])
bm=BM(); v=[[bm.verts.new(p) for p in r] for r in S]
for a,b in zip(v,v[1:]): f=bm.faces.new((a[0],b[0],b[1],a[1])); f.normal_update(); (f.normal.x<0) and f.normal_flip()
add_bm("Trim",bm,False,60)
tag('d_badge')
#---- badge (our own: a ring with a leaning E) and lettering
GLY["N"]=[[(.12,0),(.12,1)],[(.12,.93),(.88,.07)],[(.88,1),(.88,0)]]
def badge(z0,a,b,w,put,n=32):
    bm=BM(); R=[]
    for i in range(n):
        t=2*pi*i/n; c_,s_=math.cos(t),math.sin(t); R.append([bm.verts.new(put(c_*(a+o),z0+s_*(b+o),l)) for o,l in ((0,.0),(-w*.15,.004),(-w*.85,.004),(-w,.0))])
    for i in range(n):
        for k in range(3): f=bm.faces.new((R[i][k],R[(i+1)%n][k],R[(i+1)%n][k+1],R[i][k+1])); f.normal_update()
    for zz,x0,x1 in ((.52,-.36,.56),(0,-.52,.36),(-.52,-.68,.34)):
        h=b*.13; q=[(x0*a+(zz*b-h)*.35*a/b*.4,zz*b-h),(x1*a+(zz*b-h)*.35*a/b*.4,zz*b-h),(x1*a+(zz*b+h)*.35*a/b*.4,zz*b+h),(x0*a+(zz*b+h)*.35*a/b*.4,zz*b+h)]; v0=[bm.verts.new(put(x,z0+z,0)) for x,z in q]; v1=[bm.verts.new(put(x,z0+z,.0035)) for x,z in q]; bm.faces.new(v1); [bm.faces.new((v0[k],v0[(k+1)%4],v1[(k+1)%4],v1[k])) for k in range(4)]
    d=Vector(put(0,z0,1))-Vector(put(0,z0,0)); bm.normal_update()
    for f in bm.faces:
        if f.normal.dot(d)<0 and abs(f.normal.dot(d))>.2: f.normal_flip()
    add_bm("Trim",bm,False,35)
badge(.6556,.094,.0300,.0085,lambda x,z,l:(x,(front_y(x,z) or -2.24)-l*.8-.0004,z+l*.5)); badge(.966,.074,.0300,.007,lambda x,z,l:(x,(rear_y(x,z) or 2.2)+l+.0004,z))
sr=lambda u,z:(-u,(rear_y(-u,z) or 2.25)+.0016,z)
lettering("Trim","ELANTIS",0,.8085,.021,.17,sr,asp=.75,gap=3.55); lettering("Accents","N",.405,.8085,.024,.22,sr,asp=.95)
tag('d_top')
#---- wipers
for P in ([(-.314,-1.128),(-.45,-1.098),(-.60,-1.040),(-.738,-.962)],[(.317,-1.128),(.16,-1.138),(0,-1.143),(-.15,-1.140),(-.294,-1.130)]):
    add_bm("Trim",loft([[(x,y+a,(outz(x,y) or .93)+b) for a,b in ((-.006,.001),(-.003,.011),(.003,.011),(.006,.001))] for x,y in P]),False,30)
#---- wells, floor
add_bm("Shadow",loft([[(-.53,1.735,z),(.53,1.735,z),(.53,1.75,z),(-.53,1.75,z)] for z in (.232,.345)])); add_bm("Shadow",loft([[(-.60,-1.80,z),(.60,-1.80,z),(.60,-1.785,z),(-.60,-1.785,z)] for z in (.175,.30)])); wells((.372,.372),None,(.50,.600)); floor([(-2.02,-1.76,.62,.172),(-1.76,-.965,.49,.19),(-.965,.965,.838,.190),(.965,1.76,.49,.225),(1.76,2.12,.50,.32)])
if "dbgledge" in A: print("LEDGE",[(tuple(round(q,3) for q in a),tuple(round(q,3) for q in b)) for a,b in LEDGE])

# pillar sliver: one dark moulding over the thin painted line between the windscreen surround and the pillar
_fr=BVHTree.FromPolygons([Vector(p) for p in PD["frame"]["v"]],PD["frame"]["f"][:2*PD["frame"]["nsurf"]]); _su=BVHTree.FromPolygons([Vector(p) for p in PD["surr"]["v"]],PD["surr"]["f"][:2*PD["surr"]["nsurf"]]); R=[]; dr_=Vector((0,.8,-.6))
for y0 in np.linspace(-.93,.05,50):
    zs=float(np.interp(y0,[-.95,-.55,0],[.93,1.13,1.36])); runs=[]; on=False
    for k in range(420):
        x=.50+k*.0008; o=Vector((x,y0,zs))-dr_; f=_fr.ray_cast(o,dr_); u=_su.ray_cast(o,dr_); ok=f[0] is not None and f[3]<1.6 and not(u[0] is not None and u[3]<f[3]-.0002)
        if ok and not on: runs.append([f[0],f[0]])
        elif ok: runs[-1][1]=f[0]
        on=ok
    if len(runs)>1 and (runs[0][1]-runs[0][0]).length<.007 and (runs[1][0]-runs[0][1]).length<.016: R.append((runs[0][0],runs[1][0]))
    elif R and len(R)<6: R=[]
print("pillar sliver rows",len(R),[tuple(round(q,3) for q in r[0]) for r in (R[:1]+R[-1:])])
if len(R)>5: strip_("Trim",[[a+Vector((-.0025,0,0))-dr_*.0002,a-dr_*.0011,b-dr_*.0011,b+Vector((.0008,0,0))-dr_*.0004] for a,b in R],60,Vector((.3,0,.8)))
