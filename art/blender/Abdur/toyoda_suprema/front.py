# front.py (Suprema): grilles, frames, corner vents, splitter, headlamp insides, own mark. Runs inside asm.py.
exec(open(D+"/shapekit.py").read())
tag("d_front")
SKF=near(SFR,SFR.mask("bumper"),-1); _gm=SFR.mask("grille"); U_,V__=np.meshgrid(SFR.u,SFR.v)
GC=yfit(SFR,_gm&(U_<.25)&(V__>.17)&(V__<.46),-1); GS=yfit(SFR,_gm&(U_>.27)&(U_<.75)&(V__>.2)&(V__<.46),-1,sym=False); say("grille y centre",round(GC(0,.3),3),round(GC(.2,.3),3),"side",round(GS(.35,.33),3),round(GS(.65,.33),3))
def comb(part,poly,Y,s,w,dep,mirror,x0=0.,z0=0.,dead=()):      # full honeycomb: every cell is a hole with a face, a rounded edge and walls; cells at the rim are cut to the opening
    H=s*3**.5; lo,hi=poly.min(0),poly.max(0); bm=BM(); VV={}; nc=0
    def vt(x,z,d):
        k=(round(x,5),round(z,5),round(d,5))
        if k not in VV: VV[k]=bm.verts.new((x,Y(x,z)+d,z))
        return VV[k]
    for i in range(-40,41):
        for j in range(-30,31):
            cx=x0+1.5*s*i; cz=z0+H*(j+(i%2)/2)
            if not(lo[0]-s<cx<hi[0]+s and lo[2]-s<cz<hi[2]+s): continue
            if mirror and cx<-1e-6 and lo[0]>=-1e-6: continue
            C=[(cx+s*math.cos(pi/3*q),cz+s*math.sin(pi/3*q)) for q in range(6)]
            if not any(inside(c,poly) for c in C): continue
            O=[clampin(c,poly) for c in C]; A_=sum(O[q][0]*O[(q+1)%6][1]-O[(q+1)%6][0]*O[q][1] for q in range(6))/2
            if A_<.18*2.598*s*s: # crumbs: plain face
                f=[vt(*p,0) for p in O]; f=[v for q,v in enumerate(f) if v is not f[q-1]]
                if len(set(f))>2: 
                    try: bm.faces.new(list(dict.fromkeys(f))[::1])
                    except ValueError: pass
                continue
            g=(sum(p[0] for p in O)/6,sum(p[1] for p in O)/6); ri=lambda p,k:(p[0]+(g[0]-p[0])*k,p[1]+(g[1]-p[1])*k); k1=w/s; rows=[[vt(*p,0) for p in O],[vt(*ri(p,k1),0) for p in O],[vt(*ri(p,k1*1.45),.0028) for p in O],[vt(*ri(p,k1*1.7),dep) for p in O]]; nc+=1
            for a,b in zip(rows,rows[1:]):
                for q in range(6):
                    r=(q+1)%6; f=list(dict.fromkeys([a[q],a[r],b[r],b[q]]))
                    if len(f)>2 and (Vector(f[0].co)-Vector(f[1].co)).length>1e-6:
                        try: bm.faces.new(f)
                        except ValueError: pass
    bmesh.ops.dissolve_degenerate(bm,dist=2e-5,edges=bm.edges[:]); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); bm.normal_update()
    for f in bm.faces:
        if f.normal.y>.05: f.normal_flip()
    # walls look into their own cell
    add_bm(part,bm,mirror,34); say("comb cells",nc)
def frame(part,P,Y,sec,mirror,ang=36): ringsweep(part,[(p[0],p[2]) for p in P],sec,Y,None,mirror,ang)
# ---- centre opening
CH_=[(0,.4265),(.110,.4265),(.165,.4245),(.184,.413),(.196,.392),(.207,.356),(.2165,.318),(.2255,.270),(.2325,.226),(.2365,.196),(.2300,.1880),(.12,.1870),(0,.1870)]
def opening(c,box,m=120,rel=2):      # outline of an opening, read off the straight front scan
    inn=~SFR.mask("bumper","badge","carbon")&(SFR.L>=0); P=[]
    for a in np.linspace(0,2*pi,m*2,False):
        r=0.
        while True:
            u,v=c[0]+(r+.0015)*math.cos(a),c[1]+(r+.0015)*math.sin(a)
            if not(box[0]<=u<=box[1] and box[2]<=v<=box[3]) or not inn[int(round((v-SFR.v[0])/SFR.h)),int(round(abs(u)/SFR.h))]: break
            r+=.0015
        P.append((c[0]+r*math.cos(a),0,c[1]+r*math.sin(a)))
    return ccw(relax(resample(np.array(P),m),rel))
CP=relax(resample(np.array([(x,0,z) for x,z in CH_]+[(-x,0,z) for x,z in CH_[::-1][1:-1]],float),84),1); CP=ccw(CP)
yfl=lambda sg:None
_rimc=relax(np.array([[SKF(p[0]*1.035,p[2]+(.008 if p[2]>.40 else 0))] for p in CP]),6)[:,0]
def ringy(P,ys): 
    q=P[:,[0,2]]; 
    return lambda x,z:(lambda d:float((ys[np.argsort(d)[:2]]*(lambda w:w/w.sum())(1/(np.sort(d)[:2]+1e-7))).sum()))(np.hypot(q[:,0]-x,q[:,1]-z))
FRS=[(.0095,.030),(.0095,-.0006),(.0078,-.0032),(.0040,-.0042),(.0004,-.0030),(-.0030,.0030),(-.0052,.0140),(-.0060,.180)]
frame("Trim",CP,ringy(CP,_rimc),FRS,False)
ci=inset(CP,.0054); comb("GrilleMesh",ci,lambda x,z:GC(x,z)+.012,.0180,.0034,.026,False,0,.300)
_c2=ci.copy(); _c2[:,1]=[GC(p[0],p[2])+.060 for p in ci]; bucket("Shadow",_c2,[(-.004,0),(-.004,.001)],back="Shadow",yb=lambda x,z:GC(x,z)+.085)
for k in range(9): z=.205+.0255*k; e=hs(z,ci)-.006; add_bm("Trim",loft([[(x,GC(x,z)+.066,z-.006),(x,GC(x,z)+.060,z),(x,GC(x,z)+.066,z+.006)] for x in np.linspace(-e,e,7)],False,False,False),False,20)      # radiator fins far behind
# ---- side openings
SP=opening((.50,.34),(.262,.76,.205,.462),110,9); _rims=relax(np.array([[min(SKF(p[0],p[2]),SKF(p[0]+n_[0]*.012,p[2]+n_[1]*.012))] for p,n_ in zip(SP,(lambda o:(o/np.linalg.norm(o,axis=1)[:,None]))((SP-inset(SP,.01))[:,[0,2]]))]),16)[:,0]
frame("Trim",SP,ringy(SP,_rims),[(.0170,.030),(.0168,.004),(.0162,-.0012),(.0140,-.0042),(.0092,-.0052),(.0045,-.0046),(.0004,-.0032),(-.0032,.0040),(-.0060,.0180),(-.0070,.170)],True)
si=inset(SP,.0062); comb("GrilleMesh",si,lambda x,z:GS(x,z)+.018,.0180,.0034,.026,True,.300,.215)
_s2=si.copy(); _s2[:,1]=[GS(p[0],p[2])+.070 for p in si]; bucket("Shadow",_s2,[(-.004,0),(-.004,.001)],back="Shadow",yb=lambda x,z:GS(x,z)+.095,mirror=True)
# duct lip inside the side opening: a bar that comes down from the roof of the opening and turns outwards
DL=relax(resample(np.array([(.331,.436),(.334,.405),(.343,.375),(.362,.349),(.392,.334),(.44,.329),(.55,.326),(.655,.322),(.694,.320)]),26,False),2,False); T=np.gradient(DL,axis=0); T/=np.linalg.norm(T,axis=1)[:,None]; NN_=np.stack([-T[:,1],T[:,0]],1); R=[]
for p,n in zip(DL,NN_): R.append([(p[0]+n[0]*o,GS(p[0]+n[0]*o,p[1]+n[1]*o)+d,p[1]+n[1]*o) for o,d in ((-.0085,.018),(-.0085,-.008),(-.0060,-.0125),(.0040,-.0140),(.0075,-.0110),(.0095,-.002),(.0105,.018))])
add_bm("Trim",loft(R,False,False),True,34)
# parking radar on the two posts
for x,z in ((.2495,.4025),):
    y=front_y(x,z); n=Vector((.15,-1,.0)).normalized(); add_bm("Body",lathe((x,y+.004,z),n,[(.0225,0),(.0215,.0045),(.0175,.0085),(.0125,.0100),(.0118,.0092)],22),True,50); add_bm("Trim",lathe((x,y+.004,z),n,[(.0116,.006),(.0110,.0100),(.0070,.0112),(0,.0115)],18),True,50)
def dot(x,z,r=.0085,skin=front_y,sg=-1):
    y=skin(x,z); g=Vector((-(skin(x+.006,z)-skin(x-.006,z))/.012,1,-(skin(x,z+.006)-skin(x,z-.006))/.012)).normalized()*sg; g=Vector((-g.x if sg<0 else g.x,g.y,-g.z if sg<0 else g.z)) if False else (Vector(((skin(x+.006,z)-skin(x-.006,z))/.012,-1,(skin(x,z+.006)-skin(x,z-.006))/.012)).normalized()*(-sg))
    add_bm("Trim",lathe((x,y,z),g,[(r,-.004),(r,.0008),(r-.0012,.0018),(r-.0030,.0018),(r-.0036,.0011),(0,.0015)],14),True,35)
dot(.690,.395); dot(.60,.165) if False else None
# ---- corner vent: deep dark pocket with upright vanes
VP,VN=loopof("bumper_F",1); VPc=ccw(relax(resample(VP,46),1)); say("corner vent",VP.min(0).round(3).tolist(),VP.max(0).round(3).tolist())
ringv=lambda o,d:[tuple(p) for p in (inset(VPc,o)+[0,d,0])]
bm=BM(); rows=[[bm.verts.new(p) for p in ringv(o,d)] for o,d in ((-.0030,.0035),(.0012,.0010),(.0030,.0030),(.0042,.012),(.0060,.060))]
for a,b in zip(rows,rows[1:]):
    for q in range(len(a)): bm.faces.new((a[q],a[(q+1)%len(a)],b[(q+1)%len(a)],b[q]))
bm.normal_update(); sum(f.normal.y*f.calc_area() for f in bm.faces if abs(f.normal.y)>.5)>0 and bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); add_bm("Trim",bm,True,40)
q=ringv(.0055,.056); bm=BM(); w=[bm.verts.new(p) for p in q]
for t in _tess([[Vector((p[0],p[2],0)) for p in q]]): bm.faces.new([w[i] for i in t])
bm.normal_update(); [f.normal_flip() for f in bm.faces if f.normal.y>0]; add_bm("Shadow",bm,True,20)
VI=inset(VPc,.0052); Yv=ringy(VPc,VPc[:,1])
for z in np.arange(VPc[:,2].min()+.028,VPc[:,2].max()-.020,.0215):
    r=sorted(a[0]+(b[0]-a[0])*(z-a[2])/(b[2]-a[2]) for a,b in zip(VI,np.roll(VI,-1,0)) if (a[2]-z)*(b[2]-z)<=0 and a[2]!=b[2])
    if len(r)<2 or r[-1]-r[0]<.014: continue
    R=[]
    for x in np.linspace(r[0],r[-1],4): y=max(Yv(r[0],z),Yv(r[-1],z))*(0)+Yv(r[0],z)+(Yv(r[-1],z)-Yv(r[0],z))*(x-r[0])/(r[-1]-r[0]); R.append([(x,y+.018,z+.0020),(x,y+.014,z),(x,y+.046,z-.0070),(x,y+.046,z-.0040)])
    add_bm("GrilleMesh",loft(R),True,30)
# ---- lamps: dark seat behind the lens edge
underlay("Shadow","lamp_F",.018,.012,.010); underlay("Shadow","mark_F",.010,.004,.006)
tag("d_headlamp")
d=PD["lamp_F"]; LB=BVHTree.FromPolygons([tuple(p) for p in d["v"]],d["f"][:d["nsurf"]]); LPA,LNA=loopof("lamp_F")
def cover(x,z): h=LB.ray_cast(Vector((x,-3,z)),Vector((0,1,0))); return h[0].y if h[0] else None
LPc=ccw(resample(LPA,110)); _lin=inset(relax(LPc,2),.010)
_yl=ringy(LPc,LPc[:,1]); cov=lambda x,z:cover(x,z) or _yl(x,z)
# housing: walls run back from the lens edge to a stepped floor
FL=lambda x,z:cov(*clampin((x,z),_lin))
bm=BM(); rows=[]
for o,dd in ((.0015,.0030),(.0040,.0060),(.0075,.030),(.0105,.052)):
    r=inset(relax(LPc,1),o); rows.append([bm.verts.new((p[0],FL(p[0],p[2])+dd if o>.003 else q[1]+dd,p[2])) for p,q in zip(r,LPc)])
for a,b in zip(rows,rows[1:]):
    for q in range(len(a)): bm.faces.new((a[q],a[(q+1)%len(a)],b[(q+1)%len(a)],b[q]))
for f in bm.faces:
    f.normal_update(); c=f.calc_center_median(); m=Vector((LPc[:,0].mean(),0,LPc[:,2].mean())); (f.normal.dot(Vector((m.x-c.x,-.05,m.z-c.z)))<0) and f.normal_flip()
add_bm("Trim",bm,True,45)
fl=[tuple(v) for v in inset(relax(LPc,1),.0100)]; xs=np.linspace(min(p[0] for p in fl),max(p[0] for p in fl),30); bm=BM(); pr=None      # floor: strips across the lamp with fine ribs
def zr_(x,P):
    r=[a[2]+(b[2]-a[2])*(x-a[0])/(b[0]-a[0]) for a,b in zip(P,np.roll(P,-1,0)) if (a[0]-x)*(b[0]-x)<=0 and a[0]!=b[0]]; return (min(r),max(r)) if len(r)>1 else None
for i,x in enumerate(xs[1:-1]):
    a,b=zr_(x,np.array(fl)) or (0,0); cur=[bm.verts.new((x,FL(x,z)+.050-(.005 if i%2 else 0),z)) for z in np.linspace(a,b,6)]
    if pr: [bm.faces.new((pr[k],cur[k],cur[k+1],pr[k+1])) for k in range(5)]
    pr=cur
bm.normal_update(); [f.normal_flip() for f in bm.faces if f.normal.y>0]; add_bm("Shadow",bm,True,15)
def pod(cx,cz,w,h,lens):      # one light unit: chrome-edged hood, dark throat, domed lens
    y=max(cov(cx+a*w,cz+b*h) for a in(-1,0,1) for b in(-1,0,1))+.0055; q=lambda k,m:[(p[0],p[1]) for p in hexpath(cx,cz,w*k,h*m,.62,.45)]; lay=lambda k,m,dy:[(x,y+dy,z) for x,z in q(k,m)]
    def ring(part,L,cap=False,ang=36):
        bm=loft(L,False,cap); bm.normal_update(); add_bm(part,bm,True,ang)
    o_=lambda L:L
    R=[lay(1,1,.044),lay(1,1,.003),lay(.955,.93,0),lay(.90,.85,.0012),lay(.84,.76,.012),lay(.78,.68,.026)]; bm=BM(); vs=[[bm.verts.new(p) for p in r] for r in R]
    for i,(a,b) in enumerate(zip(vs,vs[1:])):
        for k in range(len(a)):
            f=bm.faces.new((a[k],a[(k+1)%len(a)],b[(k+1)%len(a)],b[k])); f.normal_update(); c=f.calc_center_median(); out=Vector((c.x-cx,0,c.z-cz)); s=f.normal.dot(out) if i==0 else -f.normal.y if i in(1,2) else -f.normal.dot(out); s<0 and f.normal_flip()
    add_bm("Chrome" if False else "InteriorTrim",bm,True,30)
    rl=min(w,h)*.66; c=(cx,y+.026,cz); prf=[(rl*1.16,-.002),(rl*1.16,.006),(rl*1.02,.0085),(rl,.0075)]; add_bm("Chrome",lathe(c,(0,-1,0),prf,20),True,40); add_bm(lens,lathe(c,(0,-1,0),[(rl,.0070),(rl*.92,.0125),(rl*.70,.0165),(rl*.36,.0190),(0,.0196)],20),True,60)
    bm=BM(); f=bm.faces.new([bm.verts.new(p) for p in lay(.79,.69,.0255)]); f.normal_update(); f.normal.y>0 and f.normal_flip(); add_bm("Shadow",bm,True)
    return y
for cx,wd in ((.470,.0265),(.548,.0305),(.632,.0335),(.718,.0335)):
    a,b=zr_(cx,_lin); h=min(.0245,(b-a)/2-.018); cz=a+(b-a)*.56+.002; tag("d_high" if cx<.60 else "d_low"); say("pod",cx,round(cz,3),round(h,3)); h>.008 and pod(cx,cz,wd,h,"Headlights")
tag("d_drl")      # running light: a thin bright line along the lower edge that turns up at the outer end, with a second short bar above
def lside(o,x0,x1,n,top=False):
    P=inset(relax(LPc,2),o); return [(x,(zr_(x,P) or (0,0))[1 if top else 0]) for x in np.linspace(x0,x1,n)]
lo_=lside(.0125,.345,.770,26); P_=inset(relax(LPc,2),.0125); k0=[(p[0],p[2]) for p in P_ if p[0]>.774 and p[2]>.62 and p[2]<.715]; k0=sorted(k0,key=lambda p:p[1]); path=relax(resample(np.array(lo_+k0),46,False),2,False)
def strip(part,path,hw,d0,d1,Y=cov):
    T=np.gradient(path,axis=0); T/=np.linalg.norm(T,axis=1)[:,None]; N2=np.stack([-T[:,1],T[:,0]],1); ys=relax(np.array([[Y(*p)] for p in path]),2,False)[:,0]; R=[]
    for i,(p,n) in enumerate(zip(path,N2)):
        e=hw*min(1,.35+.65*min(i,len(path)-1-i)/3); y=max(ys[i],Y(*(p+n*e)),Y(*(p-n*e))); R.append([(p[0]+n[0]*o,y+d,p[1]+n[1]*o) for o,d in ((-e,d1),(-e,d0+.0014),(-e*.55,d0),(e*.55,d0),(e,d0+.0014),(e,d1))])
    add_bm(part,loft(R),True,40)
strip("Headlights",path,.0046,.0055,.018)
strip("Trim",np.array(lside(.0235,.42,.775,18)),.0022,.0050,.030)
tag("d_signal"); up=np.array(lside(.0125,.52,.765,14,True)); strip("Amber",up,.0034,.0060,.018)
tag("d_front")
exec(open(D+"/badge.py").read())
