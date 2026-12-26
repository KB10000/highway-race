# one.py D panel.. : dump facts on fitted panels: range of slopes, where the field differs from the scan
import sys
D,*ns=sys.argv[sys.argv.index("--")+1:]; W=D+"/cache"
for f in("panelkit","field","common","panels"): exec(open(f"{D}/{f}.py").read())
for n in ns:
    p,c,mf,o=PANELS[n]; s=Scan(W,c,json.load(open(W+"/labels.json"))); m=mf(s); z=np.load(f"{W}/field_{next(k for k,v in FIELDS.items() if n in v[0])}.npz"); e=np.where(m,(z["F"]-s.r)*1000,np.nan); print(n,"dev mm pct",np.nanpercentile(np.abs(e),[50,90,97,99.5]).round(1)); J,I=np.where(np.abs(np.nan_to_num(e))>4)
    im_=np.clip(np.nan_to_num(e)/20+.5,0,1); g=np.zeros((*m.shape,4),np.float32); g[...,3]=1; g[m,0]=im_[m]; g[m,1]=im_[m]; g[m,2]=.5; g=np.repeat(np.repeat(g,2,0),2,1)
    im=bpy.data.images.new("l",g.shape[1],g.shape[0]); im.pixels.foreach_set(np.ascontiguousarray(g).ravel()); im.filepath_raw=f"{D}/compare/dev_{n}.png"; im.file_format="PNG"; im.save()
