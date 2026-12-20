# every outside panel of the 992: name -> (part, chart, mask function, options). Cut lines follow the car's real shut lines.
def grid(s): return np.meshgrid(s.u,s.v)
def cut(u,pts): x,y=zip(*pts); return np.interp(u,x,y)
def wp(s):
    if not hasattr(s,"W"): U,V=grid(s); q=s.pos(U,V,np.nan_to_num(s.r)); s.W=(q[...,0],q[...,1],q[...,2])
    return s.W
def sh(s): return s.mask("shell","pmisc")
FL=[(0,.567),(.42,.567),(.85,.571),(1.06,.581),(1.25,.5875),(1.45,.590)]   # nose/wing seam, front chart
RL=[(0,.80),(1.0625,.783),(1.333,.765),(1.383,.742),(1.45,.735)]           # tail/quarter seam, rear chart
def inF(s): x,y,z=wp(s); u=.9*np.arctan2(x,-(y+1.35)); return (y<-1.36)&(z<cut(u,FL))
def inR(s): x,y,z=wp(s); u=.9*np.arctan2(x,y-1.30); return (y>1.30)&(z<cut(u,RL))
def seamF(s): x,y,z=wp(s); u=.9*np.arctan2(x,-(y+1.35)); return (y<-1.36)&(np.abs(z-cut(u,FL))<.011)&(u>.40)&(u<1.08)
def seamR(s): x,y,z=wp(s); u=.9*np.arctan2(x,y-1.30); return (y>1.30)&(np.abs(z-cut(u,RL))<.011)&(u>1.055)
def fr(s): x,y,z=wp(s); return y<np.where(z<.35,-.68,-.60)
def side(s): return sh(s)&~inF(s)&~inR(s)&(grid(s)[0]>.30)
RAIL=[(-.565,.675),(-.44,.5925),(-.29,.5125),(-.04,.43),(.36,.40),(.71,.4175),(.96,.455),(1.21,.505)]
def daylight(s): U,V=grid(s); return (V>-.60)&(V<1.23)&(U>cut(V,RAIL))&(U<.80)
def pil(s): U,V=grid(s); return daylight(s)&(s.L>=0)&~s.mask("glass","shell","door","roof","handle","black226")
def pm(s): return dil(s.mask("pmisc"),3)
def box(s,a,b,c,d): U,V=grid(s); return (U>=a)&(U<b)&(V>=c)&(V<d)
def scut(s): return s.mask("surr","base*","bmisc","bsmall")
def lowrib(s):
        r=np.where(np.isnan(s.r)|(s.r<.2),0,s.r); m=r.copy()
        for k in (1,2,4,8,12): m=np.max([m]+[shift(m,a,b,0.) for a,b in((0,k),(0,-k))],0)
        return dil((r<m-.0035)&box(s,0,.5,.28,.66),1)
DK_=[(0,.302),(.26,.305),(.40,.320),(.475,.330),(.48,.9),(.9,.9)]
PANELS=dict(
 hood=("Body","over",lambda s:s.mask("hood","badge")&box(s,0,.8,-2.2,-.6),dict(gap=.0017,flange=.018,line=2500,sym=True,edge=3,maxt=4200,err=.0021,fill=lambda s:dil(s.mask("badge"),5))),
 fender=("Body","over",lambda s:(side(s)&fr(s)&(grid(s)[1]<0)|dil(s.mask("lampF"),9)&~s.mask("hood"))&~s.mask("lampF"),dict(gap=.0017,flange=.016,line=2500,edge=3,steep=1.8,err=.0030,maxt=3600,fill=lambda s:pm(s)|seamF(s)|dil(s.mask("lampF"),7))),
 door=("Body","over",lambda s:s.mask("door"),dict(gap=.0017,flange=.020,line=2500,edge=3,maxt=3000,minh=200)),
 handle=("Body","over",lambda s:s.mask("handle"),dict(gap=.0012,flange=.008,line=600,edge=1,minc=60)),
 quarter=("Body","over",lambda s:side(s)&~fr(s),dict(gap=.0017,flange=.012,line=2500,edge=3,maxt=5200,err=.0032,steep=1.8,fill=lambda s:pm(s)|seamR(s))),
 roof=("Body","top",lambda s:s.mask("roof"),dict(gap=.0017,line=2500,sym=True,edge=3)),
 bumper_F=("Body","front",lambda s:sh(s)&inF(s),dict(gap=.0017,line=1500,sym=True,edge=2,maxt=4200,err=.0028,steep=2.4,minc=200,fill=lambda s:pm(s)|seamF(s))),
 bumper_R=("Body","rear",lambda s:(sh(s)|s.mask("plate")|s.mask("bmisc","black*")&box(s,0,.34,.60,.725))&(inR(s)|s.mask("plate")|box(s,0,.34,.45,.70)),dict(gap=.0017,line=1500,sym=True,edge=3,maxt=4600,err=.0030,fill=lambda s:pm(s)|seamR(s)|dil(s.mask("bmisc","black*")&box(s,0,.34,.60,.725),4))),
 deck=("Body","trunk",lambda s:s.mask("deck")&(grid(s)[1]<cut(grid(s)[0],DK_)),dict(gap=.0017,line=1500,sym=True,edge=2,maxt=2000,err=.0020)),
 deck2=("Body","deck",lambda s:s.mask("deck")&(grid(s)[0]>.455)&(grid(s)[1]>np.interp(grid(s)[0],[.45,.50,.60,.66,.72],[.285,.295,.350,.40,.45])),dict(gap=.0,line=1500,edge=2,maxt=160,err=.0040,lift=-.0022,flange=.004)),
 wing=("Body","trunk",lambda s:s.mask("wing"),dict(gap=.0005,line=1500,sym=True,edge=2,maxt=2400,err=.0018,flange=.016)),
 lampB=("Taillights","trunk",lambda s:s.mask("lampB"),dict(gap=.0004,line=1500,sym=True,edge=1,err=.0013,flange=.010,minc=80)),
     brake3=("Taillights","trunk",lambda s:s.mask("brake3"),dict(gap=.0004,line=800,sym=True,edge=0,err=.0015,flange=.008,minc=60,close=1)),
 lampR=("TailLens","trunk",lambda s:s.mask("lampR"),dict(gap=.0004,line=4000,edge=1,err=.0013,flange=.012,minc=80)),
     lback=("Trim","trunk",lambda s:s.mask("lampR"),dict(gap=-.011,line=4000,edge=1,err=.003,flange=.004,minc=80,lift=-.0075)),
 lamp_F=("Headlights","over",lambda s:s.mask("lampF"),dict(gap=-.0010,line=2500,err=.0020,edge=1)),
 marker=("Amber","over",lambda s:s.mask("marker"),dict(line=600,err=.0015,edge=1,minc=40,flange=.004)),
 windshield=("Glass","top",lambda s:s.mask("glass")&(grid(s)[1]<-.1)&(grid(s)[0]<.70)&(grid(s)[0]<np.interp(grid(s)[1],[-.7,-.2],[.70,.60])),dict(line=1500,sym=True,err=.002,close=3,minh=9000)),
 wborder=("Trim","top",lambda s:(grid(s)[1]<-.1)&(grid(s)[0]<np.interp(grid(s)[1],[-.75,-.2],[.75,.60]))&dil(s.mask("surr")|s.mask("bmisc","bsmall")&(grid(s)[1]>np.interp(grid(s)[0],[0,.3,.6],[-.90,-.86,-.74])),1)&~s.mask("glass","shell","hood","roof"),dict(line=1500,sym=True,err=.002,close=4,gap=.0004,minc=900,minh=1200,flange=.006,fill=lambda s:dil(~s.mask("surr"),2)&~s.mask("glass"))),
 cowl=("Trim","top",lambda s:(grid(s)[1]<-.6)&(s.L>=0)&~s.mask("glass","shell","hood","surr","door","badge")&(grid(s)[1]>-1.15)&(grid(s)[1]<np.interp(grid(s)[0],[0,.3,.6,.75],[-.90,-.86,-.74,-.6])),dict(line=1000,sym=True,err=.0028,close=4,gap=.0004,minc=300,minh=900,flange=.006,fill=lambda s:dil(~s.mask("black829"),2))),
 hatch=("Glass","top",lambda s:s.mask("glass")&(grid(s)[1]>.85)&(grid(s)[0]<.52),dict(line=1500,sym=True,err=.002,close=3,minh=9000)),
 hborder=("Trim","top",lambda s:s.mask("surr")&(grid(s)[1]>.85)&(grid(s)[0]<.53),dict(line=1500,sym=True,err=.002,close=3,gap=.0004,flange=.006)),
 ecover=("Trim","deck",lambda s:s.mask("black1368","black413","base*")&box(s,0,.50,.30,.80)&~(s.r<.2),dict(line=1500,sym=True,err=.0025,close=6,gap=-.008,flange=.006,minh=9000,lift=-.003,maxt=500,fill=lowrib)),
     glass_D=("Glass","over",lambda s:s.mask("glass")&daylight(s)&(grid(s)[1]<.585),dict(line=1500,err=.002,gap=-.0100,lift=-.0035,flange=0)),
 glass_Q=("Glass","over",lambda s:s.mask("glass")&daylight(s)&(grid(s)[1]>.585),dict(line=1500,err=.002,gap=-.0100,lift=-.0035,flange=0)),
 pillar=("Trim","over",pil,dict(line=2000,err=.0034,flange=.005,close=2,minc=150,minh=700,edge=1,gap=.0004)),
 skirt=("Trim","over",lambda s:s.mask("black363"),dict(line=2500,err=.0034,edge=1,flange=.008,maxt=160)),
 scoop=("Trim","over",lambda s:s.mask("black226"),dict(line=800,err=.002,edge=1,flange=.004)),
 frame=("Trim","front",lambda s:s.mask("black2250"),dict(line=1000,sym=True,err=.0028,edge=1,flange=.012,close=1,minc=200,maxt=380)),
 drl=("Headlights","front",lambda s:s.mask("drl"),dict(line=800,err=.0015,edge=0,flange=.006,minc=60,close=1)),
 drlT=("Trim","front",lambda s:s.mask("grille")&box(s,.44,.9,.42,.5),dict(line=800,err=.002,edge=1,flange=.006,minc=60,close=1)),
 lip=("Trim","front",lambda s:(s.mask("black2101")|s.mask("bmisc","grille")&(grid(s)[1]<.206))&(grid(s)[1]<.21),dict(line=9000,sym=True,err=.0030,edge=1,flange=.014,close=10,minc=200,fill=lambda s:dil(s.mask("bmisc"),2))),
 diffuser=("Trim","rear",lambda s:s.mask("black2884"),dict(line=1200,sym=True,err=.0034,edge=1,close=2,maxt=620,flange=.012)),
 vent_R=("Trim","rear",lambda s:s.mask("black541"),dict(line=1200,err=.0034,edge=1,close=2,flange=.010,maxt=260)),
 refl=("Taillights","rear",lambda s:s.mask("reflR"),dict(line=800,err=.0015,edge=1,close=1,flange=.006)),
)
_v=dict(lu=60,lv=300,thr=.004,edge=3,steep=4)
FIELDS=dict(side=(["fender","door","quarter"],dict(**_v,nrm=dict(lu=5000,lv=40000,thr=.030))),
 pillar=(["pillar"],dict(lu=900,lv=900,thr=.006,edge=2,steep=2,nrm=dict(lu=9000,lv=9000,thr=.02))),
 hood=(["hood"],dict(sym=True,lu=200,lv=200,thr=.004,edge=3,steep=4,nrm=dict(lu=5000,lv=9000,thr=.010))),
 roof=(["roof"],dict(sym=True,lu=1500,lv=1500,nrm=dict(lu=10000,lv=10000,thr=.01))),
 deck=(["deck"],dict(sym=True,lu=300,lv=40,thr=.003,edge=2,steep=4,nrm=dict(lu=6000,lv=400,thr=.010))),
 diffuser=(["diffuser"],dict(sym=True,lu=120,lv=60,thr=.004,edge=2,steep=4,nrm=dict(lu=1500,lv=700,thr=.012))),
 frame=(["frame"],dict(sym=True,lu=200,lv=40,thr=.004,edge=1,steep=4,nrm=dict(lu=3000,lv=300,thr=.012))),
 vent_R=(["vent_R"],dict(lu=80,lv=60,thr=.004,edge=1,steep=4,nrm=dict(lu=600,lv=500,thr=.012))),
 lip=(["lip"],dict(sym=True,lu=300,lv=20,thr=.005,edge=1,steep=4,nrm=dict(lu=4000,lv=200,thr=.012))),
 skirt=(["skirt"],dict(lu=60,lv=900,thr=.004,edge=1,steep=4,nrm=dict(lu=300,lv=9000,thr=.012))),
 ecover=(["ecover"],dict(sym=True,lu=900,lv=900,thr=.006,edge=3,steep=2,nrm=dict(lu=9000,lv=9000,thr=.02))),
 wing=(["wing"],dict(sym=True,lu=300,lv=60,thr=.003,edge=2,steep=4,nrm=dict(lu=6000,lv=900,thr=.012))),
 bumper_F=(["bumper_F"],dict(sym=True,lu=120,lv=40,thr=.004,edge=2,steep=3.5,nrm=dict(lu=7000,lv=1400,thr=.016))),
 bumper_R=(["bumper_R"],dict(sym=True,lu=150,lv=60,thr=.004,edge=3,steep=3.5,nrm=dict(lu=7000,lv=1600,thr=.014))))
