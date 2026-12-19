# every outside panel: name -> (part, chart, mask function, options)
hand=lambda s:s.mask("lajsnaFL|paint","lajsnaRL|paint")
def hi(s): return s.v[:,None]>.2
def grid(s): return np.meshgrid(s.u,s.v)
def lipline(u): return np.interp(u,[0,.30,.40,.50,.56,.65,.72,.765,.81,.855,.90,1.05],[.2195,.2205,.2240,.2255,.2290,.2320,.2350,.2380,.2425,.2480,.2520,.2600])   # measured step between bumper and lip
def above(s): U,V=grid(s); return V>lipline(U)+.002
def nick(s): U,V=grid(s); return (U>.49)&(U<.575)&(np.abs(V-.339)<.015)
def band(s):
    U,V=grid(s); h=.021*np.sqrt(np.clip((.955-U)/.11,0,1)); return np.abs(V-(.782+.03*(U-.6)))<h   # clear strip across the tail lamp
def notch(s): U,V=grid(s); return s.mask("body_sedan|tepih")&(U>.44)&(U<1.06)&(V>.60)&(V<.80)   # corners between lamp, trunk and bumper that the scan saw through
PANELS=dict(
 fender=("Body","side",lambda s:s.mask("fender_L|paint"),dict(line=2500,edge=2,steep=1.6)),
 door_F=("Body","side",lambda s:s.mask("door_FL|paint","door_FL|chrome","lajsnaFL|paint"),dict(line=2500,fill=lambda s:dil(hand(s),36))),
 door_R=("Body","side",lambda s:s.mask("door_RL_sedan|paint","door_RL_sedan|chrome","lajsnaRL|paint"),dict(line=2500,fill=lambda s:dil(hand(s),36))),
 quarter=("Body","side",lambda s:s.mask("body_sedan|paint"),dict(line=2500,maxt=3500,steep=1.6,open=4)),
 hood=("Body","top",lambda s:s.mask("hood|paint"),dict(gap=-.0012,line=2500,sym=True,it=200,tau=.0005,nsig=.05,edge=1,ek=5,err=.0016)),
 roof=("Body","top",lambda s:s.mask("roof_sedan|*"),dict(line=2500,sym=True,fill=lambda s:dil(s.mask("roof_sedan|black"),4))),
 trunk=("Body","trunk",lambda s:s.mask("trunk_sedan|*"),dict(line=2500,sym=True,flat=.085,soft=3,ridge=[[(0,.360),(.11,.363),(.28,.370),(.39,.378),(.5,.385),(.61,.398)],[(0,.257),(.34,.258)],[(0,.060),(.28,.0625)],[(0,.035),(.39,.035)]],fill=lambda s:dil(s.mask("trunk_sedan|chrome"),9)|((grid(s)[0]<.06)&(np.abs(grid(s)[1]-.312)<.040)))),
 bumper_F=("Body","front",lambda s:s.mask("bumper_F_amg|paint")&above(s),dict(line=6000,fill=nick,sym=True,soft=3,ridge=[[(0,.500),(.125,.493),(.205,.493),(.285,.500),(.325,.515),(.405,.523),(.445,.530),(.485,.540),(.525,.553)],[(.365,.495),(.445,.505),(.525,.513),(.605,.523),(.685,.535),(.765,.550),(.845,.573),(.925,.608)]],maxt=4400,err=.0015,close=4,minc=3000,it=200,tau=.0005,nsig=.14,edge=1,steep=2.0,ek=5)),
 lip=("Body","front",lambda s:s.mask("bumper_F_amg|paint")&~above(s),dict(line=6000,sym=True,err=.0013,it=160,tau=.0006,nsig=.16,edge=2,steep=2.0,ek=5,minc=200,gap=.0004,flange=.010)),
 bumper_R=("Body","rear",lambda s:s.mask("bumper_RAMG|paint")|notch(s),dict(fill=lambda s:dil(notch(s),5),line=500,sym=True,soft=3,maxt=4400,err=.0018,it=220,tau=.0008,nsig=.16,edge=3,steep=2.5)),
 windshield=("Glass","top",lambda s:s.mask("windshield|*"),dict(sym=True,close=6,minh=6000,err=.002)),
 rearglass=("Glass","top",lambda s:s.mask("rearglass_sedan|*"),dict(sym=True,err=.002)),
 glass_F=("Glass","side",lambda s:s.mask("doorglass_FL|*"),dict(err=.002)),
 glass_R=("Glass","side",lambda s:s.mask("doorglass_RL_sedan|*"),dict(err=.002)),
 frames=("Trim","side",lambda s:s.mask("door_FL|black","door_RL_sedan|black","lajsnaFL|black","lajsnaRL|black","body_sedan|chrome")&hi(s),dict(err=.002,close=1,minc=150,gap=.0004,edge=1)),
 lamp_F=("Headlights","front",lambda s:s.mask("headlightglass_halogen_L|*","headlight_L|*"),dict(line=2500,err=.0015,it=120,tau=.0005,nsig=.08,ek=5,fill=lambda s:dil(s.mask("headlight_L|*"),2)&~s.mask("headlightglass_halogen_L|*"))),
 lamp_R=("Taillights","rear",lambda s:s.mask("taillight_euro_L|*")&~band(s),dict(line=2500,err=.0015,it=500,tau=.004,nsig=.3)),
 lamp_B=("Chrome","rear",lambda s:s.mask("taillight_euro_L|*")&band(s),dict(line=2500,err=.0015,it=500,tau=.004,nsig=.3)),
 strip=("Chrome","trunk",lambda s:s.mask("trunk_sedan|chrome"),dict(sym=True,err=.0015,minc=60,edge=1,flange=.006)),
)
GROUPS=[["quarter","lamp_F"],["hood","door_F","bumper_F","lip","windshield"],["door_R","trunk","fender","glass_F","rearglass"],["roof","bumper_R","frames","glass_R","lamp_R","lamp_B"]]
FIELDS=dict(side=(["fender","door_F","door_R","quarter"],dict(lu=1200,lv=60,thr=.005,edge=2,steep=4,nrm=dict(lu=40000,lv=2500,thr=.009))),hood=(["hood"],dict(sym=True,lu=300,lv=300,thr=.005,edge=2,steep=4,nrm=dict(lu=20000,lv=20000,thr=.012))),roof=(["roof"],dict(sym=True,lu=1500,lv=1500,nrm=dict(lu=10000,lv=10000,thr=.01))),trunk=(["trunk"],dict(sym=True,lu=800,lv=40,thr=.003,edge=2,steep=4,nrm=dict(lu=40000,lv=900,thr=.012,skip=(9,.045,.26)))),
 bumper_F=(["bumper_F"],dict(sym=True,lu=400,lv=40,thr=.005,edge=2,steep=3,nrm=dict(lu=9000,lv=500,thr=.04))),lip=(["lip"],dict(sym=True,lu=800,lv=30,thr=.006,edge=2,nrm=dict(lu=10000,lv=300,thr=.012))),bumper_R=(["bumper_R"],dict(sym=True,lu=400,lv=40,thr=.005,edge=2,steep=3,nrm=dict(lu=9000,lv=500,thr=.04))))
