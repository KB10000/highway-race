# maskpic.py D chart u0 u1 v0 v1 panel,panel.. : labels in grey, chosen panel masks tinted, one chart cell = k px -> compare/mask.jpg
import sys; A=sys.argv[sys.argv.index("--")+1:]; D=A[0]; W=D+"/cache"
for f in("panelkit","common","panels"): exec(open(f"{D}/{f}.py").read())
names=json.load(open(W+"/labels.json")); s=Scan(W,A[1],names); u0,u1,v0,v1=map(float,A[2:6]); i0,i1=[int((u-s.u[0])/s.h) for u in(u0,u1)]; j0,j1=[int((v-s.v[0])/s.h) for v in(v0,v1)]
L=s.L[j0:j1,i0:i1]; rng=np.random.default_rng(3); C=rng.random((len(names)+1,3))*.5; I=C[L]; I[L<0]=1
for q,c in zip(A[6].split(","),((1,0,0),(0,1,0),(0,.4,1))): m=PANELS[q][2](s)[j0:j1,i0:i1]; I[m]=I[m]*.5+np.array(c)*.5
print({names[k]:int((L==k).sum()) for k in np.unique(L) if k>=0}, "h",s.h, "hole",int((L<0).sum()))
k=max(1,900//I.shape[1]); I=np.repeat(np.repeat(I,k,0),k,1); m=np.ones((*I.shape[:2],4),np.float32); m[...,:3]=I
i=bpy.data.images.new("o",m.shape[1],m.shape[0]); i.pixels.foreach_set(m.ravel()); i.filepath_raw=D+"/compare/mask.jpg"; i.file_format="JPEG"; i.save()
