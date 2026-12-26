import bpy,sys,numpy as np
o,n,*f=sys.argv[sys.argv.index("--")+2:]; n=int(n); A=[]
for p in f:
    i=bpy.data.images.load(p if ":" in p else sys.argv[sys.argv.index("--")+1]+"/"+p); w,h=i.size; q=np.empty(w*h*4,np.float32); i.pixels.foreach_get(q); A.append(q.reshape(h,w,4))
R=[np.concatenate(A[k:k+n]+[np.ones_like(A[0])]*(n-len(A[k:k+n])),1) for k in range(0,len(A),n)][::-1]; M=np.concatenate(R,0)
m=bpy.data.images.new("m",M.shape[1],M.shape[0]); m.pixels.foreach_set(M.ravel()); m.filepath_raw=sys.argv[sys.argv.index("--")+1]+"/"+o; m.file_format="JPEG"; m.save()
