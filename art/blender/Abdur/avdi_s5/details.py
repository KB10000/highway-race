# details.py : hand-built exterior parts of the S5. Runs inside asm.py after detkit. Numbers are read off the scans (probe.py) and pictures.
I_=lambda x,xs,ys:float(np.interp(x,xs,ys))
def clean(bm): bmesh.ops.dissolve_degenerate(bm,dist=2e-4,edges=bm.edges[:]); bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>4]); return bm
def strip_(part,A,ang,flip=None,both=True):
    bm=BM(); v=[[bm.verts.new(p) for p in r] for r in A]
    for a,b in zip(v,v[1:]):
        for c in range(len(a)-1):
            q=[a[c],b[c],b[c+1],a[c+1]]; q=[p for n,p in enumerate(q) if all((p.co-o.co).length>1e-5 for o in q[:n])]
            if len(q)>2: bm.faces.new(q)
    bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=1e-5); bm.normal_update(); t=sum(f.normal.dot(f.calc_center_median()-Vector(flip))*f.calc_area() for f in bm.faces); t<0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm(part,bm,both,ang)
tag("d_boot")
# boot lip: a slim ridge along the edge of the lid, fading out at the corners
XS=[0,.1,.225,.375,.55,.606]; DK=[(2.2742,1.0268),(2.2734,1.0271),(2.2677,1.0237),(2.2355,1.0163),(2.2031,.9967),(2.186,.987)]; TP=[(2.3275,1.0460),(2.3255,1.0449),(2.3168,1.0399),(2.2942,1.0269),(2.2365,1.0020),(2.2115,.9865)]; BT=[(2.3180,1.0280),(2.3174,1.0270),(2.3090,1.0222),(2.2875,1.0110),(2.2340,.9895),(2.2110,.9800)]
from mathutils import geometry as _g
def cur(P,x):   # smooth even curve through the stations
    A=np.array([[1,a*a,a**4,a**6] for a in XS]); return np.array([np.array([1,x*x,x**4,x**6])@np.linalg.lstsq(A,np.array(P)[:,k],rcond=None)[0] for k in (0,1)])
R=[]
for x in np.linspace(0,.606,17):
    d,t,b=cur(DK,x),cur(TP,x),cur(BT,x); m=d*.45+t*.55+np.array([0,-.0035]); zd=outz(x,float(d[0])) or d[1]; d=np.array([d[0],zd-.0012]); R.append([(x,)+tuple(q) for q in (d,m,t+[-.006,.0002],t,t+[.0002,-.0035],b+[-.0005,.001],b+[-.010,-.004])])
def endrow(x,k):     # rounded end: keeps its width on the lid, only the height runs out
    r=R[16]; d,b_=np.array(r[0][1:]),np.array(r[-1][1:]); o=[]
    for q in r:
        y,z=q[1:]; e=min(1,max(0,(y-d[0])/(b_[0]-d[0]))); z0=d[1]*(1-e)+b_[1]*e; y0=min(y,b_[0]+.004); o.append((x,y0+(y-y0)*k,z0+(z-z0)*k))
    return o
R+=[endrow(.6072,.72),endrow(.6080,.10)]
strip_("Body",R,34,(0,2.25,.9))
# corner of the lid in front of the end of the lip: closes the small open notch
strip_("Body",[[(.5600,2.1852,.9930),(.5600,2.1920,.9925),(.5600,2.2010,.9920)],[(.5750,2.1808,.9903),(.5750,2.1880,.9890),(.5750,2.2010,.9880)],[(.5900,2.1766,.9869),(.5900,2.1860,.9850),(.5900,2.2010,.9845)],[(.5956,2.1756,.9853),(.5956,2.1860,.9836),(.5956,2.2005,.9832)],[(.6055,2.1796,.9806),(.6055,2.1875,.9820),(.6055,2.2003,.9834)],[(.6080,2.1866,.9800),(.6080,2.1905,.9808),(.6080,2.2003,.9800)]],34,(0,2.15,.8))
# dark plate inside the slit under the lip, so nobody looks through it into the cabin
R=[]
for x in np.r_[np.linspace(0,.560,12),.580,.592,.6005]:
    zb_=_bz(x)-.014; d=cur(DK,min(x,.606)); R.append([(x,BAND(min(x,.600),zb_)-.0045,zb_-.010),(x,BAND(min(x,.600),zb_)-.0045,zb_),(x,d[0]+.004,min(d[1]-.0075,zb_+.012)),(x,d[0]-.030,d[1]-.0060)])
strip_("Trim",R,60,(0,2.15,.90))
# ledge under the upper band of the boot, down to the plate panel
R=[]
for x in np.linspace(0,.300,13):
    k=(x/.3)**2; z0=.8868-.010*k; yu=BAND(x,z0); yl=rear_y(x,.846) or 2.30; R.append([(x,yu-.0045,z0+.0075),(x,yu-.0004,z0+.003),(x,yu-.0006,z0-.006),(x,yu-.005,z0-.0125),(x,(yu+yl)/2,.866-.008*k),(x,yl-.004,.8575-.004*k)])
for x,t in ((.306,.35),(.312,.70),(.3165,.97)):      # tapers off towards the tip of the lamp
    c=np.array([BAND(x,.8768)-.0030,.8720]); R.append([(x,)+tuple(np.array(q[1:])*(1-t)+(c+(np.array(q[1:])-c)*.10)*t) for q in R[12]])
strip_("Body",R,34,(0,2.30,1.0))
# dark plate behind the tip of the lamp, closes the slits round it
strip_("Trim",[[(x,BAND(x,.893)-.028,.893),(x,BAND(x,.875)-.036,.875),(x,BAND(x,.875)-.044,.858),(x,BAND(x,.875)-.052,.842)] for x in (.287,.300,.313,.328)],60,(0,2.0,.86))
tag("d_doorside")
# belt mouldings: from the top edge of the door up to the glass, read from the fitted sheets
_z=np.load(W+"/field_side.npz")["F"]; _w=np.load(W+"/field_win.npz")["F"]
def fr(F,u,v): j=int(round((v-SO.v[0])/SO.h)); i=int(round((u-SO.u[0])/SO.h)); q=F[max(j-2,0):j+3,max(i-1,0):i+2]; return float(np.nanmedian(q)) if np.isfinite(q).any() else None
LO=([605,613,700,800,900,1000,1030],[272.5,271.5,274.4,274.2,272.2,269.6,268.5]),([1044,1150,1250,1330,1391],[267.6,263.8,259.4,255.4,252.2]); UP=([605,683,800,900,1010,1040],[268,264.8,263.5,262,259.3,258.4]),([1040,1067,1150,1260,1377,1395],[259.6,258.8,255,248.6,241.6,240.6])
for (lx,ly),(ux,uy) in zip(LO,UP):
    R=[]
    pxa,pxb=(620,1033.5) if lx[0]<700 else (1038.,lx[-1])     # the two strips end 11 mm apart at the shut line
    for px in np.r_[pxa,pxa+2.5,np.linspace(pxa+7,pxb-7,20),pxb-2.5,pxb]:
        v=-2.30+px*.0025; ua=I_(px,lx,ly)*.0025; ub=I_(px,ux,uy)*.0025; ra=fr(_z,ua+.006,v); rb=fr(_w,ub,v)
        if ra is None or rb is None: continue
        ra0=fr(_z,ua,v) or ra; pt=lambda u,r:Vector(SO.pos(np.array(u),np.array(v),np.array(r)))
        mx=lambda t:ra0*(1-t)+rb*t; w=ua-ub; e=min(1,.12+min(px-pxa,pxb-px)/7); R.append([pt(ua+.0015,ra0-.006),pt(ua+.0015,ra0+.0008*e),pt(ua-.10*w,mx(.10)+.0030*e),pt(ua-.45*w,mx(.45)+.0036*e),pt(ua-.80*w,mx(.80)+.0030*e),pt(ub-.001,rb+.0010),pt(ub-.001,rb-.006)])
    say("belt rows",len(R)); add_bm("Trim",loft(R),True,32)
