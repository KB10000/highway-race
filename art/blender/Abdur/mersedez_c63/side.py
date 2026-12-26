# side.py (MercK63Coupe): mirrors, handles, wipers, cowl. Own shapes at the measured places
# side.py : mirrors, door handles, fender vents, wipers and cowl. Runs inside asm.py after rear.py
tag("d_mirror")
MX=[.772,.780,.795,.82,.85,.88,.91,.94,.96,.975,.987,.996,1.002]; MT_=[1.050,1.077,1.092,1.0995,1.100,1.097,1.091,1.082,1.072,1.060,1.047,1.033,1.018]; MD=[.085,.115,.135,.147,.150,.147,.142,.133,.120,.092,.066,.045,.025]
MZ0=lambda x:.9860+max(0,x-.96)*.36; YB=lambda x:-.3830+(min(x,.985)-.80)*.40
_cr=lambda x,Y:(lambda i:(lambda t,p0,p1,p2,p3,h:p1+t*(.5*(p2-p0)+t*(p0-2.5*p1+2*p2-.5*p3+t*(-.5*p0+1.5*p1-1.5*p2+.5*p3))))((x-MX[i])/(MX[i+1]-MX[i]),Y[max(i-1,0)],Y[i],Y[i+1],Y[min(i+2,len(Y)-1)],0))(min(max(int(np.searchsorted(MX,x,"right"))-1,0),len(MX)-2))
MS=sorted(set(np.round(np.concatenate([np.linspace(.772,.970,13),np.linspace(.970,1.002,7)]),4)))
def mdp(x): return max(.0045,_cr(x,MD))      # depth from the leaning back edge to the same front as before
def msec(x,zt,Dp,a,b,m=7):   # front outline of the housing between height fractions a..b
    z0=MZ0(x); return [(YB(x)-Dp*max(0,1-t**2.7)**.5,z0+(zt-z0)*t) for t in a+(b-a)*(1-(1-np.linspace(0,1,m))**1.35)]
_LX=[.772,.82,.92,.975,1.002]; _LH=[.018,.033,.033,.020,.007]; FR=.0118      # height of the dark lower shell; how deep the glass sits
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
        bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); bm.normal_update(); m=Vector((s*.89,-.40,1.02)); sum((f.calc_center_median()-m).dot(f.normal)*f.calc_area() for f in bm.faces)<0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm(part,bm,False,ang)
        bm.free() if 0 else None
    shell(cap[::s],"Mirrors",38,lambda r:(r[0][0],YB(abs(r[0][0])),r[0][2])); shell(low[::s],"Trim",38,lambda r:(r[0][0],YB(abs(r[0][0])),r[0][2])); lowT=BVHTree.FromPolygons([Vector(p) for r in low for p in r],[(i*7+j,i*7+j+1,i*7+j+8,i*7+j+7) for i in range(len(low)-1) for j in range(6)])
    sg=[]
    for x in np.r_[.826,.833,np.linspace(.845,.985,13),.993]:      # clear strip with the indicator, lies on the front of the housing and runs round its end
        z0=MZ0(x); zt=_cr(x,MT_); a=I_(x,[.826,.90,.96,1.002],[1.0045,1.0035,1.0030,1.0060]); b=a+I_(x,[.826,.845,.905,.930,.960,.985,.993],[.0012,.0075,.0135,.0230,.0290,.0270,.0230]); b=min(b,zt-.004); F_=lambda z:YB(x)-mdp(x)*max(0,1-((z-z0)/(zt-z0))**2.7)**.5; w=b-a; sg.append([(s*x,F_(z)+d,z) for z,d in ((a,.002),(a+w*.05,-.0012),(a+w*.25,-.0022),(a+w*.75,-.0022),(b-w*.05,-.0012),(b,.002))])
    add_bm("Amber",loft(sg[::s]),False,38)
    # frame round the back edge, with a wall that runs in to the glass
    X=np.r_[.772,.7765,np.linspace(.786,.974,11),.988,.996,1.002]; zt=lambda x:_cr(x,MT_); zb=lambda x:MZ0(x)-I_(x,_LX,_LH)*.70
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
        a=2*pi*k/18; ca,sa=se(math.cos(a)),se(math.sin(a)); y,z=-.4250+.0400*ca,.8900-.0200*sa; A.append(Vector(((outx(y,z) or .80)-.0030,y,z)))
        x,y=.8120+.0260*sa,-.4350+.0340*ca; h_=lowT.ray_cast(Vector((s*x,y,.80)),Vector((0,0,1))); B.append(Vector((x,y,(h_[0].z if h_[0] else .9540)+.0006)))
    R=[]
    for t,k in ((0,1.),(.10,.985),(.30,.95),(.52,.93),(.72,.945),(.80,.955),(.815,.925),(.835,.925),(.85,.965),(1,1.)):
        w=t*t*(3-2*t)*.6+t*.4; m=[p.lerp(q,w)+Vector((.010*math.sin(pi*t),0,-.005*math.sin(pi*t))) for p,q in zip(A,B)]; c=sum(m,Vector())/18; R.append([tuple(Vector((s*(c+(p-c)*k).x,(c+(p-c)*k).y,(c+(p-c)*k).z))) for p in m])
    add_bm("Trim",loft(R[::s]),False,44)
# door handles: body-coloured grip standing off the door, dark recess strip above and below
for y0,y1,zc,sl,tg in ((.2880,.5160,.8740,.0,"d_handle"),):
    tag(tg); G=[]; L_h=y1-y0; U=[0,.0025,.0070,.0140,.0230,.0330,.0450,.0620,.0880]; st=U+[L_h/2]+[L_h-u for u in U[::-1]]
    for y_ in st:
        u=min(y_,L_h-y_); y=y0+y_; z=zc+.002+(y_/L_h-.5)*sl*.35; S=lambda q:(lambda h:h.x if h else (outx(y,q) or .88))(CUPS['door'].ray_cast(Vector((2,y,q)),Vector((-1,0,0)))[0])
        o=I_(u,[0,.0025,.007,.014,.023,.033,.045,.062,.088],[.0100,.0165,.0215,.0243,.0258,.0268,.0276,.0283,.0288]); hz=I_(u,[0,.0025,.007,.014,.023,.033,.045,.062],[.0080,.0112,.0142,.0166,.0180,.0188,.0193,.0195]); k=min(1,max(0,(u-.026)/.022)); k=k*k*(3-2*k); bk=-.0012*(1-k)+(o-.0125)*k
        s0=S(z); dz=(S(z+.015)-S(z-.015))/.03*(1-.0); p=lambda f,g:(s0+dz*g*hz+bk+(o-bk)*f,y,z+g*hz)
        G.append([p(*q) for q in ((0,-.80),(.25,-.97),(.55,-1.),(.80,-.90),(.95,-.62),(1.,-.20),(1.,.22),(.94,.62),(.78,.90),(.52,1.),(.22,.97),(0,.80))])
    add_bm("Body",loft(G),True,50)
    pt_=lambda y,g:CUPS and next((h[0] for h in [HT_.ray_cast(Vector((2,y,g)),Vector((-1,0,0)))] if h[0]),None); HT_=BVHTree.FromPolygons([Vector(p) for r in G for p in r],[(i*12+j,i*12+j+1,i*12+j+13,i*12+j+12) for i in range(len(G)-1) for j in range(11)])
    R=[]
    for y in np.linspace(y0+.022,y1-.066,17):      # bright band along the lower half of the grip
        h=[pt_(y,z) for z in (.8745,.8725,.8640,.8615)]
        if None not in h: R.append([(h[0].x-.001,y,.8745),(h[1].x+.0012,y,.8725),(h[2].x+.0012,y,.8640),(h[3].x-.001,y,.8615)])
    add_bm("Chrome",loft(R),True,30)
    y=y1-.056; r=[pt_(y,z) for z in np.linspace(.8580,.8900,7)]; add_bm("Trim",loft([[(q.x-.001,y-.0012,q.z),(q.x+.0006,y-.0010,q.z),(q.x+.0006,y+.0010,q.z),(q.x-.001,y+.0012,q.z)] for q in r if q]),True,30)
# key oval on the handle, wipers and cowl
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
wiper(.450,.560,-.010,.034,.42); wiper(-.085,-.055,-.560,.036,.50)
# closed dark tray between bonnet and windscreen, with a fine water rail
R=[];K=[]
for x in np.linspace(0,.650,26):
    a=_edg("hood",max(x,.004),max); b=_edg("windshield",max(x,.004),min)
    if a is None or b is None: continue
    R.append([(x,a[1]-.030,a[2]-.016),(x,a[1]-.002,a[2]-.020),(x,max(b[1]-.004,a[1]+.002),b[2]-.006),(x,b[1]+.022,b[2]-.004)]); K.append([(x,b[1]-.0045,b[2]-.004),(x,b[1]-.0040,b[2]+.0016),(x,b[1]+.0050,b[2]+.0050),(x,b[1]+.0060,b[2]+.0005)])
say("cowl",len(R),"gap mm",[round(float(r[2][1]-r[1][1])*1000) for r in R[::5]])
bm=loft(R,False,False,False); bm.normal_update(); sum(f.normal.z*f.calc_area() for f in bm.faces)<0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("Trim",bm,True,40)
# ---- black blade let into the sill, clean ends
tag("d_skirt"); SK=np.array(PD["sill"]["loops"][1],float); R=[]; y0,y1=SK[:,1].min(),SK[:,1].max()
def rimz(y):
    r=sorted(((a+(b-a)*(y-a[1])/(b[1]-a[1])) for a,b in zip(SK,np.roll(SK,-1,0)) if (a[1]-y)*(b[1]-y)<=0 and a[1]!=b[1]),key=lambda p:p[2]); return r[0],r[-1]
for t in np.r_[.0015,.012,.03,np.linspace(.06,.94,29),.97,.988,.9985]:
    y=y0+(y1-y0)*t; a,b=rimz(y); h=b[2]-a[2]; o=min(.004,h*.12); R.append([(a[0]-.004,y,a[2]-.003),(a[0]+.0002,y,a[2]+h*.02),(a[0]*.55+b[0]*.45+o,y,a[2]+h*.42),(a[0]*.45+b[0]*.55+o,y,a[2]+h*.58),(b[0]+.0002,y,b[2]-h*.02),(b[0]-.004,y,b[2]+.003)])
bm=loft(R,False,False,False); bm.normal_update(); sum(f.normal.x*f.calc_area() for f in bm.faces)<0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("Trim",bm,True,30)
# ---- lettering in the hollow of the front wing: own wording
tag("d_front"); 
def wingf(y0,z0,sg):
    def f(a,b):
        y,z=y0+a*sg,z0+b; h=SKIN.ray_cast(Vector((sg*2,y,z)),Vector((-sg,0,0))); n=h[1] if h[1].x*sg>0 else -h[1]; return tuple(h[0]),tuple(n)
    return f
for sg in (1,-1): text3("Trim","V8",wingf(-.9905,.7100,sg) if sg>0 else wingf(-.8450,.7100,sg),.0220,.0200,.0040,.0050,.0022,.20); text3("Trim","DUOTURBO",wingf(-.9000,.7070,sg) if sg>0 else wingf(-.9300,.7070,sg),.0118,.0125,.0032,.0028,.0018,.20)
tag()
