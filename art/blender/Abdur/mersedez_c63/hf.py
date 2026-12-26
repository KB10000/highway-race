import sys,json
D=sys.argv[sys.argv.index("--")+1]; W=D+"/cache"
for f in("panelkit","field","common","panels"): exec(open(f"{D}/{f}.py").read())
names=json.load(open(W+"/labels.json")); s=Scan(W,"side",names); J=jump(s); F=np.load(W+"/field_side.npz"); print(s.h)
for u in np.arange(-1.10,-.80,.03):
    i=int(round((u-s.u[0])/s.h)); j0,j1=[int(round((v-s.v[0])/s.h)) for v in(-.08,.10)]
    c=J[j0:j1,i-1:i+2].mean(1).copy(); o=[]
    for _ in range(3): k=int(c.argmax()); o.append(f"{s.v[j0+k]:.3f}:{c[k]:.3f}"); c[max(k-6,0):k+7]=0
    d=(F["F"][j0:j1:8,i]-s.r[j0:j1:8,i])*1000; print(f"{u:.2f}",o,"dev",np.round(d,1).tolist())
