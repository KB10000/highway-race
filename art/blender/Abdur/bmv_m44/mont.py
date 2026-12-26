# mont.py D out "a.png:scale" ... : stack pictures into one jpg
import bpy,sys,numpy as np
A=sys.argv[sys.argv.index("--")+1:]; D,out=A[:2]; R=[]
for a in A[2:]:
    f,k=(a.split(":")+["1"])[:2]; i=bpy.data.images.load(f"{D}/cache/{f}"); w,h=i.size; i.scale(int(w*float(k)),int(h*float(k))); w,h=i.size; R.append(np.array(i.pixels[:],np.float32).reshape(h,w,4)[::-1])
W=1940; rows=[]; cur=[]; cw=0
for r in R:
    if cw+r.shape[1]>W: rows.append(cur); cur=[]; cw=0
    cur.append(r); cw+=r.shape[1]+4
rows.append(cur); H=sum(max(r.shape[0] for r in q)+4 for q in rows); m=np.ones((H,W,4),np.float32); y=0
for q in rows:
    x=0
    for r in q: m[y:y+r.shape[0],x:x+r.shape[1]]=r[:,:W-x]; x+=r.shape[1]+4
    y+=max(r.shape[0] for r in q)+4
m=m[::-1]; i=bpy.data.images.new("o",m.shape[1],m.shape[0]); i.pixels.foreach_set(m.ravel()); i.filepath_raw=f"{D}/compare/{out}.jpg"; i.file_format="JPEG"; i.save()
