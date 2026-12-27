# side.py (BMV M44): mirrors with the indicator let into the housing, door handles, wipers and cowl. Runs inside asm.py after rear.py
tag("d_top")      # dark plate under the gap between bonnet corner, wing and windscreen
def _u(x,y):
    h=[t.ray_cast(Vector((x,y,2)),Vector((0,0,-1)))[0] for t in (SKIN,)]; return (h[0].z if h[0] else .955)-.0125
_c=[[(x,y,min(_u(x+a,y+b) for a in (-.012,0,.012) for b in (-.012,0,.012) if _u(x+a,y+b)>.86)) for x in (.690,.715,.740,.765,.788)] for y in (-.800,-.780,-.760,-.740)]
_bm=loft(_c,False,False,False); _bm.normal_update(); sum(f.normal.z for f in _bm.faces)<0 and bmesh.ops.reverse_faces(_bm,faces=_bm.faces[:]); add_bm("Trim",_bm,True,40)
exec(open(D+"/surround.py").read())
tag("d_top")      # dark strips behind the open joints: side window frame to body, windscreen to pillars and roof (they stay with the body)
def _under(p,nn,dep):
    h=SKIN.ray_cast(p+nn*.05,-nn,.09); return (h[0] if h[0] is not None else p)-nn*dep
def _strip(R,NN):      # faces look outwards
    bm=loft(R,False,False,False); bm.normal_update(); K=[Vector(r[1]) for r in R]
    c=0
    for f in bm.faces:
        m=f.calc_center_median()
        if m.x>0: c+=f.normal.dot(NN[min(range(len(K)),key=lambda q:(K[q]-m).length)])*f.calc_area()
    c<0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("Trim",bm,True,40)
    b2=loft([[tuple(Vector(p)-n*.0012) for p in (r[0],r[2],r[3])] for r,n in zip(R,NN)],False,False,False); b2.normal_update(); K=[Vector(r[2]) for r in R]; c=0      # the same strip as seen from the seats
    for f in b2.faces:
        m=f.calc_center_median()
        if m.x>0: c+=f.normal.dot(NN[min(range(len(K)),key=lambda q:(K[q]-m).length)])*f.calc_area()
    c>0 and bmesh.ops.reverse_faces(b2,faces=b2.faces[:]); add_bm("Interior",b2,True,40)
_R=[];_NN=[]
for g,gn in list(zip(G,np.gradient(G[:,2],axis=0)))[::2]+[(G[-1],G[-1][2]-G[-2][2])]:
    a=Vector(g[-1]-g[0]).normalized(); t_=Vector(gn).normalized(); nn=a.cross(t_).normalized(); nn=nn if nn.x>0 else -nn; _NN.append(nn); p=Vector(g[0]); _tl=p.y>1.50; _R.append([tuple(_under(p-a*(.034 if _tl else .018),nn,.0045 if _tl else .0065)),tuple(_under(p-a*.006,nn,.0045 if _tl else .0090)),tuple(p+a*.0005-nn*.0150),tuple(p+a*.010-nn*.0165)])
_strip(_R,_NN); GSUR=np.array(G)
_w=[np.array(p,float) for p in max(PD["windshield"]["loops"],key=len)]; _t0=max([p for p in _w if abs(p[0])<=.002],key=lambda p:p[2]); _w=np.array([_t0]+[p for p in _w if p[0]>.002 and not(p[1]<-.70)]); _w=_w[np.argsort(np.arctan2(_w[:,0],(_w[:,1]+.72)*.8))]; _w=_w[np.r_[True,np.linalg.norm(np.diff(_w,axis=0),axis=1)>.002]]; _w=resample(_w,36,False); _c=Vector((0,-.45,1.10)); _R=[]; _NN=[]
for i,p in enumerate(_w):
    t_=Vector(_w[min(i+1,35)]-_w[max(i-1,0)]).normalized(); p=Vector(p); q=p-(p-_c).normalized()*.02; h=SKIN.find_nearest(q); nn=Vector(h[1]) if h[1] is not None else Vector((0,-.5,.85)); nn=nn if nn.z>0 else -nn; nn=(nn-t_*nn.dot(t_)).normalized(); o=t_.cross(nn); o=o if o.dot(p-_c)>0 else -o
    if i==0: o.x=0; nn.x=0
    r=[p-o*.012-nn*.0065,p-nn*.0080,p+o*.008-nn*.0100,_under(p+o*(.022 if p.z>1.30 else .042),nn,.0050)]; _NN.append(nn.copy())
    if i==0:
        for v in r: v.x=0
    _R.append([tuple(v) for v in r])
_strip(_R,_NN); GSUR=np.array(G)
tag("d_mirror")
PLX=lambda y,z:.770-.507*(z-.904)+.06*(y+.55)
MX=[.828,.840,.850,.870,.900,.930,.960,.985,1.0,1.015,1.025,1.033,1.040]; MT_=[1.0905,1.0960,1.0990,1.1020,1.1022,1.1000,1.0970,1.0930,1.0900,1.0850,1.0800,1.0730,1.0600]; MD=[.100,.104,.106,.108,.106,.103,.098,.092,.086,.078,.067,.049,.022]
MZ0=lambda x:.9860+(x-.828)*.100; YB=lambda x:-.4020+(x-.828)*.355
_cr=lambda x,Y:(lambda i:(lambda t,p0,p1,p2,p3,h:p1+t*(.5*(p2-p0)+t*(p0-2.5*p1+2*p2-.5*p3+t*(-.5*p0+1.5*p1-1.5*p2+.5*p3))))((x-MX[i])/(MX[i+1]-MX[i]),Y[max(i-1,0)],Y[i],Y[i+1],Y[min(i+2,len(Y)-1)],0))(min(max(int(np.searchsorted(MX,x,"right"))-1,0),len(MX)-2))
MS=sorted(set(np.round(np.concatenate([np.linspace(.828,1.005,13),np.linspace(1.005,1.040,8)]),4)))
def mdp(x): return max(.0045,_cr(x,MD))      # depth from the leaning back edge to the same front as before
def msec(x,zt,Dp,a,b,m=7):   # front outline of the housing between height fractions a..b
    z0=MZ0(x); return [(YB(x)-Dp*max(0,1-t**2.7)**.5,z0+(zt-z0)*t) for t in a+(b-a)*(1-(1-np.linspace(0,1,m))**1.35)]
_LX=[.828,.87,.985,1.015,1.040]; _LH=[.022,.031,.032,.021,.006]; FR=.0118      # height of the dark lower shell; how deep the glass sits
for s in (1,-1):
    cap=[];am=[];low=[]
    for x in MS:
        zt,Dm=_cr(x,MT_),mdp(x); z0=MZ0(x); sp=.0105/(zt-z0); yb=YB(x); c=msec(x,zt,Dm,0.,1.,11); cap.append([(s*x,y,z) for y,z in c]+[(s*x,yb,c[-1][1])]*0)
        bk_=.72
        am.append([(s*x,yb-Dm*bk_,z0+.0008),(s*x,yb-Dm*.972,z0+.0008),(s*x,yb-Dm*.978,z0+.0100),(s*x,yb-Dm*bk_,z0+.0100)])
        h=I_(x,_LX,_LH); low.append([(s*x,yb-Dm*.75,z0),(s*x,yb-Dm*1.0,z0),(s*x,yb-Dm*.985,z0-h*.35),(s*x,yb-Dm*.86,z0-h*.80),(s*x,yb-Dm*.62,z0-h),(s*x,yb-Dm*.25,z0-h*.95),(s*x,yb,z0-h*.70)])
    def shell(rows,part,ang,cn):      # open shell: the back is closed by the frame and the glass
        bm=loft(rows,False,False,False); bm.verts.ensure_lookup_table(); n_=len(rows[0])
        vv=list(bm.verts)
        for st in (0,len(rows)-1): e=bm.verts.new(cn(rows[st])); bm.faces.new([vv[st*n_+i] for i in range(n_)]+[e])      # end walls with a square back corner
        bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); bm.normal_update(); m=Vector((s*.93,-.42,1.045)); sum((f.calc_center_median()-m).dot(f.normal)*f.calc_area() for f in bm.faces)<0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm(part,bm,False,ang)
        bm.free() if 0 else None
    shell(cap[::s],"Mirrors",38,lambda r:(r[0][0],YB(abs(r[0][0])),r[0][2])); shell(low[::s],"Trim",38,lambda r:(r[0][0],YB(abs(r[0][0])),r[0][2])); lowT=BVHTree.FromPolygons([Vector(p) for r in low for p in r],[(i*7+j,i*7+j+1,i*7+j+8,i*7+j+7) for i in range(len(low)-1) for j in range(6)])
    sg=[]
    for x in (lambda q:.862+.168*(1-np.cos(np.pi*q))/2)(np.linspace(0,1,21)):      # clear strip with the indicator, lies on the front of the housing and runs round its end
        z0=MZ0(x); zt=_cr(x,MT_); t_=(x-.862)/.168; h_=(.0052-.0014*t_)*max(1-abs(2*t_-1)**5,.0005)**.4; c_=1.0300+.0060*t_; a,b=c_-h_,c_+h_; b=min(b,zt-.004); F_=lambda z:YB(x)-mdp(x)*max(0,1-((z-z0)/(zt-z0))**2.7)**.5; w=b-a; sg.append([(s*x,F_(z)+d,z) for z,d in ((a,.002),(a+w*.05,-.0012),(a+w*.25,-.0022),(a+w*.75,-.0022),(b-w*.05,-.0012),(b,.002))])
    add_bm("Amber",loft(sg[::s]),False,38)
    # frame round the back edge, with a wall that runs in to the glass
    X=np.r_[.828,.8325,np.linspace(.842,1.004,11),1.020,1.031,1.040]; zt=lambda x:_cr(x,MT_); zb=lambda x:MZ0(x)-I_(x,_LX,_LH)*.70
    P=np.array([[s*x,0,zt(x)] for x in X]+[[s*x,0,zb(x)] for x in X[::-1]]); T=np.roll(P,-1,0)-np.roll(P,1,0); T/=np.linalg.norm(T,axis=1)[:,None]; Nn=np.stack([-T[:,2],0*T[:,0],T[:,0]],1); c=P.mean(0); Nn*=np.sign(np.sum(Nn*(P-c),1))[:,None]
    for _ in range(3): Nn=Nn*.5+(np.roll(Nn,1,0)+np.roll(Nn,-1,0))*.25; Nn/=np.linalg.norm(Nn,axis=1)[:,None]
    def fr(q,n,i,l): v=q-n*i; return (v[0],YB(abs(v[0]))+l,v[2])
    Rr=[[fr(q,n,*o) for o in ((0.,0.),(.0006,.0022),(.0026,.0034),(.0066,.0030),(.0082,.0014),(.0094,-FR))] for q,n in zip(P,Nn)]
    bm=BM(); v=[[bm.verts.new(p) for p in r] for r in Rr]
    for a_,b_ in zip(v,v[1:]+v[:1]):
        for i in range(5): bm.faces.new([a_[i],a_[i+1],b_[i+1],b_[i]])
    bm.normal_update(); sum(f.normal.y*f.calc_area() for f in bm.faces)<0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("Trim",bm,False,34)
    bm=BM(); w=[bm.verts.new(r[5]) for r in Rr]
    for t in _tess([[Vector((r[5][0],r[5][2],0)) for r in Rr]]): bm.faces.new([w[i] for i in t])
    bm.normal_update(); [f.normal_flip() for f in bm.faces if f.normal.y<0]; tag("d_mirrorglass"); add_bm("MirrorGlass",bm,False,20); tag("d_mirror")
    # arm: a flat wedge from the door, back and up to the underside of the housing, with a fine joint near the top
    A=[];B=[]; se=lambda c:math.copysign(abs(c)**.55,c)
    for k in range(18):
        a=2*pi*k/18; ca,sa=se(math.cos(a)),se(math.sin(a)); y,z=-.5250+.0620*ca,.9420-.0170*sa+.012*ca; A.append(Vector((PLX(y,z)-.0030,y,z)))
        x,y=.8600+.0220*sa,-.4500+.0360*ca; h_=lowT.ray_cast(Vector((s*x,y,.82)),Vector((0,0,1))); B.append(Vector((x,y,(h_[0].z if h_[0] else .9600)+.0006)))
    R=[]
    for t,k in ((0,1.),(.10,.985),(.30,.95),(.52,.93),(.72,.945),(.80,.955),(.815,.925),(.835,.925),(.85,.965),(1,1.)):
        w=t*t*(3-2*t)*.6+t*.4; m=[p.lerp(q,w)+Vector((.010*math.sin(pi*t),0,-.005*math.sin(pi*t))) for p,q in zip(A,B)]; c=sum(m,Vector())/18; R.append([tuple(Vector((s*(c+(p-c)*k).x,(c+(p-c)*k).y,(c+(p-c)*k).z))) for p in m])
    add_bm("Trim",loft(R[::s]),False,44)
# door handles: body-coloured grip standing off the door, dark recess strip above and below
for y0,y1,zc,sl,tg,dn in ((-.0040,.2290,.8050,.050,"d_handleF","doorF"),(.8930,1.1270,.8340,.050,"d_handleR","doorR")):
    tag(tg); G=[]; L_h=y1-y0; U=[0,.0025,.0070,.0140,.0230,.0330,.0450,.0620,.0880]; st=U+[L_h/2]+[L_h-u for u in U[::-1]]
    for y_ in st:
        u=min(y_,L_h-y_); y=y0+y_; z=zc+.002+(y_/L_h-.5)*sl*.35; S=lambda q:(lambda h:h.x if h else (outx(y,q) or .88))(CUPS[dn].ray_cast(Vector((2,y,q)),Vector((-1,0,0)))[0])
        o=I_(u,[0,.0025,.007,.014,.023,.033,.045,.062,.088],[.0036,.0060,.0078,.0090,.0098,.0103,.0107,.0110,.0112]); hz=I_(u,[0,.0025,.007,.014,.023,.033,.045,.062],[.0068,.0096,.0120,.0138,.0148,.0153,.0156,.0158]); k=min(1,max(0,(u-.026)/.022)); k=k*k*(3-2*k); bk=-.0012*(1-k)+(o-.0096)*k
        s0=S(z); dz=(S(z+.015)-S(z-.015))/.03*(1-.0); ht=I_(u,[0,.004,.012,.022,.034],[.0010,.0045,.0105,.0142,.0150]); hb=I_(u,[0,.003,.010,.040],[.0085,.0108,.0124,.0138]); hz=1; p=lambda f,g:(lambda w:(s0+dz*w+bk+(o-bk)*f,y,z+w))(g*(ht if g>0 else hb))
        G.append([p(*q) for q in ((0,-.80),(.25,-.97),(.55,-1.),(.80,-.90),(.95,-.62),(1.,-.20),(1.,.22),(.94,.62),(.78,.90),(.52,1.),(.22,.97),(0,.80))])
    add_bm("Body",loft(G),True,50)
    pt_=lambda y,g:CUPS and next((h[0] for h in [HT_.ray_cast(Vector((2,y,g)),Vector((-1,0,0)))] if h[0]),None); HT_=BVHTree.FromPolygons([Vector(p) for r in G for p in r],[(i*12+j,i*12+j+1,i*12+j+13,i*12+j+12) for i in range(len(G)-1) for j in range(11)])
    y=y1-.056; r=[pt_(y,z) for z in np.linspace(zc-.0090,zc+.0190,7)]; add_bm("Trim",loft([[(q.x-.001,y-.0012,q.z),(q.x+.0006,y-.0010,q.z),(q.x+.0006,y+.0010,q.z),(q.x-.001,y+.0012,q.z)] for q in r if q]),True,30)
# key oval on the handle, wipers and cowl
tag("d_mirror")
for s in (1,-1):      # wing-shaped inner end of the mirror cap
    R=[]
    for x in np.linspace(.786,.858,9):
        q=(x-.786)/.072; zt=1.0775+.0205*q**1.2; zb=1.0540-.0100*q; y0=-.5160+.022*q; y1=-.4640+.066*q; R.append([(s*x,y0+.010*(1-q),(zt+zb)/2-.003),(s*x,y0+.014,zt-.006),(s*x,(y0+y1)/2,zt),(s*x,y1-.004,zt-.002),(s*x,y1,zt-.008),(s*x,y1,zb+.004),(s*x,y1-.006,zb),(s*x,y0+.020,zb)])
    add_bm("Mirrors",loft(R[::s]),False,40)
tag("d_top"); gz=lambda x,y:(SKIN.ray_cast(Vector((x,y,3)),Vector((0,0,-1)))[0] or Vector((0,0,.90))).z
def _edg(n,x,pk):
    q=[a+(b-a)*(x-a[0])/(b[0]-a[0]) for l in PD[n]["loops"] for a,b in zip(np.array(l,float),np.roll(np.array(l,float),-1,0)) if (a[0]-x)*(b[0]-x)<=0 and abs(a[0]-b[0])>1e-7]
    return pk(q,key=lambda p:p[1]) if q else None
_we=[(x,_edg("windshield",max(x,.004),min)) for x in np.linspace(0,.655,34)]; _we=[(x,p[1]) for x,p in _we if p is not None]; fy=lambda x:I_(abs(x),[q[0] for q in _we],[q[1] for q in _we])
def wiper(px,x0,x1,off,at):
    Y=lambda x:fy(x)+off; p0=Vector((px,fy(px)+.016,gz(px,fy(px)+.016))); mx=x0+(x1-x0)*at; top_=Vector((mx,Y(mx),gz(mx,Y(mx))+.0165)); add_bm("Trim",lathe(tuple(p0-Vector((0,0,.004))),(0,-.2,1),[(.0125,0),(.0125,.014),(.0095,.0185),(0,.0195)],12),False,40)
    a0=p0+Vector((0,0,.0125)); A=[a0,a0.lerp(top_,.55)+Vector((0,-.004,.006)),top_]; R=[]
    for p,w in ((A[0]-(A[1]-A[0]).normalized()*.008,.0085),(A[0].lerp(A[1],.5),.0080),(A[1],.0068),(A[1].lerp(A[2],.6),.0055),(A[2],.0050)):
        d=(A[2]-A[0]).normalized(); sd=d.cross(Vector((0,-.35,1))).normalized(); up=sd.cross(d); up=up if up.z>0 else -up; R.append([p+sd*u*w+up*h for u,h in ((-1,0),(-.7,.0042),(.7,.0042),(1,0))])
    add_bm("Trim",loft(R),False,30); d=1 if x1>x0 else -1; R=[]     # clip on the blade
    for u in (-.026,-.018,.018,.026): x=mx+u*d; k=.7 if abs(u)>.02 else 1; R.append([(x,Y(x)-.0085*k,gz(x,Y(x))+.0100),(x,Y(x)-.0065*k,gz(x,Y(x))+.0180*k+.003),(x,Y(x)+.0065*k,gz(x,Y(x))+.0180*k+.003),(x,Y(x)+.0085*k,gz(x,Y(x))+.0100)])
    add_bm("Trim",loft(R[::d]),False,30); B=[]
    for t in np.linspace(0,1,13):
        x=x0+(x1-x0)*t; y=Y(x); z=max(gz(x,y+q) for q in (-.004,0,.004)); w=.0060*(.5+.5*math.sin(pi*(.08+.84*t))); B.append([(x,y-w,z+.0058),(x,y-w*.3,z+.0128),(x,y+w,z+.0062),(x,y+.0010,z+.0012),(x,y-.0010,z+.0012)])
    add_bm("Trim",loft(B[::d]),False,40)
_px=[np.linspace(-.6,.6,49)]; _pp=np.polyfit(_px[0],[fy(x) for x in _px[0]],4); fy=lambda x:float(np.polyval(_pp,x))
wiper(.498,.400,-.165,.040,.50); wiper(-.078,-.160,-.640,.036,.50)
# closed dark tray between bonnet and windscreen, with a fine water rail
R=[];K=[]
for x in np.linspace(0,.738,30):
    a=_edg("hood",max(x,.004),max); b=_edg("windshield",max(x,.004),min)
    if a is None or b is None: continue
    R.append([(x,a[1]-.030,a[2]-.016),(x,a[1]-.002,a[2]-.020),(x,max(b[1]-.004,a[1]+.002),b[2]-.006),(x,b[1]+.022,b[2]-.004)]); K.append([(x,b[1]-.0045,b[2]-.004),(x,b[1]-.0040,b[2]+.0016),(x,b[1]+.0050,b[2]+.0050),(x,b[1]+.0060,b[2]+.0005)])
say("cowl",len(R),"gap mm",[round(float(r[2][1]-r[1][1])*1000) for r in R[::5]])
bm=loft(R,False,False,False); bm.normal_update(); sum(f.normal.z*f.calc_area() for f in bm.faces)<0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("Trim",bm,True,40)
# dark post behind the gap between the doors, from sill to roof
# vent behind the front wheel: hollow in black with two fins
tag("d_vent"); VX=lambda y,z:I_(z,[.28,.33,.42,.54,.58],[.8560,.8590,.8640,.8620,.8600])+.02*(y+.9)
R=[[(VX(y,z)-.004,y,z) for z in np.linspace(.300,.585,8)] for y in np.linspace(-.992,-.790,7)]; bm=loft(R,False,False,False); bm.normal_update(); sum(f.normal.x for f in bm.faces)<0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("Trim",bm,True,40)
for y0,y1,z in ((-.984,-.8435,.4515),(-.945,-.7800,.3545)):
    R=[]
    for t in (0,.12,.25,.38,.5,.62,.75,.87,.96,1.):
        y=y0+(y1-y0)*t; h_=.0032+.0125*min(1,(1-t)*1.45)**.9; zc_=z; z=zc_+.004*t; o=(outx(y,z) or .900); xo=max(VX(y,z)+.010,min(o,.915)-.0050+.0062*min(1,t*1.8)); R.append([(VX(y,z)-.010,y,z-h_*1.3),(xo-.004,y,z-h_),(xo,y,z-h_*.3),(xo,y,z+h_*.3),(xo-.004,y,z+h_*.8),(VX(y,z)-.010,y,z+h_)]); z=zc_
    add_bm("Trim",loft(R),True,34)
tag("rest"); add_bm("Shadow",loft([[(x_,y_,z_) for y_,z_ in ((yb,.228),(yb,.285),(yb-.012,.285),(yb-.012,.228))] for x_,yb in ((.640,2.175),(.690,2.135),(.735,2.085),(.772,2.030))]),True,30)      # behind the seams low on the rear bumper
BR_=np.array(max(PD["bumper_R"]["loops"],key=len),float); R=[]      # closes the slit between the rear bumper foot and the wheel well
for z in np.linspace(BR_[(BR_[:,0]>.7)&(BR_[:,1]<1.95),2].min()+.004,.34,7):
    q=[a_+(b_-a_)*(z-a_[2])/(b_[2]-a_[2]) for a_,b_ in zip(BR_,np.roll(BR_,-1,0)) if (a_[2]-z)*(b_[2]-z)<=0 and abs(a_[2]-b_[2])>1e-9]; q=[p for p in q if p[0]>.7]
    if q: p=min(q,key=lambda p:p[1]); yw=WHL[1][0]+math.sqrt(max(0,.425**2-(z-WHL[1][1])**2))+.003; R.append([(p[0]-.075,yw,z),(p[0]-.014,yw,z),(p[0]-.014,yw+.014,z),(p[0]-.075,yw+.014,z)]); say("foot",np.round(p,3).tolist())
if len(R)>2: add_bm("Shadow",loft(R),True,30)
add_bm("Shadow",loft([[(x_,y_,z_) for y_,z_ in ((-1.0960,.1500),(-1.1000,.1545),(-1.1000,.2010),(-1.0960,.2050),(-1.0300,.2050),(-1.0300,.1500))] for x_ in (.700,.760,.820,.8640,.8735)]),True,30)      # closes the front end of the sill
BE=np.array(max(PD["doorF"]["loops"],key=len),float); R=[]
def back_(P,z): r=[a+(b-a)*(z-a[2])/(b[2]-a[2]) for a,b in zip(P,np.roll(P,-1,0)) if (a[2]-z)*(b[2]-z)<=0 and a[2]!=b[2]]; r=[p for p in r if p[1]>.15]; return max(r,key=lambda p:p[1]) if r else None
for z in np.linspace(.29,.965,26):
    p=back_(BE,z)
    if p is None: continue
    x=min([q for q in (outx(p[1]-.022,z),outx(p[1]+.026,z),p[0]) if q])-.0185; R.append([(x,p[1]-.030,z),(x,p[1]+.034,z),(x-.004,p[1]+.034,z),(x-.004,p[1]-.030,z)])
add_bm("Shadow",loft(R),True,30); say("door post",len(R))
tag()
tag("d_top")      # closing plate behind the foot of the windscreen pillar, seen from both sides
_P=[]; _W=_w[::-1]; _W=_W[_W[:,2]<1.10]
for y in np.linspace(-.755,-.565,7):
    xi=float(np.interp(y,_W[:,1],_W[:,0]))-.004; zi=float(np.interp(y,_W[:,1],_W[:,2]))-.0200; zo=[h[0].z for a in (-.006,0,.006) for b in (-.008,0,.008) for h in (SKIN.ray_cast(Vector((.782+a,y+b,1.6)),Vector((0,0,-1))),) if h[0] is not None]; zo=min(zo+[.962])-.0125; _P.append([(xi+(.782-xi)*u,y,zi+(max(zo,.915)-zi)*u) for u in (0,.33,.67,1)])
for m_,s_ in (("Trim",1),("Interior",-1)):
    bm=loft([[(x,y,z-(.0015 if s_<0 else 0)) for x,y,z in r] for r in _P],False,False,False); bm.normal_update(); sum(f.normal.z*s_ for f in bm.faces)<0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm(m_,bm,True,50)
say("foot plate",[round(r[3][2],3) for r in _P],[round(p[2],3) for p in _P[5]])
# one smooth inner cover for the windscreen pillar, from the windscreen edge to the window frame
_F=[]
for g,gn in zip(GSUR,np.gradient(GSUR[:,2],axis=0)):
    if g[0][1]<-.14 and g[0][2]>.96:
        a=Vector(g[-1]-g[0]).normalized(); t_=Vector(gn).normalized(); nn=a.cross(t_).normalized(); nn=nn if nn.x>0 else -nn; q=Vector(g[0])+a*.010-nn*.0195; _F.append((float(q.z),q.x,q.y))
_F.sort(); _F=np.array(_F); _wz=_w[np.argsort(_w[:,2])]; _R=[]; say("pillar cover",len(_F),_F[0].round(3).tolist(),_F[-1].round(3).tolist())
_w=_w[_w[:,0]>.55]
for y in np.linspace(-.655,float(_w[0][1])-.004,16):
    B=Vector((float(np.interp(y,_w[::-1][:,1],_w[::-1][:,0])),y,float(np.interp(y,_w[::-1][:,1],_w[::-1][:,2])))); o_=_F[np.argsort(_F[:,2])]; q=Vector((float(np.interp(y,o_[:,2],o_[:,1])),y,float(np.interp(y,o_[:,2],o_[:,0]))))
    d=(q-B); nn=Vector((0,1,0)).cross(d).normalized(); nn=nn if nn.x<0 or nn.z<0 else -nn; nn=nn if nn.z<0 else -nn; b=B+Vector((-.010,0,-.018)); _R.append([tuple(b),tuple(b+(q-b)*.12+nn*.006),tuple(b+(q-b)*.5+nn*.009),tuple(b+(q-b)*.88+nn*.006),tuple(q),tuple(q+Vector((.009,0,-.012)))])
bm=loft(_R,False,False,False); bm.normal_update(); sum(f.normal.dot(Vector((.35,.1,1.0))-f.calc_center_median()) for f in bm.faces)<0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("Interior",bm,True,50)
# mirror triangle at the front of the door glass: smooth plate tucked under the window frame
tag("p_sail"); _e=np.array([g[-1] for g in GSUR if g[0][1]<-.20 and g[0][2]>.93]); _e=_e[np.argsort(_e[:,1])]; _R=[]; say("sail edge",_e[0].round(3).tolist(),_e[-1].round(3).tolist())
for y in np.linspace(max(-.592,float(_e[0][1])),-.356,12):
    T_=Vector((float(np.interp(y,_e[:,1],_e[:,0]))-.0035,y,float(np.interp(y,_e[:,1],_e[:,2]))+.004)); B_=Vector((float(np.interp(y,[-.59,-.40],[.770,.763]))-.002,y,.940)); T_.z=max(T_.z,.943); _R.append([tuple(B_.lerp(T_,u)+Vector((.0025*math.sin(pi*u),0,0))) for u in (0,.33,.67,1)])
for o_,s_ in ((0,1),(-.0015,-1)):
    bm=loft([[(x+o_,y,z) for x,y,z in r] for r in _R],False,False,False); bm.normal_update(); sum(f.normal.x*s_ for f in bm.faces)<0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("Trim",bm,True,40)
tag("d_side")
tag("d_top"); _lm=lambda x,y,z:min([z]+[h[0].z-.012 for a in (-.008,0,.008) for b in (-.010,0,.010) for h in (SKIN.ray_cast(Vector((x+a,y+b,1.5)),Vector((0,0,-1))),) if h[0] is not None])
bm=loft([[(x,y,min(_lm(x,y,z),.951 if y<-.645 else 9)) for y in (-.715,-.680,-.650,-.630,-.590,-.515)] for x,z in ((.752,.885),(.758,.935),(.750,.975),(.738,1.000))],False,False,False); bm.normal_update(); sum(f.normal.x for f in bm.faces)>0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("Interior",bm,True,50); tag("d_side")      # closes the corner between dash end, pillar and door
# inner face of the window sill trims: from the seats nobody looks out under the glass
for n_ in ("beltF","beltR"):
    V_b=np.array(PD[n_]["v"],float); V_b=V_b[V_b[:,0]>0]; tag("p_"+n_); y0_,y1_=max(-.600,V_b[:,1].min()),V_b[:,1].max(); _R=[]
    for y in np.linspace(y0_+.002,y1_-.002,14):
        q=V_b[np.abs(V_b[:,1]-y)<max(.03,(y1_-y0_)/26)]; tp=q[q[:,2].argmax()]; bt=q[q[:,2].argmin()]; k=(y-tp[1])*0
        _R.append([(tp[0]-.0025,y,tp[2]-.001),((tp[0]+bt[0])/2-.0040,y,(tp[2]+bt[2])/2),(bt[0]-.0060,y,bt[2]-.012),(bt[0]-.0060,y,bt[2]-.042)])
    _A=np.array(_R)
    for j in range(4):
        for c in (0,2): _A[:,j,c]=np.polyval(np.polyfit(_A[:,j,1],_A[:,j,c],3),_A[:,j,1])
    _A[:,0,2]-=.0012; bm=loft([[tuple(p) for p in r] for r in _A],False,False,False); bm.normal_update(); sum(f.normal.x for f in bm.faces)>0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("Trim",bm,True,50); say("sill",n_,_A[0].round(3).tolist(),_A[-1].round(3).tolist())
tag("d_side")
tag("pillar"); bm=loft([[(x,y,z) for y in (.326,.360,.440,.570)] for x,z in ((.812,.800),(.806,.900),(.786,.950),(.778,.978))],False,False,False); bm.normal_update(); sum(f.normal.x for f in bm.faces)>0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("Interior",bm,True,50); tag("d_side")      # behind the front edge of the rear door
# black skirt under the doors: clean strip through the measured section
tag("p_sill1"); _d=PD["sill1"]; _V=np.array(_d["v"],float); _k=_d["nsurf"]*2; _st=BVHTree.FromPolygons([Vector(p) for p in _V],[tuple(f) for f in _d["f"][:_k]]); _ys=np.concatenate([[-1.026,-1.015,-.995],np.linspace(-.965,.985,27),[1.010,1.030,1.043]]); _T=[];_X=[]
_LV=(.0,.35,.70)      # part of the way from the top edge down to z .185
for y in _ys:
    cz=[];
    for L in PD["skirt"]["loops"]:
        L=np.array(L,float)
        for p,q in zip(L,np.roll(L,-1,0)):
            if p[0]>0 and q[0]>0 and (p[1]-y)*(q[1]-y)<=0 and p[1]!=q[1]: cz.append(p[2]+(q[2]-p[2])*(y-p[1])/(q[1]-p[1]))
    _T.append(min(cz) if cz and min(cz)<.24 else np.nan)
_T=np.array(_T); _g=np.isfinite(_T); _T=np.interp(_ys,_ys[_g],_T[_g]); _T=np.maximum(np.array(sm1(_T,1)),.160); say("skirt edge",_T[::4].round(3).tolist())
for y,zt in zip(_ys,_T):
    r=[]
    for z in [zt-.002-(zt-.187)*u if zt>.20 else zt-.002-(zt-.1665)*u for u in _LV]+[min(zt-.001,.186) if zt>.20 else (zt-(zt-.1665)*.85),min(.168,zt-(zt-.1665)*.95),.1575]:
        h=_st.ray_cast(Vector((1.2,y,z)),Vector((-1,0,0)),.45)[0]; r.append(h.x if h is not None and h.x>.80 else np.nan)
    _X.append(r)
_X=np.array(_X); say("skirt hits",np.isfinite(_X).sum(0).tolist(),_X[12].tolist())
for j in range(_X.shape[1])[::-1]:
    c=_X[:,j]; g_=np.isfinite(c)
    if g_.sum()<8: _X[:,j]=_X[:,j+1]; continue
    c=np.interp(_ys,_ys[g_],c[g_]); _X[:,j]=sm1(np.array([np.median(c[max(0,i-1):i+2]) for i in range(len(c))]),3)
_R=[]
for y,zt,xs in zip(_ys,_T,_X):
    zz=[zt-(zt-.187)*u if zt>.20 else zt-(zt-.1665)*u for u in _LV]+[min(zt-.001,.186) if zt>.20 else (zt-(zt-.1665)*.85),min(.168,zt-(zt-.1665)*.95),.1575]; e=1 if -.98<y<1.02 else 0
    _R.append([(xs[0]-.006,y,zt+.010),(xs[0]-.0022,y,zt+.001)]+[(x,y,z) for x,z in list(zip(xs,zz))[1:]]+[(xs[5]-.0045,y,.1522),(.840,y,.1398),(.838,y,.1342)])
bm=loft(_R,False,False,False); bm.normal_update(); sum(f.normal.x*f.calc_area() for f in bm.faces)<0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("Trim",bm,True,40)
_o=0;_F=[];_N=[]      # the black band between door and painted sill is kept as measured
for f in _d["f"]:
    n_=_d["n"][_o:_o+len(f)]; _o+=len(f); P=_V[list(f)]
    if all(p[2]>np.interp(p[1],_ys,_T)+.012 for p in P): _F.append(tuple(f)); _N+=[tuple(q) for q in n_]
_u=sorted({i for f in _F for i in f}); _m={i:j for j,i in enumerate(_u)}; ms["Trim"].add([tuple(_V[i]) for i in _u],_N,[tuple(_m[i] for i in f) for f in _F],False); say("sill band",len(_F))
for i,s_ in ((0,-1),(-1,1)):      # ends
    r=_R[i]; bm=loft([[p for p in r],[(p[0]-.03,p[1],p[2]) if k<7 else (p[0]-.01,p[1],p[2]) for k,p in enumerate(r)]],False,False,False); bm.normal_update(); sum(f.normal.y*s_ for f in bm.faces)<0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("Trim",bm,True,40)
tag("d_side")
tag("pillar")      # inside of the narrow post between rear door glass and quarter glass
_P=[(.7330,1.186,1.012),(.7080,1.158,1.075),(.6760,1.122,1.150),(.6380,1.085,1.215),(.6020,1.052,1.268)]; R=[]
for x,y,z in _P: R.append([(x-.0100,y-.030,z),(x-.0240,y-.026,z),(x-.0270,y,z),(x-.0240,y+.024,z),(x-.0120,y+.028,z)])
bm=loft(R,False,False,False); bm.normal_update(); sum(f.normal.x for f in bm.faces)>0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("Interior",bm,True,50); tag("d_side")
