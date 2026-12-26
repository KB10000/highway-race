# sheet.py D out.jpg cols width img img ... : contact sheet
import bpy,sys,numpy as np
A=sys.argv[sys.argv.index("--")+1:]; D,out,c,w=A[0],A[1],int(A[2]),int(A[3]); R=[]
for p in A[4:]:
    i=bpy.data.images.load(D+"/"+p); a,b=i.size; i.scale(w,int(b*w/a)); a,b=i.size; q=np.empty(a*b*4,np.float32); i.pixels.foreach_get(q); R.append(q.reshape(b,a,4)[::-1])
rows=[]
for k in range(0,len(R),c):
    g=R[k:k+c]; h=max(x.shape[0] for x in g); rows.append(np.concatenate([np.pad(x,((0,h-x.shape[0]),(0,6),(0,0)),constant_values=1) for x in g]+[np.ones((h,(w+6)*(c-len(g)),4),np.float32)],1))
m=np.concatenate(rows,0)[::-1]; h,W=m.shape[:2]; i=bpy.data.images.new("o",W,h); i.pixels.foreach_set(m.ravel()); i.filepath_raw=D+"/"+out; i.file_format="JPEG"; i.save()
