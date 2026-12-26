# labgrid.py D out chart:u0,u1,v0,v1,scale ... : label picture parts with a grid (thin .05, thick .25 m), stacked in one sheet
import bpy,sys,numpy as np
D,out,*C=sys.argv[sys.argv.index("--")+1:]; R=[]
for c in C:
    n,q=c.split(":"); u0,u1,v0,v1,k=map(float,q.split(",")); k=int(k); z=np.load(f"{D}/cache/scan_{n}.npz"); u,v=z["u"],z["v"]; i=bpy.data.images.load(f"{D}/cache/lab_{n}.png"); w,h=i.size; p=np.empty(w*h*4,np.float32); i.pixels.foreach_get(p); p=p.reshape(h,w,4)
    a,b=np.searchsorted(u,[u0,u1]); c_,d=np.searchsorted(v,[v0,v1]); p=p[c_:d,a:b].repeat(k,0).repeat(k,1).copy(); uu=u[a:b].repeat(k); vv=v[c_:d].repeat(k)
    for ax,x in ((1,uu),(0,vv)):
        for s,al,cc in ((.05,.28,(0,0,0)),(.25,.75,(1,0,0))):
            g=np.floor(x/s+1e-6); e=np.where(np.diff(g)>0)[0]+1
            for j in e:
                if ax: p[:,j,:3]=p[:,j,:3]*(1-al)+al*np.array(cc)
                else: p[j,:,:3]=p[j,:,:3]*(1-al)+al*np.array(cc)
    p[...,3]=1; R.append(p[::-1])
W=max(r.shape[1] for r in R); m=np.concatenate([np.pad(r,((0,8),(0,W-r.shape[1]),(0,0)),constant_values=1) for r in R],0)[::-1]; h,w=m.shape[:2]
i=bpy.data.images.new("o",w,h); i.pixels.foreach_set(m.astype(np.float32).ravel()); i.filepath_raw=D+"/compare/"+out; i.file_format="JPEG"; i.save(); print(w,h)
