import pickle,numpy as np,sys
for n in sys.argv[1:]:
    d=pickle.load(open(f"cache/{n}.pkl","rb"))
    for l in d["loops"]:
        l=np.array(l); s=max(1,len(l)//40); print(n,len(l)," ".join(f"{p[0]:.3f},{p[1]:.3f},{p[2]:.3f}" for p in l[::s]))
