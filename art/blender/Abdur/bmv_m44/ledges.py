# ledges.py : painted ledge above each tail lamp (lid part and corner part), skirts behind open edges. Runs in rear.py
def bridge(part,xs,start,end,drop=.018,ang=35):
    R=[]
    for x,a,b in zip(xs,start,end):
        a=[np.array(q,float) for q in a]; b=np.array(b,float); s=a[-1]; row=[(x,*q) for q in a]
        for t in (.25,.5,.75,.93): q=s+(b-s)*t; q[1]+=.0012*math.sin(math.pi*t); row.append((x,*q))
        row+= [(x,b[0]-.0030,b[1]-.0022),(x,b[0]-.0045,b[1]-.0060),(x,b[0]-.0065,b[1]-drop)]; R.append(row)
    n=max(map(len,R)); assert all(len(r)==n for r in R),"bridge rows"
    bm=loft(R,False,False,False); bm.normal_update()
    if sum(f.normal.z*f.calc_area() for f in bm.faces)<0: bmesh.ops.reverse_faces(bm,faces=bm.faces[:])
    add_bm(part,bm,True,ang)
top=lambda x:edge_at("lamp_R",[x],lambda p:1,max)[0]
tag("d_boot"); xs=np.linspace(.292,.589,18); E_=edge_at("duck",xs,lambda p:p[1]>1.90 and p[2]<.83 and p[2]>.77,min); L_=[top(x) for x in xs]
ok=[i for i in range(len(xs)) if E_[i] is not None and L_[i] is not None]; say("lid ledge",len(ok))
bridge("Body",[xs[i] for i in ok],[[(E_[i][1]-.001,E_[i][2]-.0005)] for i in ok],[(L_[i][1],L_[i][2]) for i in ok])
tag("p_quarter"); xs=np.r_[.5935,.600,.612,.625,.638,.650,.663,.676,.690,.704,.718,.732,.745,.755]; S=[]
for x in xs:
    e=edge_at("quarter",[x],lambda p:p[1]>1.6,min)[0]; t=float(np.clip((x-.612)/.038,0,1)); t=t*t*(3-2*t); y0=min(e[1],1.925); c=lambda k:(y0+(1.931-y0)*k,e[2]+(.849-e[2])*k)
    a=np.array([(e[1]-.0008,e[2]-.0002),c(.35),c(.7),c(1),(1.9400,.8455),(1.9455,.8390),(1.9480,.8190)]); q=np.array([(e[1]-.0008+.0012*k,e[2]-.0002-.0002*k) for k in range(7)]); S.append(list(a+(q-a)*t))
bridge("Body",xs,S,[(top(x)[1],top(x)[2]) for x in xs])
tag("d_aero")
skirt("bumper_R",lambda p,o:p[2]<.53 and p[2]>.24 and o[2]<.3 and p[0]<=.775,.022,.004)
skirt("bumper_R",lambda p,o:p[2]<.53 and p[2]>.24 and o[2]<.3 and p[0]>.765 and p[2]>.31,.026,.004,"Body")
skirt("bumper_S",lambda p,o:.31<p[2]<.45 and p[1]>1.6,.030,.0035,"Body")
skirt("bumper_K",lambda p,o:p[2]<.47 and p[1]>-1.80 and o[2]<.0,.045,.0040,"Body",which=0)
skirt("bumper_F",lambda p,o:p[2]<.32 and o[2]<-.5 and p[0]<.735,.030,.0045)
skirt("sill",lambda p,o:p[2]<.36 and o[2]<.3,.035,.0040,"Body")
tag("d_boot"); skirt("duck",lambda p,o:p[2]>.86 and p[1]>1.70 and p[0]<.56,.024,.0090,"Shadow")
tag("d_aero"); skirt("bumper_R",lambda p,o:p[2]>.70 and p[0]<.60 and o[2]>.3,.014,.006)
skirt("lamp_R",lambda p,o:o[2]<.45,.013,.0075)
