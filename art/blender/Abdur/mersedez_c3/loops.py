# loops.py D names: outlines of panels
import sys,pickle,numpy as np
D,*N=sys.argv[sys.argv.index("--")+1:]
for n in N:
    d=pickle.load(open(f"{D}/cache/{n}.pkl","rb"))
    for i,l in enumerate(d["loops"]):
        l=np.array(l); print(n,i,len(l),l.min(0).round(3),l.max(0).round(3)); s=max(1,len(l)//26); print("   "," ".join("(%.3f,%.3f,%.3f)"%tuple(p) for p in l[::s]))
