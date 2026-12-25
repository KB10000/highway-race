# lidfix.py (exec'd by asm.py before the panels are added): cuts the painted tab of the boot face off the lamp wedge
def cutabove(d,line,x0,x1,z0,z1):
    V=[tuple(p) for p in d["v"]]; F=[];N=[];o=0;ns=2*d["nsurf"]; nf=0; side=lambda p:line(abs(p[0]))-p[2]
    for i,t in enumerate(d["f"]):
        nn=d["n"][o:o+len(t)]; o+=len(t); P=[V[k] for k in t]; c=np.mean(P,0); keep=[(t,nn)]
        if x0<max(abs(p[0]) for p in P) and min(abs(p[0]) for p in P)<x1 and max(p[2] for p in P)>z0 and c[2]<z1 and any(side(p)<0 for p in P):
            Q=[];M=[]
            for a in range(len(t)):
                b=(a+1)%len(t); sa,sb=side(P[a]),side(P[b])
                if sa>=0: Q.append(t[a]); M.append(nn[a])
                if (sa>=0)!=(sb>=0):
                    k=sa/(sa-sb); V.append(tuple(np.array(P[a])+(np.array(P[b])-P[a])*k)); w=np.array(nn[a])+(np.array(nn[b])-np.array(nn[a]))*k; Q.append(len(V)-1); M.append(tuple(w/max(np.linalg.norm(w),1e-9)))
            keep=[((Q[0],Q[j],Q[j+1]),[M[0],M[j],M[j+1]]) for j in range(1,len(Q)-1)] if len(Q)>2 else []; nf+=1
        for f,m in keep: F.append(f); N+=list(m)
        if i+1==ns: d["_ns"]=len(F)
    d["v"]=V; d["f"]=F; d["n"]=N; say("lid tab: faces cut",nf)
cutabove(PD["trunkP"],lambda x:float(np.interp(x,[.342,.481,.557,.62],[.863,.832,.822,.814]))-.0035,.44,.60,.80,.90)
# the lid's rear edge meets the boot face in a crease, not a gap: its return strip is not needed there
def dropreturn(d,test):
    F=[];N=[];o=0;ns=2*d["nsurf"];c_=0
    for i,t in enumerate(d["f"]):
        nn=d["n"][o:o+len(t)]; o+=len(t)
        if i>=ns and test(np.mean([d["v"][k] for k in t],0)): c_+=1; continue
        F.append(t); N+=list(nn)
    d["f"]=F; d["n"]=N; say("returns dropped",c_)
dropreturn(PD["trunk"],lambda c:c[1]>2.03)
# straight lower bumper edge above the plate (the plate-lamp notches read as damage)
if "dbgb" in A: print("BMP",sorted({(round(abs(p[0]),3),round(p[1],3),round(p[2],4)) for p in PD["bumperR"]["v"] if abs(p[0])<.36 and p[2]<.63}))
_d=PD["bumperR"]; _ln=lambda x:float(np.interp(x,[0,.10,.30],[.6135,.6135,.6115])); _k=0
for i,p in enumerate(_d["v"]):
    if .03<abs(p[0])<.20 and _ln(abs(p[0]))<p[2]<.6245 and p[1]>2.3: _d["v"][i]=(p[0],p[1],_ln(abs(p[0]))); _k+=1
say("bumper edge points",_k)
