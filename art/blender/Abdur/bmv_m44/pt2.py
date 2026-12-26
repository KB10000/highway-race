import sys,pickle,numpy as np
D=sys.argv[sys.argv.index("--")+1]
d=pickle.load(open(D+"/cache/skirt.pkl","rb")); V=np.vstack(d["loops"])
for y in np.arange(-.95,.96,.1):
    q=V[abs(V[:,1]-y)<.05]; print(round(y,2),q.min(0).round(3).tolist(),q.max(0).round(3).tolist()) if len(q) else 0
for n in("sill","hood","windshield","surr"):
    d=pickle.load(open(D+f"/cache/{n}.pkl","rb")); print(n,[(len(l),np.array(l).min(0).round(3).tolist(),np.array(l).max(0).round(3).tolist()) for l in d["loops"]])
