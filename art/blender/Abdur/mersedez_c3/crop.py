# crop.py D in out scale x0 y0 x1 y1 [...] : nearest-scaled crops of cache pictures, coordinates kept by a tick every 50 px
import bpy,sys,numpy as np
D,f,out,s,*b=sys.argv[sys.argv.index("--")+1:]; s=int(s); i=bpy.data.images.load(f"{D}/{f}"); w,h=i.size; q=np.empty(w*h*4,np.float32); i.pixels.foreach_get(q); q=q.reshape(h,w,4)[::-1]; b=list(map(int,b))
for k in range(0,len(b),4):
    x0,y0,x1,y1=b[k:k+4]; m=np.repeat(np.repeat(q[y0:y1,x0:x1],s,0),s,1).copy()
    for x in range((x0+49)//50*50,x1,50): m[::3 if x%100 else 1,(x-x0)*s,:3]=(1,0,0) if x%100 else (0,0,1)
    for y in range((y0+49)//50*50,y1,50): m[(y-y0)*s,::3 if y%100 else 1,:3]=(1,0,0) if y%100 else (0,0,1)
    m=np.ascontiguousarray(m[::-1]); o=bpy.data.images.new("o",m.shape[1],m.shape[0]); o.pixels.foreach_set(m.ravel()); o.filepath_raw=f"{D}/{out}{k//4}.jpg"; o.file_format="JPEG"; o.save()
