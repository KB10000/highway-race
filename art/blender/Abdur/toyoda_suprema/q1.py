import pickle,sys,numpy as np
W=sys.argv[sys.argv.index("--")+1] if "--" in sys.argv else "."
for n in ("duck","lamp_R","quarter","bumper_R","bumper_S","bumper_K","sill","diffuser","mark_R","tip"):
    d=pickle.load(open(W+"/cache/%s.pkl"%n,"rb"))
    for l in d["loops"]:
        l=np.array(l); print(n,d["part"],len(l),"min",l.min(0).round(3),"max",l.max(0).round(3))
def at(n,xs,ax=0):
    d=pickle.load(open(W+"/cache/%s.pkl"%n,"rb")); o=[]
    for x in xs:
        c=[]
        for l in d["loops"]:
            l=np.array(l)
            for a,b in zip(l,np.roll(l,-1,0)):
                if (a[ax]-x)*(b[ax]-x)<0: t=(x-a[ax])/(b[ax]-a[ax]); c.append(tuple((a+(b-a)*t).round(3)[[1,2]]))
        o.append((x,[tuple(map(float,q)) for q in sorted(c,key=lambda q:q[1])]))
    return o
for n in ("duck","lamp_R","bumper_R","quarter"):
    print(n); [print("  ",r) for r in at(n,(.1,.2,.3,.4,.5,.55,.6,.65,.7,.75,.8))]
