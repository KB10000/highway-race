import pickle,sys,numpy as np
W=sys.argv[sys.argv.index("--")+1]
def ed(n,xs,ax,o):
    L=[np.array(l) for l in pickle.load(open(W+"/cache/%s.pkl"%n,"rb"))["loops"]]; print(n,[len(l) for l in L])
    for x in xs:
        c=[]
        for l in L:
            for a,b in zip(l,np.roll(l,-1,0)):
                if (a[ax]-x)*(b[ax]-x)<0: t=(x-a[ax])/(b[ax]-a[ax]); c.append((a+(b-a)*t).round(3).tolist())
        print("  ",x,sorted(c,key=lambda p:p[o]))
ed("hood",(.01,.3,.6,.7),0,1); ed("wborder",(.01,.3,.6,.7),0,1); ed("pillar",(-.5,-.4,-.3,-.2),1,2); ed("glass_D",(-.2,-.1,0),1,2); ed("door",(.4,.6),1,2)
