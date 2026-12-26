# cab_console.py (Mersedez C63): one sweeping stack from the outlets down between the seats
tag('console')
PT=[(-.4320,.9130,.150),(-.4030,.8650,.151),(-.3610,.8000,.146),(-.3330,.7600,.137),(-.3070,.7230,.128),(-.2830,.6970,.122),(-.2550,.6800,.117),(-.2150,.6710,.112),(-.1500,.6680,.106),(-.0600,.6675,.100),(.0400,.6675,.096),(.1050,.6675,.094)]
PS=np.array(spl(PT,45)); _T=np.gradient(PS[:,:2],axis=0); _T/=np.linalg.norm(_T,axis=1)[:,None]; NS=np.stack([-_T[:,1],_T[:,0]],1); NS=np.where(NS[:,1:]<-.0,-NS,NS); NS[NS[:,0]<0]*=1; DS=[ip(y,[(-.43,.050),(-.36,.060),(-.30,.110),(-.25,.250),(-.20,.375),(.11,.385)]) for y in PS[:,0]]
def on_(i,x,d):      # i: place along the sweep
    y,z,w=[float(np.interp(i,range(len(PS)),PS[:,k])) for k in range(3)]; n=[float(np.interp(i,range(len(PS)),NS[:,k])) for k in range(2)]; return (x,y+n[0]*d,z+n[1]*d)
iz=lambda z:float(np.interp(-z,-PS[:30,1],range(30))); iy=lambda y:float(np.interp(y,PS[:,0],range(len(PS)))); cf=lambda x,z,d:on_(iz(z),x,d); pf=lambda x,y,d:on_(iy(y),x,d)
R=[]
for i in list(range(0,45,2)):
    w=PS[i,2]; dp=DS[i]; lo=.0850; k=max(0,min(1,(dp-.06)/.08)); wl=(w-.002)*(1-k)+min(w-.002,lo)*k; r=[(wl,-dp),(wl,-min(dp*.98,.095)),(w-.001,-min(dp*.7,.045)),(w,-.008),(w-.0025,-.0022),(w-.0080,0)]; R.append([on_(i,-x,d) for x,d in r]+[on_(i,x,d) for x,d in r[::-1]])
bm=loft(R,False,False,False); add_bm("Trim",bm,False,34)
for q in (R[0],R[-1]):
    bm=BM(); f=bm.faces.new([bm.verts.new(p) for p in q]); f.normal_update(); s_=1 if q is R[-1] else -1; f.normal.y*s_<0 and f.normal_flip(); bmesh.ops.triangulate(bm,faces=[f]); add_bm("Trim",bm,False,30)
for s in (1,-1): skin("InteriorTrim",[[on_(i,s*(PS[int(i),2]-.0125+e),.0012) for e in (-.0010,.0010)] for i in range(2,45,2)],lambda c:Vector((0,.7,.7)),60)
nv=lambda i:(0,float(np.interp(i,range(len(PS)),NS[:,0])),float(np.interp(i,range(len(PS)),NS[:,1])))
for x in (-.0960,0,.0960): vent(cf(x,.8660,.0122),nv(iz(.8660)),.0410)
# slot strip, climate bar with its dial
FW=lambda c:Vector((0,.8,.5))
def bar_(part,xa,xb,za,zb,d0,d1,r=.0030): Q=rcorner([(xa,za),(xb,za),(xb,zb),(xa,zb)],r,3); add_bm(part,loft([[cf(x,z,d) for x,z in q] for q,d in ((Q,d0),(Q,d1-.0010),(rcorner(off([(xa,za),(xb,za),(xb,zb),(xa,zb)],.0012),r,3),d1))],False,True),False,34)
bar_("InteriorTrim",-.1150,.1150,.7960,.8080,-.002,.0050); bar_("Trim",-.1150,.1150,.7780,.7945,-.002,.0030)
for xa,xb in ((-.110,-.024),(-.020,.020),(.024,.110)): quad("Shadow",xa,xb,.7805,.7920,cf,.0036,FW,3); add_bm("InteriorTrim",loft([[cf(x,z,d) for z,d in ((.7855,.0030),(.7855,.0060),(.7868,.0060),(.7868,.0030))] for x in (xa,xb)]),False,30)
bar_("InteriorTrim",-.1080,.1080,.7440,.7620,-.002,.0060)
for s in (1,-1):
    for k in range(4): xc=s*(.0340+.0195*k); bar_("Interior",xc-.0088,xc+.0088,.7470,.7590,.0050,.0080,.0018); quad("Accents" if k==3 and s>0 else "Ambient" if k==0 else "Trim",xc-.0030,xc+.0030,.7524,.7536,cf,.0086,FW)
c=cf(0,.7480,.0060); n_=nv(iz(.7480)); add_bm("Chrome",lathe(c,n_,[(.0175,-.001),(.0175,.0060),(.0162,.0078),(0,.0080)],28,False,True),False,38); add_bm("Interior",lathe(c,n_,[(.0142,.0076),(.0136,.0092),(0,.0096)],28,False,True),False,38)
# lid of the tray: fine joint, bright handle line
LD=[(-.0900,-.2960),(.0900,-.2960),(.0850,-.1860),(-.0850,-.1860)]
for k,p,d in ((0,"Shadow",.0011),(.0050,"InteriorTrim",.0010)):
    A_,B_=rcorner(off(LD,k),.012,4),rcorner(off(LD,k+.0016),.012,4); m=lambda P:[tuple(np.array(a)+(np.array(b)-np.array(a))*t) for a,b in zip(P,P[1:]+P[:1]) for t in (np.linspace(0,1,max(1,int(math.hypot(b[0]-a[0],b[1]-a[1])/.02)),False) if 1 else 0)]
    a_=m(A_); b_=[tuple(np.array(p)+(np.mean(LD,0)-np.array(p))/np.linalg.norm(np.mean(LD,0)-np.array(p))*.0018) for p in a_]; skin(p,[[pf(x,y,d) for x,y in a_],[pf(x,y,d) for x,y in b_]],lambda c:Vector((0,.5,.8)),60,True)
quad("InteriorTrim",-.0550,.0550,-.1990,-.1972,pf,.0016,UPV,3)
# side plates and the hand rest with the selector
for s in (1,-1):
    Q=[(s*.0310,-.1620),(s*.0800,-.1620),(s*.0760,-.0900),(s*.0560,-.0640),(s*.0310,-.0640)]; plate3("InteriorTrim",[(rcorner(Q,.006,3),0),(rcorner(Q,.006,3),.0022),(rcorner(off(Q,.0014),.006,3),.0032)],pf,30,True,False)
    for k in range(3): add_bm("Trim",loft([[pf(s*.0520+a*q,-.1460+.0230*k+b*q,d) for a,b in rcorner([(-.0145,-.0085),(.0145,-.0085),(.0145,.0085),(-.0145,.0085)],.003,3)] for q,d in ((1,.0028),(1,.0052),(.93,.0062))]),False,30); quad("Accents" if k==2 and s>0 else "InteriorTrim",s*.0520-.0040,s*.0520+.0040,-.1468+.0230*k,-.1452+.0230*k,pf,.0070,UPV)
tag('shifter'); R=[]
for y,h,w in ((-.1660,.0060,.0180),(-.1600,.0170,.0220),(-.1420,.0290,.0240),(-.1150,.0420,.0255),(-.0850,.0500,.0260),(-.0620,.0500,.0255),(-.0480,.0400,.0235),(-.0430,.0220,.0200)):
    R.append([pf(x,y,d) for x,d in ((-w-.001,-.001),(-w,h*.55),(-w*.86,h*.90),(-w*.45,h),(w*.45,h),(w*.86,h*.90),(w,h*.55),(w+.001,-.001))])
add_bm("Trim",loft(R),False,44); skin("Chrome",[[(x,y,z+.0008) for x,y,z in (pf(a,yy,hh) for a in (-.0100,.0100))] for yy,hh in ((-.1150,.0420),(-.0850,.0500))],UPV,60)
tag('console')
# dish with start button and drive dial
DS_=[(-.0700,-.0250),(.0700,-.0250),(.0700,.0850),(-.0700,.0850)]; plate3("Interior",[(rcorner(DS_,.012,4),0),(rcorner(DS_,.012,4),.0016),(rcorner(off(DS_,.0015),.012,4),.0024)],pf,30,True,False)
for x,p in ((-.0380,"Accents"),(.0380,"Trim")): c=pf(x,.0080,.0020); add_bm("Chrome",lathe(c,(0,0,1),[(.0190,-.001),(.0190,.0040),(.0172,.0056),(.0156,.0050)],28),False,38); add_bm(p,lathe(c,(0,0,1),[(.0156,.0050),(.0150,.0062),(0,.0068)],28),False,38)
for k in range(3): quad("InteriorTrim",-.0500+.0360*k,-.0220+.0360*k,.0420,.0560,pf,.0032,UPV); quad("Ambient" if k==1 else "Trim",-.0420+.0360*k,-.0300+.0360*k,.0482,.0496,pf,.0038,UPV)
moved("cab_arm",(0,.1105,.062))
add_bm("Interior",loft([[(-.0885,y,.2803),(-.0860,y,.3060),(.0860,y,.3060),(.0885,y,.2803)] for y in (.512,.700)]),False,30)
