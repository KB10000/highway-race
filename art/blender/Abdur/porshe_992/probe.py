import sys
D=sys.argv[sys.argv.index("--")+1]; W=D+"/cache"
for f in("panelkit","common"): exec(open(f"{D}/{f}.py").read())
names=json.load(open(W+"/labels.json")); s=Scan(W,"deck",names); np.set_printoptions(linewidth=220,suppress=True)
for x in (40,90,150,220):
    print("x",x*.0025)
    for j in range(256,340,3):
        r=459-j; p=s.pos(s.u[x],s.v[r],s.r[r,x]); print(j,names[s.L[r,x]],p.round(4).tolist())
