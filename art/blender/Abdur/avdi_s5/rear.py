# rear.py : diffuser, four tips, rear lamp insides, plate, own mark, high brake light, aerial. Runs inside asm.py after front.py. Numbers: cache/rear_slices.txt
tag("d_rear")
E_=_ed("0.000,2.452,0.431 0.120,2.449,0.431 0.241,2.440,0.431 0.314,2.433,0.430 0.388,2.422,0.428 0.483,2.402,0.424 0.577,2.374,0.420 0.643,2.345,0.415 0.685,2.319,0.409 0.713,2.295,0.401 0.724,2.282,0.393 0.734,2.266,0.384 0.743,2.247,0.370 0.764,2.180,0.322 0.778,2.111,0.275 0.780,2.094,0.265")
ex=lambda x,k:float(np.interp(abs(x),E_[:12,0],E_[:12,k]))
ZR=[.404,.392,.380,.368,.356,.344,.332,.320,.308,.296,.284,.272]
YC={0:[2.427,2.423,2.424,2.431,2.423,2.408,2.393,2.375,2.350,2.320,2.283,2.236],.15:[2.422,2.419,2.419,2.427,2.419,2.405,2.390,2.372,2.347,2.316,2.281,2.236],.30:[2.411,2.407,2.406,2.415,2.408,2.396,2.380,2.363,2.340,2.311,2.273,2.230],.42:[2.393,2.395,2.401,2.397,2.392,2.386,2.380,2.373,2.365,2.323,2.261,2.211],.47:[2.388,2.390,2.394,2.391,2.386,2.379,2.372,2.363,2.352,2.318,2.262,2.215],.52:[2.380,2.386,2.387,2.383,2.376,2.367,2.357,2.346,2.334,2.305,2.262,2.215],.60:[2.360,2.357,2.361,2.358,2.351,2.342,2.332,2.321,2.308,2.285,2.250,2.205],.66:[2.332,2.325,2.323,2.321,2.319,2.309,2.299,2.289,2.276,2.258,2.232,2.190],.70:[2.300,2.292,2.284,2.279,2.273,2.268,2.262,2.254,2.243,2.227,2.206,2.165],.74:[2.262,2.250,2.238,2.232,2.226,2.224,2.220,2.214,2.201,2.186,2.167,2.125],.79:[2.180,2.170,2.160,2.152,2.145,2.140,2.132,2.122,2.108,2.092,2.072,2.040]}
_xs=sorted(YC); _yt=np.array([YC[k] for k in _xs])
def Yd(x,z): x=abs(x); c=[float(np.interp(z,ZR[::-1],r[::-1])) for r in _yt]; return float(np.interp(x,_xs,c))
xend=lambda z:float(np.interp(-z,-E_[8:,2],E_[8:,0]))-.0012   # outer end follows the bumper cut-out
TIP=((.6085,.3165,2.3440),(.5115,.3185,2.3720))
# bright strip along the whole cut-out: across the top and down both outer ends
def edgepath():
    P=np.vstack([E_[::-1]*[1,1,1],E_[1:]*[-1,1,1]]); T=np.gradient(P[:,[0,2]],axis=0); T/=np.linalg.norm(T,axis=1)[:,None]; N=np.stack([T[:,1],-T[:,0]],1); N*=np.sign((N*(np.array([0,.33])-P[:,[0,2]])).sum(1))[:,None]; return P,N
_P,_N=edgepath(); R=[]
for p,n in zip(_P,_N): R.append([(p[0]+n[0]*d,p[1]+dy,p[2]+n[1]*d) for d,dy in ((.0010,-.012),(.0010,-.0024),(.0036,.0008),(.0168,.0014),(.0193,-.0010),(.0198,-.023))])
add_bm("Chrome",loft(R),False,34)
R=[]
for p,n in zip(_P,_N): R.append([(p[0]+n[0]*d,p[1]+dy,p[2]+n[1]*d) for d,dy in ((.0200,-.0240),(.0200,-.0190),(.0235,-.0190),(.0290,-.0225),(.0290,-.0320),(.0200,-.0320))])
add_bm("Diffuser",loft(R),False,30)
# insert as a grid: set-back panel on top, four standing fins whose webs widen towards the bottom, arched openings for the tips
bot=.272; FX=(.0990,.3000); XL,XR,ZT=.4400,.6680,.3835
RZ=[.3995,.3965,.3870,ZT,.3700,.3560,.3480,.3380,.3250,.3085,.2990,.2890,.2800,bot]
finl=lambda z:float(np.interp(-z,[-.356,-.35,-.34,-.33,-.32,-.3085,-.300,-.289,-.280],[0,.0045,.0095,.0165,.0265,.0410,.0330,.0085,0]))   # how far a fin stands out
web=lambda z:float(np.interp(-z,[-.356,-.340,-.3085,-.299,-.289,-.272],[.0125,.0150,.0230,.0310,.0430,.0560]))
def ygrid(x,z):
    y=Yd(x,max(z,.274)); k=min(1,max(0,(.425-x)/.02)); return y-.0052*k*(1 if .3865<z<.3970 else 0)
def cols(z):   # x of every column in this row, and whether it stands on a fin
    a,b=FX; h=.0095; w=web(z); return [(0,0),(a*.5-.012,0),(a-w,0),(a-h,1),(a+h,1),(a+w,0),(.2,0),(b-w,0),(b-h,1),(b+h,1),(min(b+w,.350),0),(.366,0),(.392,0),(.4065,2),(.4240,2),(XL,2)]
sold=lambda z:float(np.interp(-z,[-.356,-.340,-.3085,-.299,-.289,-.280],[0,.0040,.0190,.0150,.0040,0]))   # solid foot between the last bay and the opening
def ycol(x,z,k): return ygrid(x,z)+(finl(z) if k==1 else sold(z) if k==2 else 0)
_r=.034; ARC=[]
def outline():   # opening for the two tips: up the inner side, over the top, down the outer side; paired with points on the grid border
    I=[];O_=[]; low=[z for z in RZ if z<=.3385][::-1]
    for z in low: I.append((.4515,z)); O_.append((XL,z))
    A_=np.linspace(pi,pi/2,6)[1:]; up=[z for z in RZ if .3385<z<=ZT][::-1]; q=[(XL,z) for z in up]+[(.4700,ZT)]; q=[q[int(round(i))] for i in np.linspace(0,len(q)-1,5)] if len(q)!=5 else q
    for a,o in zip(A_,q): I.append((.4515+_r+_r*math.cos(a),.3385+_r*math.sin(a))); O_.append(o)
    for x in (.512,.560,.608): I.append((x,.3725)); O_.append((x,ZT))
    q=[(.640,ZT)]+[(XR,z) for z in up[::-1]]; A_=np.linspace(pi/2,0,6)[:-1]
    for a,o in zip(A_,q): I.append((.6565-_r+_r*math.cos(a),.3385+_r*math.sin(a))); O_.append(o)
    for z in low[::-1]: I.append((.6565+(.3385-z)*.03,z)); O_.append((XR,z))
    return I,O_
def yo(x,z): return Yd(x,max(z,.274))+(sold(z) if x<.55 else .0040*min(1,max(0,(.36-z)/.05)))
def fy_(x,z): return ycol(x,z,2) if x<=XL+1e-6 else yo(x,z)
def panel(s):
    bm=BM(); G={}
    def pt(x,z,y):
        z=min(z,(ex(x,2) if x<.70 else .4045-(x-.70)*.25)-.0262); k=(round(x,4),round(z,4)); G.setdefault(k,None)
        if G[k] is None: G[k]=bm.verts.new((s*x,y,z))
        return G[k]
    def f(q):
        v=[]; [v.append(p) for p in q if p not in v]; len(v)>2 and bm.faces.new(v if s>0 else v[::-1])
    for a,b in zip(RZ,RZ[1:]):
        P,Q=cols(a),cols(b)
        for i in range(len(P)-1): f([pt(*c,ycol(*c,k)) for c,k in (((P[i][0],a),P[i][1]),((P[i+1][0],a),P[i+1][1]),((Q[i+1][0],b),Q[i+1][1]),((Q[i][0],b),Q[i][1]))])
    TX=[XL,.4700,.512,.560,.608,.640,XR]
    for a,b in zip(RZ[:3],RZ[1:4]):
        for u,w in zip(TX,TX[1:]): f([pt(u,a,fy_(u,a)),pt(w,a,fy_(w,a)),pt(w,b,fy_(w,b)),pt(u,b,fy_(u,b))])
    for a,b in zip(RZ,RZ[1:]):       # outer cheek, runs in behind the strip
        E1=[XR,.692,.716,max(xend(a)-.0150,.7165)]; E2=[XR,.692,.716,max(xend(b)-.0150,.7165)]
        for i in range(3): f([pt(x,z,yo(x,z)) for x,z in ((E1[i],a),(E1[i+1],a),(E2[i+1],b),(E2[i],b))])
    I,O_=outline(); lip=[]
    ci=np.array([.554,.325])
    for (x,z),(u,w) in zip(I,O_):
        d=np.array([u,w])-[x,z]; d=d/np.linalg.norm(d)*min(.0050,np.linalg.norm(d)*.6); lip.append((x+d[0],z+d[1]))
    A_=[pt(u,w,fy_(u,w)) for u,w in O_]; B_=[bm.verts.new((s*x,fy_(x,z)+.0012,z)) for x,z in lip]; C_=[bm.verts.new((s*x,fy_(x,z)-.0050,z)) for x,z in I]; D_=[bm.verts.new((s*(x+(.554-x)*.05),2.205,z)) for x,z in I]
    for U_,V_ in ((A_,B_),(B_,C_),(C_,D_)):
        for i in range(len(U_)-1): f([U_[i],U_[i+1],V_[i+1],V_[i]])
    add_bm("Diffuser",bm,False,46)
    bm=BM(); q=[bm.verts.new((s*(x+(.554-x)*.05),2.2052,z)) for x,z in I]+[bm.verts.new((s*x,2.2052,.262)) for x in (.660,.450)]; q[-1].co.z=q[-2].co.z=.2690; bm.faces.new(q); bm.normal_update(); g=list(bm.faces)[0]; g.normal.y<0 and g.normal_flip(); bmesh.ops.triangulate(bm,faces=bm.faces[:]); add_bm("Shadow",bm,False,20)
for s in (1,-1): panel(s)
for s in (1,-1):   # folded lower edge
    for lo,hi in ((0.,.4510),(.6590,.766)):
        cs=[c[0] for c in cols(bot)] if lo==0 else [.6590,.680,.705,.735,.766]; cs=[min(c,hi) for c in cs]; cs[-1]=hi
        y0=lambda x:(ycol(x,bot,0) if x<.41 else yo(x,bot))
        add_bm("Diffuser",loft([[(s*x,y0(x)-.0005,bot),(s*x,y0(x)-.004,bot-.005),(s*x,y0(x)-(.150 if lo==0 else .08),bot-.007),(s*x,y0(x)-(.150 if lo==0 else .08),bot+.0005)] for x in cs][::s],lo>0,True),False,30)
    for cx,cz,cy in TIP:   # polished tip: rolled rim, dark inside, pipe behind it
        c=(s*cx,cy,cz); Y=(0,1,0); add_bm("Chrome",lathe(c,Y,[(.0290,-.118),(.0345,-.112),(.0375,-.100),(.0392,-.030),(.0396,-.004),(.0388,0),(.0370,.0006),(.0350,-.0010),(.0338,-.010)],26),False,35); add_bm("Shadow",lathe(c,Y,[(.0338,-.0100),(.0325,-.060),(0,-.066)],20),False,30); add_bm("Shadow",lathe(c,Y,[(.0290,2.2060-cy),(.0290,-.1175)],14),False,30)
# rear lamp insides on the fitted lamp sheets
tag("d_rear")
class Sheet_:
    def __init__(s,n,sc): q=np.load(f"{W}/field_{n}.npz"); s.F=q["F"]; s.sc=sc
    def p(s,x,z):
        j=(z-s.sc.v[0])/s.sc.h; i=(x-s.sc.u[0])/s.sc.h; j0,i0=int(j),int(i); q=s.F[j0:j0+2,i0:i0+2]; a,b=j-j0,i-i0
        r=float(np.array([(1-a)*(1-b),(1-a)*b,a*(1-b),a*b])@q.ravel()) if np.isfinite(q).all() else float(np.nanmedian(s.F[max(j0-5,0):j0+6,max(i0-5,0):i0+6])); return np.array(s.sc.pos(np.array(x),np.array(z),np.array(r)))+np.array([0,LD(x,z),0])
    def on(s,x,z,l): h=.006; a=s.p(x+h,z)-s.p(x-h,z); b=s.p(x,z+h)-s.p(x,z-h); n=np.cross(a,b); n=n if n[1]>0 else -n; return s.p(x,z)+n/np.linalg.norm(n)*l
def rstrip(part,sh,C0,C1,n,l0,l1):
    pz=lambda C:np.array([(x*.0025,.14+(415-y)*.0025) for x,y in C])
    def rs(C): C=pz(C); t=np.r_[0,np.cumsum(np.hypot(*np.diff(C,axis=0).T))]; q=np.linspace(0,t[-1],n); return np.stack([np.interp(q,t,C[:,k]) for k in (0,1)],1)
    A,B=rs(C0),rs(C1); add_bm(part,loft([[sh.on(*a,l0),sh.on(*a,l1),sh.on(*b,l1),sh.on(*b,l0)] for a,b in zip(A,B)]),True,40)
so,si=Sheet_("tailO",SR),Sheet_("tailI",SR)
def tub(n,tg,dp):   # closed dark bowl right behind the lens: smooth floor and side walls, so nothing rough can be seen through the red
    d=PD[n]; ns=d["nsurf"]; key=lambda p:tuple(np.round(p,5)); P={};NN={};T=[]; o=0
    for t in d["f"][:2*ns]:
        k=[]
        for i,j in enumerate(t): q=key(d["v"][j]); P[q]=np.array(d["v"][j],float); NN[q]=NN.get(q,0)+np.array(d["n"][o+i],float); k.append(q)
        T.append(k); o+=len(t)
    E={}
    for t in T:
        for a,b in zip(t,t[1:]+t[:1]): E[frozenset((a,b))]=E.get(frozenset((a,b)),0)+1
    un=lambda q:NN[q]/np.linalg.norm(NN[q]); dn=lambda q,l:tuple(P[q]-un(q)*l); tag(tg); v=[];f=[];nn=[]
    for t in T: b=len(v); v+=[dn(q,dp) for q in t]; nn+=[tuple(un(q)) for q in t]; f.append((b,b+1,b+2))
    for t in T:
        for a,b_ in zip(t,t[1:]+t[:1]):
            if E[frozenset((a,b_))]==1 and a!=b_:
                b=len(v); w=np.cross(P[b_]-P[a],un(a)); w=-w/(np.linalg.norm(w)+1e-12); v+=[dn(a,.0005),dn(a,dp),dn(b_,dp),dn(b_,.0005)]; nn+=[tuple(w)]*4; f.append((b+3,b+2,b+1,b)); 
    ms["Shadow"].add(v,nn,f,False); say("tub",n,len(f))
tub("tailO","p_tailOb",.0079); tub("tailI","p_tailIb",.0079); tag("d_rear")
# upright light segments between the two red lines
for x in np.arange(212,262,5.2): rstrip("Taillights",so,[(x,122.3),(x+1.5,122.3)],[(x-.6,125.6),(x+.9,125.6)],2,-.0082,-.0056)
rstrip("Taillights",so,[(208,118),(262,118),(281,120.5)],[(207,121.5),(260,121.5),(279,124)],12,-.0082,-.0042)
rstrip("Taillights",so,[(204.5,126.2),(248,126.4),(274,127.2)],[(203.8,128.9),(246,129.2),(271,130)],12,-.0082,-.0042)
rstrip("Amber",so,[(202,140),(236,140),(248,144),(250,155)],[(201,143.5),(234,143.5),(244,146.5),(246,155)],10,-.0082,-.0046)
rstrip("Headlights",so,[(200.5,150.2),(214,150.2),(228,150.4)],[(200,153.4),(214,153.4),(228,153.6)],7,-.0082,-.0046)   # reversing light
tag("d_boot")
rstrip("Taillights",si,[(118,121),(150,118),(196,117.6)],[(120,124.2),(150,121.4),(195.2,121)],9,-.0082,-.0042)
rstrip("Taillights",si,[(121,127.4),(150,125.9),(193.6,125.7)],[(123,129.4),(150,128.5),(193,128.4)],8,-.0082,-.0042)
for x in np.arange(130,192,5.2): rstrip("Taillights",si,[(x,122.9 if x<150 else 122.2),(x+1.5,122.9 if x<150 else 122.2)],[(x+.4,125.2),(x+1.9,125.2)],2,-.0082,-.0056)
rstrip("Amber",si,[(140,141.5),(160,140),(187.5,139.6)],[(143,144.8),(160,143.2),(186,142.8)],6,-.0082,-.0042)
# blank plate in a thin frame, lamp slot above it, small red tag, own mark on the band
ry=lambda x,z:rear_y(x,z) or 2.33
def plate(hw,z0,z1):
    y0,y1=max(ry(x,z0) for x in (0,.08,.15)),max(ry(x,z1) for x in (0,.08,.15)); yy=lambda z:y0+(y1-y0)*(z-z0)/(z1-z0)
    def quadbox(part,hw,a,b,l0,l1,ch): add_bm(part,loft([[(x,yy(z)+l,z) for x,z,l in ((-hw+i,a+i,q),(hw-i,a+i,q),(hw-i,b-i,q),(-hw+i,b-i,q))] for i,q in ((0,l0),(0,l1-ch),(ch,l1))]),False,30)
    quadbox("Trim",hw+.006,z0-.006,z1+.006,-.004,.0050,.0015); quadbox("InteriorTrim",hw,z0,z1,.0052,.0066,.0006)
plate(.152,.690,.792)
def rtag(x0,z0):
    add_bm("Chrome",loft([[(x0-a,ry(x0-a,z0+b)+l,z0+b) for a,b in [(-.0325,-.0117),(.0254,-.0117),(.0325,.0117),(-.0254,.0117)]] for l in (-.002,.0014)]),False,30)
    P=[(-.030,-.0100),(.024,-.0100),(.030,.0100),(-.024,.0100)]; add_bm("Accents",loft([[(x0-a,ry(x0-a,z0+b)+l,z0+b) for a,b in P] for l in (-.002,.0022)]),False,30)
rtag(.372,.735)
for i,x in enumerate([(i-2)*.0275 for i in range(5)]):   # five linked rings
    z0=.9475; bm=BM(); R=[]
    for k in range(28):
        a=2*pi*k/28; e=1; q=lambda rr,l:(lambda X,Z:(X,BAND(abs(X),Z)+l+(.0014 if i%2 else 0),Z))(x+rr*e*math.cos(a),z0+rr*e*math.sin(a)); r=.0205; w=.0050; R.append([q(r,-.0025),q(r-.0002,.0034),q(r-.0014,.0054),q(r-w+.0014,.0054),q(r-w+.0002,.0034),q(r-w,-.0025)])
    v=[[bm.verts.new(p) for p in c] for c in R]
    for a,b in zip(v,v[1:]+v[:1]):
        for j in range(5): bm.faces.new([a[j],a[j+1],b[j+1],b[j]])
    bm.normal_update(); t=sum(f.normal.y*f.calc_area() for f in bm.faces if abs(f.normal.y)>.5); t<0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("Chrome",bm,False,65)
# high brake light at the top of the rear glass
X=np.linspace(-.440,.440,13); oz=lambda x,y:outz(x,y) or 1.28
add_bm("Trim",loft([[(x,1.3990,oz(x,1.399)-.003),(x,1.3990,oz(x,1.399)+.0020),(x,1.4180,oz(x,1.418)+.0040),(x,1.4205,oz(x,1.4205)-.003)] for x in X*1.03]),False,30)
add_bm("Taillights",loft([[(x,1.4030,oz(x,1.403)+.0018),(x,1.4035,oz(x,1.4035)+.0040),(x,1.4155,oz(x,1.4155)+.0055),(x,1.4165,oz(x,1.4165)+.0030)] for x in X]),False,30)
# shark-fin aerial on the roof
tag("d_top"); R=[]
for t in np.linspace(0,1,17):
    y=1.030+.117*t; zb=oz(0,y)-.0025; h=.070*(math.sin(min(1,t*1.12)*pi/2)**1.25)*(1 if t<.86 else 1-(t-.86)*2.6); w=.0165*math.sin(pi*(.12+.80*t))**.6; S_=[(1,0),(.97,.07),(.80,.28),(.62,.50),(.45,.70),(.29,.87),(.13,.97)]; R.append([(-w*a,y+.006*t*b,zb+h*b+(.0045*b)) for a,b in S_]+[(0,y+.006*t,zb+h+.0045)]+[(w*a,y+.006*t*b,zb+h*b+(.0045*b)) for a,b in S_[::-1]])
add_bm("Roof",loft(R),False,50)
