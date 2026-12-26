# side.py : mirrors, door handles, fender vents, wipers and cowl. Runs inside asm.py after rear.py
tag("d_mirror")
MX=[.812,.830,.850,.870,.890,.910,.930,.950,.967,.982,.996,1.006,1.0125]; MT_=[1.005,1.034,1.0435,1.0465,1.0445,1.0380,1.0315,1.0240,1.0140,1.0015,.9890,.9780,.9680]; MD=[.146,.166,.169,.166,.158,.146,.133,.119,.106,.090,.068,.046,.020]
MZ0=lambda x:.9435+max(0,x-.93)*.10; YB=lambda x:-.6240+(min(x,1.002)-.82)*.30      # the open back leans: further forward beside the car
_cr=lambda x,Y:(lambda i:(lambda t,p0,p1,p2,p3,h:p1+t*(.5*(p2-p0)+t*(p0-2.5*p1+2*p2-.5*p3+t*(-.5*p0+1.5*p1-1.5*p2+.5*p3))))((x-MX[i])/(MX[i+1]-MX[i]),Y[max(i-1,0)],Y[i],Y[i+1],Y[min(i+2,len(Y)-1)],0))(min(max(int(np.searchsorted(MX,x,"right"))-1,0),len(MX)-2))
MS=sorted(set(np.round(np.concatenate([np.linspace(.812,.982,12),np.linspace(.982,1.0125,6)]),4)))
def mdp(x): return max(.0045,_cr(x,MD)+YB(x)+.5790)      # depth from the leaning back edge to the same front as before
def msec(x,zt,Dp,a,b,m=7):   # front outline of the housing between height fractions a..b
    z0=MZ0(x); return [(YB(x)-Dp*max(0,1-t**1.8)**.5,z0+(zt-z0)*t) for t in a+(b-a)*(1-(1-np.linspace(0,1,m))**1.35)]
_LX=[.812,.87,.93,.98,1.0125]; _LH=[.015,.036,.030,.022,.008]; FR=.0118      # height of the dark lower shell; how deep the glass sits
for s in (1,-1):
    cap=[];am=[];low=[]
    for x in MS:
        zt,Dm=_cr(x,MT_),mdp(x); z0=MZ0(x); sp=.0105/(zt-z0); yb=YB(x); c=msec(x,zt,Dm,min(sp,.8),1.,11); cap.append([(s*x,y,z) for y,z in c]+[(s*x,yb,c[-1][1])]*0)
        bk_=.72 if x<1.004 else .03
        am.append([(s*x,yb-Dm*bk_,z0+.0008),(s*x,yb-Dm*.972,z0+.0008),(s*x,yb-Dm*.978,z0+.0100),(s*x,yb-Dm*bk_,z0+.0100)])
        h=I_(x,_LX,_LH); low.append([(s*x,yb-Dm*.75,z0),(s*x,yb-Dm*1.0,z0),(s*x,yb-Dm*.985,z0-h*.35),(s*x,yb-Dm*.86,z0-h*.80),(s*x,yb-Dm*.62,z0-h),(s*x,yb-Dm*.25,z0-h*.95),(s*x,yb,z0-h*.70)])
    def shell(rows,part,ang,cn):      # open shell: the back is closed by the frame and the glass
        bm=loft(rows,False,False,False); bm.verts.ensure_lookup_table(); n_=len(rows[0])
        vv=list(bm.verts)
        for st in (0,len(rows)-1): e=bm.verts.new(cn(rows[st])); bm.faces.new([vv[st*n_+i] for i in range(n_)]+[e])      # end walls with a square back corner
        bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); bm.normal_update(); m=Vector((s*.90,-.62,.965)); sum((f.calc_center_median()-m).dot(f.normal)*f.calc_area() for f in bm.faces)<0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm(part,bm,False,ang)
        bm.free() if 0 else None
    shell(cap[::s],"Mirrors",38,lambda r:(r[0][0],YB(abs(r[0][0])),r[0][2])); shell(low[::s],"Trim",38,lambda r:(r[0][0],YB(abs(r[0][0])),r[0][2])); lowT=BVHTree.FromPolygons([Vector(p) for r in low for p in r],[(i*7+j,i*7+j+1,i*7+j+8,i*7+j+7) for i in range(len(low)-1) for j in range(6)])
    i0=next(i for i,x in enumerate(MS) if x>=.846); add_bm("Trim",loft(am[:i0+1][::s]),False,38); add_bm("Amber",loft(am[i0:][::s]),False,38)
    # frame round the back edge, with a wall that runs in to the glass
    X=np.r_[.812,.8155,np.linspace(.826,.985,11),.998,1.006,1.0125]; zt=lambda x:_cr(x,MT_); zb=lambda x:MZ0(x)-I_(x,_LX,_LH)*.70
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
        a=2*pi*k/18; ca,sa=se(math.cos(a)),se(math.sin(a)); y,z=-.7395+.0445*ca,.8835-.0185*sa; A.append(Vector(((outx(y,z) or .83)-.0012,y,z)))
        x,y=.8565+.0235*sa,-.6900+.0390*ca; h_=lowT.ray_cast(Vector((s*x,y,.80)),Vector((0,0,1))); B.append(Vector((x,y,(h_[0].z if h_[0] else .9150)+.0006)))
    R=[]
    for t,k in ((0,1.),(.10,.985),(.30,.95),(.52,.93),(.72,.945),(.80,.955),(.815,.925),(.835,.925),(.85,.965),(1,1.)):
        w=t*t*(3-2*t)*.6+t*.4; m=[p.lerp(q,w)+Vector((.010*math.sin(pi*t),0,-.005*math.sin(pi*t))) for p,q in zip(A,B)]; c=sum(m,Vector())/18; R.append([tuple(Vector((s*(c+(p-c)*k).x,(c+(p-c)*k).y,(c+(p-c)*k).z))) for p in m])
    add_bm("Trim",loft(R[::s]),False,44)
# door handles: body-coloured grip standing off the door, dark recess strip above and below
for y0,y1,zc,sl,tg in ((-.026,.211,.7850,.035,"d_handle"),(.902,1.139,.8180,.030,"d_handleR")):
    tag(tg); G=[]; L_h=y1-y0; U=[0,.0025,.0070,.0140,.0230,.0330,.0450,.0620,.0880]; st=U+[L_h/2]+[L_h-u for u in U[::-1]]
    for y_ in st:
        u=min(y_,L_h-y_); y=y0+y_; z=zc+.002+(y_/L_h-.5)*sl*.35; S=lambda q:outx(y,q) or .88
        o=I_(u,[0,.0025,.007,.014,.023,.033,.045,.062,.088],[.0100,.0165,.0215,.0243,.0258,.0268,.0276,.0283,.0288]); hz=I_(u,[0,.0025,.007,.014,.023,.033,.045,.062],[.0080,.0112,.0142,.0166,.0180,.0188,.0193,.0195]); k=min(1,max(0,(u-.026)/.022)); k=k*k*(3-2*k); bk=-.0012*(1-k)+(o-.0125)*k
        s0=S(z); dz=(S(z+.015)-S(z-.015))/.03*(1-.0); p=lambda f,g:(s0+dz*g*hz+bk+(o-bk)*f,y,z+g*hz)
        G.append([p(*q) for q in ((0,-.80),(.25,-.97),(.55,-1.),(.80,-.90),(.95,-.62),(1.,-.20),(1.,.22),(.94,.62),(.78,.90),(.52,1.),(.22,.97),(0,.80))])
    add_bm("Body",loft(G),True,50)
# fender vent trim, split at the door gap
FS=np.load(W+"/field_side.npz")["F"]
def onside(px,py,l):
    def p(px,py): j,i=int(px),int(py); q=FS[j:j+2,i:i+2]; a,b=px-j,py-i; r=float(np.array([(1-a)*(1-b),(1-a)*b,a*(1-b),a*b])@q.ravel()) if np.isfinite(q).all() else float(np.nanmedian(FS[max(j-4,0):j+5,max(i-4,0):i+5])); return np.array(SO.pos(np.array(SO.u[0]+py*SO.h),np.array(SO.v[0]+px*SO.h),np.array(r)))
    n=np.cross(p(px+3,py)-p(px-3,py),p(px,py+3)-p(px,py-3)); n=n if n[0]>0 else -n; return p(px,py)+n/np.linalg.norm(n)*l
def patch(part,P,l,rim=.45,nn=5,e=0.):
    C=np.mean(P,0); top_,bot_=P[0],P[1]; R=[]
    for t in np.linspace(0,1,nn):
        g=lambda E:np.array([np.interp(t,np.linspace(0,1,len(E)),[e[k] for e in E]) for k in (0,1)]); a,b=g(P[0]),g(P[1]); d=(b-a)/max(np.linalg.norm(b-a),1e-6)
        R.append([onside(*a,-.0015),onside(*(a),l-.0012+e),onside(*(a+d*rim),l+e*.8),onside(*(b-d*rim),l),onside(*(b),l-.0012),onside(*b,-.0015)])
    add_bm(part,loft([[tuple(p) for p in r] for r in R]),True,34)
tag("d_front"); patch("Trim",([(529,314.9),(560,314.1),(591.3,313.3)],[(543,327.0),(566,326.9),(589.4,326.8)]),.0034,e=.0020); 
def patch2(part,P,l0,l1): R=[[tuple(onside(*a,l0)),tuple(onside(*a,l1)),tuple(onside(*b,l1)),tuple(onside(*b,l0))] for a,b in zip(*P)]; add_bm(part,loft(R),True,30)
patch2("Chrome",([(533.9,317.0),(558,316.8),(582.0,316.6)],[(545.0,325.7),(562,325.6),(575.6,325.5)]),.0030,.0047); patch2("Accents",([(536,317.6),(558,317.4),(580,317.2)],[(546,325.0),(562,324.9),(574,324.8)]),.0036,.0056)
tag("d_doorside"); patch("Trim",([(598.0,314.7),(622,314.5),(636,316.0),(652,322.6)],[(596.2,326.8),(618,326.7),(634,326.2),(650,325.0)]),.0034)
for x in (600.5,606.7,612.9,619.1,625.3,631.5,637.7):   # slanted louvres: each one rises towards the back
    y0,y1=(318.1,324.0) if x<636 else (319.0,323.4); k=(-1.2,) ; R=[]
    for px,py in ((x,y0),(x+k[0],y1)): R.append([tuple(onside(px,py,.0028)),tuple(onside(px+.4,py,.0044)),tuple(onside(px+3.6,py,.0074)),tuple(onside(px+4.1,py,.0066)),tuple(onside(px+4.1,py,.0028))])
    add_bm("GrilleMesh",loft(R),True,25)
# cowl under the glass edge and two wipers lying on the glass
tag("d_top"); gz=lambda x,y:(SKIN.ray_cast(Vector((x,y,3)),Vector((0,0,-1)))[0] or Vector((0,0,.95))).z
def wiper(px,py,tx,ty,b0,b1):
    P=[(px,py),(px+(tx-px)*.18,py+(ty-py)*.22),(tx,ty)]; arm=[Vector((P[0][0],P[0][1],gz(*P[0])+.014)),Vector((P[1][0],P[1][1],gz(*P[1])+.017)),Vector((P[2][0],P[2][1],gz(*P[2])+.0135))]
    add_bm("Trim",lathe((px,py,gz(px,py)+.002),(0,-.35,1),[(.0135,0),(.0135,.012),(.0100,.0175),(0,.0185)],12),False,40)
    d=(arm[2]-arm[1]).normalized(); sd=d.cross(Vector((0,-.35,1))).normalized(); up=sd.cross(d); up=up if up.z>0 else -up
    R=[[p+sd*w+up*h for w,h in ((-a,0),(-a*.7,.0042),(a*.7,.0042),(a,0))] for p,a in ((arm[0]-d*.006,.0095),(arm[0]+(arm[1]-arm[0])*.9,.0085),(arm[1],.0072),(arm[1]+(arm[2]-arm[1])*.5,.0055),(arm[2],.0045))]; add_bm("Trim",loft(R),False,30)
    B=[]
    for t in np.linspace(0,1,9):
        x=b0[0]+(b1[0]-b0[0])*t; y=b0[1]+(b1[1]-b0[1])*t-.006*math.sin(pi*t); z=gz(x,y); w=.0052*(.55+.45*math.sin(pi*(.08+.84*t))); B.append([(x,y-w,z+.0055),(x,y-w*.2,z+.0125),(x,y+w,z+.0060),(x,y+.0010,z+.0012),(x,y-.0010,z+.0012)])
    add_bm("Trim",loft(B),False,40)
wiper(.545,-.905,.165,-.868,(.500,-.846),(-.115,-.895)); wiper(-.075,-.925,-.420,-.850,(-.100,-.874),(-.640,-.775))
