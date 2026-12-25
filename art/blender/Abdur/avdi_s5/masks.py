# masks.py D chart : every panel mask, crease and seam painted over the scan (check before fitting)
import sys,os,pickle
D,ch=sys.argv[sys.argv.index("--")+1:][:2]; W=D+"/cache"
for f in("panelkit","field","common","panels"): exec(open(f"{D}/{f}.py").read())
names=json.load(open(W+"/labels.json")); s=Scan(W,ch,names); creases(s); rng=np.random.RandomState(4); img=np.zeros((*s.L.shape,4),np.float32); img[...,3]=1; img[s.L>=0,:3]=.18; ov=np.zeros(s.L.shape,int)
for n,(p,c,mf,o) in PANELS.items():
    col=rng.rand(3)*.7+.3
    if c!=ch: continue
    m=mf(s); img[m,:3]=col; ov+=m; lab,k=comps(ero(m,1)); q=np.bincount(lab.ravel())[1:]; print(n,int(m.sum()),"pieces",sorted(q[q>60].tolist(),reverse=True)[:8])
img[ov>1,:3]=(1,0,0); img[s.CM,:3]=1
for k in getattr(s,"SM",{}):
    for a,b in np.round(s.SM[k]).astype(int):
        if 0<=b<img.shape[0] and 0<=a<img.shape[1]: img[b,a,:3]=(1,1,0)
print("overlap px",int((ov>1).sum())); 
if ch=="over": img=img.transpose(1,0,2)[::-1]
im=bpy.data.images.new("l",img.shape[1],img.shape[0]); im.pixels.foreach_set(np.ascontiguousarray(img).ravel()); im.filepath_raw=f"{W}/mask_{ch}.png"; im.file_format="PNG"; im.save()
