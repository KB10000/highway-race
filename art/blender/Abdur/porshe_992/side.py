# side.py (Porshe 992): mirrors on a dark angular foot, wing-shaped door grips, window seal, side intake bowl, parking sensors.
# Sizes from hm.py and mm.py. Runs inside asm.py after rear.py
I_=lambda x,X,Y:float(np.interp(x,X,Y))
def grid_(part,R,want,ang=40,mirror=True):      # open sheet from rows of points; faces look towards want(face centre)
    bm=loft(R,False,False,False); bm.normal_update(); s=sum(f.normal.dot(want(f.calc_center_median()))*f.calc_area() for f in bm.faces); s<0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm(part,bm,mirror,ang)
#---- door grip: flush blade, pointed and low at the front end, open below its rear half
tag("d_handleF"); S0=CUPS["door"]
def sx_(y,z): h=S0.ray_cast(Vector((2,y,z)),Vector((-1,0,0)))[0]; return h.x if h else outx(y,z)
Y0,Y1=.2840,.5115; ZT=lambda y:I_(y,[Y0,.2870,.2930,.3020,.3150,.3320,.3550,.4000,.4600,.4930,.5020,.5080,Y1],[.7015,.7060,.7105,.7155,.7208,.7255,.7288,.7318,.7345,.7350,.7338,.7300,.7220]); ZB=lambda y:I_(y,[Y0,.2870,.2930,.3050,.4000,.4950,.5030,.5085,Y1],[.6985,.6968,.6960,.6958,.6962,.6968,.6975,.7010,.7090])
st=[Y0,.2850,.2875,.2920,.2990,.3080,.3200,.3350,.3550,.3800,.4100,.4400,.4700,.4880,.4970,.5030,.5075,.5100,Y1]; R=[];E_=[]
for y in st:
    a,b=ZB(y),ZT(y); k=min(1,(y-Y0)/.050,(Y1-y)/.012); o=.0014+.0034*max(0,k)**.6; hol=min(1,max(0,(y-.350)/.016),max(0,(.494-y)/.010)); w=b-a; P=[]
    bk=-.0012-.0085*hol
    for t,f in ((0,-.1),(0,.62),(.07,.93),(.20,1),(.50,1.02),(.80,1),(.93,.90),(1,.55),(1,-.1)): z=a+w*t; P.append((sx_(y,z)+(o*f if f>=0 else (bk if t==0 else -.0012)),y,z))
    R.append(P); E_.append((y,a,b))
add_bm("Body",loft(R),True,42)
R=[]      # dark joint round the grip
lo=[(y,a) for y,a,b in E_]; up=[(y,b) for y,a,b in E_][::-1]; O_=lo+up; c_=np.mean(O_,0); n=len(O_)
for i,(y,z) in enumerate(O_):
    t=np.subtract(O_[(i+1)%n],O_[i-1]); t=t/(np.linalg.norm(t)+1e-9); q=(y+t[1]*.0016,z-t[0]*.0016); R.append([(sx_(y-t[1]*.0008,z+t[0]*.0008)+.0004,y-t[1]*.0008,z+t[0]*.0008),(sx_(*q)+.0004,*q)])
keep=[i for i,(y,z) in enumerate(O_) if not(i<len(lo) and .345<y<.499)]      # not over the hollow
seg=[];[seg.append([i]) if not seg or i!=seg[-1][-1]+1 else seg[-1].append(i) for i in keep]
if len(seg)>1: seg=[seg[1]+seg[0]] if seg[0][0]==0 and seg[-1][-1]==n-1 else seg
for s_ in seg: grid_("Shadow",[R[i] for i in s_],lambda c:Vector((1,0,0)))
R=[]      # pressed line in the grip
for y in np.linspace(.350,.400,6): u=(y-.350)/.05; z0=.7205+.0005*u; w=.0036*(1-u)+.0003; R.append([(sx_(y,z0+q)+.0049,y,z0+q) for q in (-w/2,w/2)])
grid_("Shadow",R,lambda c:Vector((1,0,0)))
#---- mirror
tag("d_mirror")
MX=[.8150,.8175,.8220,.8300,.8400,.8600,.8800,.9000,.9200,.9400,.9600,.9750,.9860,.9950,1.0020,1.0070,1.0100]
MTP=[.9620,.9720,.9820,.9905,.9950,.9965,.9960,.9940,.9910,.9875,.9830,.9785,.9740,.9685,.9615,.9520,.9400]
MBT=[.8850,.8780,.8720,.8660,.8630,.8620,.8630,.8650,.8680,.8720,.8765,.8810,.8855,.8915,.8990,.9075,.9180]
MD=[.120,.140,.156,.168,.174,.176,.177,.172,.165,.156,.144,.132,.120,.106,.090,.070,.040]; YB=lambda x:-.2680+(x-.840)*.368; ZC=lambda x:.9200+(x-.84)*.030
def crv(x,Y): i=min(max(int(np.searchsorted(MX,x,"right"))-1,0),len(MX)-2); t=(x-MX[i])/(MX[i+1]-MX[i]); g=lambda j:Y[min(max(j,0),len(Y)-1)]; return g(i)*(1-t)+g(i+1)*t
def fy_(x,z,out=0.):      # front of the housing at height z
    zc=ZC(x); a=crv(x,MTP)-zc+out if z>zc else zc-crv(x,MBT)+out; t=min(1,abs(z-zc)/a); return YB(x)-(crv(x,MD)+out)*(max(0,1-t**1.35)**.467 if z>zc else max(0,1-t**4.)**.5)
XS=sorted(set(MX+[.850,.870,.890,.910,.930,.950]))
def outl(x,m=13):
    zc,a,b=ZC(x),crv(x,MTP),crv(x,MBT); th=np.linspace(0,1,m); up_=[zc+(a-zc)*(1-(1-t)**1.9) for t in th]; dn=[zc-(zc-b)*(1-(1-t)**1.7) for t in th]; return [(x,fy_(x,z),z) for z in up_[::-1]]+[(x,fy_(x,z),z) for z in dn[1:]]
cM=Vector((.91,-.33,.93)); out_=lambda c:(c-cM)
R=[outl(x) for x in XS]; grid_("Mirrors",R,out_,40)
for r,d_ in ((R[0],-1),(R[-1],1)):      # end walls
    c=Vector((r[0][0]+d_*.0018,YB(r[0][0])+.0002,ZC(r[0][0]))); bm=BM(); v=[bm.verts.new(p) for p in r]+[bm.verts.new(tuple(c))]; [bm.faces.new((v[i],v[i+1],v[-1])) for i in range(len(r)-1)]; bm.normal_update()
    (sum(f.normal.x*d_*f.calc_area() for f in bm.faces)<0) and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("Mirrors",bm,True,50)
# rim round the glass
tp=[(x,crv(x,MTP)) for x in XS]; bt=[(x,crv(x,MBT)) for x in XS][::-1]; L=[(.8135,.9430),(.8128,.9200),(.8135,.9000)]; Rr=[(1.0118,.9290)]; O_=np.array(tp+Rr+bt+L[::-1]); T=np.roll(O_,-1,0)-np.roll(O_,1,0); T/=np.linalg.norm(T,axis=1)[:,None]; N_=np.stack([-T[:,1],T[:,0]],1); cc=O_.mean(0); N_*=np.sign(np.sum(N_*(O_-cc),1))[:,None]
for _ in range(4): N_=N_*.5+(np.roll(N_,1,0)+np.roll(N_,-1,0))*.25; N_/=np.linalg.norm(N_,axis=1)[:,None]
f_=lambda p,n,i,l:(p[0]-n[0]*i,YB(p[0])+l,p[1]-n[1]*i)
Q=[[f_(p,n,i,l) for i,l in ((0,0),(.0004,.0030),(.0022,.0052),(.0050,.0052),(.0072,.0030),(.0085,-.0040),(.0100,-.0190))] for p,n in zip(O_,N_)]; grid_("Mirrors",Q+[Q[0]],lambda c:Vector((0,1,0)),42)
bm=BM(); v=[bm.verts.new(q[-1]) for q in Q]; bm.faces.new(v); bm.normal_update(); [f.normal_flip() for f in bm.faces if f.normal.y<0]; bmesh.ops.triangulate(bm,faces=bm.faces[:]); tag("d_mirrorglass"); add_bm("MirrorGlass",bm,True,20); tag("d_mirror")
# dark blade along the front with the indicator let in
BX=[.8180,.8240,.8330,.8450,.8600,.8800,.9000,.9200,.9400,.9600,.9720,.9800,.9850,.9880]; BL=[.8700,.8690,.8690,.8700,.8720,.8770,.8820,.8870,.8925,.8985,.9025,.9062,.9095,.9130]; BU=[.9140,.9150,.9155,.9157,.9159,.9162,.9165,.9168,.9172,.9178,.9182,.9180,.9172,.9155]; BO=[.0060,.0085,.0100,.0110,.0112,.0110,.0104,.0096,.0086,.0072,.0058,.0042,.0028,.0010]; R=[];A=[]
for x,a,b,o in zip(BX,BL,BU,BO):
    r=[]
    for t,k in ((-.10,-.55),(.04,.45),(.16,.80),(.40,1),(.70,1.02),(.88,.86),(.97,.45),(1,-.15)): z=a+(b-a)*t; r.append((x,fy_(x,z)-o*k,z))
    R.append(r)
    if .845<=x<=.975:
        zm=a+(b-a)*.62; h=.0030*min(1,(.9760-x)/.02+.25); A.append([(x,fy_(x,z)-o*1.02-d,z) for z,d in ((zm-h,-.0006),(zm-h*.8,.0008),(zm+h*.8,.0008),(zm+h,-.0006))])
grid_("Trim",R,lambda c:Vector((0,-1,-.1)),44); grid_("Amber",A,lambda c:Vector((0,-1,0)),44)
R=[]      # fine joint across the paint from the blade's tip to the back edge
for u in np.linspace(0,1,7): x=.9885+.0190*min(1,u*1.6); z=.9160+.003*u; y=fy_(min(x,1.0095),z)+max(0,u-.6)*.10; R.append([(x+.0008,y-.0008,z-.0007),(x+.0008,y-.0008,z+.0007)])
# foot on the door and neck up to the housing
def plan(z,xo,y0,y1,r,xi=None,k=5):
    P=[]; m=[(xo-r,y1-r,0),(None,None,None)]
    for i in range(k+1): a=pi/2*i/k; P.append((xo-r+r*math.cos(a)*1.0,y0+r-r*math.sin(a)*1.0) if 0 else (xo-r+r*math.sin(a),y0+r-r*math.cos(a)))
    for i in range(k+1): a=pi/2*i/k; P.append((xo-r+r*math.cos(a),y1-r+r*math.sin(a)))
    xa=lambda y:(outx(y,min(z,.878)) or .77)-.0025 if xi is None else xi
    P=[(xa(y0),y0)]+P+[(xa(y1),y1)]+[(xa(y),y) for y in np.linspace(y1,y0,5)[1:-1]]; return [(x,y,z) for x,y in P]
rows=[(.8062,.8190,-.4300,-.3960),(.8085,.8260,-.4400,-.3860),(.8150,.8335,-.4490,-.3755),(.8280,.8405,-.4600,-.3640),(.8450,.8465,-.4680,-.3550),(.8640,.8500,-.4735,-.3500),(.8690,.8505,-.4740,-.3495)]
add_bm("Trim",loft([plan(z,xo,a,b,.022) for z,xo,a,b in rows]),True,34)
add_bm("Trim",loft([plan(z,xo,a,b,.020,xi) for z,xo,a,b,xi in ((.8690,.8470,-.4705,-.3530,.7880),(.8712,.8470,-.4705,-.3530,.7880))]),True,34)
add_bm("Trim",loft([plan(z,xo,a,b,.022,xi) for z,xo,a,b,xi in ((.8712,.8505,-.4740,-.3495,.7900),(.8800,.8540,-.4725,-.3450,.7950),(.8900,.8580,-.4660,-.3380,.8030),(.9000,.8600,-.4560,-.3300,.8090),(.9080,.8600,-.4460,-.3230,.8130))]),True,34)
#---- window seal: a rounded rubber along the whole opening, the lower front part goes with the door
def seal(P,inn,w=.0125,h=.0042,part="Trim"):
    P=[Vector(p) for p in P]; R=[]; NN=[]
    for i,p in enumerate(P):
        t=(P[min(i+1,len(P)-1)]-P[max(i-1,0)]).normalized(); q=p+(inn-p).normalized()*.008; hn=SKIN.find_nearest(q)[1]; hn=hn if hn.x>0 else -hn; hn=(hn-t*hn.dot(t)).normalized(); b=hn.cross(t).normalized(); b=b if b.dot(inn-p)>0 else -b; NN.append((hn,b))
    for _ in range(3): NN=[tuple(((NN[max(i-1,0)][k]+NN[i][k]*2+NN[min(i+1,len(P)-1)][k])).normalized() for k in (0,1)) for i in range(len(P))]
    for p,(hn,b) in zip(P,NN):
        r=[]
        for s_,l in ((.0,-.0030),(.02,.35),(.14,.80),(.38,1.),(.66,.95),(.88,.60),(1.,.0),(1.,-.3)):
            q=p+b*(.0012+w*s_); d=SKIN.ray_cast(q+hn*.03,-hn,.07)[0] or q; r.append(tuple(d+hn*(h*l if abs(l)>.01 else l)))
        R.append(r)
    H=[]      # height over the skin evened out along the strip
    A=np.array(R); 
    for _ in range(2): A[1:-1]=A[1:-1]*.5+(A[:-2]+A[2:])*.25
    ctr=[Vector(p) for p in A[:,3]]; add_bm(part,(lambda bm:(bm.normal_update(),bmesh.ops.reverse_faces(bm,faces=bm.faces[:]) if sum(f.normal.dot(NN[min(range(len(ctr)),key=lambda j:(ctr[j]-f.calc_center_median()).length)][0]) for f in bm.faces if f.verts[0].index%8 not in(0,7))<0 else 0,bm)[-1])((lambda bm:(bm.verts.index_update(),bm)[-1])(loft(A.tolist(),False,False,False))),True,45)
def path_(L,step):
    L=np.array(L,float); s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(L,axis=0),axis=1))]; n=max(2,int(s[-1]/step)); return np.stack([np.interp(np.linspace(0,s[-1],n),s,L[:,k]) for k in range(3)],1)
Lq=np.array(max(PD["quarter"]["loops"],key=len),float); Lq=Lq[Lq[:,0]>0]; inn=Vector((.66,.25,1.03))
i0=int(np.argmin(np.linalg.norm(Lq-[.703,-.542,.927],axis=1))); i1=int(np.argmin(np.linalg.norm(Lq-[.738,.523,.903],axis=1)))
a_,b_=min(i0,i1),max(i0,i1); q1,q2=Lq[a_:b_+1],np.r_[Lq[b_:],Lq[:a_+1]]; op=q1 if (q1[:,2].max()>1.1 and q1[:,2].min()>.85) else q2; op=op if op[0][1]<op[-1][1]*0 -.3 else op[::-1]
say("seal path",len(op),op[0].round(3),op[-1].round(3),op[:,2].min().round(3),op[:,2].max().round(3))
op=op[op[:,1]>-.512] if op[0][1]<-.3 else op; tag("d_seal"); op=np.array(path_(op,.012))
for _ in range(60): op[1:-1]+=np.where((op[1:-1,1]>.35)&(op[1:-1,2]>.98),.5,0)[:,None]*((op[:-2]+op[2:])/2-op[1:-1])      # calm line over the rear side window
SEALP=path_(op,.030); seal(SEALP,inn)
Ld=np.array(max(PD["door"]["loops"],key=len),float); Ld=Ld[(Ld[:,0]>0)&(Ld[:,2]>.876)&(Ld[:,1]>-.52)&(Ld[:,1]<.5232)]; Ld=Ld[np.argsort(Ld[:,1])]; tag("d_beltF"); seal(path_(Ld,.040),inn,w=.0110,h=.0036)
# dark triangle in the front corner of the window
tag("d_beltF"); T_=[(-.497,.8915),(-.392,.8915),(-.392,.9510),(-.400,.9585)]; bm=BM(); f=lambda y,z:(outx(y,z) or .74)
rows=[]
for u in np.linspace(0,1,6): y=-.497+.105*u; zt=.8915+.0660*u; rows.append([(f(y,z)+.0022,y,z) for z in np.linspace(.8915,max(zt,.8918),4)])
grid_("Trim",rows,lambda c:Vector((1,0,0)),40); grid_("Trim",[[p,(p[0]-.004,p[1],p[2])] for p in rows[-1]],lambda c:Vector((0,1,0)),40); grid_("Trim",[[(p[0]-.004,p[1],p[2]) for p in r] for r in rows],lambda c:Vector((-1,0,0)),40)      # its inside, seen from the seat
#---- side intake: flat rim, then a bowl that gets deep towards its rear wall
tag("d_scoop"); L=np.array(max(PD["scoop"]["loops"],key=len),float); L=L[L[:,0]>0]; L=path_(np.r_[L,L[:1]],.022)[:-1]; c=L.mean(0); ax=np.array([0,.905-.735,.815-.585]); ax/=np.linalg.norm(ax); cr=np.array([0,ax[2],-ax[1]]); wd=lambda p:(p-c)@cr; wmin,wmax=min(map(wd,L)),max(map(wd,L)); al=lambda p:(p-c)@ax; amax=max(map(al,L))
ex=lambda p:p+np.array([.0,0,0]); R=[]
for p in L:
    r=[]
    for m_,k in ((.0000,-.0035),(.0004,.0008),(.0030,.0020),(.0095,.0016),(.0115,-.0010)):
        q=p+(c-p)/np.linalg.norm(c-p)*m_; r.append(tuple(q+[k,0,0]))
    p1=np.array(r[-1])
    for g,s_ in ((.05,.30),(.12,.62),(.24,.85),(.42,.96),(.65,1.),(.86,1.)):
        q=p1+(c-p1)*g; u=(wd(q)-wmin)/(wmax-wmin); v=np.clip(al(q)/amax*.5+.5,0,1); r.append(tuple(q-[(.010+.062*u**1.1*(.35+.65*v))*s_,0,0]))
    R.append(r)
bm=loft(R+[R[0]],False,False,False); bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=1e-6); e=[x for x in bm.edges if x.is_boundary and (x.verts[0].co-Vector(c)).length<.05]
if e: bmesh.ops.contextual_create(bm,geom=e)
bm.normal_update(); (sum(f.normal.x*f.calc_area() for f in bm.faces)<0) and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("Trim",bm,True,38)
#---- parking sensors
tag("d_side")
for y,z in ((-1.580,.535),(1.597,.553)):
    x=outx(y,z)
    if not x: continue
    n_=Vector((1,-(outx(y+.01,z)-outx(y-.01,z))/.02,-(outx(y,z+.01)-outx(y,z-.01))/.02)).normalized(); add_bm("Shadow",lathe((x,y,z),n_,[(.0118,-.0008),(.0114,.0006),(.0100,.0007)],20,False,True),True,40); add_bm("Body",lathe((x,y,z),n_,[(.0098,0),(.0098,.0012),(.0090,.0019)],20,False,True),True,40)
tag("d_top")      # dark plate under the joints where bonnet corner, wing, door and windscreen pillar meet
def _u(x,y): h=SKIN.ray_cast(Vector((x,y,2)),Vector((0,0,-1)))[0]; return h.z if h else None
rows=[]
for y in np.linspace(-.840,-.560,9):
    w=I_(y,[-.84,-.68,-.56],[.800,.768,.742]); r=[]
    for x in np.linspace(max(w-.13,I_(y,[-.70,-.66,-.56],[.60,.672,.692])),w,8):      # stays under the black border, never inboard of it
        q=[_u(x+a,y+b) for a in (-.014,0,.014) for b in (-.014,0,.014)]; q=[v for v in q if v and v>.80]; r.append((x,y,(min(q) if q else .90)-.011))
    rows.append(r)
A_=np.array(rows)
for _ in range(2): A_[1:-1,:,2]=np.minimum(A_[1:-1,:,2],(A_[:-2,:,2]+A_[2:,:,2])/2); A_[:,1:-1,2]=np.minimum(A_[:,1:-1,2],(A_[:,:-2,2]+A_[:,2:,2])/2)
grid_("Shadow",A_.tolist(),lambda c:Vector((0,0,1)),60)
tag()
