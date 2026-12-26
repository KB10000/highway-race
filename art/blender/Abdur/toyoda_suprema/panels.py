# Toyoda Suprema R91: every outside panel: name -> (part, chart, mask, options). Cut lines follow the shut lines of the real car.
def grid(s): return np.meshgrid(s.u,s.v)
def cut(u,pts): x,y=zip(*pts); return np.interp(u,x,y)
DITCH_O=[(.05,.6825),(.15,.705),(.40,.735),(.65,.750),(1.025,.745),(2.2,.745)]
DITCH_I=[(.05,.6875),(.15,.715),(.40,.760),(.65,.7775),(1.025,.7825),(2.2,.7825)]
QB=[(1.40,-.052),(1.45,-.045),(1.8375,.005),(2.2,.03)]
RB=[(.1875,.9875),(.375,.9625),(.475,.945),(.55,.9375),(.705,.875),(.825,.80)]   # v -> u in the rear chart
def sh(s): return s.mask("shell","pmisc")
def fender(s): U,V=grid(s); return sh(s)&(U<-.482)&(V<.2)
def sill(s): U,V=grid(s); return s.mask("shell")&(U>-.482)&(U<1.0)&(V<-.122)
def quarter(s): U,V=grid(s); return s.mask("shell","pmisc")&(U>.04)&(U<2.0)&(V<np.where(U<1.03,cut(U,DITCH_O),.95))&(V>np.where(U<1.38,-.122,cut(U,QB)))&(U<1.922)
def qfill(s):
    U,V=grid(s); return (np.abs(V-cut(U,QB))<.012)&(U>1.38)|(np.abs(V-cut(U,DITCH_O))<.010)&(U<1.03)|(np.abs(V+.122)<.012)&(U<1.2)|dil(s.mask("pmisc"),3)
def rline(s): U,V=grid(s); return U-cut(V,RB)
def rtop(s): U,V=grid(s); return V<cut(U,[(0,1.0),(.80,1.0),(.8001,.712),(.875,.705),(1.2875,.65),(1.45,.63)])
def bumR(s): return s.mask("shell","pmisc","badge","plate")&(rline(s)<0)&(grid(s)[1]<np.where(grid(s)[0]<.60,.835,.735))
def bumS(s): return s.mask("shell","pmisc")&(rline(s)>0)&rtop(s)
def roofm(s): U,V=grid(s); return s.mask("shell")&(V>-.08)&(V<1.1)&(U<cut(V,[(-.08,.575),(.05,.561),(.40,.516),(1.10,.452)]))
def ball(s): U,V=grid(s); return (U-.292)**2+(V-.397)**2<.030**2
def handle(s): return dil(s.mask("handle","black266"),16)
def doorall(s): return s.mask("door","handle")|dil(s.mask("handle","black266"),8)&~s.mask("shell")
exec(open(D+"/crease.py").read())
S_=dict(line=2500)
PANELS=dict(
 hood=("Body","over",lambda s:s.mask("hood"),dict(gap=.0017,flange=.018,line=2500,sym=True,edge=3,maxt=5200,err=.0021,fill=lambda s:dil(s.mask("hoodvent"),2))),
 fender=("Body","side",fender,dict(gap=.0017,flange=.016,line=2500,edge=3,steep=1.8)),
 door=("Body","side",lambda s:doorall(s)&(ledge(s)>-.0017)&(shoulder(s)<.0017),dict(flange=.022,line=2500,edge=3,err=.0026,maxt=5600,minh=6000,fill=lambda s:handle(s)|(dil(s.mask("shell","pmisc","bmisc"),3)&(grid(s)[0]<-.10)&(grid(s)[0]>-.30)&(grid(s)[1]<-.2)))),
 door_L=("Body","side",lambda s:doorall(s)&(ledge(s)<.0017),dict(flange=.004,line=2500,edge=3,err=.0026,maxt=5600,minh=6000,fill=lambda s:handle(s)|(dil(s.mask("shell","pmisc","bmisc"),3)&(grid(s)[0]<-.10)&(grid(s)[0]>-.30)&(grid(s)[1]<-.2)))),
 door_T=("Body","side",lambda s:doorall(s)&(shoulder(s)>-.0017),dict(flange=.004,line=2500,edge=3,err=.0026,maxt=5600,minh=6000,fill=lambda s:handle(s)|(dil(s.mask("shell","pmisc","bmisc"),3)&(grid(s)[0]<-.10)&(grid(s)[0]>-.30)&(grid(s)[1]<-.2)))),
 sill=("Body","side",sill,dict(gap=.0017,line=2500,edge=2,minc=200,steep=2.5)),
 quarter=("Body","side",quarter,dict(gap=.0017,flange=.011,err=.0034,line=2500,edge=3,maxt=5200,steep=1.8,open=3,fill=qfill)),
 roof=("Body","top",roofm,dict(gap=.0017,line=2500,sym=True,edge=3)),
 bumper_F=("Body","front",lambda s:s.mask("bumper","badge")&(grid(s)[1]<.76),dict(gap=.0017,line=1500,sym=True,edge=2,maxt=5600,err=.0020,steep=2.4,minc=300,fill=lambda s:dil(s.mask("badge"),5)|ball(s))),
 bumper_R=("Body","rear",bumR,dict(gap=.0017,line=1500,sym=True,edge=3,maxt=4200,err=.0021,fill=lambda s:dil(s.mask("badge"),12))),
 bumper_S=("Body","rear",bumS,dict(gap=.0017,line=1500,edge=3,fill=lambda s:np.abs(rline(s))<.012)),
 duck=("Body","trunk",lambda s:s.mask("duck","badge")&(grid(s)[1]>.10),dict(gap=.0017,line=1500,sym=True,edge=2,maxt=3200,err=.0020,fill=lambda s:dil(s.mask("badge"),5))),
 lamp_F=("Headlights","front",lambda s:s.mask("lensF")&(grid(s)[1]>.45),dict(gap=-.0015,line=2500,err=.0015)),
 lamp_R=("TailLens","rear",lambda s:s.mask("lensR")&(grid(s)[1]>.60)&(grid(s)[0]<1.0),dict(line=2500,err=.0015)),
 windshield=("Glass","top",lambda s:s.mask("glass")&(grid(s)[1]<.15)&(grid(s)[0]<np.where(grid(s)[1]>-.2,.60,.66)),dict(line=1500,sym=True,err=.002,close=3,minh=9000)),
 wborder=("Trim","top",lambda s:s.mask("surr","base176")&(grid(s)[1]<.15)&(grid(s)[0]<.70),dict(line=1500,sym=True,err=.002,close=4,gap=.0004,minc=900,flange=.006)),
 hatch=("Glass","top",lambda s:s.mask("glass","base98")&(grid(s)[1]>1.1)&(grid(s)[1]<1.95),dict(line=1500,sym=True,err=.002,close=3,minh=9000)),
 hborder=("Trim","top",lambda s:s.mask("black2447")&(grid(s)[1]>.9)&(grid(s)[1]<1.95),dict(line=1500,sym=True,err=.002,close=3,gap=.0004,flange=.006)),
 ditch=("Trim","side",lambda s:s.mask("shell")&(grid(s)[0]>.05)&(grid(s)[0]<1.02)&(grid(s)[1]>cut(grid(s)[0],DITCH_O)-.003)&(grid(s)[1]<cut(grid(s)[0],DITCH_I)+.003),dict(line=2500,err=.002,close=1,edge=1,minc=100,gap=.0,flange=.008,lift=-.003)),
 glass_D=("Glass","side",lambda s:s.mask("glass")&(grid(s)[0]>-.25)&(grid(s)[0]<.82)&(grid(s)[1]>.1)&(grid(s)[1]<.62),dict(line=1500,err=.002,gap=-.0120,lift=-.0040,flange=0)),
 glass_Q=("Glass","side",lambda s:s.mask("glass")&(grid(s)[0]>.80)&(grid(s)[0]<1.10)&(grid(s)[1]>.2)&(grid(s)[1]<.60),dict(line=1500,err=.002,gap=-.0120,lift=-.0040,flange=0)),
 pillar=("Trim","side",lambda s:~s.mask("glass")&s.mask("black5233","surr")&(grid(s)[0]>-.55)&(grid(s)[0]<1.12)&(grid(s)[1]>.15)&~(s.mask("surr")&(grid(s)[0]<.7)),dict(line=1500,err=.0026,flange=.005,close=2,minc=150,minh=700,edge=1,gap=.0004,fill=lambda s:(grid(s)[0]>-.34)&(grid(s)[0]<-.14)&(grid(s)[1]<.30))),
 #blade_S=("Carbon","side",lambda s:s.mask("carbon")&(grid(s)[0]>-.9)&(grid(s)[0]<1.0),dict(line=600,err=.0015,edge=1,minc=100)),
 #canard_F=("Carbon","front",lambda s:s.mask("carbon"),dict(line=600,err=.0015,edge=1,minc=100,maxt=1800)),
 #blade_R=("Carbon","rear",lambda s:s.mask("carbon"),dict(line=600,err=.0015,edge=1,minc=100)),
 #diffuser=("Trim","rear",lambda s:s.mask("black3486"),dict(line=400,sym=True,err=.002,edge=1,maxt=3000,close=3,minh=4000,fill=lambda s:s.mask("lensR","grille","black907","black266","bmisc","black433","glass","lensF","lsmall"))),
 #wing=("Carbon","trunk",lambda s:s.mask("wingc"),dict(line=2500,sym=True,err=.0015,edge=1,minc=100,flange=.010)),
 mark_F=("Amber","side",lambda s:s.mask("lensO")&(grid(s)[0]<-1.4),dict(line=400,err=.0015,edge=0,minc=40,flange=.004)),
 mark_R=("TailLens","side",lambda s:s.mask("lensR")&(grid(s)[0]<1.70)&(grid(s)[0]>1.4),dict(line=400,err=.0015,edge=0,minc=40,flange=.004)),
 vent_H=("Trim","side",lambda s:s.mask("hoodvent"),dict(line=400,err=.0015,edge=1,minc=60,flange=.004)),
 vent_F=("Trim","front",lambda s:s.mask("grille")&(grid(s)[0]>.9)&(grid(s)[1]>.38),dict(line=400,err=.002,edge=0,minc=40,flange=.004)),
 #intake=("GrilleMesh","front",lambda s:s.mask("grille","black553","black740","bmisc","lensF","lensO","glass")&(grid(s)[1]>.17)&(grid(s)[1]<.46)&(grid(s)[0]<.86),dict(line=400,sym=True,err=.0025,edge=1,close=3,minc=200,maxt=1800,flange=.004)),
)
FIELDS=dict(pillar=(["pillar"],dict(lu=900,lv=900,thr=.006,edge=3,steep=1.2,nrm=dict(lu=9000,lv=9000,thr=.02))),
 door=(["door"],dict(lu=300,lv=60,thr=.004,edge=2,steep=4,nrm=dict(lu=60000,lv=7000,thr=.035))),
 door_L=(["door_L"],dict(lu=300,lv=60,thr=.004,edge=2,steep=4,nrm=dict(lu=60000,lv=7000,thr=.035))),
 door_T=(["door_T"],dict(lu=300,lv=60,thr=.004,edge=2,steep=4,nrm=dict(lu=24000,lv=1400,thr=.012))),
 side=(["fender","sill","quarter"],dict(lu=300,lv=60,thr=.004,edge=3,steep=4,nrm=dict(lu=60000,lv=7000,thr=.035))),
 hood=(["hood"],dict(sym=True,lu=200,lv=200,thr=.004,edge=3,steep=4,nrm=dict(lu=4000,lv=4000,thr=.008))),
 roof=(["roof"],dict(sym=True,lu=1500,lv=1500,nrm=dict(lu=10000,lv=10000,thr=.01))),
 duck=(["duck"],dict(sym=True,lu=300,lv=40,thr=.003,edge=2,steep=4,nrm=dict(lu=6000,lv=400,thr=.010))),
 bumper_F=(["bumper_F"],dict(sym=True,lu=120,lv=40,thr=.004,edge=2,steep=3.5,nrm=dict(lu=7000,lv=1400,thr=.016))),
 bumper_R=(["bumper_R","bumper_S"],dict(sym=True,lu=150,lv=60,thr=.004,edge=3,steep=3.5,nrm=dict(lu=7000,lv=1600,thr=.014))))
for _k,(_p,_c,_m,_o) in PANELS.items(): _o.setdefault("err",.0022); _o.setdefault("maxt",3200)
JOBS=dict(a=["fender","sill","quarter"],b=["bumper_F"],c=["door","door_L","door_T"],d=["hood"],e=["roof","duck","windshield","wborder"],f=["=bumper_R","bumper_R","bumper_S","lamp_F","lamp_R"],g=["hatch","hborder","ditch","glass_D","glass_Q"],h=["pillar","mark_F","mark_R","vent_H","vent_F"])
def creases(s): s.CM=np.zeros(s.L.shape,bool); s.CL=[]
# ---- bumpers: middle part seen straight from the front / back (shows the corner vents), flanks from the round charts
CRF=[(.2775,.8293),(.285,.857),(.305,.8907),(.3575,.9334),(.415,.9827),(.4675,1.0194),(.52,1.0541),(.575,1.0874),(.6225,1.1186),(.6475,1.1381),(.70,1.18)]
def urf(s): x,y,z=wp(s); return .9*np.arctan2(x,-(y+1.35))
def urr(s): x,y,z=wp(s); return .9*np.arctan2(x,y-1.30)
def bumF(s): U,V=grid(s); return s.mask("bumper","badge")&(urf(s)<cut(V,CRF))&(V<.76)&~((V<.205)&(U>.60))
def bumK(s): U,V=grid(s); return s.mask("bumper")&(U>cut(V,CRF))&(V<.72)&(V>.19)
def bumR0(s): U,V=grid(s); return s.mask("shell","pmisc","badge","plate")&(urr(s)-cut(V,RB)<0)&(V<np.where(U<.60,.835,.735))
PANELS["bumper_F"]=("Body","fr0",bumF,dict(gap=.0017,line=1500,sym=True,edge=2,maxt=6400,err=.0016,steep=3.2,minc=600,fill=lambda s:dil(s.mask("badge"),5)|(((grid(s)[0]-.249)**2+(grid(s)[1]-.402)**2)<.030**2)|dil(s.mask("lensF")&(grid(s)[1]<.45)|s.mask("pmisc","bmisc"),1)&False))
PANELS["bumper_K"]=("Body","front",bumK,dict(gap=.0017,line=1500,edge=2,maxt=2600,err=.0016,steep=2.4,minc=600))
PANELS["bumper_R"]=("Body","re0",bumR0,dict(gap=.0017,line=1500,sym=True,edge=3,maxt=5200,err=.0016,steep=3.2,minc=600,fill=lambda s:dil(s.mask("badge"),12)))
FIELDS["bumper_F"]=(["bumper_F"],dict(sym=True,lu=120,lv=40,thr=.004,edge=2,steep=3.5,nrm=dict(lu=5000,lv=1400,thr=.016)))
FIELDS["bumper_K"]=(["bumper_K"],dict(lu=120,lv=40,thr=.004,edge=2,steep=3.5,nrm=dict(lu=5000,lv=1400,thr=.016)))
FIELDS["bumper_R"]=(["bumper_R"],dict(sym=True,lu=150,lv=60,thr=.004,edge=3,steep=3.5,nrm=dict(lu=5000,lv=1600,thr=.014)))
FIELDS["bumper_S"]=(["bumper_S"],dict(lu=150,lv=60,thr=.004,edge=3,steep=3.5,nrm=dict(lu=7000,lv=1600,thr=.014)))
for _k,_e in dict(fender=.0014,sill=.0014,quarter=.0018,roof=.0013,hood=.0015,duck=.0014,door=.0016,door_L=.0016,door_T=.0015,bumper_S=.0014).items(): PANELS[_k][3]["err"]=_e; PANELS[_k][3]["maxt"]=5200
PANELS.pop("vent_F")
JOBS=dict(a=["=side","fender","sill","quarter"],b=["bumper_F"],c=["door","door_L","door_T"],d=["hood"],e=["roof","duck","windshield","wborder"],f=["bumper_K","bumper_S","lamp_F","lamp_R"],g=["hatch","hborder","ditch","glass_D","glass_Q"],h=["pillar","mark_F","mark_R","vent_H"],i=["bumper_R"])
for _k in ("bumper_F","bumper_R"):
    PANELS[_k][3].update(steep=12,edge=1); FIELDS[_k][1].update(steep=12,edge=1,thr=.008,lu=60,lv=30)
PANELS["bumper_F"][3]["fill"]=lambda s:dil(s.mask("badge"),5)|(((grid(s)[0]-.249)**2+(grid(s)[1]-.402)**2)<.030**2)
JOBS=dict(a=["=side","fender","sill","quarter"],b=["=bumper_F","bumper_F"],c=["=door","door","=door_L","door_L"],c2=["=door_T","door_T"],d=["=hood","hood"],e=["=roof","roof","=duck","duck","windshield","wborder"],f=["=bumper_K","bumper_K","=bumper_S","bumper_S","lamp_F","lamp_R"],g=["hatch","hborder","ditch","glass_D","glass_Q"],h=["=pillar","pillar","mark_F","mark_R","vent_H"],i=["=bumper_R","bumper_R"])
def mx(a,k):
    b=np.nan_to_num(a,nan=-9.); 
    for d in ((1,0),(-1,0),(0,1),(0,-1)):
        for q in range(1,k+1): b=np.maximum(b,shift(np.nan_to_num(a,nan=-9.),d[0]*q,d[1]*q,-9.))
    return b
_bF=bumF; _bR=bumR0
def bumF2(s):   # the wall that runs back into the intake is not skin
    m=_bF(s); U,V=grid(s); w=dil(s.mask("grille","black553","black740","black5233"),7)&(mx(s.r,5)-s.r>.007)&(U>.55)&(V<.46)&(V>.2); return m&~w
def cornerfill(s): U,V=grid(s); return s.mask("carbon")&(U>.70)&(V>.19)&(V<.42)&(urr(s)-cut(V,RB)<.004)
PANELS["bumper_F"]=("Body","fr0",bumF2,PANELS["bumper_F"][3])
PANELS["bumper_R"]=("Body","re0",lambda s:_bR(s)|cornerfill(s),dict(PANELS["bumper_R"][3],fill=lambda s:dil(s.mask("badge"),12)|dil(cornerfill(s),3)))
def tipm(s): x,y,z=wp(s); U,V=grid(s); return s.mask("shell")&(y>1.9235)&(V>.755)&(V<.93)&(urr(s)-cut(V,RB)<9)&(x>.40)
PANELS["tip"]=("Body","corr",tipm,dict(gap=.0008,line=1500,edge=2,maxt=900,err=.0010,steep=6,minc=40,minh=20,flange=.010))
PANELS["lamp_R"]=("TailLens","corr",lambda s:s.mask("lensR")&(grid(s)[1]>.60)&(wp(s)[1]>1.80),dict(line=2500,err=.0011,maxt=2600,edge=2))
PANELS["lamp_F"][3].update(err=.0011,maxt=2600)
PANELS.pop("vent_H")
JOBS["h"]=["=pillar","pillar","mark_F","mark_R"]; JOBS["f2"]=["tip"]
def inpoly(s,P):
    U,V=grid(s); c=np.zeros(U.shape,bool); n=len(P)
    for i in range(n):
        (x0,y0),(x1,y1)=P[i],P[(i+1)%n]
        if y0!=y1: c^=((V>=min(y0,y1))&(V<max(y0,y1)))&(U<x0+(V-y0)/(y1-y0)*(x1-x0))
    return c
def bumF2(s):
    m=_bF(s); U,V=grid(s); w=dil(s.mask("grille","black553","black740","black5233"),7)&(mx(s.r,5)-s.r>.007)&(U>.60)&(U<.735)&(V<.425)&(V>.238); return m&~w
PANELS["bumper_F"]=("Body","fr0",bumF2,PANELS["bumper_F"][3])
XSB=[(.170,.803),(.195,.807),(.27,.819),(.325,.825),(.342,.826),(.369,.823),(.472,.823),(.548,.821),(.569,.817),(.636,.802),(.690,.785)]
def bumRm(s): U,V=grid(s); return (_bR(s)&((V>.69)|(U<cut(V,XSB))))|((V<.44)&(V>cut(U,[(0,1),(.7575,1),(.758,.205),(.95,.205)]))&(U<cut(V,XSB)-.001))
PANELS["bumper_R"]=("Body","re0",bumRm,dict(PANELS["bumper_R"][3],fill=lambda s:dil(s.mask("badge"),12)|dil(s.mask("carbon")&(grid(s)[1]<.45),4)&(grid(s)[0]>.70)))
TIP3=[(.786,1.831,.706),(.759,1.854,.759),(.74,1.869,.785),(.715,1.886,.808),(.675,1.91,.825),(.663,1.916,.83),(.654,1.919,.836),(.644,1.92,.842),(.606,1.917,.852),(.587,1.925,.852),(.584,1.937,.845),(.574,1.947,.821),(.541,1.959,.820),(.60,1.99,.76),(.74,1.88,.700)]
PANELS["tip"]=("Body","corr",lambda s:s.mask("shell","duck","bmisc","black907")&inpoly(s,[(x-.22*(y-1),z) for x,y,z in TIP3]),dict(gap=.0008,line=1500,edge=1,maxt=900,err=.0010,steep=9,minc=30,minh=20,flange=.010))
PANELS["lamp_F"]=("LampCover",)+PANELS["lamp_F"][1:]
PANELS["diffuser"]=("Trim","re0",lambda s:s.mask("black3486","black907")&(grid(s)[1]>.17)&(grid(s)[0]<.80),dict(line=400,sym=True,err=.0016,edge=1,maxt=6000,close=3,minh=6000,minc=400,flange=.012,fill=lambda s:s.mask("lensR","grille","black266","bmisc","black433","glass","lensF","lsmall","black907")&(grid(s)[1]<.50)))
JOBS["dif"]=["diffuser"]
EC=(.5225,.309)
def difm(s): U,V=grid(s); return (s.mask("black3486","black907","lensR","grille","black266","bmisc","black433","glass","lensF","lsmall")&(U<.80)&(V<.50)&(V>cut(U,[(0,.232),(.10,.232),(.20,.262),(.36,.262),(.56,.225),(.60,.215),(.80,.215)])))&~(np.hypot(U-EC[0],V-EC[1])<.056)
def diff(s): U,V=grid(s); return ((np.abs(U-.352)<.040)&(V<.40))|((U<.105)&(V<.425)&(V>.265))|(s.mask("lensR","grille","black266","bmisc","black433","glass","lensF","lsmall","black907")&(V<.50))|(np.hypot(U-EC[0],V-EC[1])<.075)
PANELS["diffuser"]=("Trim","re0",difm,dict(line=400,sym=True,err=.0015,edge=1,maxt=5000,close=3,minh=500,minc=400,flange=.012,fill=diff))
FIELDS["diffuser"]=(["diffuser"],dict(sym=True,lu=30,lv=12,thr=.006,edge=1,steep=9,nrm=dict(lu=1200,lv=300,thr=.014)))
JOBS["dif"]=["=diffuser","diffuser"]
