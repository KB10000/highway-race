#================================================================ REAR BENCH: three places, fold-down centre part, pressed seams
tag('bench')
def rc_(z): return ip(z,[(.46,1.030),(.56,1.062),(.70,1.118),(.82,1.182),(.925,1.248),(1.025,1.312),(1.045,1.330),(1.056,1.352)])
def wb_(z): return ip(z,[(.700,.583),(.790,.650),(1.0,.640),(1.056,.625)])
BX=[(0,-.010),(.086,-.008),(.094,.004),(.112,.005),(.150,.002),(.163,-.008),(.186,.010),(.300,.014),(.420,.010),(.450,-.012),(.540,-.024),(.575,-.016)]
def rrow(z): f=ip(z,[(.98,1),(1.056,.1)]); w=wb_(z); P=[(min(x,w-.004*(12-i)),rc_(z)+d*f) for i,(x,d) in enumerate(BX)]; return P+[(w,rc_(z)+.022*f)]
R=[]
for z in (.440,.50,.56,.63,.70,.745,.79,.85,.91,.965,1.005,1.030,1.045,1.056): P=rrow(z); w=P[-1][0]; R.append([(-x,y,z) for x,y in P[:0:-1]]+[(x,y,z) for x,y in P]+[(w,1.410,z-.003),(-w,1.410,z-.003)])
add_bm("Seats",loft(R),False,40)
def rface(x,z,l): P=rrow(z); return (x,float(np.interp(abs(x),[p[0] for p in P],[p[1] for p in P]))-l*.88,z+l*.48)
CX=[(0,.012),(.125,.010),(.142,.002),(.156,-.006),(.180,.002),(.320,-.006),(.450,.002),(.485,.009),(.560,.006)]
CY=[(.632,.470),(.637,.515),(.652,.546),(.688,.563),(.76,.561),(.84,.552),(.92,.545),(1.00,.538),(1.09,.533)]
wc_=lambda y:ip(y,[(.90,.650),(.965,.584)])
def rcz(x,y): return ip(abs(x),CX+[(wc_(y),-.022)])*ip(y,[(.637,.3),(.70,1)])+ip(y,CY)
R=[]
for y,_ in CY: w=wc_(y); f=[(x,rcz(x,y)) for x,_ in CX]+[(w,rcz(w,y))]; R.append([(-x,y,z) for x,z in f[:0:-1]]+[(x,y,z) for x,z in f]+[(w,y,.3000),(-w,y,.3000)])
add_bm("Seats",loft(R),False,42)
VL=lambda x,z0,z1,l=.0013,w=.0010:skin("InteriorTrim",[[rface(x+e,z,l) for e in (-w,w)] for z in np.linspace(z0,z1,8)],FO,60)
HL=lambda xa,xb,z,l=.0013,w=.0010:skin("InteriorTrim",[[rface(x,z+e,l) for x in np.linspace(xa,xb,6)] for e in (-w,w)],FO,60)
for s in (1,-1):
    VL(s*.174,.57,1.02); VL(s*.436,.57,1.02); HL(s*.176,s*.434,.900)
    for x in (.240,.305,.370): VL(s*x,.57,.895,.0012,.0009)
    skin("InteriorTrim",[[(s*(.168+e),y,rcz(.168+e,y)+.0012) for e in (-.0012,.0012)] for y in (.655,.70,.76,.82,.90,.98,1.04)],UPV,60)
    for y in (.76,.84,.92): skin("InteriorTrim",[[(s*x,y+e,rcz(x,y)+.0012) for x in (.172,.25,.32,.39,.45)] for e in (-.0009,.0009)],UPV,60)
    rbox((s*.200,1.032,.5640),(.022,.014,.050),.003,"Trim",32,-.35); rbox((s*.200,1.0215,.5890),(.014,.0060,.0050),0,"Accents",32,-.35)
    for x in (.255,.355): skin("Shadow",[[rface(s*x+e,z,.0014) for e in (-.018,.018)] for z in (.572,.582)],FO,60)
# centre part that folds down as an armrest: raised pad, strap at the top
R=[[rface(x*k,z0+(z1-z0)*t,l) for x,t in [(-.080,0),(.080,0),(.080,.25),(.080,.5),(.080,.75),(.080,1),(-.080,1),(-.080,.75),(-.080,.5),(-.080,.25)]] for k,l,z0,z1 in ((1,.001,.615,.985),(1,.0085,.615,.985),(.95,.0125,.622,.978))]
add_bm("Seats",loft(R,False,False),False,40); skin("Seats",[[rface(x*.95,.622+.356*t,.0125) for x in (-.080,-.027,.027,.080)] for t in np.linspace(0,1,8)],FO,60)
HL(-.070,.070,.930,.0138); rbox(rface(0,.968,.0150),(.050,.004,.012),.001,"InteriorTrim",32,-.55)
for x,z0,z1,w in ((.350,1.084,1.196,.104),(-.350,1.084,1.196,.104),(0,1.078,1.170,.092)): head_(x,z0,z1,w,1.385,.036)
for s in (1,-1): skin("Trim",[[rface(s*(x+e),z,.0045) for e in (-.022,.022)] for x,z in ((.560,1.030),(.556,.95),(.552,.86),(.545,.78),(.530,.70),(.520,.62),(.515,.56))],FO,50); rbox(rface(s*.528,.690,.0100),(.054,.0060,.024),.002,"InteriorTrim",32,-.45)
