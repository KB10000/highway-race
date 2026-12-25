# sheet2.py D out cols w img... : tiles pictures (paths relative to D)
import bpy,sys,numpy as np
A=sys.argv[sys.argv.index("--")+1:]; D,out,C,w=A[0],A[1],int(A[2]),int(A[3]); T=[]
for p in A[4:]:
    i=bpy.data.images.load(D+"/"+p); W,H=i.size; i.scale(w,int(H*w/W)); a=np.empty(w*i.size[1]*4,np.float32); i.pixels.foreach_get(a); T.append(a.reshape(i.size[1],w,4))
R=[]
for k in range(0,len(T),C):
    r=T[k:k+C]; h=max(t.shape[0] for t in r); r=[np.pad(t,((h-t.shape[0],0),(0,0),(0,0))) for t in r]+[np.zeros((h,w,4),np.float32)]*(C-len(r)); R.insert(0,np.concatenate(r,1))
a=np.concatenate(R,0); a[...,3]=1; o=bpy.data.images.new("o",a.shape[1],a.shape[0]); o.pixels.foreach_set(a.ravel()); o.filepath_raw=D+"/"+out; o.file_format="JPEG"; o.save()
