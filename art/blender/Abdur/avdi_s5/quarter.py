# quarter.py (runs in asm.py after side.py): raised moulding around the rear side window, seated in the edge of the paint
tag("d_quarter")
_qt={k:BVHTree.FromPolygons([Vector(q) for q in ms[k].v],ms[k].f) for k in ("Body","Trim","Glass")}
def qhit(y,z):
    r=[(h[0].x,k) for k,h in ((k,t.ray_cast(Vector((3,y,z)),Vector((-1,0,0)),3)) for k,t in _qt.items()) if h[0]]; return max(r) if r else (0,"")
def qdark(y,z): x,k=qhit(y,z); return k!="Body"
def qlast(a,b,n=160):   # walk from paint towards the window: last paint point
    p=None
    for t in np.linspace(0,1,n):
        q=a+(b-a)*t
        if qdark(*q): return p
        p=q
E1=[]
for y in (1.193,1.215,1.24,1.28,1.32,1.36,1.38,1.40,1.42,1.44,1.46,1.48,1.50,1.52): E1.append(qlast(np.array([y,.965+max(0,y-1.4)*.5]),np.array([y,1.10])))
for z in (1.085,1.093,1.100,1.107,1.114): E1.append(qlast(np.array([1.62,z]),np.array([1.45,z])))
def qtop(y):      # from above: the first paint, then its last point before the window trim
    p=None
    for z in np.arange(1.46 if not 1.2<y<1.34 else float(np.interp(y,[1.18,1.28,1.36],[1.2254,1.1996,1.178]))+.010,.93,-.0006):     # stay off the roof joint near the lid hinge
        x,k=qhit(y,z)
        if k=="Body" and x>.45: p=np.array([y,z])
        elif p is not None: return p
    return None
for y in np.r_[1.525,1.50,1.48,1.45,1.42,1.39,1.36,1.32,1.28,1.24,np.arange(1.18,-.36,-.06),np.arange(-.38,-.70,-.035)]: E1.append(qtop(y))
say("quarter rim missing",sum(e is None for e in E1),"of",len(E1)); O2=np.array([e for e in E1 if e is not None])
tp=np.array([1.5480,1.1000]); O2=O2[np.linalg.norm(O2-tp,axis=1)>.012]; i=int(np.argmax(O2[:,0]-(O2[:,1]>1.1)*9))+1; O2=np.vstack([O2[:i],tp+[-.0030,-.0040],tp,tp+[-.0045,.0035],O2[i:]])
T2=np.gradient(O2,axis=0); T2/=np.linalg.norm(T2,axis=1)[:,None]; N2=np.stack([-T2[:,1],T2[:,0]],1)      # left of the path = towards the glass
s2=np.r_[0,np.cumsum(np.hypot(*np.diff(O2,axis=0).T))]; tip=int(np.argmax(O2[:,0])); w2=np.interp(s2-s2[tip],[-.36,-.24,-.12,0,.10,.30,.45],[.0140,.0160,.0200,.0215,.0170,.0130,.0115]); I2=O2+N2*w2[:,None]
ds=np.array([np.min(np.linalg.norm(O2[None]-q,axis=2)) for q in I2]); ok=ds>.93*w2; I2=np.stack([np.interp(s2,s2[ok],I2[ok][:,k]) for k in (0,1)],1)
for _ in range(5): j=np.arange(max(tip-5,1),tip+6); I2[j]=.25*I2[j-1]+.5*I2[j]+.25*I2[j+1]
say("quarter inner fixed",int((~ok).sum()))
e2=np.clip((s2[-1]-s2)/.05,0,1)      # runs out at the foot of the front pillar
def qin(p,q):      # inner edge of the moulding: goes on towards the window until it lands on trim or glass near the paint depth
    x0=qhit(*p)[0]; u=(q-p)/np.linalg.norm(q-p)
    for a in np.arange(0,.032,.001):
        r=[h[0].x for k in ("Trim","Glass") for h in [_qt[k].ray_cast(Vector((3,*(q+u*a))),Vector((-1,0,0)),3)] if h[0]]
        if r and x0-.045<max(r)<x0+.02: return max(r),q+u*a
    return None
R=[]; _miss=[]
for p,q,e in zip(O2,I2,e2):
    xo=qhit(*p)[0]; r_=qin(p,q)
    if r_ is None: _miss.append([round(float(c),3) for c in p]); continue
    xi,q=r_; q=q-(q-p)/np.linalg.norm(q-p)*(.0020 if -.70<p[0]<1.02 and p[1]>1.0 else 0); xi+=.0002+.0042*e; xm=lambda t:xo+(xi-xo)*t; g=lambda t:p+(q-p)*t
    c_h=float(np.interp(p[0],[1.17,1.20,1.32,1.35],[1,.02,.02,1])) if p[1]>1.17 else 1.      # shallow foot where the lid hinges
    R.append([(xo-.0090*c_h,*p),(xo+.0002,*p),(xm(.12)+.0010*e,*g(.12)),(xm(.80)+.0012*e,*g(.80)),(xi,*q),(xi-.0065*c_h,*(q+(q-p)*.04))])
add_bm("Trim",loft(R),True,36)
# seal behind the moulding along the doors: closes the shut gap above the door frames
Q_=[r for r in R if -.62<r[0][1]<1.02 and r[0][2]>1.05]; strip_("Trim",[[r[5],(r[5][0]-.0055,r[5][1],r[5][2]-.0050),(r[5][0]-.0075,r[5][1],r[5][2]-.0165)] for r in Q_],60,(0,.2,1.0)); say("rail seal",len(Q_))
# dark plates under the joint of bonnet, windscreen and front pillar, either side of the inner wall
tag("under")
for X_,Y_ in ((np.linspace(.600,.790,8),np.linspace(-1.000,-.885,5)),(np.linspace(.7075,.790,4),np.linspace(-.885,-.800,4))):
    Zp=np.array([[np.nan if (z:=outz(x,y)) is None else z for x in X_] for y in Y_],float); Zp=np.where(np.isfinite(Zp),Zp,np.nanmedian(Zp)); strip_("Trim",[[(x,y,float(z)-.024) for x,z in zip(X_,r)] for y,r in zip(Y_,Zp)],60,(.7,-.9,.5))
_sv=np.array([p for t in PD["surW"]["f"] for p in [PD["surW"]["v"][i] for i in t]]); _st=BVHTree.FromPolygons([Vector(p) for p in PD["surW"]["v"]],PD["surW"]["f"]); R_=[]
for x in np.linspace(0,.595,11):      # dark tray in the slot between bonnet and windscreen
    q=_sv[np.abs(np.abs(_sv[:,0])-x)<.05]; q=q[q[:,1]<q[:,1].min()+.06]; h=[(y,h_.z) for y in np.arange(q[:,1].min()-.01,q[:,1].min()+.06,.002) if (h_:=_st.ray_cast(Vector((x,y,.80)),Vector((0,0,1)),.2)[0])]
    if h: R_.append([(x,h[0][0]+.004,h[0][1]-.0035),(x,h[0][0]-.042,h[0][1]-.0065)])
strip_("Trim",R_,60,(0,-1.0,.5)); say("cowl tray",len(R_),np.round(R_[0],3).tolist(),np.round(R_[-1],3).tolist())
tag("d_quarter")
say("quarter no landing",_miss)
