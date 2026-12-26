# cab_console.py (BMV M44): high tunnel console: phone tray under the stack, bright shoulders, selector plate, split armrest, rear vents
tag('console')
# y: half width at floor, half width of shoulder, shoulder z, top edge half width, top z, top inner half width, inner z
CO=[(-.590,.170,.188,.560,.182,.590,.150,.584),(-.500,.172,.180,.600,.170,.645,.142,.638),(-.420,.168,.166,.650,.150,.680,.130,.671),(-.350,.160,.150,.645,.134,.671,.114,.645),(-.250,.146,.132,.598,.122,.622,.112,.610),(-.120,.132,.118,.592,.101,.618,.090,.616),(.000,.124,.106,.594,.088,.620,.078,.620),(.080,.120,.100,.605,.085,.634,.075,.634),(.180,.117,.096,.622,.085,.640,.074,.640),(.300,.115,.094,.624,.085,.640,.072,.640),(.400,.114,.092,.622,.084,.638,.071,.638),(.432,.110,.088,.600,.080,.622,.068,.624)]
Yc_=np.r_[np.linspace(-.590,-.02,20),np.linspace(.01,.432,12)]; Ca=np.array([[np.interp(y,[c[0] for c in CO],[c[k] for c in CO]) for k in range(1,8)] for y in Yc_])
t_=Ca.copy(); t_[1:-1]=.25*Ca[:-2]+.5*Ca[1:-1]+.25*Ca[2:]; Ca=t_
add_bm("Interior",loft([[(q*x,y,z) for x,z in ((w0,.2800),((w0+w1)/2+.003,.44),(w1,z1),(w1-.004,z1+.010),(w2,z2),(w3,z3))][::q] if False else [(x,y,z) for x,z in ((w0,.2800),((w0+w1)/2+.003,.44),(w1,z1),(w1-.004,z1+.010),(w2,z2),(w3,z3))]+[(-x,y,z) for x,z in ((w3,z3),(w2,z2),(w1-.004,z1+.010),(w1,z1),((w0+w1)/2+.003,.44),(w0,.2800))] for y,(w0,w1,z1,w2,z2,w3,z3) in zip(Yc_,Ca)]),False,38)
co=lambda y:[float(np.interp(y,Yc_,Ca[:,k])) for k in range(7)]
for s in (1,-1):      # bright shoulders and a light line
    ys=np.linspace(-.560,-.030,18); R=[]
    for y in ys: w0,w1,z1,w2,z2,w3,z3=co(y); a=np.array((w1-.004,z1+.010)); b=np.array((w2,z2)); d=b-a; d/=np.linalg.norm(d); n=np.array((d[1],-d[0])); n=n if n[0]>0 else -n; R.append([(s*p[0],y,p[1]) for p in (a+d*.002-n*.003,a+d*.002+n*.0022,(a+b)/2+n*.0036,b-d*.001+n*.0022,b-d*.001-n*.003)])
    add_bm("InteriorTrim",loft(R),False,36); skin("Ambient",[[(s*(co(y)[1]+.0009),y,co(y)[2]+e) for e in (-.0060,-.0035)] for y in ys],lambda c,s=s:Vector((s,0,0)),60)
flat=lambda y:co(y)[6]
def plate_(part,y0,y1,w0,w1,h0,h1,r=.010,k=.004,base=flat): Q=rcorner([(-w0,y0),(w0,y0),(w1,y1),(-w1,y1)],r,4); m=lambda x,y,q:(x*(1-q/w0),(y0+y1)/2+(y-(y0+y1)/2)*(1-q/((y1-y0)/2))); add_bm(part,loft([[(x,y,base(y)+h0) for x,y in Q],[(x,y,base(y)+h1-.0012) for x,y in Q],[(*m(x,y,.0012),base(y)+h1) for x,y in Q]]),False,34)
# roller lid in front, phone mat, cup rings
sl=[(y,flat(y)) for y in np.linspace(-.475,-.265,11)]
for y,z in sl[1:-1]: rbox((0,y,z+.0024),(2*co(y)[5]-.010,.0165,.0052),.0016,"Trim",32,math.atan2(flat(y+.01)-flat(y-.01),.02))
skin("Trim",[[(x*(co(y)[5]-.012),y,flat(y)+.0012) for x in (-1,1)] for y in np.linspace(-.575,-.490,6)],UPV,50); rbox((0,-.4880,flat(-.488)+.0050),(.070,.008,.006),.002,"InteriorTrim",32,.5)
# selector plate
plate_("Trim",-.236,-.018,.0960,.0730,-.003,.0040); plate_("InteriorTrim",-.2300,-.0240,.0915,.0690,.0030,.0046); plate_("Trim",-.2270,-.0270,.0890,.0668,.0040,.0056)
b0=flat(-.12)+.0056
for i,y in enumerate((-.200,-.175,-.150,-.125)): rbox((-.0660 if i<4 else 0,y,b0+.0016),(.026,.018,.0040),.0015,"Interior"); 
for i in range(4): rbox((.0660-.004*i*.6,-.075+.014*i-.02,b0+.0014),(.018,.010,.0036),.0012,"Interior")
rbox((.0650,-.1900,b0+.0018),(.028,.030,.0044),.002,"InteriorTrim"); skin("Accents",[[(.0650+x,-.1900+y,b0+.0043) for x in (-.007,.007)] for y in (-.0015,.0015)],UPV,60)
add_bm("InteriorTrim",lathe((-.0300,-.0760,b0),(0,0,1),[(.0255,-.001),(.0255,.0030),(.0235,.0040)],32),False,40); add_bm("Trim",lathe((-.0300,-.0760,b0),(0,0,1),[(.0215,.003),(.0205,.0200),(.0195,.0215)],32),False,40); add_bm("Chrome",lathe((-.0300,-.0760,b0),(0,0,1),[(.0200,.0195),(.0200,.0215),(.0180,.0228),(.0165,.0228)],32),False,40); add_bm("Trim",lathe((-.0300,-.0760,b0),(0,0,1),[(.0170,.0226),(.0001,.0232)],32),False,60)
tag('shifter'); sx,sy=.0230,-.1560
add_bm("Trim",loft([[(sx+w*math.cos(a),sy+l*math.sin(a),b0+h) for a in np.linspace(0,2*pi,20,False)] for h,w,l in ((-.001,.022,.030),(.003,.020,.028),(.008,.013,.018),(.030,.0085,.011))],True,False),False,50)
SH=[(.026,.0090,.0115,.000),(.040,.0125,.0165,.002),(.056,.0170,.0225,.006),(.072,.0190,.0265,.011),(.084,.0180,.0255,.014),(.092,.0140,.0200,.016),(.0955,.0070,.0110,.017)]
add_bm("Interior",loft([[(sx+w*math.copysign(abs(math.cos(a))**.8,math.cos(a)),sy+o+l*math.copysign(abs(math.sin(a))**.8,math.sin(a)),b0+h) for a in np.linspace(0,2*pi,22,False)] for h,w,l,o in SH]),False,58)
rbox((sx,sy+.0100,b0+.0940),(.013,.020,.0040),.0015,"InteriorTrim"); rbox((sx+.0178,sy+.006,b0+.066),(.0050,.018,.012),.002,"InteriorTrim")
tag('console')
# armrest: two padded lids
AZ=lambda y:float(np.interp(y,[.012,.030,.060,.215,.330,.385,.402,.410],[.652,.664,.671,.6845,.6875,.6860,.6780,.6640]))
for s in (1,-1):
    R=[]
    for y in np.r_[.012,.018,.030,.060,np.linspace(.10,.36,6),.385,.398,.408]:
        z=AZ(y); w=float(np.interp(y,[.012,.03,.38,.408],[.078,.0835,.0835,.078])); R.append([(s*x,y,q) for x,q in ((.0012,.6405),(.0012,z-.004),(.0050,z),(.040,z+.0015),(w-.012,z-.0010),(w-.002,z-.0090),(w,z-.020),(w,.6405))])
    add_bm("Interior",loft(R),False,48); skin("InteriorTrim",[[(s*(.0700+e),y,AZ(y)+.0007) for e in (-.0010,.0010)] for y in np.linspace(.040,.375,9)],UPV,60)
rbox((0,.0080,.6500),(.050,.010,.010),.003,"InteriorTrim")
# back end: two small vents, climate strip, sockets
be=lambda x,z,d:(x,.4320+d,z)
def bplate(part,x0,x1,z0,z1,d0,d1,r=.006): Q=rcorner([(x0,z0),(x1,z0),(x1,z1),(x0,z1)],r,3); add_bm(part,loft([[be(x,z,d0) for x,z in Q],[be(x,z,d1) for x,z in Q]]),False,30)
bplate("Trim",-.074,.074,.430,.606,-.002,.004,.010)
for s in (1,-1):
    a,b=sorted((s*.008,s*.066)); bplate("InteriorTrim",a,b,.552,.598,.003,.0062); bplate("Trim",a+.004,b-.004,.556,.594,.005,.0070,.004); [bplate("Interior",a+.006,b-.006,z,z+.005,.0065,.0092,.001) for z in (.562,.573,.584)]
    bplate("Interior",min(s*.010,s*.030),max(s*.010,s*.030),.452,.462,.003,.0062,.002)
bplate("Screens",-.040,.040,.512,.538,.003,.0056,.003); [bplate("InteriorTrim",x-.006,x+.006,.520,.530,.003,.0070,.002) for x in (-.055,.055)]
