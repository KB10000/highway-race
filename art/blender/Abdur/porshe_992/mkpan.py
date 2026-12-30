import re
m=open("panels.py").read(); o=open("../P992_work/panels.py").read().replace("\r","")
tail=m[m.index("def settle("):]; tail=tail[:tail.index("RIDGE=()")]
head=o[:o.index("PANELS=dict(")]
head=re.sub(r"FL=\[.*?\]   #","FL=[(0,.555),(.42,.556),(.85,.561),(1.06,.576),(1.18,.583),(1.45,.588)]   #",head)
head=re.sub(r"RL=\[.*?\]   ","RL=[(0,.79),(1.0,.783),(1.325,.7585),(1.38,.740),(1.45,.715)]   ",head).replace("y-1.30","y-1.30")
b=o[o.index("PANELS=dict("):o.index("_v=dict(")]
T={"hood":dict(err=.0012,minh=100,maxt=5200),"fender":dict(err=.0015,maxt=5200),"door":dict(err=.0015,maxt=5200,minh=6000),"quarter":dict(err=.0015,maxt=7500),"roof":dict(err=.0013,maxt=5200),
 "bumper_F":dict(err=.0015,maxt=8000,close=1,line=1800),"bumper_R":dict(err=.0016,maxt=7500),"deck":dict(err=.0012,maxt=4500),"wing":dict(err=.0010,maxt=4000),"diffuser":dict(err=.0012,maxt=5200),"vent_R":dict(err=.0014,maxt=1800),
 "frame":dict(err=.0014,maxt=1800),"lip":dict(err=.0014,maxt=2600),"skirt":dict(err=.0016,maxt=900),"pillar":dict(err=.0018,maxt=3000),"lampR":dict(err=.0011,maxt=2600),"lamp_F":dict(err=.0010,maxt=2600)}
L=[]
for l in b.split("\n"):
    k=re.match(r"\s*(\w+)=\(",l); k=k and k.group(1)
    if k in("handle","deck2","lback","ecover"): continue
    if k=="door": l=' door=("Body","over",lambda s:s.mask("door")|hand(s),dict(gap=.0017,flange=.022,line=2500,edge=3,err=.0022,maxt=3000,minh=200,fill=hand)),'
    if k=="deck": l=' deck=("Body","deck",lambda s:s.mask("deck"),dict(gap=.0017,line=1500,sym=True,edge=2,err=.0020,maxt=2000)),'
    for a,v in T.get(k,{}).items(): 
        l,n=re.subn(rf"(?<=[(,]){a}=[\d.]+",f"{a}={v}",l) 
        if not n: l=l[:l.rindex("))")]+f",{a}={v}))"+l[l.rindex("))")+2:]
    L.append(l)
b="\n".join(L)
open("panels.py","w").write(head+'def hand(s): return dil(s.mask("handle"),20)\n'+b+'''for _k,(_p,_c,_m,_o) in PANELS.items(): _o.setdefault("err",.0022); _o.setdefault("maxt",3200)
_v=dict(lu=60,lv=300,thr=.004,edge=3,steep=4)
FIELDS=dict(side=(["fender","door","quarter"],dict(_v,nrm=dict(lu=2500,lv=20000,thr=.02))),
 pillar=(["pillar"],dict(lu=300,lv=300,thr=.004,edge=2,steep=2,nrm=dict(lu=6000,lv=6000,thr=.02))),
 hood=(["hood"],dict(sym=True,lu=90,lv=170,thr=.003,edge=3,steep=5,nrm=dict(lu=260,lv=900,thr=.004))),
 roof=(["roof"],dict(sym=True,lu=1500,lv=1500,nrm=dict(lu=10000,lv=10000,thr=.01))),
 deck=(["deck"],dict(sym=True,lu=100,lv=30,thr=.003,edge=2,steep=6,nrm=dict(lu=1500,lv=60,thr=.06))),
 diffuser=(["diffuser"],dict(sym=True,lu=60,lv=20,thr=.004,edge=2,steep=6,nrm=dict(lu=600,lv=60,thr=.05))),
 frame=(["frame"],dict(sym=True,lu=100,lv=20,thr=.004,edge=1,steep=5,nrm=dict(lu=1500,lv=100,thr=.03))),
 vent_R=(["vent_R"],dict(lu=40,lv=30,thr=.004,edge=1,steep=5,nrm=dict(lu=400,lv=300,thr=.03))),
 lip=(["lip"],dict(sym=True,lu=300,lv=20,thr=.005,edge=1,steep=4,nrm=dict(lu=4000,lv=200,thr=.012))),
 skirt=(["skirt"],dict(lu=60,lv=900,thr=.004,edge=1,steep=4,nrm=dict(lu=300,lv=9000,thr=.012))),
 wing=(["wing"],dict(sym=True,lu=150,lv=30,thr=.003,edge=2,steep=6,nrm=dict(lu=3000,lv=200,thr=.03))),
 bumper_F=(["bumper_F"],dict(sym=True,lu=150,lv=35,thr=.004,edge=2,steep=6,nrm=dict(lu=2500,lv=250,thr=.05))),
 bumper_R=(["bumper_R"],dict(sym=True,lu=150,lv=30,thr=.004,edge=2,steep=6,nrm=dict(lu=2500,lv=250,thr=.04))))
JOBS=dict(a=["=side","fender","door"],b=["=bumper_F","bumper_F","skirt","scoop","frame","drl","drlT","lip","marker"],c=["=roof","roof","lamp_F","lampR","lampB","brake3","glass_D","glass_Q","pillar","windshield","wborder","cowl","hatch","hborder"],d=["=hood","hood"],e=["=deck","deck","wing"],f=["=bumper_R","bumper_R","diffuser","vent_R","refl"],a2=["quarter"])
CREASE={}
CRKEEP={}
EXTRA={}
'''+tail+"RIDGE=()\n")
