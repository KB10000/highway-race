import sys,json,pickle
D=sys.argv[sys.argv.index("--")+1]; W=D+"/cache"
for f in("panelkit","field","common","panels"): exec(open(f"{D}/{f}.py").read())
names=json.load(open(W+"/labels.json")); s=Scan(W,"trunk",names); m=PANELS["trunk"][2](s); f=PANELS["trunk"][3]["fill"](s)
for v in(.17,.19,.21,.23,.25): j=int((v-s.v[0])/s.h); print(v,[names[int(q)] if q>=0 else -1 for q in s.L[j,:30:6]] if isinstance(names,list) else s.L[j,:30:6],m[j,:30:6],f[j,:30:6],s.r[j,:30:6].round(3))
d=pickle.load(open(W+"/trunk.pkl","rb")); V=np.array(d["v"]); F=[t for t in d["f"][:d["nsurf"]]]
c=[V[list(t)].mean(0) for t in F]; print("tris over mark",sum(1 for t in F if (lambda q:min(q[:,0])<.03 and min(q[:,2])<.837<max(q[:,2]))(V[list(t)])), len(F))
