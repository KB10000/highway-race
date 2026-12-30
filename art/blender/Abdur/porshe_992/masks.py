# masks.py D chart panel,panel.. : panel masks painted over the scan labels
import sys
D,ch,ns=sys.argv[sys.argv.index("--")+1:][:3]; W=D+"/cache"
for f in("panelkit","field","common","panels"): exec(open(f"{D}/{f}.py").read())
s=Scan(W,ch,json.load(open(W+"/labels.json"))); img=np.zeros((*s.L.shape,4),np.float32); img[...,3]=1; rng=np.random.RandomState(3); C=rng.rand(60,3)*.4+.1; ok=s.L>=0; img[ok,:3]=C[s.L[ok]]
for i,n in enumerate(ns.split(",")): p,c,mf,o=PANELS[n]; m=mf(s); img[m,:3]=[(1,.6,.2),(.3,1,.5),(.4,.7,1)][i%3]; print(n,int(m.sum())); fl=o["fill"](s) if "fill" in o else m&False; img[fl&~m,:3]=(1,1,1)
im=bpy.data.images.new("l",img.shape[1],img.shape[0]); im.pixels.foreach_set(img.ravel()); im.filepath_raw=f"{W}/mask_{ch}.png"; im.file_format="PNG"; im.save()
