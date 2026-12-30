# edges.py D panel.. : outline points (x>=0) of fitted panels, thinned
import sys,pickle,numpy as np
D=sys.argv[1] if len(sys.argv)>1 else "."
for n in sys.argv[2:]:
    d=pickle.load(open(f"{D}/cache/{n}.pkl","rb"))
    for l in d["loops"]:
        P=np.array(l); s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]; k=int(min(40,max(8,s[-1]/.06))); i=np.unique([np.abs(s-t).argmin() for t in np.linspace(0,s[-1],k)]); print(n,len(P)," ".join("(%.3f %.3f %.3f)"%tuple(P[j]) for j in i))
