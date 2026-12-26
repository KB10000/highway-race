# carbon kit and diffuser: clean lofts through measured points
def cs(t,xs,ys_):   # smooth monotone-ish interpolation
    return float(np.mean([np.interp(np.clip(t+q,min(xs),max(xs)),xs,ys_) for q in np.array([-.5,-.25,0,.25,.5])*CSW]))
CSW=.04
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
# --- rear corner winglets
cols=[[(.807,1.722,.190),(.832,1.730,.276),(.839,1.746,.348)],[(.808,1.830,.200),(.826,1.852,.288),(.828,1.868,.376)],[(.794,1.938,.216),(.806,1.968,.308),(.806,1.990,.404)]]
def wl_(u,v): 
    B=lambda t:((1-t)*(1-2*t),4*t*(1-t),t*(2*t-1)); bu,bv=B(u),B(v); return Vector([sum(bu[i]*bv[j]*cols[i][j][k] for i in range(3) for j in range(3)) for k in range(3)])
R=[]
for u in np.linspace(0,1,7):
    col=[wl_(u,v) for v in (0,.25,.5,.75,1)]; n=Vector((.93,.33,-.12)).normalized(); e=.0035
    R.append([tuple(p+n*(.004 if 0<i<4 else .0025)) for i,p in enumerate(col)]+[tuple(p-n*e) for p in reversed(col)])
add_bm("Carbon",loft(R),True,40)
# --- diffuser
dd=pickle.load(open(W+"/cache/diffuser.pkl","rb")); DB=BVHTree.FromPolygons([tuple(p) for p in dd["v"]],dd["f"][:dd["nsurf"]])
def dy_(x,z): h=DB.ray_cast(Vector((x,4,z)),Vector((0,-1,0)))[0]; return h.y if h else None
xs=np.linspace(0,.60,13); g=[(x,dy_(x,.487)) for x in xs]; g=[(x,y) for x,y in g if y]; cb=np.polyfit([x for x,_ in g],[y for _,y in g],3); yb=lambda x:float(np.polyval(cb,min(abs(x),.62)))-max(0,abs(x)-.62)*.75
say("diffuser y band",[round(yb(x),3) for x in (0,.2,.4,.6,.8)],"mid",[round(dy_(x,.37) or 0,3) for x in (.2,.3,.4,.6)],"low",[round(dy_(x,.27) or 0,3) for x in (0,.2,.3)])
def zplane(pts,d,part,ang=30,mir=False): add_bm(part,loft(pts),mir,ang)
pth=spl([(0,.477),(.28,.477),(.50,.474),(.575,.455),(.620,.400),(.650,.330),(.690,.272),(.750,.243),(.800,.236)],19); P=np.array(pth); T=np.gradient(P,axis=0); T/=np.linalg.norm(T,axis=1)[:,None]; R=[]
for i,(p,t) in enumerate(zip(P,T)):
    n=np.array([-t[1],t[0]]); w=float(np.interp(i,[0,11,18],[.036,.033,.026])); R.append([(p[0]+n[0]*a*w,yb(p[0])+d,p[1]+n[1]*a*w) for a,d in ((1.5,-.045),(1.5,-.016),(.9,-.006),(-.75,-.003),(-.95,-.010),(-1.0,-.045))])
R[0]=[(0,y,z) for _,y,z in R[0]]; add_bm("Trim",loft([[(-x,y,z) for x,y,z in r] for r in R[:0:-1]]+R),False,32)
xg=[.70,.55,.40,.25,.12]; xg=xg+[0]+[-x for x in reversed(xg)]; add_bm("Trim",loft([[(x,yb(x)-.075,.205),(x,yb(x)-.090,.205),(x,yb(x)-.050,.465),(x,yb(x)-.035,.465)] for x in xg]),False,40)   # recessed panel behind
add_bm("Trim",loft([[(x,yb(x)-.085,z0),(x,yb(x)-.012-.01*(abs(x)>.5),z0+.003),(x,yb(x)-.006-.01*(abs(x)>.5),z0+.010),(x,yb(x)-.010-.01*(abs(x)>.5),z0+.026),(x,yb(x)-.040,z0+.040),(x,yb(x)-.085,z0+.044)] for x,z0 in ((-.455,.232),(-.400,.222),(-.30,.216),(-.15,.212),(0,.210),(.15,.212),(.30,.216),(.400,.222),(.455,.232))]),False,32)
def trap(h0,h1,z0,z1,y): return [(-h0,y,z0),(h0,y,z0),(h1,y,z1),(-h1,y,z1)]
Y0=yb(0); add_bm("Trim",loft([trap(.096,.172,.238,.452,Y0-.060),trap(.093,.168,.242,.452,Y0-.004),trap(.084,.156,.250,.447,Y0+.004),trap(.064,.104,.286,.432,Y0+.001),trap(.060,.099,.292,.427,Y0-.022)],False,True),False,25)
for k in range(5):
    z=.306+.0235*k; h=float(np.interp(z,[.292,.427],[.056,.093])); add_bm("GrilleMesh",loft([trap(h,h,z-.004,z+.004,y) for y in (Y0-.022,Y0-.014)]),False,20)
for x in (.345,.225):
    add_bm("Trim",loft([[(x-w,yb(x)-.07,z),(x-w*.6,yb(x)+d,z),(x+w*.6,yb(x)+d,z),(x+w,yb(x)-.07,z)] for z,d,w in (((.212,.012,.006),(.260,.010,.006),(.360,-.018,.005),(.425,-.045,.004)) if x>.3 else ((.212,-.002,.005),(.260,-.004,.005),(.330,-.028,.004),(.370,-.050,.004)))]),True,28)
R=[]
for x in np.linspace(.425,.585,6): y=yb(x)-.037+.0; R.append([(x,y-.02,.412),(x,y+.010,.412),(x,y+.010,.428),(x,y-.02,.428)])
add_bm("Screens",loft(R),True,30)
ye=yb(ec[0]); add_bm("Trim",lathe((ec[0],0,ec[1]),(0,1,0),[(.072,ye-.060),(.066,ye-.020),(.0605,ye-.014),(.0555,ye-.018),(.0545,ye-.070)],26),True,35)
# --- black frame round each side intake: one clean edge with depth
pts=[(.559,-2.003,.217),(.516,-2.013,.223),(.479,-2.027,.225),(.430,-2.043,.229),(.385,-2.058,.232),(.360,-2.062,.238),(.335,-2.060,.256),(.318,-2.060,.276),(.302,-2.062,.300),(.288,-2.066,.335),(.277,-2.072,.384),(.275,-2.080,.411),(.280,-2.096,.425),(.295,-2.115,.434),(.331,-2.130,.439),(.405,-2.120,.443),(.500,-2.087,.451),(.565,-2.053,.455),(.605,-2.030,.453),(.630,-2.012,.437),(.670,-1.975,.386),(.705,-1.930,.316),(.728,-1.897,.255),(.738,-1.884,.224),(.700,-1.920,.213),(.620,-1.970,.213)]
q=np.array([(.9*math.atan2(x,-(y+1.35)),z,math.hypot(x,y+1.35)) for x,y,z in pts]); L2=np.r_[0,np.cumsum(np.linalg.norm(np.diff(np.vstack([q,q[:1]])[:,:2],axis=0),axis=1))]; t=np.linspace(0,L2[-1],96,False); q=np.stack([np.interp(t,L2,np.r_[q[:,k],q[0,k]]) for k in range(3)],1)
for _ in range(5): q=(np.roll(q,1,0)+2*q+np.roll(q,-1,0))/4
q=q[::2]; T=np.roll(q,-1,0)-np.roll(q,1,0); T=T[:,:2]/np.linalg.norm(T[:,:2],axis=1)[:,None]; N2=np.stack([-T[:,1],T[:,0]],1); cen=q.mean(0)[:2]; N2*=np.sign(((q[:,:2]-cen)*N2).sum(1))[:,None]
def fp(i,o,dr): return tuple(S_.pos(np.array(q[i,0]+N2[i,0]*o),np.array(q[i,1]+N2[i,1]*o),np.array(q[i,2]+dr)))
R=[[fp(i,o,dr) for o,dr in ((.0105,-.014),(.0080,.0040),(.0020,.0052),(-.006,.0015),(-.014,-.060))] for i in range(len(q))]
bm=loft(R+[R[0]],False,False,False); bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=1e-6); bm.normal_update()
f=min(bm.faces,key=lambda f:(f.calc_center_median()-Vector(fp(0,0,.002))).length)
if f.normal.y>0: bmesh.ops.reverse_faces(bm,faces=bm.faces[:])
add_bm("Trim",bm,True,40)
# --- closers: no light between the body's lower edge and the carbon
def closer(rows,zt):
    P=np.array([r[:2] for r in rows]); T=np.gradient(P,axis=0); T/=np.linalg.norm(T,axis=1)[:,None]
    add_bm("Trim",loft([[(p[0]-t[1]*d,p[1]+t[0]*d,z) for d,z in ((.045,.150),(.050,.150),(.056,zt),(.050,zt))] for p,t in zip(P,T)]),True,30)
closer(dense(fr_[:10],9),.222); closer(dense(sd_[:9],7),.205)
