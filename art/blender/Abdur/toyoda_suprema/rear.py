# rear.py (Suprema): splitter, sills, wing, winglets, diffuser, pipes, tail lamps, plate, name. Runs after front.py
tag("d_aero"); S_=SF
def cs(t,xs,ys_):   # smooth monotone-ish interpolation
    return float(np.mean([np.interp(np.clip(t+q,min(xs),max(xs)),xs,ys_) for q in np.array([-.5,-.25,0,.25,.5])*CSW]))
CSW=.04
tag("d_boot")
# --- ducktail blade
xw=[0,.169,.282,.320,.357,.395,.432,.470,.507,.532]
Wo=[(2.136,1.029),(2.130,1.026),(2.108,1.021),(2.092,1.014),(2.058,.997),(2.010,.973),(1.963,.950),(1.912,.926),(1.863,.906),(1.835,.889)]
Wi=[(2.080,1.006),(2.066,1.002),(2.032,.991),(2.010,.981),(1.983,.969),(1.947,.954),(1.911,.936),(1.871,.917),(1.829,.898),(1.826,.889)]
Wd=[.040,.039,.036,.033,.028,.022,.017,.013,.009,.004]
def spx(x,k,L): return cs(x,xw,[p[k] for p in L])
R=[]
for x in [-a for a in (.532,.507,.470,.432,.395,.357,.320,.282,.225,.15,.07)]+[0]+[.07,.15,.225,.282,.320,.357,.395,.432,.470,.507,.532]:
    a=abs(x); yo,zo,yi,zi=spx(a,0,Wo),spx(a,1,Wo),spx(a,0,Wi),spx(a,1,Wi); d=cs(a,xw,Wd); R.append([(x,yi-.004,zi-.010),(x,yi,zi+.0015),(x,yo-.004,zo+.0015),(x,yo,zo-.002),(x,yo-.002,zo-.009),(x,yo-.016,zo-d),(x,yo-.030,zo-d-.002)])
add_bm("Carbon",loft(R),False,35)
tag("d_aero")
def sweep(part,rows,mirror=True,ang=32,caps=(True,True)):
    """rows: (x,y, zbottom, zedge, ztop, inset of the wall top, depth underneath). The section hangs off the path, inward = left of travel."""
    P=np.array([r[:2] for r in rows]); T=np.gradient(P,axis=0); T/=np.linalg.norm(T,axis=1)[:,None]; R=[]
    for (x,y,zb,ze,zt,it,ub),t in zip(rows,T):
        n=np.array([-t[1],t[0]]); q=lambda d,z: (x+n[0]*d,y+n[1]*d,z)
        R.append([q(ub,zb+.004),q(.004,zb),q(0,zb+.003),q(0,ze),q(.0035,ze+.0035),q(max(it-.010,.005),ze+.005+(zt-ze)*.12),q(it,zt),q(it+.012,zt+.004),q(it+.018,zt-.012)])
    add_bm(part,loft(R,*caps),mirror,ang)
def dense(rows,n):
    A=np.array(rows,float); s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(A[:,:2],axis=0),axis=1)+np.abs(np.diff(A[:,4])))]; return [tuple(np.interp(t,s,A[:,k]) for k in range(A.shape[1])) for t in np.linspace(0,s[-1],n)]
def soften(rows,n=2):
    A=np.array(rows)
    for _ in range(n): A[1:-1]=(A[:-2]+2*A[1:-1]+A[2:])/4
    return [tuple(r) for r in A]
fr_=[(0,-2.200,.166,.180,.200,.045,.10),(.20,-2.194,.166,.180,.200,.045,.10),(.34,-2.186,.164,.180,.200,.045,.10),(.433,-2.164,.163,.179,.200,.045,.10),(.525,-2.128,.162,.178,.201,.045,.10),(.618,-2.080,.161,.177,.203,.045,.10),(.711,-2.014,.160,.176,.207,.042,.10),(.790,-1.945,.158,.174,.213,.036,.09),(.850,-1.868,.150,.170,.228,.026,.07),(.885,-1.785,.142,.168,.285,.014,.05),(.905,-1.710,.137,.168,.372,.006,.04),(.918,-1.650,.134,.168,.424,.004,.03),(.924,-1.606,.132,.168,.428,.004,.03)]
sweep("Carbon",soften(dense(fr_,26),1))
sd_=[(.858,-.775,.128,.146,.158,.024,.05),(.874,-.700,.127,.147,.160,.026,.05),(.890,-.480,.128,.149,.162,.028,.05),(.899,-.240,.129,.150,.164,.028,.05),(.907,0,.130,.151,.166,.028,.05),(.912,.236,.131,.151,.168,.028,.05),(.916,.440,.130,.150,.176,.022,.05),(.922,.560,.125,.148,.222,.012,.05),(.928,.680,.120,.147,.280,.004,.05),(.928,.780,.119,.147,.293,.003,.05),(.920,.888,.119,.147,.298,.003,.05)]
sweep("Carbon",soften(dense(sd_,24),1))
tag("d_aero")
# --- rear corner winglets
cols=[[(.807,1.722,.190),(.832,1.730,.276),(.839,1.746,.348)],[(.808,1.830,.200),(.826,1.852,.288),(.828,1.868,.376)],[(.794,1.938,.216),(.806,1.968,.308),(.806,1.990,.404)]]
def wl_(u,v): 
    B=lambda t:((1-t)*(1-2*t),4*t*(1-t),t*(2*t-1)); bu,bv=B(u),B(v); return Vector([sum(bu[i]*bv[j]*cols[i][j][k] for i in range(3) for j in range(3)) for k in range(3)])
R=[]
for u in np.linspace(0,1,7):
    col=[wl_(u,v) for v in (0,.25,.5,.75,1)]; n=Vector((.93,.33,-.12)).normalized(); e=.0035
    R.append([tuple(p+n*(.004 if 0<i<4 else .0025)) for i,p in enumerate(col)]+[tuple(p-n*e) for p in reversed(col)])
add_bm("Carbon",loft(R),True,40)
# --- closers: no light between the body's lower edge and the carbon
def closer(rows,zb,zt,e=0,ramp=None):
    P=np.array([r[:2] for r in rows]); T=np.gradient(P,axis=0); T/=np.linalg.norm(T,axis=1)[:,None]
    add_bm("Trim",loft([[(p[0]-t[1]*d,p[1]+t[0]*d,z) for d,z in (lambda zt:((.045+e,zb),(.050+e,zb),(.056+e,zt),(.050+e,zt)))(zt if ramp is None else zb+.004+(zt-zb-.004)*(lambda k:k*k*(3-2*k))(min(max((p[0]-ramp[0])/(ramp[1]-ramp[0]),0),1)))] for p,t in zip(P,T)]),True,30)
closer([r for r in dense(fr_[:10],14) if .245<r[0]<.60],.2010,.2085,.012); closer([r for r in dense(fr_[:10],14) if r[0]>.44],.1960,.234,.020,(.44,.625)); closer(dense(sd_[:9],7),.1630,.205)
# tray above the splitter: closes the nose from below
_fr=[r for r in dense(fr_,26) if r[0]<.86]; _P=np.array([r[:2] for r in _fr]); _T=np.gradient(_P,axis=0); _T/=np.linalg.norm(_T,axis=1)[:,None]; _Q=[(max(p[0]-t[1]*.062,0),p[1]+t[0]*.062) for p,t in zip(_P,_T)]; _Q=[q for q in _Q if q[1]<-1.67]; bm=BM(); L=[bm.verts.new((s*x,y,.2065)) for s,Q in ((1,_Q),(-1,_Q[::-1])) for x,y in Q if not(s<0 and x<1e-6)]; L+= [bm.verts.new((s*.62,-1.66,.2065)) for s in (-1,1)]; f=bm.faces.new(L); bmesh.ops.triangulate(bm,faces=bm.faces[:]); bm.normal_update(); [f.normal_flip() for f in bm.faces if f.normal.z<0]; add_bm("Shadow",bm,False,20)
tag("d_rear"); ec=EC
underlay("Shadow","mark_R",.010,.004,.006)
# corner slit beside the seam: dark back and small vanes
_sx=lambda z:I_(z,[q[0] for q in XSB],[q[1] for q in XSB]); _SP=loopof("bumper_S")[0]; _se=np.array([p for p in _SP if p[1]>1.70 and p[2]<.70]); _se=_se[np.argsort(_se[:,2])]; _sy=lambda z:float(np.interp(z,_se[:,2],_se[:,1])); R=[]
for z in np.linspace(.420,.715,16): xs_=_sx(z); yi=min(rear_y(xs_-.052,z) or 9,_sy(z)+.055); R.append([(xs_+.010,_sy(z)-.024,z),(xs_-.022,_sy(z)-.012,z),(xs_-.058,yi-.016,z)])
bm=loft(R,False,False,False); bm.normal_update(); sum(f.normal.y for f in bm.faces)<0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("Shadow",bm,True,60)
# fins of the diffuser
def dy2(x,z): return rear_y(x,z) or yb0(x)
yb0=lambda x:2.09
for x,w in ((.345,.0062),):
    R=[]
    for z in np.linspace(.402,.246,10):
        t=(.402-z)/.156; y=dy2(x,max(z,.268)); e=.002+.040*t**1.3; ww=w*(.55+.45*t); R.append([(x-ww,y-.006,z),(x-ww*.85,y+e*.8,z),(x-ww*.4,y+e,z),(x+ww*.4,y+e,z),(x+ww*.85,y+e*.8,z),(x+ww,y-.006,z)])
    add_bm("Trim",loft(R),True,40)
# pipes: rolled tip, inner sleeve, dark throat, collar in the opening
HL=[l for l in PD["diffuser"]["loops"] if len(l)>8 and np.ptp(np.array(l)[:,0])<.16 and abs(np.array(l)[:,0].mean()-ec[0])<.02]; say("pipe hole",len(HL)); ye=float(np.array(HL[0])[:,1].mean()) if HL else 2.06; c_=(ec[0],0,ec[1])
add_bm("Trim",lathe(c_,(0,1,0),[(.0600,ye-.012),(.0585,ye+.004),(.0560,ye+.0065),(.0530,ye+.004),(.0520,ye-.070)],32),True,40)
_b=lathe(c_,(0,1,0),[(.1300,ye-.022),(.0585,ye-.040),(.0480,ye-.050)],24)
for v in _b.verts:
    v.co.z=max(v.co.z,ec[1]-.0545); v.co.z=min(v.co.z,ec[1]+.066)
    if v.co.x>ec[0]+.125: v.co.x=ec[0]+.125
add_bm("Shadow",_b,True,40)
add_bm("Chrome",lathe(c_,(0,1,0),[(.0455,ye-.080),(.0470,ye-.050),(.0475,ye+.026),(.0468,ye+.0310),(.0448,ye+.0328),(.0426,ye+.0312),(.0415,ye+.024),(.0405,ye-.045)],32),True,40)
add_bm("InteriorTrim",lathe(c_,(0,1,0),[(.0402,ye-.045),(.0330,ye-.047),(.0322,ye-.035),(.0310,ye-.035),(.0300,ye-.095)],24),True,40); add_bm("Shadow",lathe(c_,(0,1,0),[(.0300,ye-.095),(0,ye-.097)],20),True,40)
# red reflectors, sensors
def rrib(part,P0,P1,l0,l1,n=18):
    R=[]
    for t in np.linspace(0,1,n):
        a=P0[0]+(P1[0]-P0[0])*t; za=P0[1]+(P1[1]-P0[1])*t; zb=P0[2]+(P1[2]-P0[2])*t; R.append([(a,dy2(a,za)+l0,za),(a,dy2(a,za)+l1,za+.0008),(a,dy2(a,zb)+l1,zb-.0008),(a,dy2(a,zb)+l0,zb)])
    add_bm(part,loft(R),True,30)
rrib("Trim",(.417,.4045,.4350),(.600,.4065,.4390),-.004,.0068); rrib("TailLens",(.4225,.4090,.4305),(.5945,.4110,.4345),.0005,.0102)
dot(.262,.437,.0100,rear_y,1); dot(.715,.520,.0085,rear_y,1)
# centre light: framed trapezoid with a grid of lit dots
yq=max(dy2(x,z) for x in (0,.06,.09) for z in (.30,.35,.42)); trp=lambda w0,w1,z0,z1,y:[(-w0,y,z0),(w0,y,z0),(w1,y,z1),(-w1,y,z1)]
R=[trp(.064,.112,.272,.428,yq-.040),trp(.063,.111,.273,.427,yq+.006),trp(.059,.106,.277,.422,yq+.012),trp(.050,.092,.287,.412,yq+.012),trp(.046,.086,.292,.407,yq-.006)]
bm=loft(R,False,False); bm.normal_update(); add_bm("Trim",bm,False,25); bm=BM(); f=bm.faces.new([bm.verts.new(p) for p in trp(.0462,.0862,.2918,.4072,yq-.0055)]); f.normal_update(); f.normal.y<0 and f.normal_flip(); add_bm("Screens",bm)
tag("d_reverse")
for r,(z,h) in enumerate(((.391,.068),(.367,.059),(.343,.050),(.319,.041))):
    for k in range(5): x=(k-2)*h/2; rr=.0068-.0006*r; add_bm("Headlights",lathe((x,yq-.0055,z),(0,1,0),[(rr,0),(rr*.9,.0024),(rr*.5,.0036),(0,.0040)],10),False,60)
exec(open(D+"/ledges.py").read())
# tail lamps: ring of light, centre bar, turn signal bar
tag("d_tail"); LR_=loopof("lamp_R")[0]
exec(open(D+"/tailsig.py").read())
# plate and name
tag("d_rear")
exec(open(D+"/plate.py").read())
tag("d_boot"); MARKF=1; exec(open(D+"/badge.py").read()); mark((0,rear_y(0,.873),.873),_sl(rear_y,.873,1),(0,0,1),.052,.035,surf=lambda P:Vector((P.x,rear_y(P.x,P.z),P.z)))
tag()
# lower rear corner beside the fin: straight finish of the dark lower part over the painted chip
tag("d_rear"); _R=[]
for x in np.linspace(.7500,.7990,9):
    zt=.2772+max(x-.7585,0)*.62
    _R.append([(float(x),max(dy2(float(x),float(z)),rear_y(float(x),float(z)))+.0016,float(z)) for z in np.linspace(.2585,zt,5)])
_b=loft(_R,False,False,False); _b.normal_update()
if sum(f.normal.y*f.calc_area() for f in _b.faces)<0: bmesh.ops.reverse_faces(_b,faces=_b.faces[:])
add_bm("Trim",_b,True,35)
