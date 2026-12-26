import sys,json
D=sys.argv[sys.argv.index("--")+1]; W=D+"/cache"
for f in("panelkit","field","common","panels","crease_h"): exec(open(f"{D}/{f}.py").read())
names=json.load(open(W+"/labels.json"))
for ch,ms_ in (("trunk",("shell","badge","star")),("rear",("shell",))):
    s=Scan(W,ch,names); J=jump(s)*ero(s.mask(*ms_),6); print(ch,s.h,s.u[0],s.v[0],len(s.u),len(s.v))
    for u in np.arange(0,.95,.05):
        i=int(round((u-s.u[0])/s.h))
        if i>=J.shape[1]: break
        c=J[:,max(i-2,0):i+3].mean(1); o=[]
        for _ in range(5):
            j=int(c.argmax()); 
            if c[j]<.004: break
            o.append(f"{s.v[j]:.3f}:{c[j]:.3f}"); c[max(j-12,0):j+13]=0
        print(f"{u:.2f}"," ".join(o))
