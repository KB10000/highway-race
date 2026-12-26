# cab_console.py (Suprema): narrow centre tunnel with a raised passenger-side knee edge, gear lever, dial, cups, armrest
tag('console'); up_=lambda x,y,d:(x,y,czt(y)+d)
CZ=[(-.240,.5520),(-.130,.5480),(-.060,.5400),(.060,.5300),(.180,.5240),(.400,.5240)]; czt=lambda y:ip(y,CZ); CWD=[(-.240,.1240),(-.130,.1180),(-.020,.1080),(.100,.0920),(.180,.0850),(.400,.0830)]; cw=lambda y:ip(y,CWD)
R=[]
for y in (-.240,-.190,-.130,-.080,-.020,.040,.100,.180,.200):
    w,z=cw(y),czt(y); l=ip(y,[(-.24,.040),(-.02,.030),(.12,.006),(.20,.0015)]); r=[(w+.012,.2300),(w+.004,z-.060),(w,z+l-.008),(w-.004,z+l),(w-.013,z+l),(w-.018,z+max(l-.010,.0004)),(w-.022,z)]
    R.append([(x,y,q) for x,q in r]+[(-x,y,q) for x,q in r[::-1]])
add_bm("Interior",loft(R,False,False,False),False,34)
for s in (1,-1): skin("Accents",[[(s*(cw(y)-.0085+e),y,czt(y)+ip(y,[(-.24,.040),(-.02,.030),(.12,.006),(.20,.0015)])+.0008) for e in (-.0010,.0010)] for y in (-.225,-.190,-.130,-.080,-.020,.040,.100,.150)],UPV,60)
# tray under the climate block: back wall, mat, sockets

for s in (1,-1): skin("Trim",[[(s*.1130,y,z) for y in (-.2350,-.1600)] for z in (.560,.632)],lambda c,s=s:Vector((-s,0,0)),40)
for x in (-.040,0,.040): add_bm("InteriorTrim",lathe((low(x,.600,0)[0],low(x,.600,0)[1],.600),(0,1,.4),[(.0120,.0),(.0120,.0030),(.0095,.0040)],18,False,False),False,35); add_bm("Shadow",lathe((low(x,.600,0)[0],low(x,.600,0)[1],.600),(0,1,.4),[(.0095,.0032),(0,.0032)],14),False,35)
MT_Q=rcorner([(-.0780,-.2280),(.0780,-.2280),(.0760,-.1360),(-.0760,-.1360)],.010,3); plate3("Trim",[(MT_Q,.0004),(MT_Q,.0032)],up_,30,True,False)
for k in range(4): quad("Interior",-.062,.062,-.216+.021*k,-.210+.021*k,up_,.0038,UPV)
# plate round the lever with a bright frame
PL=[(-.0720,-.1180),(.0720,-.1180),(.0640,.0500),(.0580,.1720),(-.0580,.1720),(-.0640,.0500)]; Yc=(-.06,.0,.06,.12); p0,p1,p2=[rcorner(off(PL,k),.012,4) for k in (0,.0012,.0032)]
skin("Chrome",[[up_(x,y,0) for x,y in p0],[up_(x,y,.0030) for x,y in p1],[up_(x,y,.0024) for x,y in p2]],UPV,60,True); flatp("Trim",p2,up_,.0024,UPV,Yc)
ST=rcorner([(-.0060,-.1000),(.0460,-.1000),(.0440,.0480),(-.0060,.0480)],.010,4); flatp("Interior",ST,up_,.0032,UPV,Yc); skin("InteriorTrim",[[up_(x,y,.0034) for x,y in ST],[up_(x,y,.0040) for x,y in off(ST,.0010)]],UPV,60,True)
un=Vector((0,.08,1)).normalized()
c=Vector(up_(-.0380,-.0820,.0024)); add_bm("Chrome",lathe(tuple(c),tuple(un),[(.0168,-.001),(.0168,.0026),(.0150,.0034)],26,False,False),False,40); add_bm("Accents",lathe(tuple(c),tuple(un),[(.0150,.0034),(.0138,.0020),(.0132,.0040),(0,.0046)],26,False,False),False,35)     # start button
for k in range(3): y=-.048+.030*k; add_bm("Interior",loft([[up_(-.0380+a*q,y+b*q,d) for a,b in rcorner([(-.0170,-.0115),(.0170,-.0115),(.0170,.0115),(-.0170,.0115)],.003,3)] for q,d in ((1,.0020),(1,.0044),(.94,.0052))]),False,30); quad("Ambient" if k==0 else "InteriorTrim",-.0430,-.0330,y-.0009,y+.0009,up_,.0060,UPV)
# round controller with keys around it
c=Vector(up_(.0060,.1160,.0024)); add_bm("InteriorTrim",lathe(tuple(c),tuple(un),[(.0310,-.001),(.0310,.0030),(.0290,.0038)],32,False,False),False,35); add_bm("Interior",lathe(tuple(c),tuple(un),[(.0285,.0030),(.0240,.0045),(.0230,.0180),(.0205,.0205),(0,.0212)],28,False,False),False,30); skin("Chrome",[[tuple(c+un*h+Vector((r*math.cos(a),r*math.sin(a),-.08*r*math.sin(a)))) for a in np.linspace(0,2*pi,29)] for r,h in ((.0190,.0214),(.0176,.0216))],UPV,60)
for x in (-.0420,.0500):
    for y in (.0880,.1160,.1440): add_bm("Interior",loft([[up_(x+a*q,y+b*q,d) for a,b in rcorner([(-.0085,-.0110),(.0085,-.0110),(.0085,.0110),(-.0085,.0110)],.0025,3)] for q,d in ((1,.0018),(1,.0040),(.92,.0048))]),False,30); quad("InteriorTrim",x-.0035,x+.0035,y-.0008,y+.0008,up_,.0056,UPV)
tag('shifter'); LX,LY=.0200,-.0260; z0=czt(LY)
bt=lambda w,h,z,dy,n=20:[(LX+w*math.copysign(abs(math.cos(a))**.7,math.cos(a)),LY+dy+h*math.copysign(abs(math.sin(a))**.7,math.sin(a)),z0+z) for a in np.linspace(0,2*pi,n,False)]
add_bm("Trim",loft([bt(.0200,.0330,.0036,0),bt(.0190,.0310,.0100,0),bt(.0150,.0240,.0200,.002),bt(.0105,.0150,.0360,.004)],False,False),False,50)
add_bm("Interior",loft([bt(.0105,.0150,.0350,.004),bt(.0125,.0180,.0520,.006),bt(.0175,.0230,.0720,.008),bt(.0205,.0260,.0920,.010),bt(.0200,.0255,.1040,.011),bt(.0160,.0205,.1110,.012),bt(.0070,.0100,.1135,.012)]),False,60)
add_bm("Chrome",loft([bt(.0168,.0222,.0690,.0078),bt(.0184,.0238,.0700,.0080),bt(.0188,.0243,.0730,.0082),bt(.0178,.0233,.0742,.0083)],False,False),False,40)
for k,(p,z) in enumerate((("InteriorTrim",.0800),("InteriorTrim",.0860),("Accents",.0920))): rbox((LX,LY+.0100+.0272,z0+z),(.0100,.0040,.0024),0,p)
tag('console')
# two cups one behind the other, then the armrest box
def cupb(cy,x0=-.0850,x1=.0850,y0=None,y1=None,rr=.0385):
    A=[2*pi*(i+.5)/28 for i in range(28)]; z=czt(cy); ring=lambda r,h:[(r*math.cos(a),cy+r*math.sin(a),z+h) for a in A]; box=[]
    for a in A: d=(math.cos(a),math.sin(a)); t=min([((x1 if d[0]>0 else x0))/d[0]]+([((y1 if d[1]>0 else y0)-cy)/d[1]] if abs(d[1])>1e-9 else [])); box.append([d[0]*t,cy+d[1]*t,z])
    for X in (x0,x1):
        for Y in (y0,y1): i=min(range(28),key=lambda i:math.hypot(box[i][0]-X,box[i][1]-Y)); box[i]=[X,Y,z]
    skin("Trim",[box,ring(rr+.001,0)],UPV,40,True); skin("Chrome",[ring(rr+.0036,0),ring(rr+.0012,.0026),ring(rr-.0022,.0006)],UPV,60,True); skin("Trim",[ring(rr-.0020,.0010),ring(rr-.0045,-.0620)],lambda c:Vector((-c.x,cy-c.y,0)),50,True)
    bm=BM(); f=bm.faces.new([bm.verts.new(p) for p in ring(rr-.0045,-.0620)]); f.normal_update(); f.normal.z<0 and f.normal_flip(); bmesh.ops.triangulate(bm,faces=[f]); add_bm("Interior",bm,False,40)
    for k in range(3): a=2*pi*k/3+.5; e=Vector((math.cos(a),math.sin(a),0)); q=Vector((-e.y,e.x,0)); o=Vector((0,cy,z)); add_bm("Interior",loft([[tuple(o+e*(rr-.003-d)+q*w+Vector((0,0,h))) for w,d in ((-.0060,0),(-.0030,.0065),(.0030,.0065),(.0060,0))] for h in (-.030,-.010)]),False,40)
cupb(.2490,y0=.2000,y1=.2960); cupb(.3420,y0=.2960,y1=.3920)
for s in (1,-1): skin("Interior",[[(s*x,y,z) for x,z in ((.0960,.2300),(.0880,.4640),(.0850,.5160),(.0850,.5240))] for y in (.2000,.3920)],lambda c,s=s:Vector((s,0,.2)),34)
R=[]
for y,z,w in ((.3930,.5480,.0560),(.3950,.5600,.0660),(.4040,.5700,.0720),(.4400,.5770,.0740),(.5200,.5830,.0745),(.6000,.5850,.0740),(.6400,.5820,.0720),(.6560,.5700,.0680),(.6600,.5560,.0620)):
    b=.5300; R.append([(-w+.003,y,b),(-w,y,z-.018),(-w+.002,y,z-.010),(-w+.010,y,z-.0030),(-w*.45,y,z),(w*.45,y,z),(w-.010,y,z-.0030),(w-.002,y,z-.010),(w,y,z-.018),(w-.003,y,b)])
add_bm("Seats",loft(R),False,48)
for s in (1,-1): skin("Accents",[[(s*(.0560+e),y,ip(y,[(.404,.5700),(.44,.5770),(.52,.5830),(.60,.5850),(.64,.5820)])-.0010) for e in (-.0010,.0010)] for y in (.412,.44,.48,.52,.56,.60,.63)],UPV,60)
add_bm("Interior",loft([[(-w-.008,y,.2300),(-w,y,z-.010),(-w+.006,y,z),(w-.006,y,z),(w,y,z-.010),(w+.008,y,.2300)] for y,w,z in ((.3920,.0850,.5290),(.6620,.0840,.5290),(.8560,.0840,.5290))]),False,30)
rbox((0,.730,.5300),(.090,.080,.006),.002,"Trim"); rbox((0,.730,.5335),(.060,.050,.003),.001,"InteriorTrim")
