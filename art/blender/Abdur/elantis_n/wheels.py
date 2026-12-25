# rims, tyres, brakes, calipers. Wheels stand upright (no camber) so they can roll. Runs inside asm.py after details.py
BEVEL_RIM=True; WXC=.780; WX=((-1.36,.327),(1.36,.327)); RT=.327
_rim=pickle.load(open(W+"/rim.pkl","rb"))
for wi,(wy,cz) in enumerate(WX):
    c=(WXC,wy,cz); X=(1,0,0)
    tp=[(.2545,.108),(.262,.1195),(.2715,.1285),(.2790,.1294),(.2805,.1306),(.2835,.1306),(.2850,.1294),(.308,.1265),(.3185,.1185),(.3245,.106),(.3268,.090),(.3270,.0470),(.3215,.0445),(.3215,.0405),(.3270,.0380),(.3270,.0050),(.3215,.0025),(.3215,-.0025),(.3270,-.0050),(.3270,-.0380),(.3215,-.0405),(.3215,-.0445),(.3270,-.0470),(.3268,-.090),(.3245,-.106),(.3185,-.1185),(.308,-.1265),(.290,-.129),(.2715,-.1285),(.258,-.115)]
    add_bm("Wheels",lathe(c,X,tp,52),True,50)
    rv,rf=np.array(_rim["v"]),_rim["f"]
    for k in range(5):
        a=2*pi*k/5+(pi if wi else 0); cs,sn=math.cos(a),math.sin(a); R_=lambda q:np.stack([q[:,0],q[:,1]*cs-q[:,2]*sn,q[:,1]*sn+q[:,2]*cs],1)
        bm=BM(); vs=[bm.verts.new(q) for q in R_(rv)+[WXC,wy,cz]]; [bm.faces.new([vs[i] for i in f]) for f in rf]; bmesh.ops.bevel(bm,geom=[e for e in bm.edges if len(e.link_faces)==2 and e.calc_face_angle(0)>.6 and e.calc_length()>.012],offset=.0011,segments=1,affect="EDGES",clamp_overlap=True) if BEVEL_RIM else None; add_bm("Rims",bm,True,28)
        ly,lz=wy-.0585*sn,cz+.0585*cs; add_bm("Rims",lathe((WXC,ly,lz),X,[(.0088,.105),(.0088,.1200),(.0062,.1222)],6,False,True),True,30)
        add_bm("Wheels",lathe((WXC,ly,lz),X,[(.0140,.106),(.0136,.1172),(.0092,.1166)],12),True,30)
    add_bm("Rims",lathe(c,X,[(.0312,.078),(.0312,.1010),(.0290,.1030),(.0,.1040)][:3]+[(.012,.1040)],20,False,True),True,35)   # plain cap, no badge
    add_bm("Rims",lathe(c,X,[(.2560,.1120),(.2550,.1240),(.2526,.1255),(.2440,.1180),(.2340,.1085),(.2220,.086),(.2215,.074),(.2300,.050),(.2360,-.02),(.2400,-.10),(.2560,-.116)],52),True,40)   # lip and barrel
    add_bm("Rims",lathe(c,X,[(.079,.010),(.079,.058),(.070,.066),(.030,.068)],20,False,True),True,35)   # hub behind the arms
    rd=.180 if wi==0 else .157; add_bm("Brakes",lathe(c,X,[(.080,.030),(rd,.030),(rd+.001,.028),(rd+.001,.006),(rd,.004),(.080,.004)],44),True,35)
    for i in range(30):   # drilled disc
        a=2*pi*i/30; q=.118+.0165*(i%3) if wi==0 else .104+.014*(i%3); o=Vector((c[0]+.0304,wy+q*math.cos(a),cz+q*math.sin(a))); add_bm('Wheels',lathe(tuple(o),X,[(.0036,0)],6,False,True),True,60)
    a=math.radians(198); add_bm('InteriorTrim' if False else 'Brakes',lathe((c[0]+.066,wy+.2255*math.cos(a),cz+.2255*math.sin(a)),(1,-.35*math.cos(a),-.35*math.sin(a)),[(.0042,-.004),(.0042,.018),(.0050,.0185),(.0050,.0260),(.0030,.0275)],8,False,True),True,40)   # valve
    # caliper: a shaped block that straddles the disc, behind the front axle and ahead of the rear one
    ca,sp,r0,r1=(math.radians(168),math.radians(35),.121,.203) if wi==0 else (math.radians(18),math.radians(31),.108,.187); RR=[]
    for t,e,xo in ((-1,.55,.052),(-.93,.80,.062),(-.70,.97,.071),(-.40,1,.074),(-.34,.93,.066),(-.10,.93,.066),(-.04,1,.074),(.45,1,.074),(.72,.95,.070),(.93,.78,.062),(1,.55,.052)):
        a=ca+t*sp; er=Vector((0,math.cos(a),math.sin(a))); O=Vector(c); top=max(rd+.006,r0+(r1-r0)*e); rb=r0+(1-e)*.018
        RR.append([O+er*q+Vector((x,0,0)) for q,x in ((rb,.036),(rb,xo-.012),(rb+.010,xo),(top-.024,xo),(top-.006,xo-.014),(top,xo-.028),(top,-.012),(top-.010,-.022),(rb,-.022),(rb,.0015),(rd+.0035,.0015),(rd+.0035,.036))])
    add_bm("Calipers",loft(RR),True,30)
    for t in (-.62,.62):   # caliper bolts and bleed nipple
        a=ca+t*sp*.55; rr=(r0+r1)/2-.006; add_bm("Calipers",lathe((c[0]+.0715,wy+rr*math.cos(a),cz+rr*math.sin(a)),X,[(.0085,0),(.0085,.0040),(.0060,.0052)],10,False,True),True,35)
    a=ca+(.80 if wi==0 else -.80)*sp; rr=r1-.020; add_bm("Calipers",lathe((c[0]+.060,wy+rr*math.cos(a),cz+rr*math.sin(a)),X,[(.0036,0),(.0036,.009),(.0024,.012)],8,False,True),True,40)
