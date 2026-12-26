# side.py (Suprema): mirrors, handles, wipers, cowl. Own shapes at the measured places
# side.py : mirrors, door handles, fender vents, wipers and cowl. Runs inside asm.py after rear.py
tag("d_mirror")
MX=[.800,.812,.826,.850,.870,.890,.910,.930,.950,.970,.985,.998,1.009]; MT_=[.990,1.0095,1.0180,1.0220,1.0235,1.0235,1.0220,1.0190,1.0145,1.0080,1.0005,.9880,.9650]; MD=[.112,.134,.142,.148,.150,.148,.143,.135,.125,.110,.093,.069,.034]
MZ0=lambda x:.9120+max(0,x-.90)*.16; YB=lambda x:-.0600+(min(x,1.002)-.80)*.06
_cr=lambda x,Y:(lambda i:(lambda t,p0,p1,p2,p3,h:p1+t*(.5*(p2-p0)+t*(p0-2.5*p1+2*p2-.5*p3+t*(-.5*p0+1.5*p1-1.5*p2+.5*p3))))((x-MX[i])/(MX[i+1]-MX[i]),Y[max(i-1,0)],Y[i],Y[i+1],Y[min(i+2,len(Y)-1)],0))(min(max(int(np.searchsorted(MX,x,"right"))-1,0),len(MX)-2))
MS=sorted(set(np.round(np.concatenate([np.linspace(.800,.978,12),np.linspace(.978,1.009,6)]),4)))
def mdp(x): return max(.0045,_cr(x,MD))      # depth from the leaning back edge to the same front as before
def msec(x,zt,Dp,a,b,m=7):   # front outline of the housing between height fractions a..b
    z0=MZ0(x); return [(YB(x)-Dp*max(0,1-t**2.7)**.5,z0+(zt-z0)*t) for t in a+(b-a)*(1-(1-np.linspace(0,1,m))**1.35)]
_LX=[.800,.86,.92,.975,1.009]; _LH=[.016,.026,.026,.020,.008]; FR=.0118      # height of the dark lower shell; how deep the glass sits
for s in (1,-1):
    cap=[];am=[];low=[]
    for x in MS:
        zt,Dm=_cr(x,MT_),mdp(x); z0=MZ0(x); sp=.0105/(zt-z0); yb=YB(x); c=msec(x,zt,Dm,min(sp,.8),1.,11); cap.append([(s*x,y,z) for y,z in c]+[(s*x,yb,c[-1][1])]*0)
        bk_=.72 if x<1.001 else .03
        am.append([(s*x,yb-Dm*bk_,z0+.0008),(s*x,yb-Dm*.972,z0+.0008),(s*x,yb-Dm*.978,z0+.0100),(s*x,yb-Dm*bk_,z0+.0100)])
        h=I_(x,_LX,_LH); low.append([(s*x,yb-Dm*.75,z0),(s*x,yb-Dm*1.0,z0),(s*x,yb-Dm*.985,z0-h*.35),(s*x,yb-Dm*.86,z0-h*.80),(s*x,yb-Dm*.62,z0-h),(s*x,yb-Dm*.25,z0-h*.95),(s*x,yb,z0-h*.70)])
    def shell(rows,part,ang,cn):      # open shell: the back is closed by the frame and the glass
        bm=loft(rows,False,False,False); bm.verts.ensure_lookup_table(); n_=len(rows[0])
        vv=list(bm.verts)
        for st in (0,len(rows)-1): e=bm.verts.new(cn(rows[st])); bm.faces.new([vv[st*n_+i] for i in range(n_)]+[e])      # end walls with a square back corner
        bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); bm.normal_update(); m=Vector((s*.90,-.085,.955)); sum((f.calc_center_median()-m).dot(f.normal)*f.calc_area() for f in bm.faces)<0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm(part,bm,False,ang)
        bm.free() if 0 else None
    shell(cap[::s],"Mirrors",38,lambda r:(r[0][0],YB(abs(r[0][0])),r[0][2])); shell(low[::s],"Trim",38,lambda r:(r[0][0],YB(abs(r[0][0])),r[0][2])); lowT=BVHTree.FromPolygons([Vector(p) for r in low for p in r],[(i*7+j,i*7+j+1,i*7+j+8,i*7+j+7) for i in range(len(low)-1) for j in range(6)])
    i0=next(i for i,x in enumerate(MS) if x>=.868); add_bm("Amber",loft(am[i0:][::s]),False,38)
    # frame round the back edge, with a wall that runs in to the glass
    X=np.r_[.800,.8045,np.linspace(.815,.982,11),.995,1.003,1.009]; zt=lambda x:_cr(x,MT_); zb=lambda x:MZ0(x)-I_(x,_LX,_LH)*.70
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
        a=2*pi*k/18; ca,sa=se(math.cos(a)),se(math.sin(a)); y,z=-.1950+.0560*ca,.8960-.0165*sa; A.append(Vector(((outx(y,z) or .75)-.0030,y,z)))
        x,y=.8390+.0240*sa,-.1130+.0360*ca; h_=lowT.ray_cast(Vector((s*x,y,.80)),Vector((0,0,1))); B.append(Vector((x,y,(h_[0].z if h_[0] else .8900)+.0006)))
    R=[]
    for t,k in ((0,1.),(.10,.985),(.30,.95),(.52,.93),(.72,.945),(.80,.955),(.815,.925),(.835,.925),(.85,.965),(1,1.)):
        w=t*t*(3-2*t)*.6+t*.4; m=[p.lerp(q,w)+Vector((.010*math.sin(pi*t),0,-.005*math.sin(pi*t))) for p,q in zip(A,B)]; c=sum(m,Vector())/18; R.append([tuple(Vector((s*(c+(p-c)*k).x,(c+(p-c)*k).y,(c+(p-c)*k).z))) for p in m])
    add_bm("Trim",loft(R[::s]),False,44)
# door handles: body-coloured grip standing off the door, dark recess strip above and below
for y0,y1,zc,sl,tg in ((.4965,.7180,.7435,.030,"d_handle"),):
    tag(tg); G=[]; L_h=y1-y0; U=[0,.0025,.0070,.0140,.0230,.0330,.0450,.0620,.0880]; st=U+[L_h/2]+[L_h-u for u in U[::-1]]
    for y_ in st:
        u=min(y_,L_h-y_); y=y0+y_; z=zc+.002+(y_/L_h-.5)*sl*.35; S=lambda q:(lambda h:h.x if h else (outx(y,q) or .88))(CUPS['door'].ray_cast(Vector((2,y,q)),Vector((-1,0,0)))[0])
        o=I_(u,[0,.0025,.007,.014,.023,.033,.045,.062,.088],[.0100,.0165,.0215,.0243,.0258,.0268,.0276,.0283,.0288]); hz=I_(u,[0,.0025,.007,.014,.023,.033,.045,.062],[.0080,.0112,.0142,.0166,.0180,.0188,.0193,.0195]); k=min(1,max(0,(u-.026)/.022)); k=k*k*(3-2*k); bk=-.0012*(1-k)+(o-.0125)*k
        s0=S(z); dz=(S(z+.015)-S(z-.015))/.03*(1-.0); p=lambda f,g:(s0+dz*g*hz+bk+(o-bk)*f,y,z+g*hz)
        G.append([p(*q) for q in ((0,-.80),(.25,-.97),(.55,-1.),(.80,-.90),(.95,-.62),(1.,-.20),(1.,.22),(.94,.62),(.78,.90),(.52,1.),(.22,.97),(0,.80))])
    add_bm("Body",loft(G),True,50)
# key oval on the handle, wipers and cowl
tag("d_top"); gz=lambda x,y:(SKIN.ray_cast(Vector((x,y,3)),Vector((0,0,-1)))[0] or Vector((0,0,.90))).z
def _edg(n,x,pk):
    q=[a+(b-a)*(x-a[0])/(b[0]-a[0]) for l in PD[n]["loops"] for a,b in zip(np.array(l,float),np.roll(np.array(l,float),-1,0)) if (a[0]-x)*(b[0]-x)<=0 and abs(a[0]-b[0])>1e-7]
    return pk(q,key=lambda p:p[1]) if q else None
_we=[(x,_edg("wborder",max(x,.004),min)) for x in np.linspace(0,.66,34)]; _we=[(x,p[1]) for x,p in _we if p is not None]; fy=lambda x:I_(abs(x),[q[0] for q in _we],[q[1] for q in _we])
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
wiper(.450,.560,-.010,.034,.42); wiper(-.085,-.055,-.560,.036,.50)
# closed dark tray between bonnet and cowl
R=[]
for x in np.linspace(0,.635,24):
    a=_edg("hood",max(x,.004),max); b=_edg("wborder",min(max(x,.004),.64),min); R.append([(x,a[1]-.030,a[2]-.016),(x,a[1]-.002,a[2]-.020),(x,b[1]-.004+max(0,x-.64),b[2]-.004),(x,b[1]+.020+max(0,x-.64),b[2]-.006)])
bm=loft(R,False,False,False); bm.normal_update(); sum(f.normal.z*f.calc_area() for f in bm.faces)<0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("Shadow",bm,True,40)
tag()
