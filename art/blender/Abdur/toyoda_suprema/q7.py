import pickle,sys,numpy as np
W=sys.argv[sys.argv.index("--")+1]
for n in ("hatch","hborder","roof","ditch","glass_Q","windshield","quarter"):
    d=pickle.load(open(W+"/cache/%s.pkl"%n,"rb"))
    for i,l in enumerate(d["loops"]): l=np.array(l); print(n,i,len(l),l.min(0).round(3),l.max(0).round(3))
