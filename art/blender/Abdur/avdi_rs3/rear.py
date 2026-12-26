# rear.py (RS3): pipes, diffuser fins, pockets, tail-lamp insides, handle ledge, plate, mark, high brake light, aerial. Runs after front.py
ROT=False; _ab=add_bm
def add_bm(part,bm,mirror=False,angle=32):      # ROT: built as if it were at the nose, then turned round the upright axis
    if ROT:
        for v in bm.verts: v.co.x*=-1; v.co.y*=-1
    _ab(part,bm,mirror,angle)
turn=lambda P:np.asarray(P,float)*[-1,-1,1]
ry=lambda x,z:rear_y(x,z) or 2.15
tag("d_rear")
# pipes: from the two openings of the fitted diffuser
LQ=sorted([np.array(l,float) for l in PD["diffR"]["loops"]],key=lambda l:-np.linalg.norm(np.ptp(l,axis=0))); say("diffuser openings",[(len(l),l.min(0).round(3).tolist(),l.max(0).round(3).tolist()) for l in LQ]); PC=None
if len(LQ)>1:
    h=LQ[1]; c=(h.min(0)+h.max(0))/2; hw,hh=(np.ptp(h[:,0])/2,np.ptp(h[:,2])/2); Yp=plane(h); ROT=True; PC=(c,hw,hh)
    a_=np.linspace(0,2*pi,28,False); k_=np.array([[c[0]+hw*math.cos(a),0,c[2]+hh*math.sin(a)] for a in a_]); k_[:,1]=[Yp(p[0],p[2]) for p in k_]
    P=ccw(turn(thin(h,.010))); C=bucket("Trim",P,[(-.0030,.0060),(.0006,.0050),(.0020,.0075),(.0024,.130)],mirror=True)
    E=ccw(turn(k_)); E_=lambda d:inset(E,d)
    bucket("Chrome",E,[(.0075,.120),(.0075,.0020),(.0085,.0002),(.0105,-.0010),(.0128,-.0006),(.0142,.0014),(.0148,.0100),(.0150,.040)],mirror=True,ang=40)      # rolled oval tip
    bucket("Shadow",E,[(.0152,.0405),(.0170,.0600),(.0175,.110)],mirror=True,ang=40)
    I=E_(.026); bucket("InteriorTrim",I,[(0,.100),(0,.0310),(.0014,.0290),(.0034,.0290),(.0046,.0310),(.0050,.085)],mirror=True,ang=40)   # inner pipe
    m=I.mean(0); sl=-(Yp(c[0],c[2]+.01)-Yp(c[0],c[2]-.01))/.02; add_bm("InteriorTrim",loft([[(m[0]+x,m[1]+d+sl*z,m[2]+z) for x,d in ((-.0014,.0425),(-.0014,.0325),(.0014,.0325),(.0014,.0425))] for z in (-(hh-.0320),(hh-.0320))]),True,30)     # flap
    ROT=False
for x in (0,.098,.196,.294):      # upright fins, growing downwards, with a rounded back edge
    for s in ((1,-1) if x else (1,)):
        R=[]
        for z in np.linspace(.352,.2350,8):
            y=ry(x,z); t=(.352-z)/.117; e=.0012+.0330*t**.8; w=.0016+.0012*t; R.append([(s*x-w-.0006,y-.004,z),(s*x-w,y+e*.80,z),(s*x-w*.5,y+e,z),(s*x+w*.5,y+e,z),(s*x+w,y+e*.80,z),(s*x+w+.0006,y-.004,z)])
        add_bm("Shadow",loft(R),False,40)
# corner pockets: slanted ribs and the parking sensors
d=PD["pockR"]; Pk=np.array(max(d["loops"],key=len),float); PkC=inset(ccw(turn(Pk)),.0050); Yk=plane(Pk); ROT=True
for z in np.arange(Pk[:,2].min()+.020,Pk[:,2].max()-.012,.0170):
    q=[a[0]+(b[0]-a[0])*(z-a[2])/(b[2]-a[2]) for a,b in zip(PkC,np.roll(PkC,-1,0)) if (a[2]-z)*(b[2]-z)<=0 and a[2]!=b[2]]
    if len(q)<2 or max(q)-min(q)<.02: continue
    X=np.linspace(min(q),max(q),6); R=[]
    for x in X:
        y=lambda zz:-(rear_y(-x,zz) or Yk(-x,zz)); R.append([(x,y(z+.0026)+.0010,z+.0026),(x,y(z)-.0042,z+.0008),(x,y(z)-.0046,z-.0010),(x,y(z-.0030)+.0010,z-.0030)])
    add_bm("Trim",loft(R),True,30)
ROT=False
Pn=np.array(PD["pockR"]["ln"][max(range(len(PD["pockR"]["loops"])),key=lambda i:len(PD["pockR"]["loops"][i]))],float); Pn/=np.linalg.norm(Pn,axis=1)[:,None]; _k=[i for i in range(len(Pk)) if np.linalg.norm(Pk[i]-Pk[i-1])>.004]      # thin black frame right round the vent
_q=Pk[_k]; _m=Pn[_k]; _w=_q.mean(0); bm=BM(); _v=[]
for i in range(len(_q)):
    t=_q[(i+1)%len(_q)]-_q[i-1]; t/=np.linalg.norm(t); o=np.cross(t,_m[i]); o/=np.linalg.norm(o); o=o if o@(_w-_q[i])>0 else -o; _v.append([bm.verts.new(_q[i]+o*a+_m[i]*h) for a,h in ((.0002,-.002),(.0002,.0022),(.0014,.0034),(.0040,.0034),(.0052,.0022),(.0052,-.002))])
for a_,b_ in zip(_v,_v[1:]+_v[:1]):
    for j in range(5): bm.faces.new([a_[j],a_[j+1],b_[j+1],b_[j]])
bm.normal_update(); sum(f.normal.dot(Vector(_m.mean(0)))*f.calc_area() for f in bm.faces)<0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("Trim",bm,True,50)
def dot(x,z,l=.0,r=.0095):      # flush parking sensor on whatever is there
    y=ry(x,z); g=Vector((-(ry(x+.01,z)-ry(x-.01,z))/.02,1,-(ry(x,z+.006)-ry(x,z-.006))/.012)).normalized(); add_bm("Trim",lathe((x,y+l,z),g,[(r,-.004),(r,.0010),(r-.0012,.0022),(r-.0030,.0022),(r-.0036,.0014),(0,.0018)],16),True,35)
_c=Pk.mean(0); dot(_c[0]+.012,_c[2]+.012,.0044,.0115); dot(.245,.505)
# tail lamps
_sr2=skinr(SR)
def tp(x,y): r=_sr2(x*.0025,.14+(415-y)*.0025); return np.array(SR.pos(np.array(x*.0025),np.array(.14+(415-y)*.0025),np.array(r)))
def ton(x,y,l):
    a=tp(x+1.5,y)-tp(x-1.5,y); b=tp(x,y-1.5)-tp(x,y+1.5); n=np.cross(a,b); n=n if n[1]>0 else -n; return tp(x,y)+n/np.linalg.norm(n)*l
def tstrip(part,C0,C1,n,l0,l1):
    def rs(C): C=np.array(C,float); t=np.r_[0,np.cumsum(np.hypot(*np.diff(C,axis=0).T))]; q=np.linspace(0,t[-1],n); return np.stack([np.interp(q,t,C[:,k]) for k in (0,1)],1)
    add_bm(part,loft([[ton(*a,l0),ton(*a,l1),ton(*b,l1),ton(*b,l0)] for a,b in zip(rs(C0),rs(C1))]),True,40)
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
tstrip("Taillights",[(234,118.8),(300,117.6),(328,118.0),(343,126)],[(233,121.6),(299,120.4),(326,121),(339.5,128)],14,-.0074,-.0040)
for x in np.arange(231,322,5.4): tstrip("Taillights",[(x,123.4),(x+1.6,123.4)],[(x-.8,127.0),(x+.8,127.0)],2,-.0074,-.0052)
for k in range(3): x=250+21*k; tstrip("Taillights",[(x,143.5),(x+12,164.5)],[(x+4.6,143.5),(x+16.4,164.5)],5,-.0074,-.0042)
tstrip("Amber",[(229,133.5),(270,133.5),(318,133.8)],[(228.6,136.3),(270,136.3),(316,136.6)],9,-.0074,-.0046)
tag("d_boot")
tstrip("Taillights",[(134,124.6),(170,121.8),(225,119.2)],[(138,127.0),(171,124.6),(224.3,122.0)],10,-.0074,-.0040)
for x in np.arange(146,221,5.4): y=lambda x:np.interp(x,[138,170,225],[129.6,126.8,124.2]); tstrip("Taillights",[(x,y(x)),(x+1.6,y(x))],[(x+.6,y(x)+3.2),(x+2.2,y(x)+3.2)],2,-.0074,-.0052)
tstrip("Headlights",[(168,137.5),(190,137.2),(217,137.0)],[(172,141),(190,140.8),(216.4,140.6)],7,-.0074,-.0046)
# ledge under the lid where the hand goes in: paint runs forward, then down to the lower panel
eM=np.array(max(PD["trunkM"]["loops"],key=len),float); eP=np.array(max(PD["trunkP"]["loops"],key=len),float); R=[]
def edge_(P,x,low):
    q=[a+(b-a)*(x-a[0])/(b[0]-a[0]) for a,b in zip(P,np.roll(P,-1,0)) if (a[0]-x)*(b[0]-x)<=0 and abs(a[0]-b[0])>1e-9]; return (min if low else max)(q,key=lambda p:p[2])
for x in np.linspace(0,.281,12):
    a,b=edge_(eM,x,True),edge_(eP,x,False); R.append([(x,a[1]-.0014,a[2]+.0022),(x,a[1]-.0060,a[2]+.0010),(x,b[1]+.0060,(a[2]*.75+b[2]*.25)),(x,b[1]-.0010,a[2]*.45+b[2]*.55),(x,b[1]-.0016,b[2]-.0024)])
say("ledge",[tuple(np.round(q,3)) for q in (R[0][0],R[0][-1],R[-1][0],R[-1][-1])]); R=[[(-p[0],p[1],p[2]) for p in r] for r in R[:0:-1]]+R
bm=loft(R,False,False,False); bm.normal_update(); sum(f.normal.y*f.calc_area() for f in bm.faces)<0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("Body",bm,False,40)
def plate(hw,z0,z1):
    y0,y1=max(ry(x,z0) for x in (0,.08,.15)),max(ry(x,z1) for x in (0,.08,.15)); yy=lambda z:y0+(y1-y0)*(z-z0)/(z1-z0)
    def q_(part,hw,a,b,l0,l1,ch): add_bm(part,loft([[(x,yy(z)+l,z) for x,z,l in ((-hw+i,a+i,q),(hw-i,a+i,q),(hw-i,b-i,q),(-hw+i,b-i,q))] for i,q in ((0,l0),(0,l1-ch),(ch,l1))]),False,30)
    q_("Trim",hw+.006,z0-.006,z1+.006,-.004,.0050,.0015); q_("InteriorTrim",hw,z0,z1,.0052,.0066,.0006)
plate(.152,.7120,.8140)
def rtag(x0,z0):
    for part,P,l1 in (("Chrome",[(-.0325,-.0117),(.0254,-.0117),(.0325,.0117),(-.0254,.0117)],.0014),("Accents",[(-.030,-.0100),(.024,-.0100),(.030,.0100),(-.024,.0100)],.0024)): add_bm(part,loft([[(x0-a,ry(x0-a,z0+b)+l,z0+b) for a,b in P] for l in (-.002,l1)]),False,30)
rtag(.400,.735)
for i,x in enumerate([(i-2)*.0275 for i in range(5)]):   # five linked rings on the lid
    z0=.9270; bm=BM(); R=[]
    for k in range(28):
        a=2*pi*k/28; q=lambda rr,l:(lambda X,Z:(X,ry(abs(X),Z)+l+(.0014 if i%2 else 0),Z))(x+rr*math.cos(a),z0+rr*math.sin(a)); r=.0205; w=.0050; R.append([q(r,-.0025),q(r-.0002,.0034),q(r-.0014,.0054),q(r-w+.0014,.0054),q(r-w+.0002,.0034),q(r-w,-.0025)])
    v=[[bm.verts.new(p) for p in c] for c in R]
    for a,b in zip(v,v[1:]+v[:1]):
        for j in range(5): bm.faces.new([a[j],a[j+1],b[j+1],b[j]])
    bm.normal_update(); t=sum(f.normal.y*f.calc_area() for f in bm.faces if abs(f.normal.y)>.5); t<0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("Chrome",bm,False,65)
tag("d_top"); oz=lambda x,y:outz(x,y) or 1.28; X=np.linspace(-.40,.40,13); Y0=1.232
add_bm("Trim",loft([[(x,Y0,oz(x,Y0)-.003),(x,Y0,oz(x,Y0)+.0020),(x,Y0+.019,oz(x,Y0+.019)+.0040),(x,Y0+.0215,oz(x,Y0+.0215)-.003)] for x in X*1.03]),False,30)
add_bm("Taillights",loft([[(x,Y0+.004,oz(x,Y0+.004)+.0018),(x,Y0+.0045,oz(x,Y0+.0045)+.0040),(x,Y0+.0165,oz(x,Y0+.0165)+.0055),(x,Y0+.0175,oz(x,Y0+.0175)+.0030)] for x in X]),False,30)
R=[]
for t in np.linspace(0,1,17):
    y=.985+.117*t; zb=oz(0,y)-.0025; h=.062*(math.sin(min(1,t*1.12)*pi/2)**1.25)*(1 if t<.86 else 1-(t-.86)*2.6); w=.0165*math.sin(pi*(.12+.80*t))**.6; S_=[(1,0),(.97,.07),(.80,.28),(.62,.50),(.45,.70),(.29,.87),(.13,.97)]; R.append([(-w*a,y+.006*t*b,zb+h*b+(.0045*b)) for a,b in S_]+[(0,y+.006*t,zb+h+.0045)]+[(w*a,y+.006*t*b,zb+h*b+(.0045*b)) for a,b in S_[::-1]])
add_bm("Roof",loft(R),False,50)
