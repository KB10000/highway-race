# crl.py D chart : list traced lines (id, ends in chart coordinates, length, strength)
import sys; A=sys.argv[sys.argv.index("--")+1:]; D=A[0]; W=D+"/cache"
for f in("panelkit","common","panels"): exec(open(f"{D}/{f}.py").read())
names=json.load(open(W+"/labels.json"))
for c in A[1:]:
    s=Scan(W,c,names); z=np.load(f"{W}/cr_{c}.npz"); print(c,z.files[:3],len(z.files))
    for k in sorted(z.files,key=lambda q:-len(z[q]))[:26]:
        L=z[k]; print(k,len(L),[(round(float(s.u[0]+L[i,0]*s.h),3),round(float(s.v[0]+L[i,1]*s.h),3)) for i in (0,len(L)//2,-1)])
