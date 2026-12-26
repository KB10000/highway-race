import sys,pickle,numpy as np
D=sys.argv[sys.argv.index("--")+1]
for n in("trunk","bumper_R"):
    d=pickle.load(open(D+f"/cache/{n}.pkl","rb")); print(n,[ (len(l),np.array(l).min(0).round(3).tolist(),np.array(l).max(0).round(3).tolist()) for l in d["loops"]])
    L=np.array(max(d["loops"],key=len)); V=np.array(d["v"]); print("near mark",np.sort(np.hypot(V[:,0],V[:,2]-.837))[:4].round(3))
    for x in(.1,.3,.45):
        print(x,[ (a+(b-a)*(x-a[0])/(b[0]-a[0])).round(3).tolist() for a,b in zip(L,np.roll(L,-1,0)) if (a[0]-x)*(b[0]-x)<0])
