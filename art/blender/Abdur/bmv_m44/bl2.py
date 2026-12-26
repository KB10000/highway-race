import pickle,sys,numpy as np
D=sys.argv[sys.argv.index("--")+1]
for n in ("bumper_R","lidB","lidT","quarter"):
    d=pickle.load(open(f"{D}/cache/{n}.pkl","rb"))
    for k,l in enumerate(d["loops"]):
        l=np.array(l); q=[p for p in l if p[0]>-.001 and p[1]>2.2 and p[2]>.55]
        if len(q)>3: print("BL",n,k,len(l)," ".join("%.3f,%.3f,%.3f"%tuple(p) for p in q[::max(1,len(q)//34)]))
